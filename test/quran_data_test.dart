import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/app_info.dart';
import 'package:quran_app/models/ayah_model.dart';
import 'package:quran_app/models/backsound_model.dart';
import 'package:quran_app/models/qari_model.dart';
import 'package:quran_app/services/quran_repository.dart';
import 'package:quran_app/utils/search.dart';
import 'package:quran_app/widgets/ambient_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory cache;
  late List<Uri> requests;
  late http.Response Function(Uri) respond;

  Future<QuranRepository> create() async {
    final repo = QuranRepository(
      await SharedPreferences.getInstance(),
      client: MockClient((r) async {
        requests.add(r.url);
        return respond(r.url);
      }),
      cacheDirectory: () async => Directory('${cache.path}/quranizer'),
    );
    await repo.loadBundled();
    return repo;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    cache = Directory.systemTemp.createTempSync('quranizer_test');
    requests = [];
    respond = (_) => http.Response('offline', 503);
  });
  tearDown(() => cache.deleteSync(recursive: true));

  String timings(int count, {bool basmalah = false}) => jsonEncode([
    if (basmalah) {'ayah': 0, 'start_time': 0, 'end_time': 900},
    for (var i = 1; i <= count; i++) {'ayah': i, 'start_time': i * 1000, 'end_time': i * 1000 + 900},
  ]);

  test('bundled text is complete and the basmalah is separated', () async {
    final repo = await create();
    expect(repo.surahs, hasLength(114));
    var total = 0;
    for (final surah in repo.surahs) {
      final text = await repo.loadText(surah.number);
      expect(text.ayahs, hasLength(surah.verses), reason: surah.name);
      total += text.ayahs.length;
      expect(text.ayahs.every((a) => a.arabic.trim().isNotEmpty && a.translation.trim().isNotEmpty), isTrue);
      if (surah.number == 1 || surah.number == 9) {
        expect(text.basmalah, isNull);
      } else {
        expect(normalizeForSearch(text.basmalah!), 'بسماللهالرحمنالرحيم', reason: surah.name);
        expect(normalizeForSearch(text.ayahs.first.arabic), isNot(startsWith('بسمالله')), reason: surah.name);
      }
    }
    expect(total, 6236);
    expect((await repo.loadText(1)).ayahs.first.arabic, startsWith('بِسْمِ'));
  });

  test('every backsound file is bundled', () async {
    for (final b in Backsound.presets) {
      expect((await rootBundle.load('assets/${b.assetPath}')).lengthInBytes, greaterThan(100000));
    }
  });

  test('every backsound has its own footage and photo', () {
    expect(AmbientBackground.scenes.keys.toSet(), Backsound.presets.map((b) => b.id).toSet());
    expect(AmbientBackground.scenes.values.toSet(), hasLength(AmbientBackground.scenes.length));
    for (final name in [...AmbientBackground.scenes.values, AmbientBackground.defaultScene]) {
      expect(File('assets/videos/$name.mp4').existsSync(), isTrue, reason: name);
      expect(File('assets/videos/$name.jpg').existsSync(), isTrue, reason: name);
    }
  });

  test('background videos use an H.264 profile that phones can decode', () {
    for (final file in Directory('assets/videos').listSync().whereType<File>().where((f) => f.path.endsWith('.mp4'))) {
      final text = latin1.decode(file.readAsBytesSync());
      final config = text.indexOf('avcC');
      expect(config, isNonNegative, reason: file.path);
      // Baseline, Main or High. 244 is 4:4:4, which shows as black on phones.
      expect(text.codeUnitAt(config + 5), isIn([66, 77, 100]), reason: file.path);
    }
  });

  test('bundled reciters are usable and include the default and popular ones', () async {
    final repo = await create();
    expect(repo.qaris.length, greaterThan(150));
    expect(repo.qaris, contains(Qari.defaultQari));
    expect(repo.qaris.map((q) => q.id), containsAll(Qari.popularIds));
    expect(repo.qaris.map((q) => q.riwayah), isNot(contains('Riwayat lain')));
    // Al-Hussary also has a teaching recording and three other riwayat.
    final hussary = repo.qaris.singleWhere((q) => q.id == 118);
    expect((hussary.riwayah, hussary.style), ('Hafs', 'Murattal'));
  });

  test('incomplete or insecure recordings are skipped', () {
    Map<String, dynamic> reciter(int total, String server) => {
      'id': 1,
      'name': 'X',
      'moshaf': [
        {'id': 1, 'name': "Rewayat Hafs A'n Assem - Murattal", 'surah_total': total, 'server': server},
      ],
    };
    expect(Qari.fromApi(reciter(113, 'https://a/')), isNull);
    expect(Qari.fromApi(reciter(114, 'http://a/')), isNull);
    expect(Qari.fromApi(reciter(114, 'https://a'))!.audioUrl(7), 'https://a/007.mp3');
  });

  test('the bundled list survives a failed refresh', () async {
    final repo = await create();
    final before = repo.qaris.length;
    await repo.refreshQaris();
    respond = (_) => http.Response('<html>', 200);
    await repo.refreshQaris();
    expect(repo.qaris, hasLength(before));
  });

  test('timings drop the basmalah entry and are cached on disk', () async {
    respond = (_) => http.Response(timings(7, basmalah: true), 200);
    var repo = await create();
    final result = await repo.loadTimings(repo.surahs[0], Qari.defaultQari);
    expect(result, hasLength(7));
    expect(result.first.ayah, 1);
    expect(requests.single.queryParameters, {'surah': '1', 'read': '123'});

    respond = (_) => http.Response('', 503);
    repo = await create();
    expect(await repo.loadTimings(repo.surahs[0], Qari.defaultQari), hasLength(7));
    expect(requests, hasLength(1));

    expect(await repo.clearCache(), greaterThan(0));
    expect(await repo.loadTimings(repo.surahs[0], Qari.defaultQari), isEmpty);
  });

  test('sync stays off when it could point at the wrong ayah', () async {
    respond = (_) => http.Response(timings(6), 200);
    final repo = await create();
    expect(await repo.loadTimings(repo.surahs[0], Qari.defaultQari), isEmpty);
    final warsh = repo.qaris.firstWhere((q) => q.riwayah == 'Warsh');
    requests.clear();
    expect(await repo.loadTimings(repo.surahs[0], warsh), isEmpty);
    expect(requests, isEmpty);
  });

  test('active ayah lookup', () {
    const t = [VerseTiming(1, 1000, 1900), VerseTiming(2, 2000, 2900)];
    expect(activeAyahAt(t, 500), isNull);
    expect(activeAyahAt(t, 1000), 1);
    expect(activeAyahAt(t, 1950), 1);
    expect(activeAyahAt(t, 99999), 2);
    expect(activeAyahAt(const [], 10), isNull);
  });

  test('favorites persist', () async {
    (await create())
      ..toggleFavorite(36)
      ..toggleFavorite(67)
      ..toggleFavorite(67);
    expect((await create()).favoriteSurahs.map((s) => s.number), [36]);
  });

  test('search accepts common spellings', () async {
    final repo = await create();
    int? first(String q) => repo.surahs.where((s) => surahMatches(s, q)).map((s) => s.number).firstOrNull;
    expect(first('yasin'), 36);
    expect(first('Yaseen'), 36);
    expect(first('ya-sin'), 36);
    expect(first('al mulk'), 67);
    expect(first('ar rahman'), 55);
    expect(first('waqiah'), 56);
    expect(first('sapi'), 2);
    expect(first('الفاتحة'), 1);
    expect(first('الملك'), 67);
    expect(first('112'), 112);
    expect(first('!!'), isNull);
    expect(first(''), 1);
  });

  test('app_info matches pubspec', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $appVersion+$appBuild'));
  });
}
