import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ayah_model.dart';
import '../models/qari_model.dart';
import '../models/surah_model.dart';

/// Quran text and metadata come from bundled assets, so reading works offline.
/// Only the reciter list refresh and ayah timings use the network.
class QuranRepository extends ChangeNotifier {
  QuranRepository(this._prefs, {http.Client? client, AssetBundle? bundle, Future<Directory> Function()? cacheDirectory})
    : _client = client ?? http.Client(),
      _bundle = bundle ?? rootBundle,
      _cacheDirectory = cacheDirectory ?? _defaultCacheDirectory;

  static const _favoritesKey = 'favorite_surahs';
  static const _api = 'https://mp3quran.net/api/v3';
  static const _timeout = Duration(seconds: 12);

  final SharedPreferences _prefs;
  final http.Client _client;
  final AssetBundle _bundle;
  final Future<Directory> Function() _cacheDirectory;

  List<Surah> _surahs = const [];
  List<Qari> _qaris = const [];
  final Set<int> _favorites = {};
  final Map<int, SurahText> _texts = {};
  final Map<String, List<VerseTiming>> _timings = {};
  final Map<String, Future<List<VerseTiming>>> _timingRequests = {};

  List<Surah> get surahs => _surahs;
  List<Qari> get qaris => _qaris;
  List<Surah> get favoriteSurahs => _surahs.where((s) => _favorites.contains(s.number)).toList();

  static Future<Directory> _defaultCacheDirectory() async =>
      Directory('${(await getApplicationCacheDirectory()).path}/quranizer');

  Future<void> loadBundled() async {
    final results = await Future.wait([
      _bundle.loadString('assets/data/surahs.json'),
      _bundle.loadString('assets/data/reciters.json'),
    ]);
    _surahs = [for (final s in jsonDecode(results[0]) as List) Surah.fromJson(s as Map<String, dynamic>)];
    _qaris = _parseQaris(results[1]);
    _favorites.addAll((_prefs.getStringList(_favoritesKey) ?? const []).map(int.tryParse).whereType<int>());
    notifyListeners();
  }

  /// Best effort: the bundled list stays in place when offline.
  Future<void> refreshQaris() async {
    try {
      final body = await _get('$_api/reciters?language=eng');
      final fresh = _parseQaris(body);
      if (fresh.isEmpty) return;
      _qaris = fresh;
      notifyListeners();
    } catch (e) {
      debugPrint('Reciter refresh skipped: $e');
    }
  }

  static List<Qari> _parseQaris(String body) {
    final list = (jsonDecode(body) as Map<String, dynamic>)['reciters'] as List;
    return [for (final r in list) Qari.fromApi(r as Map<String, dynamic>)].whereType<Qari>().toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Future<SurahText> loadText(int surahNumber) async {
    final cached = _texts[surahNumber];
    if (cached != null) return cached;
    final raw = await _bundle.loadString('assets/data/quran/$surahNumber.json', cache: false);
    return _texts[surahNumber] = SurahText.fromJson(surahNumber, jsonDecode(raw) as Map<String, dynamic>);
  }

  /// Timings recorded for exactly the file being played. Empty when ayah sync
  /// is unavailable: offline, not published, or a riwayah whose ayah numbering
  /// may differ from the bundled Hafs text.
  Future<List<VerseTiming>> loadTimings(Surah surah, Qari qari) async {
    if (!qari.isHafs) return const [];
    final key = 'timing_${qari.moshafId}_${surah.number}';
    final cached = _timings[key];
    if (cached != null) return cached;
    // The player and its screen ask for the same timings at the same moment.
    return _timingRequests[key] ??= _fetchTimings(key, surah, qari).whenComplete(() {
      _timingRequests.remove(key);
    });
  }

  Future<List<VerseTiming>> _fetchTimings(String key, Surah surah, Qari qari) async {
    final saved = _parseTimings(await _readCache(key) ?? '[]', surah.verses);
    if (saved.isNotEmpty) return _timings[key] = saved;

    try {
      final body = await _get('$_api/ayat_timing?surah=${surah.number}&read=${qari.moshafId}');
      final timings = _parseTimings(body, surah.verses);
      if (timings.isEmpty) return const [];
      _timings[key] = timings;
      await _writeCache(
        key,
        jsonEncode([
          for (final t in timings) {'ayah': t.ayah, 'start_time': t.startMs, 'end_time': t.endMs},
        ]),
      );
      return timings;
    } catch (e) {
      debugPrint('Timing unavailable for $key: $e');
      return const [];
    }
  }

  // The disk cache is optional: storage problems must not disable ayah sync.
  Future<String?> _readCache(String key) async {
    try {
      final file = File('${(await _cacheDirectory()).path}/$key.json');
      if (!file.existsSync()) return null;
      final content = await file.readAsString();
      jsonDecode(content);
      return content;
    } catch (e) {
      debugPrint('Cache read failed: $e');
      return null;
    }
  }

  Future<void> _writeCache(String key, String content) async {
    try {
      final file = File('${(await _cacheDirectory()).path}/$key.json');
      await file.parent.create(recursive: true);
      await file.writeAsString(content);
    } catch (e) {
      debugPrint('Cache write failed: $e');
    }
  }

  static List<VerseTiming> _parseTimings(String body, int expectedAyahs) {
    final data = jsonDecode(body);
    if (data is! List) return const [];
    final timings = [
      for (final t in data.cast<Map<String, dynamic>>())
        // Entry 0 is the opening basmalah, which is not an ayah.
        if ((t['ayah'] as num) > 0)
          VerseTiming((t['ayah'] as num).toInt(), (t['start_time'] as num).toInt(), (t['end_time'] as num).toInt()),
    ]..sort((a, b) => a.startMs.compareTo(b.startMs));
    return timings.length == expectedAyahs ? timings : const [];
  }

  Future<String> _get(String url) async {
    final response = await _client.get(Uri.parse(url)).timeout(_timeout);
    if (response.statusCode != 200) throw HttpException('HTTP ${response.statusCode}');
    return utf8.decode(response.bodyBytes);
  }

  bool isFavorite(int surahNumber) => _favorites.contains(surahNumber);

  void toggleFavorite(int surahNumber) {
    if (!_favorites.remove(surahNumber)) _favorites.add(surahNumber);
    _prefs.setStringList(_favoritesKey, [for (final n in _favorites) '$n']);
    notifyListeners();
  }

  /// Returns the number of bytes freed on disk.
  Future<int> clearCache() async {
    _texts.clear();
    _timings.clear();
    var freed = 0;
    final dir = await _cacheDirectory();
    if (dir.existsSync()) {
      for (final file in dir.listSync().whereType<File>()) {
        freed += file.lengthSync();
      }
      await dir.delete(recursive: true);
    }
    return freed;
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }
}
