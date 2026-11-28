import 'package:flutter/material.dart';
import '../../data/hernet_repository.dart';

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
  void _reload() => _contacts = _repository.getContacts();

  Future<void> _addContact() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final relationship = TextEditingController();
    var stationAlert = true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add trusted contact'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Contact name')),
              const SizedBox(height: 10),
              TextField(controller: phone, keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone number (include country code)')),
              const SizedBox(height: 10),
              TextField(controller: relationship,
                decoration: const InputDecoration(labelText: 'Relationship (optional)')),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: stationAlert,
                onChanged: (value) => setDialogState(() => stationAlert = value),
                title: const Text('Notify about police-station arrivals'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(context, name.text.trim().isNotEmpty && phone.text.trim().isNotEmpty),
              child: const Text('Save contact'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    try {
      await _repository.addContact(
        name: name.text, phone: phone.text, relationship: relationship.text,
        notifyOnStationArrival: stationAlert,
      );
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Trusted contact saved.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      name.dispose(); phone.dispose(); relationship.dispose();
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
        if (snapshot.hasError) return Center(child: Text('Could not load contacts: ${snapshot.error}'));
        final contacts = snapshot.data ?? [];
        if (contacts.isEmpty) return const Center(
          child: Padding(
            padding: EdgeInsets.all(28),
            child: Text('Your Safety Circle is empty. Add people you trust so HER-NET can prepare notification events for them.',
              textAlign: TextAlign.center),
          ),
        );
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 90),
          itemCount: contacts.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final contact = contacts[index];
            return Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(contact['contact_name']?.toString() ?? 'Trusted contact'),
                subtitle: Text(contact['phone_e164']?.toString() ?? ''),
                trailing: IconButton(
                  tooltip: 'Remove contact',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    try {
                      await _repository.deleteContact(contact['id'].toString());
                      if (mounted) setState(_reload);
                    } catch (error) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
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
