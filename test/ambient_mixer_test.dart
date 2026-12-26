import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/services/ambient_mixer.dart';

import 'support/fakes.dart';

void main() {
  late List<FakeVoice> voices;
  late AmbientMixer mixer;

  // Must be called inside fakeAsync so the mixer's queue uses the fake zone.
  void createMixer() {
    voices = [];
    mixer = AmbientMixer(
      createVoice: () {
        voices.add(FakeVoice());
        return voices.last;
      },
    );
  }

  void run(void Function(FakeAsync async) body) => fakeAsync((async) {
    createMixer();
    mixer.setVolume(0.8);
    mixer.select('rain');
    mixer.setPlaying(true);
    async.flushMicrotasks();
    expect(voices.first.state, 'playing');
    body(async);
  });

  test('crossfades before the end and keeps looping', () {
    run((async) {
      async.elapse(const Duration(seconds: 57));
      expect(voices[1].plays, 0);
      async.elapse(const Duration(seconds: 2));
      expect(voices.map((v) => v.state), ['playing', 'playing']);
      async.elapse(const Duration(seconds: 2));
      expect(voices[0].state, 'stopped');
      expect(voices[1].volume, closeTo(0.8, 0.001));
      async.elapse(const Duration(minutes: 5));
      expect(voices[0].plays + voices[1].plays, greaterThan(5));
      mixer.dispose();
    });
  });

  test('resume keeps the remaining time, however long the pause', () {
    run((async) {
      async.elapse(const Duration(seconds: 40));
      voices[0].at = const Duration(seconds: 40);
      mixer.setPlaying(false);
      async.elapse(const Duration(minutes: 10));
      mixer.setPlaying(true);
      async.elapse(const Duration(seconds: 17));
      expect(voices[1].plays, 0);
      async.elapse(const Duration(seconds: 2));
      expect(voices[1].plays, 1);
      mixer.dispose();
    });
  });

  test('pausing mid-fade leaves one paused voice at full volume', () {
    run((async) {
      async.elapse(const Duration(seconds: 59));
      mixer.setPlaying(false);
      async.flushMicrotasks();
      expect(voices[0].state, 'stopped');
      expect(voices[1].state, 'paused');
      expect(voices[1].volume, 0.8);
      mixer.dispose();
    });
  });

  test('switching the sound leaves only the last one playing', () {
    run((async) {
      mixer.select('wind');
      mixer.select('ocean');
      async.flushMicrotasks();
      expect(voices.where((v) => v.state == 'playing').single.asset, 'ocean');
      mixer.select(null);
      async.flushMicrotasks();
      expect(voices.where((v) => v.state == 'playing'), isEmpty);
      mixer.dispose();
    });
  });

  test('restarts on completion when the duration is unknown', () {
    fakeAsync((async) {
      createMixer();
      mixer.select('rain');
      mixer.setPlaying(true);
      async.flushMicrotasks();
      voices[0].length = null;
      voices[0].complete();
      async.flushMicrotasks();
      expect(voices[0].plays, 2);
      mixer.dispose();
    });
  });
}
