import 'package:flutter/material.dart';
import 'core/app_theme.dart';
import 'features/auth/auth_gate.dart';

class HerNetApp extends StatelessWidget {
  const HerNetApp({required this.isConfigured, super.key});
  final bool isConfigured;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'HER-NET',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: AuthGate(isConfigured: isConfigured),
  );
}
