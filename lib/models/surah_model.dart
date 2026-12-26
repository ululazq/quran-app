import 'package:equatable/equatable.dart';

class Surah extends Equatable {
  final int number;
  final String name;
  final String englishName;
  final String nameArabic;
  final String meaning;
  final int verses;
  final bool isMeccan;

  const Surah({
    required this.number,
    required this.name,
    this.englishName = '',
    this.nameArabic = '',
    this.meaning = '',
    required this.verses,
    this.isMeccan = true,
  });

  /// Several surahs, such as Yasin, have no meaning beyond their name.
  String get summary => [if (meaning != name) meaning, '$verses ayat'].join(' • ');

  String get revelationLabel => isMeccan ? 'Makkiyah' : 'Madaniyah';

  factory Surah.fromJson(Map<String, dynamic> json) => Surah(
    number: json['number'] as int,
    name: json['name'] as String,
    englishName: json['englishName'] as String,
    nameArabic: json['nameArabic'] as String,
    meaning: json['meaning'] as String,
    verses: json['verses'] as int,
    isMeccan: json['revelationType'] == 'Meccan',
  );

  @override
  List<Object?> get props => [number];
}
