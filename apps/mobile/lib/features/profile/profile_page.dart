import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_preferences.dart';
import '../../core/app_theme.dart';
import '../../core/location_service.dart';
import '../../core/push_notification_service.dart';
import '../../data/hernet_repository.dart';

// Palette taken from the approved profile mockup, now sourced from the app
// theme ("Небо / Holst" sky palette): pale canvas, brand-blue accents.
const _bg = AppTheme.canvas;
const _accent = AppTheme.brand;
const _accentSoft = AppTheme.mist;
const _ink = AppTheme.navy;
const _muted = AppTheme.muted;
const _chipBorder = AppTheme.mist;
const _iconChip = AppTheme.mist;
const _rowDivider = AppTheme.canvas;
const _chevron = AppTheme.azure;
const _danger = AppTheme.danger;
const _dangerSoft = AppTheme.dangerSoft;

class _LanguageOption {
  const _LanguageOption(this.code, this.flag, this.name);
  final String code;
  final String flag;
  final String name;
}

/// Languages offered in the picker: English + the scheduled Indian
/// languages that Flutter ships framework translations for (so the choice
/// really takes effect, including RTL for Urdu).
const List<_LanguageOption> _languages = <_LanguageOption>[
  _LanguageOption('en', '\u{1F1EC}\u{1F1E7}', 'English'),
  _LanguageOption('hi', '\u{1F1EE}\u{1F1F3}', 'हिन्दी'),
  _LanguageOption('bn', '\u{1F1EE}\u{1F1F3}', 'বাংলা'),
  _LanguageOption('ta', '\u{1F1EE}\u{1F1F3}', 'தமிழ்'),
  _LanguageOption('te', '\u{1F1EE}\u{1F1F3}', 'తెలుగు'),
  _LanguageOption('mr', '\u{1F1EE}\u{1F1F3}', 'मराठी'),
  _LanguageOption('gu', '\u{1F1EE}\u{1F1F3}', 'ગુજરાતી'),
  _LanguageOption('kn', '\u{1F1EE}\u{1F1F3}', 'ಕನ್ನಡ'),
  _LanguageOption('ml', '\u{1F1EE}\u{1F1F3}', 'മലയാളം'),
  _LanguageOption('pa', '\u{1F1EE}\u{1F1F3}', 'ਪੰਜਾਬੀ'),
  _LanguageOption('or', '\u{1F1EE}\u{1F1F3}', 'ଓଡ଼ିଆ'),
  _LanguageOption('ur', '\u{1F1EE}\u{1F1F3}', 'اردو'),
  _LanguageOption('as', '\u{1F1EE}\u{1F1F3}', 'অসমীয়া'),
  _LanguageOption('ne', '\u{1F1EE}\u{1F1F3}', 'नेपाली'),
];

