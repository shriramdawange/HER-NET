import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small persisted app preferences shared across screens.
///
/// * [locale] — chosen app language. `null` means "follow the device
///   language, falling back to English".
/// * notifications — whether HER-NET shows foreground safety alerts as
///   device notifications.
///
/// Every read/write is guarded: a preferences failure must never block the
/// emergency flows.
class AppPreferences {
  AppPreferences._();

  static const _localeKey = 'her_net_locale';
  static const _notificationsKey = 'her_net_notifications_enabled';

  /// Listenable app locale so `MaterialApp` rebuilds when it changes.
  static final ValueNotifier<Locale?> locale = ValueNotifier<Locale?>(null);

  static bool _notificationsEnabled = true;

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final tag = prefs.getString(_localeKey);
      if (tag != null && tag.isNotEmpty) {
        locale.value = Locale(tag.split(RegExp(r'[-_]')).first);
      }
      _notificationsEnabled = prefs.getBool(_notificationsKey) ?? true;
    } catch (_) {
      // Keep the defaults if preferences are unavailable.
    }
  }

  static Future<void> setLocale(Locale? value) async {
    locale.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value == null) {
        await prefs.remove(_localeKey);
      } else {
        await prefs.setString(_localeKey, value.languageCode);
      }
    } catch (_) {
      // The choice still applies for this session even if it cannot persist.
    }
  }

  /// Last value written by the user (used by the settings UI).
  static bool get notificationsEnabled => _notificationsEnabled;

  /// Fresh read — the notification display path must never trust a stale
  /// cached value.
  static Future<bool> notificationsEnabledNow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_notificationsKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> setNotificationsEnabled(bool value) async {
    _notificationsEnabled = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_notificationsKey, value);
      return true;
    } catch (_) {
      return false;
    }
  }
}
