import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_preferences.dart';
import 'core/app_theme.dart';
import 'core/push_notification_service.dart';
import 'features/auth/auth_gate.dart';

class HerNetApp extends StatefulWidget {
  const HerNetApp({required this.isConfigured, super.key});
  final bool isConfigured;

  @override
  State<HerNetApp> createState() => _HerNetAppState();
}

class _HerNetAppState extends State<HerNetApp> {
  /// Locales Flutter ships framework translations for (a subset of the 22
  /// scheduled Indian languages + English). Unlisted device locales fall
  /// back to English.
  static const List<Locale> _supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('bn'),
    Locale('ta'),
    Locale('te'),
    Locale('mr'),
    Locale('gu'),
    Locale('kn'),
    Locale('ml'),
    Locale('pa'),
    Locale('or'),
    Locale('ur'),
    Locale('as'),
    Locale('ne'),
  ];

  @override
  void initState() {
    super.initState();
    AppPreferences.load();
  }

  Locale _resolve(Locale? device) {
    if (device != null) {
      for (final supported in _supportedLocales) {
        if (supported.languageCode == device.languageCode) return supported;
      }
    }
    return const Locale('en');
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Locale?>(
    valueListenable: AppPreferences.locale,
    builder: (context, chosenLocale, _) => MaterialApp(
      title: 'HER-NET',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: PushNotificationService.scaffoldMessengerKey,
      theme: AppTheme.light,
      // Multi-language: explicit in-app choice wins, otherwise the device
      // locale, otherwise English. RTL (e.g. Urdu) is handled by the
      // framework delegates below.
      locale: chosenLocale,
      supportedLocales: _supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      localeResolutionCallback: (device, _) => chosenLocale ?? _resolve(device),
      home: AuthGate(isConfigured: widget.isConfigured),
    ),
  );
}
