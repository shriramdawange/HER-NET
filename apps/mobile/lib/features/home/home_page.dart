import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_theme.dart';
import '../../core/location_service.dart';
import '../../core/hernet_logo.dart';
import '../../data/hernet_repository.dart';
import '../activity/incident_history_page.dart';
import '../contacts/contacts_page.dart';
import '../map/safety_map_page.dart';
import '../profile/profile_page.dart';
import '../responders/responders_page.dart';
import '../stations/stations_page.dart';
import 'current_location_map.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _repository = HerNetRepository();
  final _location = LocationService();
  StreamSubscription<Position>? _stationSubscription;
  bool _stationAlertsEnabled = false;
  bool _stationMonitorReady = false;
  String _displayName = '';
  int _tab = 0;

  static const _destinations = <_NavItem>[
    _NavItem(Icons.home_rounded, 'Home'),
    _NavItem(Icons.people_alt_rounded, 'Circle'),
    _NavItem(Icons.volunteer_activism_rounded, 'Respond'),
    _NavItem(Icons.history_rounded, 'Activity'),
    _NavItem(Icons.person_rounded, 'Profile'),
  ];

  @override
  void initState() {
    super.initState();
    _loadStationPreference();
  }

  Future<void> _loadStationPreference() async {
    try {
      final profile = await _repository.getMyProfile();
      final enabled = profile['station_alerts_enabled'] == true;
      final name = profile['display_name']?.toString().trim() ?? '';
      if (!mounted) return;
      setState(() {
        _stationAlertsEnabled = enabled;
        _displayName = name;
      });
      if (enabled) await _startStationMonitor();
    } catch (_) {}
  }

  Future<void> _toggleStationAlerts(bool enabled) async {
    try {
      if (enabled) await _location.currentPosition();
      await _repository.updateStationAlerts(enabled);
      if (!mounted) return;
      setState(() => _stationAlertsEnabled = enabled);
      if (enabled) {
        await _startStationMonitor();
      } else {
        await _stopStationMonitor();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _startStationMonitor() async {
    if (_stationSubscription != null) return;
    try {
      await _location.currentPosition();
      _stationSubscription = _location.foregroundPositions().listen((position) async {
        if (position.accuracy > 150) return;
        try {
          await _repository.checkPoliceStationArrival(position);
          if (mounted && !_stationMonitorReady) setState(() => _stationMonitorReady = true);
        } catch (_) {}
      });
    } catch (_) {
      if (mounted) setState(() => _stationMonitorReady = false);
    }
  }

  Future<void> _stopStationMonitor() async {
    await _stationSubscription?.cancel();
    _stationSubscription = null;
    if (mounted) setState(() => _stationMonitorReady = false);
  }

  @override
  void dispose() {
    _stationSubscription?.cancel();
    super.dispose();
  }

  Future<void> _openSafetyMap() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SafetyMapPage()),
    );
  }

  Future<void> _openStations() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const StationsPage()),
    );
  }

  Future<void> _signOut() async {
    await _stopStationMonitor();
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _Overview(
        displayName: _displayName,
        stationAlertsEnabled: _stationAlertsEnabled,
        monitorReady: _stationMonitorReady,
        onStationAlertsChanged: _toggleStationAlerts,
        onOpenTab: (index) => setState(() => _tab = index),
        onOpenMap: _openSafetyMap,
        onOpenStations: _openStations,
      ),
      const ContactsPage(),
      const RespondersPage(),
      const IncidentHistoryPage(),
      const ProfilePage(),
    ];
    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        toolbarHeight: 46,
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        title: Row(
          children: [
            const HerNetLogoMark(size: 28),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('HER-NET', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: .1, fontSize: 16, height: 1.2)),
                Text('YOUR SAFETY NETWORK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: .7, color: AppTheme.muted, height: 1.3)),
              ],
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Account options',
            onSelected: (value) {
              if (value == 'profile') {
                setState(() => _tab = 4);
              } else if (value == 'signout') {
                _signOut();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'profile', child: Text('Profile')),
              PopupMenuItem(value: 'signout', child: Text('Sign out')),
            ],
            child: CircleAvatar(
              radius: 21,
              backgroundColor: AppTheme.paleBlue,
              child: Text(
                _displayName.trim().isEmpty
                    ? 'HN'
                    : _displayName.trim().split(RegExp(r'\s+')).take(2).map((part) => part.isEmpty ? '' : part[0].toUpperCase()).join(),
                style: const TextStyle(color: AppTheme.brand, fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ),
          ),
          const SizedBox(width: 14),
        ],
      ),
      body: SafeArea(
        top: false,
        child: IndexedStack(index: _tab, children: pages),
      ),
      bottomNavigationBar: _HerNetNavigation(
        selectedIndex: _tab,
        destinations: _destinations,
        onSelected: (value) => setState(() => _tab = value),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.icon, this.label);
  final IconData icon;
  final String label;
}

