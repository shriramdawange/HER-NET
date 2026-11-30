import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const Color brand = Color(0xFF0F5E83);
  static const Color ink = Color(0xFF04202E);
  static const Color canvas = Color(0xFFF4F9FC);
  static const Color pale = Color(0xFFE1F2FA);
  static const Color sky = Color(0xFF1786B4);
  static const Color muted = Color(0xFF5F7886);
  static const Color border = Color(0xFFD7E8F0);
  static const Color success = Color(0xFF218568);
  static const Color danger = Color(0xFFD64545);

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: brand,
      brightness: Brightness.light,
      surface: Colors.white,
    ).copyWith(
      primary: brand,
      onPrimary: Colors.white,
      secondary: sky,
      surface: Colors.white,
      error: danger,
    );
    final textTheme = ThemeData.light().textTheme.apply(
      bodyColor: ink,
      displayColor: ink,
      fontFamily: 'Roboto',
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: textTheme.copyWith(
        headlineSmall: textTheme.headlineSmall?.copyWith(
          fontSize: 24, fontWeight: FontWeight.w800, height: 1.15,
        ),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontSize: 16, fontWeight: FontWeight.w600,
        ),
        bodyMedium: textTheme.bodyMedium?.copyWith(
          fontSize: 14, height: 1.4,
        ),
        bodySmall: textTheme.bodySmall?.copyWith(
          fontSize: 12, color: muted, height: 1.35,
        ),
      ),
      scaffoldBackgroundColor: canvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        toolbarHeight: 72,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8FBFD),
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
          textStyle: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: .25,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
