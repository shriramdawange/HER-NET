import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/location_service.dart';
import '../../core/push_notification_service.dart';
import '../../data/hernet_repository.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with WidgetsBindingObserver {
  final _repository = HerNetRepository();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _available = false;
  bool _availabilityLoaded = false;
  bool _availabilityRefreshBusy = false;
  bool _busy = false;
  bool _pushBusy = false;
  bool _profileLoaded = false;
  bool _profileBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadAvailability());
    unawaited(_loadProfile());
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

  Future<void> _loadProfile() async {
    try {
      final profile = await _repository.getMyProfile();
      if (!mounted) return;
      setState(() {
        _nameController.text = profile['display_name']?.toString() ?? '';
        _phoneController.text = profile['phone_e164']?.toString() ?? '';
        _profileLoaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _profileLoaded = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load profile details: $error')),
      );
    }
  }

  bool _isValidE164(String value) {
    if (!value.startsWith('+')) return false;
    final digits = value.substring(1);
    if (digits.length < 8 || digits.length > 15 || digits.startsWith('0')) {
      return false;
    }
    return digits.codeUnits.every((code) => code >= 48 && code <= 57);
  }

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your full name.')),
      );
      return;
    }
    if (phone.isNotEmpty &&
        !_isValidE164(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Use an international mobile number, e.g. +919876543210.')),
      );
      return;
    }
    setState(() => _profileBusy = true);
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _repairPushRegistration() async {
    if (_pushBusy) return;
    setState(() => _pushBusy = true);
    try {
      await PushNotificationService.instance.repairCurrentDeviceRegistration();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This phone is registered for HER-NET push alerts again.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _pushBusy = false);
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final metadataName = user?.userMetadata?['display_name']?.toString();
    final label = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()
        : (metadataName?.isNotEmpty == true ? metadataName! : 'HER-NET user');
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const CircleAvatar(
          radius: 34,
          child: Icon(Icons.person_outline, size: 34),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Personal details', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Full name'),
                ),
                const SizedBox(height: 10),
                Text(
                  'Email: ${user?.email ?? 'Not available'}',
                  style: const TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile number',
                    hintText: '+919876543210',
                    helperText: 'Include country code. This is saved with future SOS incident records.',
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: !_profileLoaded || _profileBusy ? null : _saveProfile,
                    child: Text(_profileBusy ? 'Saving…' : 'Save personal details'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (user != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Your HER-NET account ID',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(user.id, style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: user.id));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Account ID copied. Share it only with trusted contacts.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy ID'),
                    ),
                  ),
                  const Text(
                    'Share this ID with someone you trust so they can link your account for HER-NET push alerts.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _pushBusy ? null : _repairPushRegistration,
          icon: _pushBusy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.notifications_active_outlined),
          label: Text(_pushBusy ? 'Repairing push registration…' : 'Repair this phone’s push alerts'),
        ),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            value: _available,
            onChanged: !_availabilityLoaded || _busy
                ? null
                : _setAvailability,
            title: const Text('Available as a safety responder'),
            subtitle: Text(
              !_availabilityLoaded
                  ? 'Restoring your saved preference…'
                  : _available
                  ? 'You are opted in. Your recent foreground location is used to match nearby SOS requests.'
                  : 'Opt in to receive nearby SOS alerts. Your account must still be approved by an operator.',
            ),
            secondary: _busy || !_availabilityLoaded
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.volunteer_activism_outlined),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Availability is saved to your HER-NET account and restored after you sign in again or reinstall the app. Turn it off here when you no longer want responder alerts. Responders still require operator approval.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Identity verification, police operator access, background checks and responder approval are handled outside self-service profile settings.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
        ),
      ],
    );
  }
}
).hasMatch(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Use an international mobile number, e.g. +919876543210.')),
      );
      return;
    }
    setState(() => _profileBusy = true);
    try {
      await _repository.updateMyProfile(displayName: name, phoneE164: phone);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile details saved.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save profile: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _profileBusy = false);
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _repairPushRegistration() async {
    if (_pushBusy) return;
    setState(() => _pushBusy = true);
    try {
      await PushNotificationService.instance.repairCurrentDeviceRegistration();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This phone is registered for HER-NET push alerts again.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _pushBusy = false);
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final label = user?.email ?? 'Signed-in user';
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const CircleAvatar(
          radius: 34,
          child: Icon(Icons.person_outline, size: 34),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 18),
        if (user != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Your HER-NET account ID',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(user.id, style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: user.id));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Account ID copied. Share it only with trusted contacts.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy ID'),
                    ),
                  ),
                  const Text(
                    'Share this ID with someone you trust so they can link your account for HER-NET push alerts.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _pushBusy ? null : _repairPushRegistration,
          icon: _pushBusy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.notifications_active_outlined),
          label: Text(_pushBusy ? 'Repairing push registration…' : 'Repair this phone’s push alerts'),
        ),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            value: _available,
            onChanged: !_availabilityLoaded || _busy
                ? null
                : _setAvailability,
            title: const Text('Available as a safety responder'),
            subtitle: Text(
              !_availabilityLoaded
                  ? 'Restoring your saved preference…'
                  : _available
                  ? 'You are opted in. Your recent foreground location is used to match nearby SOS requests.'
                  : 'Opt in to receive nearby SOS alerts. Your account must still be approved by an operator.',
            ),
            secondary: _busy || !_availabilityLoaded
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.volunteer_activism_outlined),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Availability is saved to your HER-NET account and restored after you sign in again or reinstall the app. Turn it off here when you no longer want responder alerts. Responders still require operator approval.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Identity verification, police operator access, background checks and responder approval are handled outside self-service profile settings.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
        ),
      ],
    );
  }
}