class _HerNetNavigation extends StatelessWidget {
  const _HerNetNavigation({
    required this.selectedIndex,
    required this.destinations,
    required this.onSelected,
  });
  final int selectedIndex;
  final List<_NavItem> destinations;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: AppTheme.border)),
      boxShadow: [BoxShadow(color: Color(0x0804202E), blurRadius: 18, offset: Offset(0, -5))],
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 78,
        child: Row(
          children: List.generate(destinations.length, (index) {
            final item = destinations[index];
            final selected = index == selectedIndex;
            return Expanded(
              child: InkWell(
                onTap: () => onSelected(index),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 22,
                      height: 3,
                      margin: const EdgeInsets.only(bottom: 7),
                      decoration: BoxDecoration(
                        color: selected ? AppTheme.brand : Colors.transparent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Icon(item.icon, size: 21, color: selected ? AppTheme.brand : AppTheme.muted),
                    const SizedBox(height: 4),
                    Text(item.label, style: TextStyle(
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppTheme.ink : AppTheme.muted,
                    )),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    ),
  );
}

class _Overview extends StatefulWidget {
  const _Overview({
    required this.displayName,
    required this.stationAlertsEnabled,
    required this.monitorReady,
    required this.onStationAlertsChanged,
    required this.onOpenTab,
    required this.onOpenMap,
    required this.onOpenStations,
  });
  final String displayName;
  final bool stationAlertsEnabled;
  final bool monitorReady;
  final ValueChanged<bool> onStationAlertsChanged;
  final ValueChanged<int> onOpenTab;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenStations;

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  final _repository = HerNetRepository();
  final _location = LocationService();
  StreamSubscription<Position>? _incidentSubscription;
  String? _activeIncidentId;
  bool _starting = false;
  bool _closing = false;
  Timer? _consentPollTimer;
  final Set<String> _seenConsentRequests = {};
  final Map<String, String> _approvedConsentRequests = {};
  bool _checkingConsent = false;
  int _trustedContactCount = 0;

  @override
  void initState() {
    super.initState();
    _restoreActiveSession();
    _loadTrustedContactCount();
  }

  Future<void> _loadTrustedContactCount() async {
    try {
      final contacts = await _repository.getContacts();
      if (mounted) setState(() => _trustedContactCount = contacts.length);
    } catch (_) {
      // Keep the dashboard useful if contact access is temporarily unavailable.
    }
  }

  Future<void> _restoreActiveSession() async {
    try {
      final session = await _repository.getMyActiveSession();
      if (!mounted || session == null) return;
      setState(() => _activeIncidentId = session['id']?.toString());
      if (_activeIncidentId != null) {
        _startIncidentLocationStream(_activeIncidentId!);
        _startConsentPolling();
      }
    } catch (_) {}
  }

  void _startConsentPolling() {
    _consentPollTimer?.cancel();
    _consentPollTimer = Timer.periodic(const Duration(seconds: 5), (_) => _checkLocationConsent());
    _checkLocationConsent();
  }

  Future<void> _checkLocationConsent() async {
    final incidentId = _activeIncidentId;
    if (incidentId == null || _checkingConsent || !mounted) return;
    _checkingConsent = true;
    try {
      final requests = await _repository.getPendingLocationRequests(incidentId);
      for (final request in requests) {
        final id = request['id']?.toString();
        if (id == null || !mounted) continue;
        final responder = request['responder_name']?.toString() ?? 'A verified responder';
        if (request['status'] == 'approved') {
          if (_approvedConsentRequests[id] != responder) setState(() => _approvedConsentRequests[id] = responder);
          continue;
        }
        if (!_seenConsentRequests.add(id)) continue;
        final allow = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Share your live location?'),
            content: Text('$responder has accepted your SOS and is requesting your precise live location to navigate to you. Share only if you feel comfortable. You can revoke access later.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Deny')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Allow location')),
            ],
          ),
        );
        if (!mounted) return;
        await _repository.respondToLocationRequest(id, allow == true ? 'approve' : 'reject');
        if (allow == true && mounted) setState(() => _approvedConsentRequests[id] = responder);
      }
    } catch (_) {
      // Retry on the next foreground poll; no coordinates are exposed on failure.
    } finally {
      _checkingConsent = false;
    }
  }

  void _startIncidentLocationStream(String incidentId) {
    _incidentSubscription?.cancel();
    _incidentSubscription = _location.foregroundPositions().listen((position) async {
      if (position.accuracy > 200) return;
      try {
        await _repository.updateEmergencyLocation(incidentId, position);
      } catch (_) {
        // The next GPS event retries while the local session remains active.
      }
    });
  }

  Future<void> _startEmergency(BuildContext context) async {
    if (_starting || _activeIncidentId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Start emergency session?'),
        content: const Text(
          'HER-NET will create an incident and queue alerts for configured contacts. '
          'This prototype does not dispatch police or guarantee message delivery.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Start SOS')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    setState(() => _starting = true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(children: [
          SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 16),
          Expanded(child: Text('Getting your location and creating the incident…')),
        ]),
      ),
    );
    try {
      final position = await _location.currentPosition();
      final result = await _repository.startEmergency(position);
      final incidentId = result['incident_id']?.toString();
      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
      if (incidentId == null) throw Exception('The server did not return an incident ID.');
      if (!mounted || !context.mounted) return;
      setState(() {
        _activeIncidentId = incidentId;
        _starting = false;
      });
      _startIncidentLocationStream(incidentId);
      _startConsentPolling();
      final pushStatus = result['push_dispatch']?.toString() ?? 'unknown';
      final pushAccepted = (result['push_accepted_by_fcm'] as num?)?.toInt() ?? 0;
      final pushError = result['push_dispatch_error']?.toString();
      final dispatchMessage = switch (pushStatus) {
        'accepted_by_fcm' => 'FCM accepted $pushAccepted alert(s). Check the recipient devices to confirm they appear.',
        'processed_no_acceptance' => 'Emergency session created, but no recipient device accepted the push alert. Call your trusted contacts directly.',
        'queued_not_sent' => 'Emergency session created, but alert dispatch failed: ${pushError ?? 'unknown dispatch error'}. Call your trusted contacts directly.',
        'no_recipients' => 'Emergency session created, but no eligible push recipients were found. Link trusted HER-NET accounts or configure SMS.',
        _ => 'Emergency session created. Notification status is not confirmed. Contact your trusted people directly.',
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 10), content: Text(dispatchMessage)));
    } catch (error) {
      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
      if (!mounted || !context.mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _revokeLocationAccess(String requestId) async {
    try {
      await _repository.respondToLocationRequest(requestId, 'revoke');
      if (mounted) setState(() => _approvedConsentRequests.remove(requestId));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _closeEmergency() async {
    final incidentId = _activeIncidentId;
    if (incidentId == null || _closing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm you are safe'),
        content: const Text('Close this emergency session? This stops the live location updates.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Keep active')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text("I'm safe")),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _closing = true);
    try {
      await _repository.closeEmergency(incidentId);
      _consentPollTimer?.cancel();
      _consentPollTimer = null;
      await _incidentSubscription?.cancel();
      _incidentSubscription = null;
      if (!mounted) return;
      setState(() {
        _activeIncidentId = null;
        _approvedConsentRequests.clear();
        _seenConsentRequests.clear();
        _closing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Emergency session closed.')));
    } catch (error) {
      if (mounted) {
        setState(() => _closing = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  void dispose() {
    _incidentSubscription?.cancel();
    _consentPollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
    children: [
      Text(
        _activeIncidentId == null
            ? 'Good ${DateTime.now().hour < 12 ? 'morning' : DateTime.now().hour < 17 ? 'afternoon' : 'evening'}, ${widget.displayName.trim().isEmpty ? 'there' : widget.displayName.trim().split(RegExp(r'\s+')).first}'
            : 'Your emergency session',
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: AppTheme.ink),
      ),
      const SizedBox(height: 4),
      Text(
        _activeIncidentId == null ? 'Your safety, at a glance.' : 'Stay connected. Your location updates while this session is active.',
        style: const TextStyle(color: AppTheme.muted, fontSize: 13),
      ),
      const SizedBox(height: 11),
      _StatusPill(label: _activeIncidentId == null ? 'PROTECTION READY' : 'SOS SESSION ACTIVE',
        color: _activeIncidentId == null ? AppTheme.success : AppTheme.danger),
      const SizedBox(height: 13),
      const CurrentLocationMap(height: 150),
      const SizedBox(height: 17),
      const _SectionTitle('Emergency support'),
      const SizedBox(height: 4),
      const Text('Press and hold to alert your Safety Circle.', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
      const SizedBox(height: 10),
      if (_activeIncidentId == null)
        _SosButton(loading: _starting, onPressed: () => _startEmergency(context))
      else
        _ActiveSessionCard(
          incidentId: _activeIncidentId!,
          closing: _closing,
          approved: _approvedConsentRequests,
          onRevoke: _revokeLocationAccess,
          onClose: _closeEmergency,
        ),
      const SizedBox(height: 18),
      const _SectionTitle('Your safety tools'),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _ToolTile(icon: Icons.people_alt_rounded, title: 'Safety Circle', subtitle: '$_trustedContactCount trusted ${_trustedContactCount == 1 ? 'person' : 'people'}', onTap: () => widget.onOpenTab(1))),
        const SizedBox(width: 12),
        Expanded(child: _ToolTile(icon: Icons.map_outlined, title: 'Live map', subtitle: 'View your GPS position', onTap: widget.onOpenMap)),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _ToolTile(icon: Icons.volunteer_activism_rounded, title: 'Responders', subtitle: 'Nearby help requests', onTap: () => widget.onOpenTab(2))),
        const SizedBox(width: 12),
        Expanded(child: _ToolTile(icon: Icons.local_police_outlined, title: 'Police stations', subtitle: 'Find verified help', onTap: widget.onOpenStations)),
      ]),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: () => widget.onOpenTab(3),
        icon: const Icon(Icons.history_rounded),
        label: const Text('View incident history'),
      ),
      const SizedBox(height: 12),
      _PrivacyCard(),
      const SizedBox(height: 12),
      Card(
        child: SwitchListTile(
          value: widget.stationAlertsEnabled,
          onChanged: widget.onStationAlertsChanged,
          title: const Text('Police-station arrival alerts', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          subtitle: Text(widget.stationAlertsEnabled
            ? (widget.monitorReady ? 'Foreground location monitoring is active.' : 'Waiting for a reliable location fix.')
            : 'Opt in to notify your safety circle when you reach a verified police station.'),
          secondary: const Icon(Icons.verified_user_outlined, color: AppTheme.brand),
        ),
      ),
    ],
  );
}

class _SosButton extends StatefulWidget {
  const _SosButton({required this.loading, required this.onPressed});
  final bool loading;
  final VoidCallback onPressed;

  @override
  State<_SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends State<_SosButton> {
  Timer? _holdTimer;
  double _holdProgress = 0;

  void _beginHold() {
    if (widget.loading || _holdTimer != null) return;
    _holdProgress = 0;
    _holdTimer = Timer.periodic(const Duration(milliseconds: 40), (timer) {
      if (!mounted || widget.loading) {
        timer.cancel();
        _holdTimer = null;
        return;
      }
      setState(() {
        _holdProgress = (_holdProgress + (0.04 / 3)).clamp(0.0, 1.0).toDouble();
      });
      if (_holdProgress >= 1) {
        timer.cancel();
        _holdTimer = null;
        widget.onPressed();
      }
    });
  }

  void _endHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (mounted && _holdProgress != 0) setState(() => _holdProgress = 0);
  }

  @override
  void didUpdateWidget(covariant _SosButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading) _endHold();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (_) => _beginHold(),
    onPointerUp: (_) => _endHold(),
    onPointerCancel: (_) => _endHold(),
    child: Semantics(
      button: true,
      label: 'Send SOS',
      hint: 'Press and hold for three seconds to start an emergency session',
      child: Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: widget.loading ? AppTheme.danger.withValues(alpha: .7) : AppTheme.danger,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x2ED64545), blurRadius: 12, offset: Offset(0, 5))],
        ),
        child: Row(children: [
          SizedBox(
            width: 38,
            height: 38,
            child: Stack(alignment: Alignment.center, children: [
              if (_holdProgress > 0)
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: _holdProgress,
                    strokeWidth: 3,
                    backgroundColor: Colors.white.withValues(alpha: .28),
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: const Text('SOS', style: TextStyle(color: AppTheme.danger, fontSize: 10, fontWeight: FontWeight.w900)),
              ),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              widget.loading
                  ? 'CREATING SESSION…'
                  : _holdProgress > 0
                      ? 'KEEP HOLDING…'
                      : 'HOLD TO SEND SOS',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: .45),
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Colors.white),
        ]),
      ),
    ),
  );
}

