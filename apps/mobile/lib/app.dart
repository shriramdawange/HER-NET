import 'package:flutter/material.dart';
import 'core/app_theme.dart';
import 'core/push_notification_service.dart';
import 'features/auth/auth_gate.dart';

class HerNetApp extends StatelessWidget {
  const HerNetApp({required this.isConfigured, super.key});
  final bool isConfigured;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'HER-NET',
    debugShowCheckedModeBanner: false,
    scaffoldMessengerKey: PushNotificationService.scaffoldMessengerKey,
    theme: AppTheme.light,
    home: AuthGate(isConfigured: isConfigured),
  );
}
