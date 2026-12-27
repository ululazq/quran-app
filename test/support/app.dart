import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/main.dart';
import 'package:quran_app/services/ambient_mixer.dart';
import 'package:quran_app/services/audio_player_service.dart';
import 'package:quran_app/services/quran_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

class TestApp {
  final FakeAudioPlatform platform;
  final QuranRepository repository;
  final AudioPlayerService player;

  TestApp(this.platform, this.repository, this.player);

  static Future<TestApp> pump(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    double textScale = 1,
    Map<String, Object> prefs = const {},
    http.Response Function(Uri url)? respond,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final app =
        (await tester.runAsync(() async {
          SharedPreferences.setMockInitialValues({'video_background': false, ...prefs});
          final platform = FakeAudioPlatform.install();
          final store = await SharedPreferences.getInstance();
          final repository = QuranRepository(
            store,
            client: MockClient((r) async => respond?.call(r.url) ?? http.Response('', 503)),
            cacheDirectory: () async => throw UnsupportedError('no disk in widget tests'),
          );
          await repository.loadBundled();
          final player = AudioPlayerService(
            prefs: store,
            surahs: repository.surahs,
            ambient: AmbientMixer(createVoice: FakeVoice.new),
            loadTimings: repository.loadTimings,
          );
          await player.initialize();
          return TestApp(platform, repository, player);
        }))!;
    await tester.pumpWidget(QuranApp(repository: app.repository, player: app.player));
    await app.settle(tester);
    return app;
  }

  /// Lets real asset and platform futures finish, then animations.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    if (finder.hitTestable().evaluate().isEmpty) {
      await tester.ensureVisible(finder);
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.tap(finder);
    await settle(tester);
  }

  /// Unmounts and disposes so no timers outlive the test.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async => player.dispose());
    await tester.pump(const Duration(seconds: 1));
  }
}
