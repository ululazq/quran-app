import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/backsound_model.dart';
import '../models/ayah_model.dart';
import '../models/qari_model.dart';
import '../models/surah_model.dart';
import 'ambient_mixer.dart';

/// One shuffled order of all surahs that survives reloading the playlist, so
/// that swiping, the skip buttons and auto-advance agree. just_audio's own
/// order changes on every load, hence the ignored callbacks.
class _SurahOrder extends ShuffleOrder {
  _SurahOrder(int count) : indices = [for (var i = 0; i < count; i++) i];

  @override
  final List<int> indices;

  void reshuffle({required int first}) {
    indices
      ..shuffle()
      ..remove(first)
      ..insert(0, first);
  }

  @override
  void shuffle({int? initialIndex}) {}
  @override
  void insert(int index, int count) {}
  @override
  void removeRange(int start, int end) {}
  @override
  void clear() {}
}

/// Plays all 114 surahs of one reciter as a native playlist, so that
/// auto-advance, repeat and shuffle keep working with the screen off.
class AudioPlayerService extends ChangeNotifier {
  AudioPlayerService({
    required SharedPreferences prefs,
    required List<Surah> surahs,
    AudioPlayer? player,
    AmbientMixer? ambient,
    Future<List<VerseTiming>> Function(Surah, Qari)? loadTimings,
  }) : assert(surahs.length == 114),
       _prefs = prefs,
       _surahs = surahs,
       _player = player ?? AudioPlayer(),
       _ambient = ambient ?? AmbientMixer(),
       _loadTimings = loadTimings;

  static const _qariKey = 'qari';
  static const _recentQarisKey = 'recent_qaris';
  static const _surahKey = 'last_surah';
  static const _positionKey = 'last_position_ms';
  static const _loopKey = 'loop_mode';
  static const _shuffleKey = 'shuffle';
  static const _quranVolumeKey = 'quran_volume';
  static const _ambientVolumeKey = 'ambient_volume';
  static const _backsoundKey = 'backsound';
  static const _backgroundPlayKey = 'background_play';
  static const _videoKey = 'video_background';

  final SharedPreferences _prefs;
  final List<Surah> _surahs;
  final AudioPlayer _player;
  final AmbientMixer _ambient;
  final Future<List<VerseTiming>> Function(Surah, Qari)? _loadTimings;
  late final _sequentialOrder = [for (var i = 0; i < _surahs.length; i++) i];
  late final _shuffledOrder = _SurahOrder(_surahs.length);
  final _subscriptions = <StreamSubscription<void>>[];

  Qari _qari = Qari.defaultQari;
  List<int> _recentQariIds = const [];
  Surah? _surah;
  final _position = ValueNotifier(Duration.zero);
  bool _isPlaying = false;
  bool _isBuffering = false;
  String? _error;
  LoopMode _loopMode = LoopMode.all;
  bool _shuffle = false;
  double _quranVolume = 1;
  double _ambientVolume = 0.5;
  Backsound? _backsound;
  bool _backgroundPlay = true;
  bool _videoBackground = true;

  /// Reciter whose playlist the native player holds; null forces a reload.
  Qari? _loadedQari;
  int _loadRequest = 0;

  /// Reciter whose recording [_position] still refers to while the matching
  /// position in the new reciter's recording is looked up.
  Qari? _switchingFrom;
  bool _playAfterSwitch = false;
  bool _isLoading = false;

  /// Index requested from the native player. Events for the previous track can
  /// still arrive after a seek and must not flip the title back.
  int? _pendingIndex;
  DateTime _positionSavedAt = DateTime.fromMillisecondsSinceEpoch(0);

  Timer? _sleepTimer;
  Timer? _sleepTicker;
  DateTime? _sleepEndsAt;
  int _sleepMinutes = 0;

  Qari get currentQari => _qari;

  /// Most recent first, starting with the current reciter.
  List<int> get recentQariIds => _recentQariIds;
  Surah? get currentSurah => _surah;

  /// Surah indices in the order that next, previous and swiping follow.
  List<int> get playOrder => _shuffle ? _shuffledOrder.indices : _sequentialOrder;
  Duration get duration => _loadedQari != _qari ? Duration.zero : _player.duration ?? Duration.zero;

