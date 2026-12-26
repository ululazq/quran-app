class Ayah {
  final int number;
  final String arabic;
  final String translation;

  const Ayah({required this.number, required this.arabic, required this.translation});
}

class SurahText {
  /// Shown above the first ayah; null for Al-Fatihah (where it is ayah 1)
  /// and At-Taubah (which has none).
  final String? basmalah;
  final List<Ayah> ayahs;

  const SurahText({required this.basmalah, required this.ayahs});

  factory SurahText.fromJson(int surahNumber, Map<String, dynamic> json) {
    final arabic = (json['ar'] as List).cast<String>();
    final translation = (json['id'] as List).cast<String>();
    String? basmalah;
    var first = arabic.first;

    // The Tanzil source prefixes the basmalah to ayah 1 of every other surah.
    if (surahNumber != 1 && surahNumber != 9) {
      final words = first.split(' ');
      basmalah = words.take(4).join(' ');
      first = words.skip(4).join(' ');
    }

    return SurahText(
      basmalah: basmalah,
      ayahs: [
        for (var i = 0; i < arabic.length; i++)
          Ayah(number: i + 1, arabic: i == 0 ? first : arabic[i], translation: translation[i]),
      ],
    );
  }
}

class VerseTiming {
  final int ayah;
  final int startMs;
  final int endMs;

  const VerseTiming(this.ayah, this.startMs, this.endMs);
}

/// The ayah being recited at [positionMs], or null before the first ayah.
int? activeAyahAt(List<VerseTiming> timings, int positionMs) {
  int? active;
  for (final t in timings) {
    if (t.startMs > positionMs) break;
    active = t.ayah;
  }
  return active;
}
