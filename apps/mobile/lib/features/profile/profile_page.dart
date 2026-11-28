import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/location_service.dart';
import '../../core/push_notification_service.dart';
import '../../data/hernet_repository.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _repository = HerNetRepository();
  bool _available = false;
  bool _busy = false;

  Future<void> _setAvailability(bool value) async {
    setState(() => _busy = true);
    try {
      final position = value ? await LocationService().currentPosition() : null;
      await _repository.updateResponderAvailability(available: value, position: position);
      if (!mounted) return;
      setState(() => _available = value);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Availability updated. Responder approval is still required.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await PushNotificationService.instance.unregisterCurrentDevice();
    } catch (_) {
      // Signing out must remain possible even if token cleanup is unavailable.
    }
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final label = user?.email ?? 'Signed-in user';
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const CircleAvatar(radius: 34, child: Icon(Icons.person_outline, size: 34)),
        const SizedBox(height: 12),
        Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 24),
        Card(child: SwitchListTile(
          value: _available,
          onChanged: _busy ? null : _setAvailability,
          title: const Text('Available as a safety responder'),
          subtitle: const Text('This does not grant responder approval. Only an authorized operator can verify your responder account.'),
        )),
        const SizedBox(height: 12),
        const Card(child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Identity verification, police operator access, background checks and responder approval are handled outside self-service profile settings.'),
        )),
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
