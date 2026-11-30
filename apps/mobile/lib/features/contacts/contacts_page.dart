import 'package:flutter/material.dart';
import '../../data/hernet_repository.dart';
import '../../core/hernet_ui.dart';

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});
  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  final _repository = HerNetRepository();
  late Future<List<Map<String, dynamic>>> _contacts;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _contacts = _repository.getContacts();
  }

  Future<void> _addContact() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final relationship = TextEditingController();
    final herNetId = TextEditingController();
    var stationAlert = true;
    var invalidId = false;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add trusted contact'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Contact name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone number (include country code)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: relationship,
                  decoration: const InputDecoration(
                    labelText: 'Relationship (optional)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: herNetId,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: 'HER-NET account ID (optional)',
                    helperText:
                        'Ask them to share their ID from Profile. Required for in-app push alerts.',
                    errorText: invalidId
                        ? 'Enter a valid HER-NET account ID.'
                        : null,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Only link an account when the person has shared their ID with you and agreed to receive HER-NET alerts. Phone-only contacts need a separate SMS service.',
                  style: TextStyle(fontSize: 12),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: stationAlert,
                  onChanged: (value) =>
                      setDialogState(() => stationAlert = value),
                  title: const Text('Notify about police-station arrivals'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final id = herNetId.text.trim();
                final valid =
                    id.isEmpty ||
                    RegExp(
                      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89aAbB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
                    ).hasMatch(id);
                setDialogState(() => invalidId = !valid);
                if (name.text.trim().isNotEmpty &&
                    phone.text.trim().isNotEmpty &&
                    valid) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save contact'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) {
      name.dispose();
      phone.dispose();
      relationship.dispose();
      herNetId.dispose();
      return;
    }
    try {
      await _repository.addContact(
        name: name.text,
        phone: phone.text,
        relationship: relationship.text,
        notifyOnStationArrival: stationAlert,
        linkedUserId: herNetId.text,
      );
      if (!mounted) return;
      setState(() {
        _reload();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Trusted contact saved.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      name.dispose();
      phone.dispose();
      relationship.dispose();
      herNetId.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _addContact,
      icon: const Icon(Icons.person_add_alt_1),
      label: const Text('Add contact'),
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _contacts,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text('Could not load contacts: ${snapshot.error}'),
          );
        }
        final contacts = snapshot.data ?? [];
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 90),
          itemCount: contacts.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const HerNetPageHeader(
                    eyebrow: 'Your people',
                    title: 'Safety Circle',
                    subtitle: 'People you trust, one tap away.',
                  ),
                  Text(
                    '${contacts.length} TRUSTED CONTACTS',
                    style: const TextStyle(
                      color: Color(0xFF1786B4), fontSize: 10,
                      fontWeight: FontWeight.w800, letterSpacing: .8,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (contacts.isEmpty)
                    const HerNetInfoCard(
                      icon: Icons.people_outline,
                      title: 'Your circle is empty',
                      description: 'Add people you trust so HER-NET can prepare emergency notifications for them.',
                    ),
                ],
              );
            }
            final contact = contacts[index - 1];
            final linked = contact['contact_user_id'] != null;
            return Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(
                  contact['contact_name']?.toString() ?? 'Trusted contact',
                ),
                subtitle: Text(
                  (contact['phone_e164']?.toString() ?? '') +
                      (linked
                          ? '\nHER-NET push linked'
                          : '\nPhone-only · SMS provider required'),
                ),
                isThreeLine: true,
                trailing: IconButton(
                  tooltip: 'Remove contact',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    try {
                      await _repository.deleteContact(contact['id'].toString());
                      if (mounted) {
                        setState(() {
                          _reload();
                        });
                      }
                    } catch (error) {
                      // `context` is the builder's context, not `State.context`;
                      // `mounted` alone does not guard it across the async gap.
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(error.toString())));
                    }
                  },
                ),
              ),
            );
          },
        );
      },
    ),
  );
}
