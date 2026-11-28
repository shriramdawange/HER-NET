import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

@pragma('vm:entry-point')
Future<void> herNetFirebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();
  static final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(herNetFirebaseBackgroundHandler);

      _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
        final title = message.notification?.title ?? 'HER-NET safety update';
        final body =
            message.notification?.body ??
            'Open HER-NET to review the latest safety update.';
        scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text('$title: $body'),
            duration: const Duration(seconds: 6),
          ),
        );
      });

      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen((
        message,
      ) {
        final title = message.notification?.title ?? 'Safety update';
        scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text('$title — open HER-NET to review the update.'),
          ),
        );
      });

      // NOTE: `onTokenRefresh`, not `onRegistered`. The backend sends FCM
      // registration tokens to FCM v1 `messages:send`; `onRegistered` emits a
      // Firebase Installation ID (FID), which would break delivery. The API is
      // deprecated upstream but functional. Revisit when FCM accepts FIDs.
      // ignore: deprecated_member_use
      _tokenRefreshSubscription = FirebaseMessaging.instance.onTokenRefresh
          .listen((token) {
            unawaited(_saveToken(token));
          });

      _initialized = true;
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange
          .listen((state) {
            if (state.session != null) {
              unawaited(_registerCurrentDevice());
            }
          });

      if (Supabase.instance.client.auth.currentUser != null) {
        await _registerCurrentDevice();
      }
    } catch (error) {
      // Push setup must never stop the app or block emergency screens.
      debugPrint('HER-NET push initialisation unavailable: $error');
    }
  }

  Future<void> _registerCurrentDevice() async {
    if (!_initialized) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }
      // `getToken`, not `register()` + `onRegistered`: a FCM registration
      // token is required, not a Firebase Installation ID. Deprecated but stable.
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await _saveToken(token);
    } catch (error) {
      debugPrint('HER-NET device token registration failed: $error');
    }
  }

  Future<void> _saveToken(String token) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || token.isEmpty) return;
    await Supabase.instance.client.from('device_push_tokens').upsert({
      'user_id': user.id,
      'token': token,
      'platform': 'android',
      'is_active': true,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,token');
  }

  Future<void> unregisterCurrentDevice() async {
    if (!_initialized) return;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;
      // `getToken`, not `register()` + `onRegistered`: match the FCM
      // registration token stored at registration, not a Firebase Installation
      // ID. Deprecated but stable.
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await Supabase.instance.client
          .from('device_push_tokens')
          .delete()
          .eq('user_id', user.id)
          .eq('token', token);
    } catch (error) {
      debugPrint('HER-NET device token cleanup failed: $error');
    }
  }

  Future<void> dispose() async {
    await _tokenRefreshSubscription?.cancel();
    await _authSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    _tokenRefreshSubscription = null;
    _authSubscription = null;
    _foregroundSubscription = null;
    _openedSubscription = null;
    _initialized = false;
  }
}
