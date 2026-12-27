import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:quran_app/screens/player/ayah_reader.dart';
import 'package:quran_app/screens/player/live_ayah.dart';
import 'package:quran_app/widgets/qari_card.dart';
import 'package:quran_app/widgets/surah_card.dart';

import 'support/app.dart';

http.Response _timings(Uri url) => _timingsFor(7, url);

http.Response _timingsFor(int ayahs, Uri url) => http.Response(
  jsonEncode([
    for (var i = 1; i <= ayahs; i++) {'ayah': i, 'start_time': i * 5000, 'end_time': i * 5000 + 4900},
  ]),
  url.path.contains('ayat_timing') ? 200 : 404,
);

void main() {
  testWidgets('tapping a surah plays it and the reader shows and follows the text', (tester) async {
    final app = await TestApp.pump(tester, respond: _timings);
    await app.tap(tester, find.text('Al-Fatihah'));
    expect(app.player.isPlaying, isTrue);

    await app.tap(tester, find.byTooltip('Buka teks ayat'));
    expect(find.descendant(of: find.byType(AyahReader), matching: find.textContaining('nama Allah')), findsOneWidget);
    expect(find.text('Al-Fatihah • 7 ayat'), findsOneWidget);

    await tester.runAsync(() => app.player.seek(const Duration(seconds: 16)));
    await app.settle(tester);
    // Tapping an ayah seeks to its start.
    await app.tap(tester, find.text('4').last);
    expect(app.platform.player!.seeks.last.position, const Duration(seconds: 20));
    await app.close(tester);
  });

  testWidgets('the player shows the recited ayah without opening the reader', (tester) async {
    final app = await TestApp.pump(tester, respond: _timings);
    await app.tap(tester, find.text('Al-Fatihah'));
    Finder shown(String text) => find.descendant(of: find.byType(LiveAyah), matching: find.textContaining(text));
    Future<void> goTo(int seconds) async {
      await tester.runAsync(() => app.player.seek(Duration(seconds: seconds)));
      await app.settle(tester);
    }

    await goTo(11);
    expect(shown('Ayat 2 dari 7'), findsOneWidget);
    expect(shown('Segala puji'), findsOneWidget);
    await goTo(21);
    expect(shown('Ayat 4 dari 7'), findsOneWidget);
    expect(shown('Segala puji'), findsNothing);
    expect(shown('Hari Pembalasan'), findsOneWidget);

    await app.tap(tester, shown('Hari Pembalasan'));
    expect(find.byTooltip('Tutup teks ayat'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a long ayah scrolls along with the recitation', (tester) async {
    final app = await TestApp.pump(
      tester,
      size: const Size(320, 568),
      respond:
          (url) => http.Response(
            jsonEncode([
              for (var i = 1; i <= 286; i++) {'ayah': i, 'start_time': i * 2000, 'end_time': i * 2000 + 1900},
            ]),
            200,
          ),
    );
    await app.tap(tester, find.text('Al-Baqarah'));
    double offset() =>
        tester
            .state<ScrollableState>(find.descendant(of: find.byType(LiveAyah), matching: find.byType(Scrollable)))
            .position
            .pixels;
    await tester.runAsync(() => app.player.seek(const Duration(milliseconds: 564050)));
    await app.settle(tester);
    expect(find.text('Ayat 282 dari 286'), findsOneWidget);
    expect(offset(), 0);
    await tester.runAsync(() => app.player.seek(const Duration(milliseconds: 565000)));
    await app.settle(tester);
    expect(offset(), greaterThan(300));
    expect(tester.takeException(), isNull);
    await app.close(tester);
  });

  testWidgets('copying an ayah names the right surah', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    final app = await TestApp.pump(tester);
    await app.tap(tester, find.text('Al-Baqarah'));
    await app.tap(tester, find.byTooltip('Buka teks ayat'));
    await tester.runAsync(app.player.playNext);
    await app.settle(tester);
    expect(find.textContaining("Ali 'Imran"), findsWidgets);
    await app.tap(tester, find.byTooltip('Salin ayat 1'));
    expect(copied, contains("(QS. Ali 'Imran: 1)"));
    expect(copied, isNot(contains('بِسْمِ')));
    await app.close(tester);
  });

  testWidgets('non-Hafs reciters are labelled and explained in the reader', (tester) async {
    final app = await TestApp.pump(tester);
    await app.tap(tester, find.text('Ganti'));
    expect(find.text('Terakhir dipakai'), findsOneWidget);
    await app.tap(tester, find.text('Riwayat lain'));
    expect(find.descendant(of: find.byType(QariCard), matching: find.textContaining('Hafs •')), findsNothing);
    await app.tap(tester, find.byType(QariCard).first);
    expect(app.player.currentQari.isHafs, isFalse);
    expect(find.byType(QariCard), findsNothing);
    expect(find.text(app.player.currentQari.name), findsOneWidget);
    await app.tap(tester, find.text('Al-Fatihah'));
    await app.tap(tester, find.byTooltip('Buka teks ayat'));
    expect(find.textContaining('Teks ini riwayat Hafs'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('offline playback shows an error with a working retry', (tester) async {
    final app = await TestApp.pump(tester);
    app.platform.failLoads = true;
    await app.tap(tester, find.text('Al-Fatihah'));
    expect(find.textContaining('Periksa koneksi internet'), findsWidgets);
    app.platform.failLoads = false;
    await app.tap(tester, find.text('Coba lagi'));
    expect(find.textContaining('Periksa koneksi internet'), findsNothing);
    expect(app.player.isPlaying, isTrue);
    await app.close(tester);
  });

  testWidgets('swiping the player changes the surah once', (tester) async {
    final app = await TestApp.pump(tester);
    await app.tap(tester, find.text('Al-Fatihah'));
    await tester.fling(find.byType(PageView).last, const Offset(-300, 0), 1200);
    await app.settle(tester);
    await app.settle(tester);
    expect(app.player.currentSurah!.number, 2);
    expect(app.platform.player!.index, 1);
    await app.close(tester);
  });

  testWidgets('swiping follows the shuffled order in both directions', (tester) async {
    final app = await TestApp.pump(tester);
    await app.tap(tester, find.text('Al-Fatihah'));
    await app.tap(tester, find.byTooltip('Acak: mati'));
    final order = app.player.playOrder;
    Future<void> swipe(double dx) async {
      await tester.fling(find.byType(PageView).last, Offset(dx, 0), 1200);
      await app.settle(tester);
      await app.settle(tester);
    }

    int current() => app.player.currentSurah!.number - 1;
    await swipe(-300);
    expect(current(), order[1]);
    await swipe(-300);
    expect(current(), order[2]);
    await swipe(300);
    expect(current(), order[1]);
    await swipe(300);
    await swipe(300);
    expect(current(), order.last);
    final name = app.player.currentSurah!.name;
    expect(find.descendant(of: find.byType(PageView).last, matching: find.text(name)).hitTestable(), findsOneWidget);

    await app.tap(tester, find.byTooltip('Acak: aktif'));
    expect(find.descendant(of: find.byType(PageView).last, matching: find.text(name)).hitTestable(), findsOneWidget);
    final before = current();
    await swipe(-300);
    expect(current(), (before + 1) % 114);
    await app.close(tester);
  });

  testWidgets('skipping forth and back while the screen is off ends on the right surah', (tester) async {
    final app = await TestApp.pump(tester);
    await app.tap(tester, find.text('Al-Fatihah'));
    // No frames in between, as with the screen off.
    await tester.runAsync(() async {
      for (final skip in [app.player.playNext, app.player.playPrevious]) {
        skip().ignore();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await app.settle(tester);
    expect(app.player.currentSurah!.number, 1);
    final shown = find.descendant(of: find.byType(PageView).last, matching: find.text('Al-Fatihah'));
    expect(shown.hitTestable(), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('the reciter can be changed from the player at the same ayah', (tester) async {
    final app = await TestApp.pump(tester, respond: _timings);
    await app.tap(tester, find.text('Al-Fatihah'));
    await tester.runAsync(() => app.player.seek(const Duration(seconds: 16)));
    await app.settle(tester);
    await app.tap(tester, find.descendant(of: find.byType(LiveAyah), matching: find.text('Mishary Alafasi')));
    await app.tap(tester, find.text('Hafs'));
    await app.tap(tester, find.byType(QariCard).first);
    final name = app.player.currentQari.name;
    expect(name, isNot('Mishary Alafasi'));
    expect(app.platform.player!.position, const Duration(seconds: 15));
    expect(find.descendant(of: find.byType(LiveAyah), matching: find.text(name)), findsOneWidget);
    expect(find.text('Ayat 3 dari 7'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('search clear button empties the field', (tester) async {
    final app = await TestApp.pump(tester);
    await tester.enterText(find.byType(TextField).first, 'yaseen');
    await app.settle(tester);
    expect(find.byType(SurahCard), findsOneWidget);
    await app.tap(tester, find.byTooltip('Hapus pencarian'));
    expect(find.text('yaseen'), findsNothing);
    expect(find.text('Al-Fatihah'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('keyboard stays closed after leaving a player opened from search', (tester) async {
    final app = await TestApp.pump(tester);
    await tester.showKeyboard(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, 'yaseen');
    await app.settle(tester);
    await app.tap(tester, find.byType(SurahCard));
    await app.tap(tester, find.byTooltip('Tutup pemutar'));
    expect(find.text('yaseen'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    await app.close(tester);
  });

  testWidgets('phone landscape shows the whole surah name in the player', (tester) async {
    final app = await TestApp.pump(tester, size: const Size(800, 360));
    await app.tap(tester, find.text('Al-Fatihah'));
    final canvas = tester.getRect(find.byType(PageView).last);
    for (final text in ['Al-Fatihah', 'Pembukaan • 7 ayat', 'Mishary Alafasi']) {
      final rect = tester.getRect(find.descendant(of: find.byType(PageView).last, matching: find.text(text)));
      expect(rect.top >= canvas.top && rect.bottom <= canvas.bottom, isTrue, reason: '$text $rect in $canvas');
    }
    await app.close(tester);
  });

  testWidgets('favorite from the list appears in the favorites tab', (tester) async {
    final app = await TestApp.pump(tester);
    await app.tap(tester, find.byTooltip('Tambah ke favorit').first);
    await app.tap(tester, find.text('Favorit'));
    expect(find.text('Al-Fatihah').hitTestable(), findsOneWidget);
    await app.close(tester);
  });

  const layouts = {
    'small phone': (Size(320, 568), 1.0),
    'phone': (Size(360, 740), 1.0),
    'phone, large text': (Size(360, 740), 2.0),
    'landscape': (Size(740, 360), 1.0),
    'tablet': (Size(1024, 768), 1.0),
  };
  for (final MapEntry(key: name, value: (size, scale)) in layouts.entries) {
    testWidgets('every screen fits and is accessible: $name', (tester) async {
      final semantics = tester.ensureSemantics();
      final app = await TestApp.pump(
        tester,
        size: size,
        textScale: scale,
        prefs: {'last_surah': 3, 'backsound': 'rain'},
        respond: (url) => _timingsFor(200, url),
      );

      Future<void> check(String screen) async {
        expect(tester.takeException(), isNull, reason: screen);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: screen);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: screen);
      }

      await check('surah');
      await app.tap(tester, find.text('Ganti'));
      await check('qari');
      await tester.tapAt(const Offset(5, 5));
      await app.settle(tester);
      await app.tap(tester, find.text('Favorit'));
      await check('favorit');
      await app.tap(tester, find.text('Pengaturan').last);
      await check('pengaturan');
      await app.tap(tester, find.byTooltip('Putar').first);
      await app.tap(tester, find.text("Ali 'Imran").last);
      expect(find.byType(LiveAyah), findsOneWidget);
      await check('pemutar');
      await app.tap(tester, find.byTooltip('Volume dan suara alam'));
      await check('mixer');
      await tester.tapAt(const Offset(5, 5));
      await app.settle(tester);
      await app.tap(tester, find.byTooltip('Daftar surah'));
      await check('daftar');
      await tester.tapAt(const Offset(5, 5));
      await app.settle(tester);
      await app.tap(tester, find.byTooltip('Buka teks ayat'));
      await check('ayat');
      await app.close(tester);
      semantics.dispose();
    });
  }
}
