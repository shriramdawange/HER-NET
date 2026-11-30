import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

@pragma('vm:entry-point')
Future<void> herNetFirebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class PushNotificationService with WidgetsBindingObserver {
  final StreamController<String> _incidentTapController = StreamController<String>.broadcast();
  String? _pendingIncidentId;
  Stream<String> get incidentTaps => _incidentTapController.stream;
  String? takePendingIncidentId() {
    final id = _pendingIncidentId;
    _pendingIncidentId = null;
    return id;
  }
  void _openIncident(String? incidentId) {
    final id = incidentId?.trim();
    if (id == null || id.isEmpty) return;
    if (_incidentTapController.hasListener) {
      _incidentTapController.add(id);
    } else {
      _pendingIncidentId = id;
    }
  }
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();
  static final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static const AndroidNotificationChannel _safetyChannel =
      AndroidNotificationChannel(
        'hernet_safety_alerts',
        'HER-NET Safety Alerts',
        description: 'Urgent SOS and nearby responder alerts.',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  bool _initialized = false;
  bool _localNotificationsReady = false;

  Future<void> _initializeLocalNotifications() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _localNotifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        _openIncident(response.payload);
      },
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_safetyChannel);
    _localNotificationsReady = true;
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    if (!_localNotificationsReady) return;
    final title = message.notification?.title ?? 'HER-NET safety alert';
    final body =
        message.notification?.body ??
        'A nearby emergency request needs attention. Open HER-NET to review.';
    final id = message.messageId?.hashCode ??
        DateTime.now().millisecondsSinceEpoch.remainder(2147483647);

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'hernet_safety_alerts',
        'HER-NET Safety Alerts',
        channelDescription: 'Urgent SOS and nearby responder alerts.',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        ticker: 'HER-NET safety alert',
        visibility: NotificationVisibility.public,
      ),
    );

    await _localNotifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
      payload: message.data['incident_id']?.toString(),
    );
  }

  Future<void> initialize() async {
    if (_initialized || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await Firebase.initializeApp();
      await _initializeLocalNotifications();
      FirebaseMessaging.onBackgroundMessage(herNetFirebaseBackgroundHandler);

      final launchDetails = await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        _openIncident(launchDetails?.notificationResponse?.payload);
      }
      final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) {
        _openIncident(initialMessage.data['incident_id']?.toString());
      }
      // FCM displays notification payloads in background or terminated states.
      // Foreground messages need an explicit local notification.
      _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
        unawaited(_showForegroundNotification(message).catchError((error) {
          debugPrint('HER-NET foreground notification failed: $error');
        }));
      });

      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        _openIncident(message.data['incident_id']?.toString());
      });

      // Use the FCM registration token, not the Firebase Installation ID.
      // ignore: deprecated_member_use
      _tokenRefreshSubscription = FirebaseMessaging.instance.onTokenRefresh
          .listen((token) {
            unawaited(_saveToken(token));
          });

      _initialized = true;
      WidgetsBinding.instance.addObserver(this);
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _initialized &&
        Supabase.instance.client.auth.currentUser != null) {
      unawaited(_registerCurrentDevice());
    }
  }

  /// Force a fresh FCM registration after a provider reports an old token as
  /// UNREGISTERED. The token is kept on-device and stored only for this user.
  Future<void> repairCurrentDeviceRegistration() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('Push repair is currently supported on Android.');
    }
    if (!_initialized) await initialize();
    if (!_initialized) {
      throw Exception('HER-NET push notifications could not initialize.');
    }
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus != AuthorizationStatus.authorized &&
        settings.authorizationStatus != AuthorizationStatus.provisional) {
      throw Exception('Allow notifications for HER-NET in Android settings first.');
    }
    await FirebaseMessaging.instance.deleteToken();
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Firebase did not issue a new device registration token.');
    }
    await _saveToken(token);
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
    WidgetsBinding.instance.removeObserver(this);
    await _tokenRefreshSubscription?.cancel();
    await _authSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    _tokenRefreshSubscription = null;
    _authSubscription = null;
    _foregroundSubscription = null;
    _openedSubscription = null;
    _initialized = false;
    _localNotificationsReady = false;
  }
}
