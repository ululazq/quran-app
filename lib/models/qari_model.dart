import 'package:equatable/equatable.dart';

/// One reciter with the single complete mushaf recording the app plays.
class Qari extends Equatable {
  final int id;
  final String name;

  /// MP3Quran recording id; also the key of its ayah timing API.
  final int moshafId;
  final String moshafName;
  final String server;

  const Qari({
    required this.id,
    required this.name,
    required this.moshafId,
    required this.moshafName,
    required this.server,
  });

  static const defaultQari = Qari(
    id: 123,
    name: 'Mishary Alafasi',
    moshafId: 123,
    moshafName: "Rewayat Hafs A'n Assem - Murattal",
    server: 'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/',
  );

  static const popularIds = {123, 54, 51, 102, 30, 118, 112, 31, 4, 92, 5};

  bool get isHafs => _isHafs(moshafName);

  String get riwayah {
    final n = moshafName.toLowerCase();
    if (_isHafs(moshafName)) return 'Hafs';
    if (n.contains('warsh')) return 'Warsh';
    if (n.contains('qalon') || n.contains('قالون')) return 'Qalun';
    if (n.contains("al-kisa'ai")) return "Ad-Duri (Al-Kisa'i)";
    if (n.contains('aldori') || n.contains('الدوري')) return 'Ad-Duri (Abu Amr)';
    if (n.contains("sho'bah") || n.contains('شعبة')) return "Syu'bah";
    if (n.contains('thakwan')) return 'Ibnu Dzakwan';
    if (n.contains('hesham')) return 'Hisyam';
    if (n.contains('albizi')) return 'Al-Bazzi';
    if (n.contains('qunbol')) return 'Qunbul';
    if (n.contains('khalaf')) return 'Khalaf';
    if (n.contains('assosi')) return 'As-Susi';
    if (n.contains('rowis')) return 'Ruwais & Rauh';
    if (n.contains('jammaz')) return 'Ibnu Jammaz';
    return 'Riwayat lain';
  }

  String get style {
    final n = moshafName.toLowerCase();
    if (n.contains('mojawwad')) return 'Mujawwad';
    if (n.contains("mo'lim")) return "Mu'allim";
    return 'Murattal';
  }

  String audioUrl(int surahNumber) => '$server${surahNumber.toString().padLeft(3, '0')}.mp3';

  static bool _isHafs(String name) => name.toLowerCase().contains('hafs') || name.contains('حفص');

  /// Lower is better: a plain Hafs murattal matches the bundled text.
  static int _rank(String name) {
    final murattal = name.endsWith('Murattal');
    if (_isHafs(name)) {
      if (murattal) return 0;
      return name.contains("Mo'lim") ? 2 : 1;
    }
    return murattal ? 3 : 4;
  }

  /// Returns null when the reciter has no complete recording.
  static Qari? fromApi(Map<String, dynamic> json) {
    final complete = [
      for (final m in (json['moshaf'] as List? ?? const []))
        if (((m as Map)['surah_total'] as num? ?? 0) >= 114 && (m['server'] as String? ?? '').startsWith('https://')) m,
    ];
    if (complete.isEmpty) return null;

    var best = complete.first;
    for (final m in complete.skip(1)) {
      if (_rank(m['name'] as String) < _rank(best['name'] as String)) best = m;
    }
    final server = best['server'] as String;
    return Qari(
      id: json['id'] as int,
      name: (json['name'] as String).trim(),
      moshafId: best['id'] as int,
      moshafName: best['name'] as String,
      server: server.endsWith('/') ? server : '$server/',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'moshafId': moshafId,
    'moshafName': moshafName,
    'server': server,
  };

  factory Qari.fromJson(Map<String, dynamic> json) => Qari(
    id: json['id'] as int,
    name: json['name'] as String,
    moshafId: json['moshafId'] as int,
    moshafName: json['moshafName'] as String,
    server: json['server'] as String,
  );

  @override
  List<Object?> get props => [id, moshafId, server];
}
