import 'dart:async';

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:flutter/foundation.dart';

/// One playback channel of the ambient loop.
abstract class AmbientVoice {
  Stream<void> get onComplete;
  Future<void> play(String asset, double volume);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> setVolume(double volume);
  Future<Duration?> position();
  Future<Duration?> duration();
  Future<void> dispose();
}

class _AudioplayersVoice implements AmbientVoice {
  // Never takes audio focus, so it can sound underneath the recitation.
  static final _context = ap.AudioContext(
    android: const ap.AudioContextAndroid(
      contentType: ap.AndroidContentType.music,
      usageType: ap.AndroidUsageType.media,
      audioFocus: ap.AndroidAudioFocus.none,
    ),
    iOS: ap.AudioContextIOS(
      category: ap.AVAudioSessionCategory.playback,
      options: const {ap.AVAudioSessionOptions.mixWithOthers},
    ),
  );

  final _player = ap.AudioPlayer();
  late final Future<void> _ready = () async {
    await _player.setAudioContext(_context);
    await _player.setReleaseMode(ap.ReleaseMode.stop);
  }();

  @override
  Stream<void> get onComplete => _player.onPlayerComplete;

  @override
  Future<void> play(String asset, double volume) async {
    await _ready;
    await _player.play(ap.AssetSource(asset), volume: volume);
  }

  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> resume() => _player.resume();
  @override
  Future<void> stop() => _player.stop();
  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);
  @override
  Future<Duration?> position() => _player.getCurrentPosition();
  @override
  Future<Duration?> duration() => _player.getDuration();
  @override
  Future<void> dispose() => _player.dispose();
}

/// Loops one ambient sound without an audible seam by crossfading between two
/// voices. It only sounds while the recitation is playing.
class AmbientMixer {
  AmbientMixer({AmbientVoice Function()? createVoice}) : _createVoice = createVoice ?? _AudioplayersVoice.new;

  static const crossfade = Duration(seconds: 2);
  static const _fadeSteps = 20;

  final AmbientVoice Function() _createVoice;
  List<AmbientVoice>? _voices;
  final _subscriptions = <StreamSubscription<void>>[];
  int _active = 0;
  String? _asset;
  bool _started = false;
  bool _playing = false;
  double _volume = 0.5;
  Timer? _loopTimer;
  Timer? _fadeTimer;
  Future<void> _queue = Future.value();

  Future<void> select(String? asset) => _enqueue(() async {
    if (asset == _asset) return;
    _cancelTimers();
    _asset = asset;
    _started = false;
    for (final voice in _voices ?? const <AmbientVoice>[]) {
      await voice.stop();
    }
    if (_playing) await _start();
  });

  Future<void> setPlaying(bool playing) => _enqueue(() async {
    if (playing == _playing) return;
    _playing = playing;
    if (playing) {
      await _start();
    } else {
      await _pause();
    }
  });

  Future<void> setVolume(double volume) {
    _volume = volume;
    return _enqueue(() async {
      // A running fade picks the new volume up on its next step.
      if (_fadeTimer == null) await _voices?[_active].setVolume(_volume);
    });
  }

  Future<void> dispose() async {
    _cancelTimers();
    for (final s in _subscriptions) {
      await s.cancel();
    }
    for (final voice in _voices ?? const <AmbientVoice>[]) {
      await voice.dispose();
    }
  }

  /// Runs operations one at a time; quick taps must not interleave.
  Future<void> _enqueue(Future<void> Function() operation) {
    return _queue = _queue.then((_) async {
      try {
        await operation();
      } catch (e) {
        debugPrint('Ambient sound error: $e');
      }
    });
  }

  List<AmbientVoice> _ensureVoices() {
    final existing = _voices;
    if (existing != null) return existing;
    final voices = [_createVoice(), _createVoice()];
    for (var i = 0; i < voices.length; i++) {
      _subscriptions.add(
        voices[i].onComplete.listen((_) {
          // Fallback for when the duration was unknown and no fade was scheduled.
          _enqueue(() async {
            if (i != _active || !_playing || _asset == null || _fadeTimer != null) return;
            _started = false;
            await _start();
          });
        }),
      );
    }
    return _voices = voices;
  }

  Future<void> _start() async {
    final asset = _asset;
    if (asset == null) return;
    final voice = _ensureVoices()[_active];
    if (_started) {
      await voice.resume();
    } else {
      await voice.play(asset, _volume);
      _started = true;
    }
    await _scheduleCrossfade();
  }

  Future<void> _pause() async {
    final wasFading = _fadeTimer != null;
    _cancelTimers();
    final voices = _voices;
    if (voices == null || !_started) return;
    await voices[_active].pause();
    if (wasFading) {
      await voices[1 - _active].stop();
      await voices[_active].setVolume(_volume);
    }
  }

  Future<void> _scheduleCrossfade() async {
    _loopTimer?.cancel();
    final voice = _voices![_active];
    final duration = await voice.duration();
    if (duration == null || duration < crossfade * 3) return;
    final position = await voice.position() ?? Duration.zero;
    final wait = duration - position - crossfade;
    _loopTimer = Timer(wait.isNegative ? Duration.zero : wait, () => _enqueue(_crossfade));
  }

  Future<void> _crossfade() async {
    final asset = _asset;
    if (!_playing || asset == null) return;
    final outgoing = _voices![_active];
    final incoming = _voices![1 - _active];
    await incoming.play(asset, 0);
    _active = 1 - _active;

    var step = 0;
    _fadeTimer?.cancel();
    _fadeTimer = Timer.periodic(crossfade ~/ _fadeSteps, (timer) {
      step++;
      final t = step / _fadeSteps;
      incoming.setVolume(_volume * t);
      if (step < _fadeSteps) {
        outgoing.setVolume(_volume * (1 - t));
      } else {
        timer.cancel();
        _fadeTimer = null;
        outgoing.stop();
      }
    });
    await _scheduleCrossfade();
  }

  void _cancelTimers() {
    _loopTimer?.cancel();
    _loopTimer = null;
    _fadeTimer?.cancel();
    _fadeTimer = null;
  }
}
