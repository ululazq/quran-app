import '../models/surah_model.dart';

final _arabicMarks = RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');

/// Folds spelling variants so "yaasin", "Ya-Sin" and "Yasin" compare equal.
String normalizeForSearch(String input) {
  return input
      .toLowerCase()
      .replaceAll(_arabicMarks, '')
      .replaceAll(RegExp('[ٱأإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[^a-z0-9\u0621-\u064A]'), '')
      .replaceAll('sy', 'sh')
      .replaceAll('ts', 's')
      .replaceAll('dz', 'z')
      .replaceAll('ee', 'i')
      .replaceAll('oo', 'u')
      .replaceAllMapped(RegExp(r'([a-z])\1+'), (m) => m[1]!);
}

bool surahMatches(Surah surah, String query) {
  final q = normalizeForSearch(query);
  if (q.isEmpty) return query.trim().isEmpty;
  if (int.tryParse(q) != null) return surah.number.toString().startsWith(q);
  return [
    surah.name,
    surah.englishName,
    surah.meaning,
    surah.nameArabic,
  ].any((field) => normalizeForSearch(field).contains(q));
}
