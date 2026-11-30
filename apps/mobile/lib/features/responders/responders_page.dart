import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/hernet_repository.dart';
import 'responder_navigation_page.dart';
import '../home/emergency_video_call_page.dart';

class RespondersPage extends StatefulWidget {
  const RespondersPage({super.key});
  @override
  State<RespondersPage> createState() => _RespondersPageState();
}

class _RespondersPageState extends State<RespondersPage> {
  final _repository = HerNetRepository();
  late Future<List<Map<String, dynamic>>> _offers;
  RealtimeChannel? _offersChannel;
  final Set<String> _acceptingOfferIds = <String>{};

  @override
  void initState() {
    super.initState();
    _reload();
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId != null) {
      _offersChannel = client
          .channel('responder-offers-$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'responder_offers',
            callback: (_) {
              if (mounted) setState(() {
                _reload();
              });
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'responder_offers',
            callback: (_) {
              if (mounted) setState(() {
                _reload();
              });
            },
          )
          .subscribe();
    }
  }

  void _reload() {
    _offers = _repository.getResponderOffers();
  }

  @override
  void dispose() {
    final channel = _offersChannel;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  Future<void> _accept(String id) async {
    if (_acceptingOfferIds.contains(id)) return;
    setState(() => _acceptingOfferIds.add(id));
    try {
      final result = await _repository.acceptResponderOffer(id);
      if (!mounted) return;
      final incident = Map<String, dynamic>.from(
        result['incident'] as Map? ?? {},
      );
      final joinVideoCall = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Request accepted'),
          content: const Text(
            'You are now associated with this incident. '
            'Your location request has been sent to the woman. Her precise location and directions stay hidden until she approves. '
            'Follow official instructions and do not approach if unsafe.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Continue to navigation'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.video_call_rounded),
              label: const Text('Join video call'),
            ),
          ],
        ),
      );
      final incidentId = incident['id']?.toString();
      if (incidentId != null && mounted && joinVideoCall == true) {
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => EmergencyVideoCallPage(incidentId: incidentId),
        ));
      }
      if (incidentId != null && mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ResponderNavigationPage(incidentId: incidentId),
          ),
        );
      }
      if (mounted) setState(() {
                _reload();
              });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
      if (mounted) setState(() {
        _reload();
      });
    } finally {
      if (mounted) {
        setState(() => _acceptingOfferIds.remove(id));
      }
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _offers,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: Text('Could not load requests: ${snapshot.error}'),
        );
      }
      final offers = snapshot.data ?? [];
      if (offers.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.volunteer_activism_outlined,
                  size: 48,
                  color: Color(0xFFD94691),
                ),
                SizedBox(height: 12),
                Text(
                  'No nearby requests',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 8),
                Text(
                  'Only a different, operator-approved HER-NET account with availability enabled and a recent location can receive an offer. You will never receive an offer for your own SOS.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.all(18),
        itemCount: offers.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final offer = offers[index];
          final distance =
              ((offer['approximate_distance_m'] as num?)?.toDouble() ?? 0)
                  .round();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.crisis_alert, color: Color(0xFFD94691)),
                      SizedBox(width: 8),
                      Text(
                        'Emergency nearby',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Approximate distance: $distance m'),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _acceptingOfferIds.contains(offer['id'].toString())
                          ? null
                          : () => _accept(offer['id'].toString()),
                      child: Text(
                        _acceptingOfferIds.contains(offer['id'].toString())
                            ? 'ACCEPTING…'
                            : 'ACCEPT & HELP',
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Exact location is shared only after acceptance is authorized.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
