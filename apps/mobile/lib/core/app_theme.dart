import 'package:flutter/material.dart';

/// HER-NET theme built on the "Небо / Holst" sky palette — 7 shades:
///
/// `#04202E` navy · `#0A3C55` deep · `#0F5E83` brand · `#1786B4` sky ·
/// `#4FB3DA` light · `#98D5EE` mist · `#E1F2FA` pale
///
/// [danger]/[dangerSoft] are the only non-palette colours: the palette has
/// no red, and destructive/error states must stay recognisable.
abstract final class AppTheme {
  // --- palette -------------------------------------------------------
  static const Color navy = Color(0xFF04202E); // darkest — primary text
  static const Color deep = Color(0xFF0A3C55); // dark blue — secondary text
  static const Color brand = Color(0xFF0F5E83); // primary actions
  static const Color sky = Color(0xFF1786B4); // accent / unverified
  static const Color azure = Color(0xFF4FB3DA); // light accent
  static const Color mist = Color(0xFF98D5EE); // borders, chips, tints
  static const Color pale = Color(0xFFE1F2FA); // canvas background

  // --- semantic helpers (back-compatible names) ----------------------
  static const Color ink = navy; // primary text
  static const Color canvas = pale; // scaffold background
  static const Color muted = Color(0xB30A3C55); // deep @ 70% — captions
  static const Color danger = Color(0xFFD64545); // destructive / error
  static const Color dangerSoft = Color(0xFFFDECEC);

  static ThemeData get light {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: brand,
          brightness: Brightness.light,
        ).copyWith(
          primary: brand,
          onPrimary: Colors.white,
          primaryContainer: mist,
          onPrimaryContainer: navy,
          secondary: sky,
          onSecondary: Colors.white,
          secondaryContainer: mist,
          onSecondaryContainer: navy,
          surface: Colors.white,
          onSurface: navy,
          onSurfaceVariant: deep,
          outline: mist,
          outlineVariant: mist,
          error: danger,
          onError: Colors.white,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: pale,
          surfaceContainerHigh: pale,
          surfaceContainerHighest: mist,
        );

    const OutlineInputBorder fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: mist),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: pale,
      appBarTheme: const AppBarTheme(
        backgroundColor: pale,
        foregroundColor: navy,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: navy),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: mist),
        ),
      ),
      dividerTheme: const DividerThemeData(color: mist, thickness: 1),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        labelStyle: TextStyle(color: deep),
        hintStyle: TextStyle(color: muted),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: brand, width: 1.6),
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
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: brand,
          side: const BorderSide(color: brand),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: brand),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        elevation: 0,
        indicatorColor: mist,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(color: selected ? brand : deep, size: 24);
        }),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: navy,
        contentTextStyle: const TextStyle(color: Colors.white, height: 1.4),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: navy,
        ),
        contentTextStyle: const TextStyle(color: deep, height: 1.45),
      ),
      listTileTheme: const ListTileThemeData(iconColor: brand),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : Colors.white,
        ),
        trackColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.selected) ? brand : mist,
        ),
        trackOutlineColor: WidgetStateProperty.all<Color?>(mist),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: brand),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: brand,
        selectionHandleColor: brand,
        selectionColor: azure.withValues(alpha: 0.35),
      ),
    );
  }
}