class _ActiveSessionCard extends StatelessWidget {
  const _ActiveSessionCard({
    required this.incidentId,
    required this.closing,
    required this.approved,
    required this.onRevoke,
    required this.onClose,
  });
  final String incidentId;
  final bool closing;
  final Map<String, String> approved;
  final ValueChanged<String> onRevoke;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xFFFFF5F4),
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.emergency_rounded, color: AppTheme.danger),
          const SizedBox(width: 8),
          const Expanded(child: Text('Emergency session is active', style: TextStyle(fontWeight: FontWeight.w900))),
          const _StatusPill(label: 'LIVE', color: AppTheme.danger),
        ]),
        const SizedBox(height: 8),
        Text('Incident: $incidentId', style: const TextStyle(fontSize: 10, color: AppTheme.muted)),
        ...approved.entries.map((entry) => ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text('Sharing live location with ${entry.value}'),
          trailing: TextButton(onPressed: () => onRevoke(entry.key), child: const Text('Revoke')),
        )),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: OutlinedButton(
          onPressed: closing ? null : onClose,
          child: Text(closing ? 'CLOSING…' : "I'M SAFE — CLOSE SESSION"),
        )),
      ]),
    ),
  );
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Container(
      height: 100,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppTheme.border), borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(icon, color: AppTheme.brand), const Spacer(), const Icon(Icons.chevron_right_rounded, color: AppTheme.brand, size: 19)]),
        const Spacer(),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        Text(subtitle, style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
      ]),
    ),
  );
}

class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: AppTheme.paleBlue, borderRadius: BorderRadius.circular(16)),
    child: const Row(children: [
      Icon(Icons.lock_outline_rounded, color: AppTheme.deepBlue),
      SizedBox(width: 12),
      Expanded(child: Text('Your exact location stays private until you approve a named responder.', style: TextStyle(color: AppTheme.deepBlue, fontSize: 12, height: 1.35))),
    ]),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppTheme.ink));
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(20)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 7),
      Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: .8, color: color)),
    ]),
  );
}
