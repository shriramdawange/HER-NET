import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/location_service.dart';
import '../../data/hernet_repository.dart';

class StationsPage extends StatefulWidget {
  const StationsPage({super.key});

  @override
  State<StationsPage> createState() => _StationsPageState();
}

class _StationsPageState extends State<StationsPage> {
  final _repository = HerNetRepository();
  late Future<Map<String, List<Map<String, dynamic>>>> _directory;
  late Future<List<Map<String, dynamic>>> _visits;
  Position? _currentPosition;
  bool _locating = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _directory = _loadDirectory();
    _visits = _repository.getMyStationVisits();
  }

  Future<Map<String, List<Map<String, dynamic>>>> _loadDirectory() async {
    final results = await Future.wait([
      _repository.getStations(),
      _repository.getStationCandidates(),
    ]);
    return {
      'verified': results[0],
      'candidates': results[1],
    };
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      final position = await LocationService().currentPosition();
      if (!mounted) return;
      setState(() => _currentPosition = position);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _checkNow() async {
    setState(() => _checking = true);
    try {
      final position = await LocationService().currentPosition();
      if (!mounted) return;
      setState(() => _currentPosition = position);
      final result = await _repository.checkPoliceStationArrival(position);
      if (!mounted) return;
      final message = result['matched'] == true
          ? (result['already_checked_in'] == true
                ? 'You are already checked in at ${result['station_name']}.'
                : 'Arrival recorded at ${result['station_name']}. Contact notification events: ${result['notifications_queued'] ?? 0}.')
          : 'No verified police station found within the configured arrival radius.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  double? _distanceTo(Map<String, dynamic> station) {
    final position = _currentPosition;
    final latitude = (station['latitude'] as num?)?.toDouble();
    final longitude = (station['longitude'] as num?)?.toDouble();
    if (position == null || latitude == null || longitude == null) return null;
    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      latitude,
      longitude,
    );
  }

  String _distanceLabel(double? metres) {
    if (metres == null) return 'Locate to see distance';
    if (metres < 1000) return '${metres.round()} m away';
    return '${(metres / 1000).toStringAsFixed(1)} km away';
  }

  List<Map<String, dynamic>> _nearest(List<Map<String, dynamic>> source) {
    final rows = [...source];
    rows.sort((a, b) {
      final left = _distanceTo(a);
      final right = _distanceTo(b);
      if (left == null || right == null) {
        return (a['name']?.toString() ?? '').compareTo(
          b['name']?.toString() ?? '',
        );
      }
      return left.compareTo(right);
    });
    return rows;
  }

  Widget _stationMap(
    List<Map<String, dynamic>> verified,
    List<Map<String, dynamic>> candidates,
  ) {
    final position = _currentPosition;
    final first = verified.isNotEmpty ? verified.first : null;
    final firstCandidate = candidates.isNotEmpty ? candidates.first : null;
    final center = position != null
        ? LatLng(position.latitude, position.longitude)
        : first != null
        ? LatLng(
            (first['latitude'] as num).toDouble(),
            (first['longitude'] as num).toDouble(),
          )
        : firstCandidate != null
        ? LatLng(
            (firstCandidate['latitude'] as num).toDouble(),
            (firstCandidate['longitude'] as num).toDouble(),
          )
        : const LatLng(19.7515, 75.7139);

    final markers = <Marker>[
      ...verified.map(
        (station) => Marker(
          point: LatLng(
            (station['latitude'] as num).toDouble(),
            (station['longitude'] as num).toDouble(),
          ),
          width: 42,
          height: 42,
          child: const Icon(
            Icons.local_police,
            color: Color(0xFFD94691),
            size: 30,
          ),
        ),
      ),
      ...candidates.map(
        (station) => Marker(
          point: LatLng(
            (station['latitude'] as num).toDouble(),
            (station['longitude'] as num).toDouble(),
          ),
          width: 38,
          height: 38,
          child: const Icon(
            Icons.location_on,
            color: Color(0xFF8792A2),
            size: 27,
          ),
        ),
      ),
      if (position != null)
        Marker(
          point: LatLng(position.latitude, position.longitude),
          width: 42,
          height: 42,
          child: const Icon(
            Icons.my_location,
            color: Color(0xFF2477D4),
            size: 30,
          ),
        ),
    ];

    return SizedBox(
      height: 270,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: FlutterMap(
          options: MapOptions(
            initialCenter: center,
            initialZoom: position == null ? 6 : 12,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'in.gensolutions.her_net',
            ),
            MarkerLayer(markers: markers),
            const RichAttributionWidget(
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Text('Police stations', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text(
        'Find verified police stations near your current location. Mapped OpenStreetMap entries are shown separately until their names and coordinates are checked against an authoritative source.',
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          OutlinedButton.icon(
            onPressed: _locating ? null : _locate,
            icon: const Icon(Icons.my_location),
            label: Text(_locating ? 'Locating…' : 'Find nearby stations'),
          ),
          FilledButton.icon(
            onPressed: _checking ? null : _checkNow,
            icon: const Icon(Icons.location_searching),
            label: Text(
              _checking ? 'Checking…' : 'Record station arrival',
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      FutureBuilder<Map<String, List<Map<String, dynamic>>>>(
        future: _directory,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LinearProgressIndicator();
          }
          if (snapshot.hasError) {
            return Text('Station directory unavailable: ${snapshot.error}');
          }

          final verified = snapshot.data?['verified'] ?? [];
          final candidates = snapshot.data?['candidates'] ?? [];
          final nearestVerified = _nearest(verified);
          final nearestCandidates = _nearest(candidates);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _stationMap(verified, candidates),
              const SizedBox(height: 10),
              const Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  _MapLegend(color: Color(0xFFD94691), label: 'Verified station'),
                  _MapLegend(color: Color(0xFF8792A2), label: 'OSM · unverified'),
                  _MapLegend(color: Color(0xFF2477D4), label: 'Your location'),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Verified nearby stations',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (nearestVerified.isEmpty)
                const Text(
                  'No verified active station records are available yet. Use 112 in India for immediate emergencies.',
                )
              else
                ...nearestVerified.map(
                  (station) => Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.local_police_outlined,
                        color: Color(0xFFD94691),
                      ),
                      title: Text(station['name']?.toString() ?? 'Police station'),
                      subtitle: Text(
                        '${[
                          station['city'],
                          station['region'],
                          _distanceLabel(_distanceTo(station)),
                        ].whereType<String>().where((value) => value.isNotEmpty).join(' · ')}\nVerified HER-NET directory entry',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(
                        Icons.verified,
                        color: Colors.green,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Text(
                'OpenStreetMap discovery layer',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 5),
              Text(
                '${nearestCandidates.length} mapped candidate(s). These are community-mapped points, not official confirmations or live station availability.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              if (nearestCandidates.isEmpty)
                const Text(
                  'No OSM candidates have been synced into HER-NET yet.',
                )
              else
                ...nearestCandidates.take(50).map(
                  (station) => Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.location_on_outlined,
                        color: Color(0xFF8792A2),
                      ),
                      title: Text(
                        station['name']?.toString() ?? 'Unnamed police facility',
                      ),
                      subtitle: Text(
                        '${[
                          station['city'],
                          station['district'],
                          _distanceLabel(_distanceTo(station)),
                        ].whereType<String>().where((value) => value.isNotEmpty).join(' · ')}\nOSM candidate · pending verification',
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: 'Copy OpenStreetMap source',
                        onPressed: () {
                          final url = station['source_url']?.toString();
                          if (url != null && url.isNotEmpty) {
                            Clipboard.setData(ClipboardData(text: url));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('OSM source link copied.')),
                            );
                          }
                        },
                        icon: const Icon(Icons.info_outline),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              const Text(
                'Directory status is not a real-time police duty/availability feed. OSM records are never used for station-arrival detection until a station is separately verified and activated by a HER-NET super-admin.',
              ),
            ],
          );
        },
      ),
      const SizedBox(height: 22),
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

class _MapLegend extends StatelessWidget {
  const _MapLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.circle, size: 9, color: color),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
