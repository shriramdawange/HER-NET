import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const Color brand = Color(0xFF0F5E83);
  static const Color deepBlue = Color(0xFF0A3C55);
  static const Color ink = Color(0xFF04202E);
  static const Color muted = Color(0xFF5F7886);
  static const Color canvas = Color(0xFFF4F9FC);
  static const Color paleBlue = Color(0xFFE1F2FA);
  static const Color border = Color(0xFFD7E8F0);
  static const Color success = Color(0xFF218568);
  static const Color danger = Color(0xFFD64545);

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: brand,
      brightness: Brightness.light,
      surface: Colors.white,
      error: danger,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme.copyWith(
        primary: brand,
        secondary: deepBlue,
        surface: Colors.white,
        error: danger,
      ),
      scaffoldBackgroundColor: canvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brand,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(color: ink, fontSize: 23, height: 1.2, fontWeight: FontWeight.w800),
        titleLarge: TextStyle(color: ink, fontSize: 19, fontWeight: FontWeight.w800),
        titleMedium: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w700),
        bodyMedium: TextStyle(color: ink, fontSize: 13, height: 1.4),
        bodySmall: TextStyle(color: muted, fontSize: 11, height: 1.4),
      ),
    );
  }
}
