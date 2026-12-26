import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  static const arabicFont = 'AmiriQuran';

  static const bgPrimary = Color(0xFF0D0E15);
  static const bgSurface = Color(0xFF161822);
  static const bgCard = Color(0xFF1E202E);
  static const bgElevated = Color(0xFF26293B);

  static const primaryEmerald = Color(0xFF10B981);
  static const primaryEmeraldDark = Color(0xFF059669);
  static const primaryEmeraldLight = Color(0xFF34D399);

  static const accentGold = Color(0xFFF59E0B);
  static const accentGoldLight = Color(0xFFFCD34D);

  static const textPrimary = Color(0xFFF8FAFC);
  static const textSecondary = Color(0xFF94A3B8);
  static const textTertiary = Color(0xFF8492A8);
  static const caption = TextStyle(color: textSecondary, fontSize: 13, height: 1.4);
  static const divider = Color(0xFF2E3248);

  static const emeraldGradient = LinearGradient(
    colors: [Color(0xFF10B981), Color(0xFF047857)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    primaryColor: primaryEmerald,
    scaffoldBackgroundColor: bgPrimary,
    colorScheme: const ColorScheme.dark(
      primary: primaryEmerald,
      secondary: primaryEmeraldLight,
      surface: bgSurface,
      onSurface: textPrimary,
      onPrimary: Colors.black,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(color: textPrimary, fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 0.2),
      iconTheme: IconThemeData(color: textPrimary),
    ),
    cardTheme: CardThemeData(
      color: bgCard,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    listTileTheme: const ListTileThemeData(iconColor: textSecondary, textColor: textPrimary),
    sliderTheme: SliderThemeData(
      activeTrackColor: primaryEmerald,
      inactiveTrackColor: bgElevated,
      thumbColor: Colors.white,
      overlayColor: primaryEmerald.withValues(alpha: 0.2),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: primaryEmerald,
      contentTextStyle: TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: bgSurface,
      selectedColor: primaryEmerald,
      labelStyle: const TextStyle(color: textSecondary, fontSize: 13),
      secondaryLabelStyle: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
      side: const BorderSide(color: divider),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      showCheckmark: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: bgSurface,
      hintStyle: const TextStyle(color: textTertiary, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: _inputBorder(divider, 1),
      focusedBorder: _inputBorder(primaryEmerald, 1.5),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: bgCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: bgSurface,
      selectedItemColor: primaryEmerald,
      unselectedItemColor: textTertiary,
      type: BottomNavigationBarType.fixed,
      elevation: 8,
      selectedLabelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
      unselectedLabelStyle: TextStyle(fontWeight: FontWeight.normal, fontSize: 12),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(color: textPrimary, fontSize: 26, fontWeight: FontWeight.bold, letterSpacing: -0.5),
      headlineMedium: TextStyle(color: textPrimary, fontSize: 20, fontWeight: FontWeight.bold),
      headlineSmall: TextStyle(color: textPrimary, fontSize: 17, fontWeight: FontWeight.w600),
      titleLarge: TextStyle(color: textPrimary, fontSize: 16, fontWeight: FontWeight.w600),
      titleMedium: TextStyle(color: textPrimary, fontSize: 14, fontWeight: FontWeight.w500),
      bodyLarge: TextStyle(color: textPrimary, fontSize: 15, height: 1.5),
      bodyMedium: TextStyle(color: textPrimary, fontSize: 14, height: 1.4),
      bodySmall: TextStyle(color: textTertiary, fontSize: 12),
    ),
  );

  static OutlineInputBorder _inputBorder(Color color, double width) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color, width: width));
}