  /// Kept out of [notifyListeners]: it changes several times per second.
  ValueListenable<Duration> get position => _position;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering || _isLoading;
  String? get error => _error;
  LoopMode get loopMode => _loopMode;
  bool get isShuffle => _shuffle;
  double get quranVolume => _quranVolume;
  double get ambientVolume => _ambientVolume;
  Backsound? get backsound => _backsound;
  bool get backgroundPlay => _backgroundPlay;
  bool get videoBackground => _videoBackground;
  int get sleepTimerMinutes => _sleepMinutes;
  int get sleepMinutesLeft {
    final end = _sleepEndsAt;
    if (end == null) return 0;
    return (end.difference(DateTime.now()).inSeconds / 60).ceil().clamp(0, _sleepMinutes);
  }

  /// Must run before the first [AudioPlayer] is created.
  static Future<void> initBackground() async {
    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'io.github.ululazq.quranizer.audio',
        androidNotificationChannelName: 'Pemutaran Al-Quran',
        androidNotificationOngoing: true,
        androidNotificationIcon: 'drawable/ic_stat_quran',
      );
    } catch (e) {
      debugPrint('Background audio unavailable: $e');
    }
  }

  Future<void> initialize() async {
    _restore();
    _subscriptions.addAll([
      _player.playerStateStream.listen(_onPlayerState, onError: _ignore),
      _player.playbackEventStream.listen((_) => _syncTrack(), onError: _ignore),
      _player.durationStream.listen((_) => notifyListeners(), onError: _ignore),
      _player.positionStream.listen(_onPosition, onError: _ignore),
      _player.errorStream.listen(_onError),
    ]);
    try {
      await _player.setVolume(_quranVolume);
      await _player.setLoopMode(_loopMode);
      await _ambient.setVolume(_ambientVolume);
      await _ambient.select(_backsound?.assetPath);
    } catch (e) {
      debugPrint('Player setup: $e');
    }
  }

  // Errors are reported once, through errorStream.
  static void _ignore(Object _, StackTrace __) {}

  void _restore() {
    try {
      final qari = _prefs.getString(_qariKey);
      if (qari != null) _qari = Qari.fromJson(jsonDecode(qari) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Saved reciter ignored: $e');
    }
    _recentQariIds = [
      _qari.id,
      ...(_prefs.getStringList(_recentQarisKey) ?? const [])
          .map(int.tryParse)
          .whereType<int>()
          .where((id) => id != _qari.id),
    ];
    final surah = _prefs.getInt(_surahKey);
    if (surah != null && surah >= 1 && surah <= _surahs.length) {
      _surah = _surahs[surah - 1];
      _position.value = Duration(milliseconds: _prefs.getInt(_positionKey) ?? 0);
    }
    _loopMode = LoopMode.values.asNameMap()[_prefs.getString(_loopKey)] ?? LoopMode.all;
    _shuffle = _prefs.getBool(_shuffleKey) ?? false;
    if (_shuffle) _shuffledOrder.reshuffle(first: (_surah?.number ?? 1) - 1);
    _quranVolume = (_prefs.getDouble(_quranVolumeKey) ?? 1).clamp(0, 1).toDouble();
    _ambientVolume = (_prefs.getDouble(_ambientVolumeKey) ?? 0.5).clamp(0, 1).toDouble();
    _backsound = Backsound.byId(_prefs.getString(_backsoundKey));
    _backgroundPlay = _prefs.getBool(_backgroundPlayKey) ?? true;
    _videoBackground = _prefs.getBool(_videoKey) ?? true;
  }

  void _onPlayerState(PlayerState state) {
    if (state.playing && state.processingState == ProcessingState.completed && !_isLoading) {
      _finishPlaylist();
      return;
    }
    final playing = state.playing && state.processingState != ProcessingState.idle;
    final buffering =
        state.playing &&
        (state.processingState == ProcessingState.buffering || state.processingState == ProcessingState.loading);
    if (playing != _isPlaying) {
      _ambient.setPlaying(playing);
      if (!playing) _savePosition();
    }
    if (playing != _isPlaying || buffering != _isBuffering) {
      _isPlaying = playing;
      _isBuffering = buffering;
      notifyListeners();
    }
  }

  Future<void> _finishPlaylist() async {
    await _player.pause();
    await _player.seek(Duration.zero, index: _player.currentIndex);
  }

  void _syncTrack() {
    final index = _player.currentIndex;
    if (_isLoading || index == null || index >= _surahs.length) return;
    if (_pendingIndex != null) {
      if (index != _pendingIndex) return;
      _pendingIndex = null;
    }
    // Until this reciter's playlist is loaded the native index says nothing about _surah.
    if (_loadedQari != _qari || _surah?.number == index + 1) return;
    _surah = _surahs[index];
    _position.value = Duration.zero;
    _saveTrack();
    notifyListeners();
  }

  void _onPosition(Duration position) {
    if (_isLoading || _loadedQari != _qari || _pendingIndex != null) return;
    if (_player.processingState == ProcessingState.idle) return;
    _position.value = position;
    if (_isPlaying && DateTime.now().difference(_positionSavedAt) > const Duration(seconds: 10)) {
      _savePosition();
    }
  }

  void _onError(PlayerException e) {
    debugPrint('Playback error: $e');
    _fail();
  }

  void _fail() {
    // Forces the next attempt to rebuild the playlist at the kept position.
    _loadedQari = null;
    _pendingIndex = null;
    _isLoading = false;
    _error = 'Audio gagal dimuat. Periksa koneksi internet lalu coba lagi.';
    _player.pause();
    notifyListeners();
  }

  Future<void> play(Surah surah, {Qari? qari, Duration position = Duration.zero}) async {
    final request = ++_loadRequest;
    final target = qari ?? _qari;
    final index = surah.number - 1;
    _switchingFrom = null;
    _qari = target;
    _surah = surah;
    _position.value = position;
    _error = null;
    _isLoading = true;
    _pendingIndex = index;
    _saveTrack();
    notifyListeners();

    try {
      if (_loadedQari == target) {
        await _player.seek(position, index: index);
      } else {
        _loadedQari = null;
        await _player.setAudioSources(
          _buildPlaylist(target),
          initialIndex: index,
          initialPosition: position,
          shuffleOrder: _shuffledOrder,
        );
        if (request != _loadRequest) return;
        _loadedQari = target;
        if (_shuffle) await _player.setShuffleModeEnabled(true);
      }
      if (request != _loadRequest) return;
      _isLoading = false;
      _syncTrack();
      notifyListeners();
      // play() completes only when playback stops, so it must not be awaited.
      unawaited(_player.play());
    } on PlayerInterruptedException {
      // A newer request replaced this one.
    } catch (e) {
      debugPrint('Playback error: $e');
      if (request == _loadRequest) _fail();
    }
  }

  List<AudioSource> _buildPlaylist(Qari qari) => [
    for (final s in _surahs)
      AudioSource.uri(
        Uri.parse(qari.audioUrl(s.number)),
        tag: MediaItem(id: '${qari.moshafId}/${s.number}', album: 'Quranizer', title: s.name, artist: qari.name),
      ),
  ];

  /// Continues at the same ayah when both recordings have ayah timings,
  /// otherwise at the start of the surah. Does not start a paused player.
  Future<void> selectQari(Qari qari) async {
    if (qari == _qari) return;
    final surah = _surah;
    final from = _switchingFrom ?? _qari;
    if (_switchingFrom == null) _playAfterSwitch = _isPlaying;
    _qari = qari;
    _recentQariIds = [qari.id, ..._recentQariIds.where((id) => id != qari.id)].take(4).toList();
    _prefs.setStringList(_recentQarisKey, [for (final id in _recentQariIds) '$id']);
    if (surah == null) {
      _saveTrack();
      notifyListeners();
      return;
    }

    final request = ++_loadRequest;
    _switchingFrom = from;
    _isLoading = true;
    notifyListeners();
    final position = await _sameAyah(surah, from, qari);
    if (request != _loadRequest) return;
    if (_playAfterSwitch) return play(surah, position: position);
    _switchingFrom = null;
    _isLoading = false;
    _position.value = position;
    _saveTrack();
    notifyListeners();
  }

  Future<Duration> _sameAyah(Surah surah, Qari from, Qari to) async {
    final load = _loadTimings;
    if (from == to) return _position.value;
    if (load == null) return Duration.zero;
    final List<List<VerseTiming>> timings;
    try {
      timings = await Future.wait([load(surah, from), load(surah, to)]).timeout(const Duration(seconds: 4));
    } on TimeoutException {
      return Duration.zero;
    }
    final ayah = activeAyahAt(timings[0], _position.value.inMilliseconds);
    for (final t in timings[1]) {
      if (t.ayah == ayah) return Duration(milliseconds: t.startMs);
    }
    return Duration.zero;
  }

  Future<void> playNext() => _skip(1);
  Future<void> playPrevious() => _skip(-1);

  Future<void> _skip(int offset) async {
    final surah = _surah;
    if (surah == null) return;
    final order = playOrder;
    final at = order.indexOf(surah.number - 1);
    await play(_surahs[order[(at + offset) % order.length]]);
  }

  Future<void> pause() async {
    _playAfterSwitch = false;
    try {
      await _player.pause();
    } catch (e) {
      debugPrint('Pause failed: $e');
    }
  }

  Future<void> resume() async {
    final surah = _surah;
    if (surah == null) return;
    if (_switchingFrom != null) {
      _playAfterSwitch = true;
      return;
    }
    if (_loadedQari != _qari) return play(surah, position: _position.value);
    unawaited(_player.play());
  }

  Future<void> togglePlay() => _isPlaying ? pause() : resume();

  Future<void> seek(Duration position) async {
    _position.value = position;
    if (_loadedQari == _qari) await _player.seek(position);
  }

  Future<void> cycleLoopMode() async {
    _loopMode = switch (_loopMode) {
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
      LoopMode.off => LoopMode.all,
    };
    _prefs.setString(_loopKey, _loopMode.name);
    notifyListeners();
    await _player.setLoopMode(_loopMode);
  }

  Future<void> toggleShuffle() async {
    _shuffle = !_shuffle;
    if (_shuffle) _shuffledOrder.reshuffle(first: (_surah?.number ?? 1) - 1);
    _prefs.setBool(_shuffleKey, _shuffle);
    notifyListeners();
    if (_loadedQari == null) return;
    if (_shuffle) await _player.shuffle();
    await _player.setShuffleModeEnabled(_shuffle);
  }

  Future<void> setQuranVolume(double volume) async {
    _quranVolume = volume;
    _prefs.setDouble(_quranVolumeKey, volume);
    notifyListeners();
    await _player.setVolume(volume);
  }

  Future<void> setAmbientVolume(double volume) async {
    _ambientVolume = volume;
    _prefs.setDouble(_ambientVolumeKey, volume);
    notifyListeners();
    await _ambient.setVolume(volume);
  }

  /// Selecting the active sound again turns it off.
  Future<void> toggleBacksound(Backsound backsound) => _setBacksound(_backsound?.id == backsound.id ? null : backsound);

  Future<void> stopBacksound() => _setBacksound(null);

  Future<void> _setBacksound(Backsound? backsound) async {
    _backsound = backsound;
    if (backsound == null) {
      _prefs.remove(_backsoundKey);
    } else {
      _prefs.setString(_backsoundKey, backsound.id);
    }
    notifyListeners();
    await _ambient.select(backsound?.assetPath);
  }

  void setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    _sleepTicker?.cancel();
    _sleepMinutes = minutes;
    _sleepEndsAt = null;
    if (minutes > 0) {
      _sleepEndsAt = DateTime.now().add(Duration(minutes: minutes));
      _sleepTimer = Timer(Duration(minutes: minutes), () {
        pause();
        setSleepTimer(0);
      });
      _sleepTicker = Timer.periodic(const Duration(seconds: 30), (_) => notifyListeners());
    }
    notifyListeners();
  }

  void setBackgroundPlay(bool enabled) {
    _backgroundPlay = enabled;
    _prefs.setBool(_backgroundPlayKey, enabled);
    notifyListeners();
  }

  void setVideoBackground(bool enabled) {
    _videoBackground = enabled;
    _prefs.setBool(_videoKey, enabled);
    notifyListeners();
  }

  void onAppBackgrounded() {
    _savePosition();
    if (!_backgroundPlay && _isPlaying) pause();
  }

  void _saveTrack() {
    _prefs.setString(_qariKey, jsonEncode(_qari.toJson()));
    final surah = _surah;
    if (surah != null) _prefs.setInt(_surahKey, surah.number);
    _savePosition();
  }

  void _savePosition() {
    _positionSavedAt = DateTime.now();
    _prefs.setInt(_positionKey, _position.value.inMilliseconds);
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _sleepTicker?.cancel();
    for (final s in _subscriptions) {
      s.cancel();
    }
    _player.dispose();
    _ambient.dispose();
    _position.dispose();
    super.dispose();
  }
}
