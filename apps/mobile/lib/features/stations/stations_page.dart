import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/location_service.dart';
import '../../data/hernet_repository.dart';

class StationsPage extends StatefulWidget {
  const StationsPage({super.key});
  @override
  State<StationsPage> createState() => _StationsPageState();
}

class _StationsPageState extends State<StationsPage> {
  final _repository = HerNetRepository();
  late Future<List<Map<String, dynamic>>> _stations;
  late Future<List<Map<String, dynamic>>> _visits;
  bool _checking = false;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _stations = _repository.getStations();
    _visits = _repository.getMyStationVisits();
  }

  Future<void> _checkNow() async {
    setState(() => _checking = true);
    try {
      final Position position = await LocationService().currentPosition();
      final result = await _repository.checkPoliceStationArrival(position);
      if (!mounted) return;
      final message = result['matched'] == true
          ? (result['already_checked_in'] == true
                ? 'You are already checked in at ${result['station_name']}.'
                : 'Arrival recorded at ${result['station_name']}. Contact notification events: ${result['notifications_queued'] ?? 0}.')
          : 'No verified police station found within the configured arrival radius.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Text('Police stations', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text(
        'Station-arrival alerts are separate from SOS and work only when you opt in. The monitor is foreground-only in this MVP.',
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: _checking ? null : _checkNow,
        icon: const Icon(Icons.location_searching),
        label: Text(
          _checking ? 'Checking location…' : 'Check my current location',
        ),
      ),
      const SizedBox(height: 20),
      Text(
        'Verified station directory',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _stations,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LinearProgressIndicator();
          }
          if (snapshot.hasError) {
            return Text('Directory unavailable: ${snapshot.error}');
          }
          final stations = snapshot.data ?? [];
          if (stations.isEmpty) {
            return const Text(
              'No verified police stations have been added to this project yet.',
            );
          }
          return Column(
            children: stations
                .map(
                  (station) => Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.local_police_outlined,
                        color: Color(0xFFD94691),
                      ),
                      title: Text(
                        station['name']?.toString() ?? 'Police station',
                      ),
                      subtitle: Text(
                        [
                          station['city'],
                          station['region'],
                        ].whereType<String>().join(', '),
                      ),
                    ),
                  ),
                )
                .toList(),
          );
        },
      ),
      const SizedBox(height: 20),
      Text(
        'Recent arrival events',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _visits,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LinearProgressIndicator();
          }
          if (snapshot.hasError) {
            return Text('Visit history unavailable: ${snapshot.error}');
          }
          final visits = snapshot.data ?? [];
          if (visits.isEmpty) {
            return const Text('No police-station arrival events recorded.');
          }
          return Column(
            children: visits.map((visit) {
              final station = visit['police_stations'] as Map<String, dynamic>?;
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(station?['name']?.toString() ?? 'Police station'),
                  subtitle: Text(visit['arrival_at']?.toString() ?? ''),
                  trailing: const Icon(
                    Icons.check_circle_outline,
                    color: Colors.green,
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    ],
  );
}
