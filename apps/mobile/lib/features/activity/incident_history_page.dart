import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';
import '../../data/hernet_repository.dart';

class IncidentHistoryPage extends StatefulWidget {
  const IncidentHistoryPage({super.key});

  @override
  State<IncidentHistoryPage> createState() => _IncidentHistoryPageState();
}

class _IncidentHistoryPageState extends State<IncidentHistoryPage> {
  final _repository = HerNetRepository();
  late Future<List<Map<String, dynamic>>> _incidents;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _incidents = _repository.getMyIncidentHistory();
  }

  Future<void> _refresh() async {
    setState(_reload);
    await _incidents;
  }

  String _dateLabel(Object? value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (parsed == null) return 'Date unavailable';
    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');
    final hour = parsed.hour.toString().padLeft(2, '0');
    final minute = parsed.minute.toString().padLeft(2, '0');
    return '$day/$month/${parsed.year} · $hour:$minute';
  }

  String _statusLabel(Object? value) {
    final status = value?.toString().trim();
    if (status == null || status.isEmpty) return 'Status unavailable';
    return status.replaceAll('_', ' ').toUpperCase();
  }

  bool _isActive(Object? value) {
    final status = value?.toString().toLowerCase();
    return status == 'active' || status == 'responder_assigned';
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _refresh,
    child: FutureBuilder<List<Map<String, dynamic>>>(
      future: _incidents,
      builder: (context, snapshot) {
        final incidents = snapshot.data ?? const <Map<String, dynamic>>[];
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text('Your safety activity', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 5),
            const Text(
              'A private record of the emergency sessions linked to your account.',
              style: TextStyle(color: AppTheme.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            if (snapshot.connectionState == ConnectionState.waiting && incidents.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (snapshot.hasError)
              _HistoryMessage(
                icon: Icons.cloud_off_outlined,
                title: 'History is unavailable',
                message: 'We could not load your incident records. Pull down to retry.',
                action: TextButton.icon(
                  onPressed: () => setState(_reload),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              )
            else if (incidents.isEmpty)
              const _HistoryMessage(
                icon: Icons.shield_outlined,
                title: 'No incidents recorded',
                message: 'When an emergency session is created, its record will appear here.',
              )
            else ...[
              Row(
                children: [
                  const Expanded(child: Text('Incident records', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
                  Text('${incidents.length} shown', style: const TextStyle(color: AppTheme.muted, fontSize: 10)),
                ],
              ),
              const SizedBox(height: 10),
              ...incidents.map((incident) {
                final id = incident['id']?.toString() ?? '';
                final status = incident['status'];
                final active = _isActive(status);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      leading: CircleAvatar(
                        backgroundColor: active ? AppTheme.danger.withValues(alpha: .10) : AppTheme.paleBlue,
                        child: Icon(
                          active ? Icons.emergency_rounded : Icons.history_rounded,
                          color: active ? AppTheme.danger : AppTheme.brand,
                        ),
                      ),
                      title: Text(
                        id.isEmpty ? 'Emergency session' : 'Incident · ${id.length > 10 ? id.substring(0, 8) : id}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${_dateLabel(incident['started_at'])}\\n${_statusLabel(status)}',
                          style: const TextStyle(fontSize: 10, color: AppTheme.muted, height: 1.5),
                        ),
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => IncidentDetailPage(incident: incident),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
            const SizedBox(height: 12),
            const _HistoryPrivacyNote(),
          ],
        );
      },
    ),
  );
}

class IncidentDetailPage extends StatelessWidget {
  const IncidentDetailPage({required this.incident, super.key});

  final Map<String, dynamic> incident;

  @override
  Widget build(BuildContext context) {
    final id = incident['id']?.toString() ?? 'Unavailable';
    final status = incident['status']?.toString().replaceAll('_', ' ') ?? 'Unavailable';
    final startedAt = DateTime.tryParse(incident['started_at']?.toString() ?? '')?.toLocal();

    return Scaffold(
      appBar: AppBar(title: const Text('Incident details')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Icon(Icons.shield_outlined, size: 42, color: AppTheme.brand),
          const SizedBox(height: 12),
          Text(
            'Emergency session',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('INCIDENT ID', style: TextStyle(color: AppTheme.muted, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .8)),
                  const SizedBox(height: 6),
                  SelectableText(id, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const Divider(height: 24),
                  const Text('STATUS', style: TextStyle(color: AppTheme.muted, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .8)),
                  const SizedBox(height: 6),
                  Text(status.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  const Divider(height: 24),
                  const Text('STARTED', style: TextStyle(color: AppTheme.muted, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .8)),
                  const SizedBox(height: 6),
                  Text(
                    startedAt == null ? 'Timestamp unavailable' : startedAt.toString(),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _HistoryPrivacyNote(),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: id == 'Unavailable'
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: id));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Incident ID copied.')),
                      );
                    }
                  },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copy incident ID'),
          ),
        ],
      ),
    );
  }
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 12),
    child: Column(
      children: [
        Icon(icon, size: 42, color: AppTheme.brand),
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
        if (action != null) ...[const SizedBox(height: 8), action!],
      ],
    ),
  );
}

class _HistoryPrivacyNote extends StatelessWidget {
  const _HistoryPrivacyNote();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: AppTheme.paleBlue, borderRadius: BorderRadius.circular(16)),
    child: const Row(
      children: [
        Icon(Icons.lock_outline_rounded, color: AppTheme.deepBlue, size: 20),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'This view shows the incident fields currently available to your mobile account. Sensitive location details remain protected by incident permissions.',
            style: TextStyle(color: AppTheme.deepBlue, fontSize: 10, height: 1.4),
          ),
        ),
      ],
    ),
  );
}
