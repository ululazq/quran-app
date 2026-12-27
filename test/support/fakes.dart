import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:quran_app/models/surah_model.dart';
import 'package:quran_app/services/ambient_mixer.dart';

final testSurahs = [
  for (var i = 1; i <= 114; i++) Surah(number: i, name: 'S$i', nameArabic: 'سُورَةُ يسٓ', meaning: 'Arti', verses: 7),
];

/// Follows the contract of just_audio's Android player: `play` completes only
/// when playback pauses or ends, and a seek is reported through events.
class FakePlayer extends AudioPlayerPlatform {
  FakePlayer(super.id, this.owner);

  final FakeAudioPlatform owner;
  final _events = StreamController<PlaybackEventMessage>.broadcast();
  Completer<PlayResponse>? _play;
  int index = 0;
  Duration position = Duration.zero;
  bool playing = false;
  LoopModeMessage loopMode = LoopModeMessage.off;
  ShuffleModeMessage shuffleMode = ShuffleModeMessage.none;
  final seeks = <SeekRequest>[];
  List<String> urls = [];
  List<int> shuffleOrder = [];

  void emit([ProcessingStateMessage state = ProcessingStateMessage.ready]) {
    _events.add(
      PlaybackEventMessage(
        processingState: state,
        updateTime: DateTime.now(),
        updatePosition: position,
        bufferedPosition: position,
        duration: const Duration(minutes: 10),
        icyMetadata: null,
        currentIndex: index,
        androidAudioSessionId: null,
      ),
    );
  }

  void autoAdvance() {
    index++;
    position = Duration.zero;
    emit();
  }

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    if (owner.failLoads) throw PlatformException(code: '0', message: 'offline');
    final source = request.audioSourceMessage as ConcatenatingAudioSourceMessage;
    urls = [for (final c in source.children) (c as UriAudioSourceMessage).uri];
    shuffleOrder = source.shuffleOrder;
    index = request.initialIndex ?? 0;
    position = request.initialPosition ?? Duration.zero;
    owner.loads++;
    emit();
    return LoadResponse(duration: const Duration(minutes: 10));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) {
    playing = true;
    return (_play = Completer()).future;
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async {
    playing = false;
    _play?.complete(PlayResponse());
    _play = null;
    return PauseResponse();
  }

  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    seeks.add(request);
    index = request.index ?? index;
    position = request.position ?? Duration.zero;
    emit();
    return SeekResponse();
  }

  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async {
    loopMode = request.loopMode;
    return SetLoopModeResponse();
  }

  @override
  Future<SetShuffleModeResponse> setShuffleMode(SetShuffleModeRequest request) async {
    shuffleMode = request.shuffleMode;
    return SetShuffleModeResponse();
  }

  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(SetShuffleOrderRequest request) async {
    shuffleOrder = (request.audioSourceMessage as ConcatenatingAudioSourceMessage).shuffleOrder;
    return SetShuffleOrderResponse();
  }

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async => SetVolumeResponse();
  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async => SetSpeedResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async => SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(SetSkipSilenceRequest request) async => SetSkipSilenceResponse();
  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async => DisposeResponse();
}

class FakeAudioPlatform extends JustAudioPlatform {
  FakePlayer? player;
  int loads = 0;
  bool failLoads = false;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async => player = FakePlayer(request.id, this);
  @override
  Future<DisposePlayerResponse> disposePlayer(DisposePlayerRequest request) async => DisposePlayerResponse();
  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(DisposeAllPlayersRequest request) async =>
      DisposeAllPlayersResponse();

  static FakeAudioPlatform install() {
    for (final name in ['audio_session', 'android_audio_manager', 'av_audio_session']) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel('com.ryanheise.$name'),
        (_) async => null,
      );
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => '.dart_tool/test_cache',
    );
    final platform = FakeAudioPlatform();
    JustAudioPlatform.instance = platform;
    return platform;
  }
}

class FakeVoice implements AmbientVoice {
  final _complete = StreamController<void>.broadcast();
  String? asset;
  String state = 'stopped';
  double volume = 0;
  Duration? length = const Duration(seconds: 60);
  Duration at = Duration.zero;
  int plays = 0;

  void complete() => _complete.add(null);

  @override
  Stream<void> get onComplete => _complete.stream;
  @override
  Future<void> play(String asset, double volume) async {
    this.asset = asset;
    this.volume = volume;
    at = Duration.zero;
    plays++;
    state = 'playing';
  }

  @override
  Future<void> pause() async => state = 'paused';
  @override
  Future<void> resume() async => state = 'playing';
  @override
  Future<void> stop() async => state = 'stopped';
  @override
  Future<void> setVolume(double volume) async => this.volume = volume;
  @override
  Future<Duration?> position() async => at;
  @override
  Future<Duration?> duration() async => length;
  @override
  Future<void> dispose() async {}
}
