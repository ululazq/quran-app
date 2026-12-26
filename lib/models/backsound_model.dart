import 'package:flutter/material.dart';

class Backsound {
  final String id;
  final String name;
  final IconData icon;

  const Backsound(this.id, this.name, this.icon);

  /// Relative to `assets/`, as audioplayers' AssetSource expects.
  String get assetPath => 'audio/backsounds/$id.m4a';

  static const presets = [
    Backsound('rain', 'Hujan', Icons.water_drop),
    Backsound('ocean', 'Ombak', Icons.waves),
    Backsound('wind', 'Angin', Icons.air),
    Backsound('birds', 'Burung', Icons.nature),
    Backsound('night', 'Malam', Icons.nights_stay),
    Backsound('fireplace', 'Perapian', Icons.local_fire_department),
    Backsound('river', 'Sungai', Icons.water),
    Backsound('waterfall', 'Air terjun', Icons.landscape),
    Backsound('tent', 'Tenda', Icons.holiday_village),
    Backsound('pond', 'Katak', Icons.grass),
    Backsound('noise', 'Derau', Icons.graphic_eq),
  ];

  static Backsound? byId(String? id) {
    for (final b in presets) {
      if (b.id == id) return b;
    }
    return null;
  }
}
