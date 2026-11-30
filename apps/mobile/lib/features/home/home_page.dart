import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/location_service.dart';
import '../../core/app_theme.dart';
import '../../core/hernet_ui.dart';
import '../../core/push_notification_service.dart';
import '../../data/hernet_repository.dart';
import '../contacts/contacts_page.dart';
import '../profile/profile_page.dart';
import '../responders/responders_page.dart';
import '../stations/stations_page.dart';
import 'current_location_map.dart';
import 'emergency_video_call_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _repository = HerNetRepository();
  final _location = LocationService();
  StreamSubscription<Position>? _stationSubscription;
  StreamSubscription<String>? _incidentTapSubscription;
  bool _stationAlertsEnabled = false;
  bool _stationMonitorReady = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _loadStationPreference();
    final push = PushNotificationService.instance;
    _incidentTapSubscription = push.incidentTaps.listen((incidentId) {
      if (!mounted) return;
      unawaited(_showIncomingEmergencyAlert(incidentId));
    });
    final pendingIncidentId = push.takePendingIncidentId();
    if (pendingIncidentId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_showIncomingEmergencyAlert(pendingIncidentId));
      });
    }
  }

  Future<void> _showIncomingEmergencyAlert(String incidentId) async {
    if (!mounted) return;
    setState(() => _tab = 0);
    final shortId = incidentId.length >= 8
        ? incidentId.substring(0, 8).toUpperCase()
        : incidentId.toUpperCase();
    final joinCall = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.sos_rounded, color: Color(0xFFD64545), size: 34),
        title: const Text('Emergency alert received'),
        content: Text(
          'A trusted HER-NET contact has activated SOS. Incident reference: HN-$shortId. Contact them as soon as possible. If there is immediate danger, call 112.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Not now'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.video_call_rounded),
            label: const Text('Join video call'),
          ),
        ],
      ),
    );
    if (joinCall == true && mounted) {
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => EmergencyVideoCallPage(incidentId: incidentId),
      ));
    }
  }

  Future<void> _loadStationPreference() async {
    try {
      final profile = await _repository.getMyProfile();
      final enabled = profile['station_alerts_enabled'] == true;
      if (!mounted) return;
      setState(() => _stationAlertsEnabled = enabled);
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
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _startStationMonitor() async {
    if (_stationSubscription != null) return;
    try {
      await _location.currentPosition();
      _stationSubscription = _location.foregroundPositions().listen((
        position,
      ) async {
        if (position.accuracy > 150) return;
        try {
          await _repository.checkPoliceStationArrival(position);
          if (mounted && !_stationMonitorReady) {
            setState(() => _stationMonitorReady = true);
          }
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
    _incidentTapSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _Overview(
        stationAlertsEnabled: _stationAlertsEnabled,
        monitorReady: _stationMonitorReady,
        onStationAlertsChanged: _toggleStationAlerts,
      ),
      const RespondersPage(),
      const ContactsPage(),
      const StationsPage(),
      const ProfilePage(),
    ];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset(
                'assets/branding/hernet_logo.png',
                width: 34,
                height: 34,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.shield_rounded, size: 30, color: AppTheme.brand,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('HER-NET', style: TextStyle(
                    color: AppTheme.ink, fontWeight: FontWeight.w800,
                    fontSize: 16, letterSpacing: .5,
                  )),
                  Text('YOUR SAFETY NETWORK', style: TextStyle(
                    color: AppTheme.muted, fontSize: 9,
                    fontWeight: FontWeight.w700, letterSpacing: .8,
                  )),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              await _stopStationMonitor();
              try {
                await PushNotificationService.instance.unregisterCurrentDevice();
              } catch (_) {}
              await Supabase.instance.client.auth.signOut();
            },
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        elevation: 0,
        backgroundColor: Colors.white,
        indicatorColor: Theme.of(context).colorScheme.primaryContainer,
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.volunteer_activism_outlined),
            label: 'Respond',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            label: 'Circle',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_police_outlined),
            label: 'Stations',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _Overview extends StatefulWidget {
  const _Overview({
    required this.stationAlertsEnabled,
    required this.monitorReady,
    required this.onStationAlertsChanged,
  });
  final bool stationAlertsEnabled;
  final bool monitorReady;
  final ValueChanged<bool> onStationAlertsChanged;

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
  Timer? _assignmentPollTimer;
  bool _checkingAssignment = false;
  Map<String, dynamic>? _stationAssignment;
  final Set<String> _seenConsentRequests = {};
  final Map<String, String> _approvedConsentRequests = {};
  bool _checkingConsent = false;

  @override
  void initState() {
    super.initState();
    _restoreActiveSession();
  }

  Future<void> _restoreActiveSession() async {
    try {
      final status = await _repository.getMyActiveEmergencyStatus();
      if (!mounted || status['active'] != true) return;
      final incident = Map<String, dynamic>.from(status['incident'] as Map);
      final incidentId = incident['id']?.toString();
      if (incidentId == null) return;
      final rawAssignment = status['station_assignment'];
      setState(() {
        _activeIncidentId = incidentId;
        _stationAssignment = rawAssignment is Map
            ? Map<String, dynamic>.from(rawAssignment)
            : null;
      });
      _startIncidentLocationStream(incidentId);
      _startConsentPolling();
      _startAssignmentPolling();
    } catch (_) {}
  }

  void _startAssignmentPolling() {
    _assignmentPollTimer?.cancel();
    unawaited(_refreshAssignmentStatus());
    _assignmentPollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_refreshAssignmentStatus()),
    );
  }

  Future<void> _refreshAssignmentStatus() async {
    if (_checkingAssignment || _activeIncidentId == null || !mounted) return;
    _checkingAssignment = true;
    try {
      final status = await _repository.getMyActiveEmergencyStatus();
      if (!mounted || status['active'] != true) return;
      final incident = Map<String, dynamic>.from(status['incident'] as Map);
      if (incident['id']?.toString() != _activeIncidentId) return;
      final rawAssignment = status['station_assignment'];
      final nextAssignment = rawAssignment is Map
          ? Map<String, dynamic>.from(rawAssignment)
          : null;
      if (!_sameStationAssignment(_stationAssignment, nextAssignment)) {
        setState(() => _stationAssignment = nextAssignment);
      }
    } catch (_) {
      // A brief network outage must not dismiss the active SOS card.
    } finally {
      _checkingAssignment = false;
    }
  }

  bool _sameStationAssignment(
    Map<String, dynamic>? current,
    Map<String, dynamic>? next,
  ) {
    if (identical(current, next)) return true;
    if (current == null || next == null) return current == next;
    const keys = ['id', 'status', 'station_name', 'station_city', 'emergency_phone', 'acknowledged_at', 'resolved_at'];
    for (final key in keys) {
      if (current[key]?.toString() != next[key]?.toString()) return false;
    }
    return true;
  }

  void _startConsentPolling() {
    _consentPollTimer?.cancel();
    _consentPollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _checkLocationConsent(),
    );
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
        final responder =
            request['responder_name']?.toString() ?? 'A verified responder';
        if (request['status'] == 'approved') {
          if (_approvedConsentRequests[id] != responder) {
            setState(() => _approvedConsentRequests[id] = responder);
          }
          continue;
        }
        if (!_seenConsentRequests.add(id)) continue;
        final allow = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Share your live location?'),
            content: Text(
              '$responder has accepted your SOS and is requesting your precise live location to navigate to you. Share only if you feel comfortable. You can revoke access later.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Deny'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Allow location'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        await _repository.respondToLocationRequest(
          id,
          allow == true ? 'approve' : 'reject',
        );
        if (allow == true && mounted) {
          setState(() => _approvedConsentRequests[id] = responder);
        }
      }
    } catch (_) {
      // The next foreground poll retries; no coordinates are exposed on failure.
    } finally {
      _checkingConsent = false;
    }
  }

  void _startIncidentLocationStream(String incidentId) {
    _incidentSubscription?.cancel();
    _incidentSubscription = _location.foregroundPositions().listen((
      position,
    ) async {
      if (position.accuracy > 200) return;
      try {
        await _repository.updateEmergencyLocation(incidentId, position);
      } catch (_) {
        // Keep the local session active; the next GPS event retries.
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
          'HER-NET will create an incident and attempt to alert linked trusted contacts and eligible nearby responders. '
          'A police-station assignment is not an emergency-services dispatch. Call 112 for immediate help.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Start SOS'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    setState(() => _starting = true);
    try {
      final position = await _location.emergencyPosition();
      final result = await _repository.startEmergency(position);
      final incidentId = result['incident_id']?.toString();
      if (incidentId == null) {
        throw Exception('The server did not return an incident ID.');
      }
      // `mounted` (State) and `context.mounted` (this method's context) differ
      // across the async gap; guard both before touching context.
      if (!mounted || !context.mounted) return;
      setState(() {
        _activeIncidentId = incidentId;
        _stationAssignment = null;
        _starting = false;
      });
      _startIncidentLocationStream(incidentId);
      _startConsentPolling();
      _startAssignmentPolling();
      final pushStatus = result['push_dispatch']?.toString() ?? 'unknown';
      final pushAccepted = (result['push_accepted_by_fcm'] as num?)?.toInt() ?? 0;
      final pushError = result['push_dispatch_error']?.toString();
      final phoneOnlyCount =
          (result['phone_only_contacts_need_sms'] as num?)?.toInt() ?? 0;
      var dispatchMessage = switch (pushStatus) {
        'accepted_by_fcm' =>
          'FCM accepted $pushAccepted alert(s). Check the recipient devices to confirm they appear.',
        'processed_no_acceptance' =>
          'Emergency session created, but no recipient device accepted the push alert. Call your trusted contacts directly.',
        'queued_not_sent' =>
          'SOS session created, but push delivery is blocked: ${pushError ?? 'dispatcher unavailable'}. Call your trusted contacts directly and use 112 for immediate help.',
        'no_recipients' =>
          'Emergency session created, but no eligible push recipients were found. Link trusted HER-NET accounts or configure SMS.',
        _ =>
          'Emergency session created. Notification status is not confirmed. Contact your trusted people directly.',
      };
      final smsAccepted =
          (result['sms_accepted_by_twilio'] as num?)?.toInt() ?? 0;
      if (smsAccepted > 0) {
        dispatchMessage +=
            ' Twilio accepted $smsAccepted phone-only SMS alert(s); handset receipt is not confirmed.';
      }
      if (phoneOnlyCount > 0) {
        dispatchMessage +=
            ' $phoneOnlyCount phone-only contact(s) still need an SMS provider or a linked HER-NET account.';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 12),
          content: Text(dispatchMessage),
        ),
      );
    } catch (error) {
      // Guard `context.mounted`, not just State `mounted`, before using context.
      if (!mounted || !context.mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _joinEmergencyVideoCall() async {
    final incidentId = _activeIncidentId;
    if (incidentId == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => EmergencyVideoCallPage(incidentId: incidentId),
    ));
  }

  Future<void> _revokeLocationAccess(String requestId) async {
    try {
      await _repository.respondToLocationRequest(requestId, 'revoke');
      if (mounted) setState(() => _approvedConsentRequests.remove(requestId));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  Future<void> _closeEmergency() async {
    final incidentId = _activeIncidentId;
    if (incidentId == null || _closing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm you are safe'),
        content: const Text(
          'Close this emergency session? This stops the live location updates.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep active'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text("I'm safe"),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _closing = true);
    try {
      await _repository.closeEmergency(incidentId);
      _consentPollTimer?.cancel();
      _consentPollTimer = null;
      _assignmentPollTimer?.cancel();
      _assignmentPollTimer = null;
      await _incidentSubscription?.cancel();
      _incidentSubscription = null;
      if (!mounted) return;
      setState(() {
        _activeIncidentId = null;
        _stationAssignment = null;
        _approvedConsentRequests.clear();
        _seenConsentRequests.clear();
        _closing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Emergency session closed.')),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _closing = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  void dispose() {
    _incidentSubscription?.cancel();
    _consentPollTimer?.cancel();
    _assignmentPollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
    children: [
      HerNetPageHeader(
        eyebrow: _activeIncidentId == null ? 'Personal safety' : 'Emergency session',
        title: _activeIncidentId == null
            ? 'Your safety, at a glance.'
            : 'Your SOS is active',
        subtitle: _activeIncidentId == null
            ? 'One session. Trusted people. Coordinated help.'
            : 'Your trusted network is being notified. Review updates below.',
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F5EF),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, color: AppTheme.success, size: 14),
            SizedBox(width: 7),
            Text('PROTECTION READY', style: TextStyle(
              color: AppTheme.success, fontSize: 10,
              fontWeight: FontWeight.w800, letterSpacing: .7,
            )),
          ],
        ),
      ),
      const SizedBox(height: 14),
      const CurrentLocationMap(height: 230),
      const SizedBox(height: 18),
      if (_activeIncidentId == null)
        Card(
          color: const Color(0xFFE1F2FA),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                const Icon(
                  Icons.sos_rounded,
                  color: Color(0xFFD51F6D),
                  size: 38,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Need help?',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'HER-NET will create an incident and queue alerts for configured contacts. '
                  'This prototype does not dispatch police or guarantee message delivery.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.danger,
                      minimumSize: const Size.fromHeight(58),
                    ),
                    onPressed: _starting
                        ? null
                        : () => _startEmergency(context),
                    child: _starting
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 10),
                              Text('GETTING LOCATION…'),
                            ],
                          )
                        : const Text('START SOS'),
                  ),
                ),
              ],
            ),
          ),
        ),
      if (_activeIncidentId != null)
        Card(
          color: const Color(0xFFE1F2FA),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                const Icon(
                  Icons.sos_rounded,
                  color: Color(0xFFD51F6D),
                  size: 38,
                ),
                const SizedBox(height: 8),
                Text(
                  'Incident: $_activeIncidentId',
                  style: const TextStyle(fontSize: 11),
                ),
                if (_stationAssignment != null)
                  Card(
                    margin: const EdgeInsets.only(top: 12),
                    color: const Color(0xFFEAF4FF),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.local_police_outlined, color: Color(0xFF245E9A)),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'POLICE STATION ASSIGNMENT',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _stationAssignment!['station_name']?.toString() ??
                                'Verified police station',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          if ((_stationAssignment!['station_city']?.toString() ?? '').isNotEmpty)
                            Text(_stationAssignment!['station_city'].toString()),
                          const SizedBox(height: 6),
                          Text(
                            switch (_stationAssignment!['status']?.toString()) {
                              'acknowledged' => 'Station acknowledged the assignment.',
                              'resolved' => 'Station marked its assignment resolved.',
                              'cancelled' => 'Station assignment was cancelled.',
                              _ => 'Assigned by HER-NET operations. Station acknowledgement is pending.',
                            },
                          ),
                          if ((_stationAssignment!['emergency_phone']?.toString() ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: SelectableText(
                                'Station phone: ${_stationAssignment!['emergency_phone']}',
                              ),
                            ),
                          const SizedBox(height: 4),
                          const Text(
                            'Assignment in HER-NET does not confirm that officers have been dispatched. For immediate assistance in India, call 112.',
                            style: TextStyle(fontSize: 12, color: Colors.black87),
                          ),
                        ],
                      ),
                    ),
                  ),
                ..._approvedConsentRequests.entries.map(
                  (entry) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('Sharing live location with ${entry.value}'),
                    trailing: TextButton(
                      onPressed: () => _revokeLocationAccess(entry.key),
                      child: const Text('Revoke'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _joinEmergencyVideoCall,
                    icon: const Icon(Icons.video_call_rounded),
                    label: const Text('START / JOIN VIDEO CALL'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _closing ? null : _closeEmergency,
                    child: Text(
                      _closing ? 'CLOSING…' : "I'M SAFE — CLOSE SESSION",
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 16),
      Card(
        child: SwitchListTile(
          value: widget.stationAlertsEnabled,
          onChanged: widget.onStationAlertsChanged,
          title: const Text(
            'Police-station arrival alerts',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            widget.stationAlertsEnabled
                ? (widget.monitorReady
                      ? 'Foreground location monitoring is active.'
                      : 'Waiting for a reliable location fix.')
                : 'Opt in to notify your safety circle when you reach a verified police station.',
          ),
          secondary: const Icon(
            Icons.local_police_outlined,
            color: Color(0xFF0F5E83),
          ),
        ),
      ),
      const SizedBox(height: 10),
      const _InfoCard(
        icon: Icons.verified_user_outlined,
        title: 'Verified responders',
        description:
            'Responders must be approved by an operator. Accepting a request is logged.',
      ),
      const SizedBox(height: 10),
      const _InfoCard(
        icon: Icons.lock_outline,
        title: 'Your location stays private',
        description:
            'Nearby users receive an approximate alert. Exact location is shared only after she explicitly approves a named responder, and she can revoke access at any time.',
      ),
      const SizedBox(height: 10),
      const _InfoCard(
        icon: Icons.call_outlined,
        title: 'Keep official help available',
        description:
            'HER-NET is not a replacement for emergency services. In India, call 112 when immediate assistance is needed.',
      ),
    ],
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.description,
  });
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      leading: Icon(icon, color: const Color(0xFF0F5E83), size: 28),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Text(description),
      ),
    ),
  );
}
