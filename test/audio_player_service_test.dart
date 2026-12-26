import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart'
    show LoopModeMessage, ProcessingStateMessage, ShuffleModeMessage;
import 'package:quran_app/models/backsound_model.dart';
import 'package:quran_app/models/qari_model.dart';
import 'package:quran_app/services/ambient_mixer.dart';
import 'package:quran_app/services/audio_player_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

const otherQari = Qari(
  id: 9,
  name: 'Other',
  moshafId: 9,
  moshafName: "Rewayat Hafs A'n Assem - Murattal",
  server: 'https://example.com/other/',
);

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 60));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeAudioPlatform platform;
  late List<FakeVoice> voices;
  late AudioPlayerService service;

  Future<AudioPlayerService> create() async {
    voices = [];
    final s = AudioPlayerService(
      prefs: await SharedPreferences.getInstance(),
      surahs: testSurahs,
      ambient: AmbientMixer(
        createVoice: () {
          voices.add(FakeVoice());
          return voices.last;
        },
      ),
    );
    await s.initialize();
    return s;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    platform = FakeAudioPlatform.install();
    service = await create();
  });
  tearDown(() => service.dispose());

  Future<FakePlayer> start([int surah = 1]) async {
    await service.play(testSurahs[surah - 1]);
    await settle();
    expect(service.isPlaying, isTrue);
    return platform.player!;
  }

  test('title follows the native auto-advance on first play', () async {
    final player = await start();
    player.autoAdvance();
    await settle();
    expect(service.currentSurah!.number, 2);
  });

  test('a late event of the previous track does not flip the title back', () async {
    final player = await start(5);
    final future = service.play(testSurahs[49]);
    player.index = 4;
    player.emit();
    await future;
    await settle();
    expect(service.currentSurah!.number, 50);
    player.autoAdvance();
    await settle();
    expect(service.currentSurah!.number, 51);
  });

  test('loop mode reaches the native player', () async {
    final player = await start();
    expect(player.loopMode, LoopModeMessage.all);
    await service.cycleLoopMode();
    expect(player.loopMode, LoopModeMessage.one);
    await service.cycleLoopMode();
    expect(player.loopMode, LoopModeMessage.off);
  });

  test('next leaves the surah even in repeat-one', () async {
    await start(3);
    await service.cycleLoopMode();
    await service.playNext();
    await settle();
    expect(service.currentSurah!.number, 4);
  });

  test('next and previous wrap around', () async {
    await start(114);
    await service.playNext();
    expect(service.currentSurah!.number, 1);
    await service.playPrevious();
    expect(service.currentSurah!.number, 114);
  });

  test('with loop off the playlist ends paused and can be resumed', () async {
    await service.cycleLoopMode();
    await service.cycleLoopMode();
    expect(service.loopMode, LoopMode.off);
    final player = await start(114);
    player.emit(ProcessingStateMessage.completed);
    await settle();
    expect(service.isPlaying, isFalse);
    expect(player.playing, isFalse);
    expect(service.currentSurah!.number, 114);
    await service.resume();
    await settle();
    expect(service.isPlaying, isTrue);
  });

  test('shuffle is native and visits every surah once', () async {
    final player = await start(10);
    await service.toggleShuffle();
    expect(player.shuffleMode, ShuffleModeMessage.all);
    final visited = <int>{service.currentSurah!.number};
    for (var i = 0; i < 113; i++) {
      await service.playNext();
      visited.add(service.currentSurah!.number);
    }
    expect(visited, hasLength(114));
  });

  test('switching qari reloads the same surah from that qari', () async {
    await start(36);
    await service.selectQari(otherQari);
    await settle();
    expect(platform.loads, 2);
    expect(platform.player!.urls[35], 'https://example.com/other/036.mp3');
    expect(service.currentSurah!.number, 36);
    expect(service.isPlaying, isTrue);
  });

  test('selecting a qari while paused does not start playback', () async {
    await start(36);
    await service.pause();
    await settle();
    await service.selectQari(otherQari);
    await settle();
    expect(service.isPlaying, isFalse);
    await service.resume();
    await settle();
    expect(platform.player!.urls.first, startsWith(otherQari.server));
  });

  test('the last of several quick taps wins', () async {
    await Future.wait([
      service.play(testSurahs[0]),
      service.play(testSurahs[1], qari: otherQari),
      service.play(testSurahs[2]),
    ]);
    await settle();
    expect(service.currentSurah!.number, 3);
    expect(platform.player!.index, 2);
    expect(platform.player!.urls[2], startsWith(otherQari.server));
    expect(service.isPlaying, isTrue);
  });

  test('a failed load is reported and retry works', () async {
    platform.failLoads = true;
    await service.play(testSurahs[1]);
    await settle();
    expect(service.error, isNotNull);
    expect(service.isBuffering, isFalse);
    expect(service.isPlaying, isFalse);

    platform.failLoads = false;
    await service.resume();
    await settle();
    expect(service.error, isNull);
    expect(service.isPlaying, isTrue);
    expect(platform.player!.index, 1);
  });

  test('session is restored paused, and resumes at the saved position', () async {
    await start(18);
    await service.selectQari(otherQari);
    await service.seek(const Duration(minutes: 3));
    await service.pause();
    await service.toggleBacksound(Backsound.presets.first);
    await settle();
    service.dispose();

    platform = FakeAudioPlatform.install();
    service = await create();
    expect(service.currentSurah!.number, 18);
    expect(service.currentQari, otherQari);
    expect(service.backsound!.id, 'rain');
    expect(service.isPlaying, isFalse);
    expect(service.position.value.inSeconds, 180);

    await service.resume();
    await settle();
    expect(platform.player!.index, 17);
    expect(platform.player!.position.inSeconds, 180);
  });

  test('corrupt saved data falls back to defaults', () async {
    SharedPreferences.setMockInitialValues({'qari': '{oops', 'last_surah': 900, 'loop_mode': 'x', 'quran_volume': 7.0});
    service.dispose();
    service = await create();
    expect(service.currentQari, Qari.defaultQari);
    expect(service.currentSurah, isNull);
    expect(service.loopMode, LoopMode.all);
    expect(service.quranVolume, 1);
  });

  test('background switch really pauses playback', () async {
    await start();
    service.onAppBackgrounded();
    await settle();
    expect(service.isPlaying, isTrue);
    service.setBackgroundPlay(false);
    service.onAppBackgrounded();
    await settle();
    expect(service.isPlaying, isFalse);
  });

  test('ambient sound follows play and pause', () async {
    await service.toggleBacksound(Backsound.presets.first);
    expect(voices, isEmpty);
    await start();
    expect(voices.first.state, 'playing');
    await service.pause();
    await settle();
    expect(voices.first.state, 'paused');
  });
}