/// Profile screen following the approved mockup: centered identity header,
/// blue "Edit Profile" pill, and a single white card of settings rows
/// (icon chip + label + trailing value + chevron).
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> with WidgetsBindingObserver {
  final _repository = HerNetRepository();
  bool _available = false;
  bool _availabilityLoaded = false;
  bool _availabilityRefreshBusy = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadAvailability());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _availabilityLoaded &&
        _available &&
        !_busy) {
      unawaited(_refreshAvailabilityLocation());
    }
  }

  Future<void> _loadAvailability() async {
    try {
      // Availability is account state, not temporary widget state. Restore it
      // from Supabase so login, app restart, and reinstall do not show a false
      // OFF state while the responder is still opted in on the server.
      final presence = await _repository.getMyResponderPresence();
      final available = presence?['is_available'] == true;
      if (!mounted) return;
      setState(() {
        _available = available;
        _availabilityLoaded = true;
      });
      if (available) {
        await _refreshAvailabilityLocation();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _availabilityLoaded = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not restore responder availability: ${error.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    }
  }

  Future<void> _refreshAvailabilityLocation() async {
    if (!_available || _availabilityRefreshBusy || _busy) return;
    _availabilityRefreshBusy = true;
    try {
      // Refresh only while the app is in the foreground. The backend rejects
      // stale locations, so an old coordinate cannot make someone appear
      // nearby indefinitely after they stop using the app.
      final position = await LocationService().currentPosition();
      await _repository.updateResponderAvailability(
        available: true,
        position: position,
      );
    } catch (error) {
      debugPrint('HER-NET responder location refresh unavailable: $error');
    } finally {
      _availabilityRefreshBusy = false;
    }
  }

  Future<void> _setAvailability(bool value) async {
    if (!_availabilityLoaded || _busy) return;
    setState(() => _busy = true);
    try {
      final position = value ? await LocationService().currentPosition() : null;
      await _repository.updateResponderAvailability(
        available: value,
        position: position,
      );
      if (!mounted) return;
      setState(() => _available = value);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value
                ? 'You are opted in. Nearby SOS alerts can reach this device when your location is fresh.'
                : 'You are no longer available for responder alerts.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await PushNotificationService.instance.unregisterCurrentDevice();
    } catch (_) {
      // Signing out must remain possible if token cleanup is unavailable.
    }
    // Do not silently overwrite the saved responder preference on sign-out.
    // The user can explicitly switch availability off before signing out.
    await Supabase.instance.client.auth.signOut();
  }

  String _displayName(User? user) {
    final meta = user?.userMetadata?['display_name']?.toString().trim();
    if (meta != null && meta.isNotEmpty) return meta;
    final email = user?.email ?? '';
    final at = email.indexOf('@');
    if (at > 0) return email.substring(0, at);
    return 'HER-NET user';
  }

  String _languageName(Locale locale) {
    for (final option in _languages) {
      if (option.code == locale.languageCode) return option.name;
    }
    return 'English';
  }

  // ---------------------------------------------------------------- header

  Future<void> _openEditProfile() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    // The sheet owns its controllers and disposes them when it unmounts
    // (after the closing animation). Disposing them here used to throw
    // "A TextEditingController was used after being disposed".
    final result = await showModalBottomSheet<({String name, String email})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => _EditProfileSheet(
        initialName: _displayName(user),
        initialEmail: user.email ?? '',
      ),
    );

    if (result == null || !mounted) return;
    await _saveProfile(name: result.name, email: result.email);
  }

  Future<void> _saveProfile({
    required String name,
    required String email,
  }) async {
    setState(() => _busy = true);
    try {
      final auth = Supabase.instance.client.auth;
      final currentEmail = auth.currentUser?.email ?? '';
      final emailChanged = email != currentEmail;
      await auth.updateUser(
        UserAttributes(
          data: {'display_name': name},
          // An email change needs confirmation from the new inbox; Supabase
          // mails a link and keeps the old address until it is used.
          email: emailChanged ? email : null,
        ),
      );
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            emailChanged
                ? 'Profile saved. Confirm the new address from the link sent to $email.'
                : 'Profile saved.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save profile: ${error.toString().replaceFirst('Exception: ', '')}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ------------------------------------------------------------ dialogs

  Future<void> _openNotifications() async {
    var enabled = AppPreferences.notificationsEnabled;
    bool? systemEnabled;
    try {
      systemEnabled = await FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.areNotificationsEnabled();
    } catch (_) {
      // Permission APIs are unavailable on some platforms (e.g. web).
    }

    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Notifications'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: enabled,
                onChanged: (value) => setDialogState(() => enabled = value),
                title: const Text('Show HER-NET safety alerts'),
                subtitle: const Text(
                  'Foreground SOS and nearby-responder alerts appear as device notifications.',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                systemEnabled == null
                    ? 'System-level permission is managed in your device settings.'
                    : systemEnabled
                    ? 'System notifications: allowed'
                    : 'System notifications: blocked in system settings',
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;

    if (enabled) {
      try {
        final granted = await FlutterLocalNotificationsPlugin()
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
        if (granted == false) {
          await AppPreferences.setNotificationsEnabled(false);
          if (!mounted) return;
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Notifications are blocked in system settings, so HER-NET alerts would stay hidden.',
              ),
            ),
          );
          return;
        }
      } catch (_) {
        // No OS permission API here (e.g. web); the in-app switch still applies.
      }
    }

    await AppPreferences.setNotificationsEnabled(enabled);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          enabled
              ? 'HER-NET alerts are on for this device.'
              : 'HER-NET alerts are off for this device.',
        ),
      ),
    );
  }

  Future<void> _openLanguage() async {
    var selected =
        AppPreferences.locale.value?.languageCode ??
        Localizations.localeOf(context).languageCode;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Expanded(
                child: Text(
                  'Language Selected',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => Navigator.pop(dialogContext, false),
                icon: const Icon(Icons.cancel_rounded, color: _muted),
              ),
            ],
          ),
          content: SizedBox(
            width: 360,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in _languages)
                  _LanguageChip(
                    option: option,
                    selected: selected == option.code,
                    onTap: () => setDialogState(() => selected = option.code),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.pop(dialogContext, false),
              icon: const Icon(Icons.close_rounded, size: 17),
              label: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved != true || !mounted) return;
    await AppPreferences.setLocale(Locale(selected));
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          selected == Localizations.localeOf(context).languageCode
              ? 'Language updated.'
              : 'Language set to ${_languages.firstWhere((option) => option.code == selected).name}.',
        ),
      ),
    );
  }

  Future<void> _openAvailability() async {
    var pending = _available;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Responder availability'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: pending,
                onChanged: !_availabilityLoaded || _busy
                    ? null
                    : (value) => setDialogState(() => pending = value),
                title: const Text('Available for nearby SOS alerts'),
              ),
              const SizedBox(height: 8),
              Text(
                !_availabilityLoaded
                    ? 'Restoring your saved preference…'
                    : pending
                    ? 'Your recent foreground location is used to match nearby SOS requests. Availability is saved to your account and restored after you sign in again.'
                    : 'Opt in to receive nearby SOS alerts. Your account must still be approved by an operator. Turn this off when you no longer want responder alerts.',
                style: const TextStyle(fontSize: 13, color: _muted),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted || pending == _available) return;
    await _setAvailability(pending);
  }

  Future<void> _openAccountId() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Your HER-NET account ID'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              user.id,
              style: const TextStyle(fontSize: 13, color: _ink),
            ),
            const SizedBox(height: 12),
            const Text(
              'Share this ID with someone you trust so they can link your account for HER-NET push alerts. Share it only with people you trust.',
              style: TextStyle(fontSize: 13, color: _muted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: user.id));
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
                PushNotificationService.scaffoldMessengerKey.currentState
                    ?.showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Account ID copied. Share it only with trusted contacts.',
                        ),
                      ),
                    );
              }
            },
            icon: const Icon(Icons.copy, size: 17),
            label: const Text('Copy ID'),
          ),
        ],
      ),
    );
  }

  Future<void> _openHelp() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Help & Support'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HER-NET connects you with your trusted circle, approved responders and nearby police stations.',
                style: TextStyle(fontSize: 14, color: _ink),
              ),
              SizedBox(height: 10),
              Text(
                'HER-NET is a support-network prototype, not a certified emergency service. In India, call 112 when immediate assistance is needed.',
                style: TextStyle(fontSize: 14, color: _ink),
              ),
              SizedBox(height: 10),
              Text(
                'Identity verification, police operator access, background checks and responder approval are handled outside self-service profile settings.',
                style: TextStyle(fontSize: 13, color: _muted),
              ),
              SizedBox(height: 10),
              Text(
                'Your Account ID lets a trusted contact link your account for HER-NET push alerts. Share it only with people you trust.',
                style: TextStyle(fontSize: 13, color: _muted),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'You will stop receiving HER-NET alerts on this device until you sign in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _signOut();
  }

  // -------------------------------------------------------------- build

  Widget _row({
    required IconData icon,
    required String label,
    String? value,
    required VoidCallback onTap,
    bool destructive = false,
  }) {
    final color = destructive ? _danger : _accent;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: destructive ? _dangerSoft : _iconChip,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: destructive ? _danger : _ink,
                ),
              ),
            ),
            if (value != null) ...[
              const SizedBox(width: 8),
              Text(value, style: const TextStyle(fontSize: 13, color: _muted)),
            ],
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, size: 20, color: _chevron),
          ],
        ),
      ),
    );
  }

  static const Widget _divider = Divider(
    height: 1,
    indent: 62,
    endIndent: 14,
    color: _rowDivider,
  );

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final email = user?.email ?? '';
    final languageName = _languageName(Localizations.localeOf(context));
    final availabilityValue = !_availabilityLoaded
        ? 'Loading…'
        : _available
        ? 'On'
        : 'Off';

    return ColoredBox(
      color: _bg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 32),
        children: [
          const Center(
            child: CircleAvatar(
              radius: 46,
              backgroundColor: _iconChip,
              child: Icon(Icons.person, size: 50, color: _accent),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _displayName(user),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            email.isEmpty ? 'Signed-in user' : email,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: _muted),
          ),
          const SizedBox(height: 16),
          Center(
            child: FilledButton.icon(
              onPressed: _openEditProfile,
              icon: const Icon(Icons.edit_rounded, size: 17),
              label: const Text('Edit Profile'),
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _chipBorder),
            ),
            child: Column(
              children: [
                _row(
                  icon: Icons.notifications_none_rounded,
                  label: 'Notifications',
                  value: AppPreferences.notificationsEnabled ? 'On' : 'Off',
                  onTap: _openNotifications,
                ),
                _divider,
                _row(
                  icon: Icons.translate_rounded,
                  label: 'Language',
                  value: languageName,
                  onTap: _openLanguage,
                ),
                _divider,
                _row(
                  icon: Icons.volunteer_activism_outlined,
                  label: 'Responder availability',
                  value: availabilityValue,
                  onTap: _openAvailability,
                ),
                _divider,
                _row(
                  icon: Icons.badge_outlined,
                  label: 'Account ID',
                  value: 'Copy',
                  onTap: _openAccountId,
                ),
                _divider,
                _row(
                  icon: Icons.help_outline_rounded,
                  label: 'Help & Support',
                  onTap: _openHelp,
                ),
                _divider,
                _row(
                  icon: Icons.logout_rounded,
                  label: 'Sign out',
                  destructive: true,
                  onTap: _confirmSignOut,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'HER-NET is a support-network prototype, not an emergency service. In India, call 112 when immediate assistance is needed.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: _muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _LanguageOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: selected ? _accentSoft : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected ? _accent : _chipBorder,
          width: selected ? 1.4 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(option.flag, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 7),
          Text(
            option.name,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: _ink,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Edit-profile bottom sheet.
///
/// It owns its [TextEditingController]s and disposes them in [dispose], which
/// runs only after the route's closing animation has finished — disposing
/// them earlier crashed the sheet while it was still rebuilding.
class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.initialName,
    required this.initialEmail,
  });

  final String initialName;
  final String initialEmail;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(context, (
      name: _nameController.text.trim(),
      email: _emailController.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      left: 20,
      right: 20,
      top: 20,
      bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
    ),
    // Scrollable so the keyboard can never overflow the sheet.
    child: SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _iconChip,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.badge_outlined,
                    color: _accent,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Edit Profile',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: _muted),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Enter your name'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: (value) {
                final email = value?.trim() ?? '';
                if (email.isEmpty || !email.contains('@')) {
                  return 'Enter a valid email address';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check_circle_outline, size: 19),
                label: const Text('Save changes'),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
