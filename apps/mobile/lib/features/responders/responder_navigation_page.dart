import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../../core/app_theme.dart';
import '../../data/hernet_repository.dart';

class ResponderNavigationPage extends StatefulWidget {
  const ResponderNavigationPage({super.key, required this.incidentId});
  final String incidentId;
  @override
  State<ResponderNavigationPage> createState() =>
      _ResponderNavigationPageState();
}

class _ResponderNavigationPageState extends State<ResponderNavigationPage> {
  final _repository = HerNetRepository();
  Timer? _timer;
  LatLng? _origin;
  LatLng? _destination;
  List<LatLng> _route = [];
  double? _accuracy;
  String? _message;
  bool _loading = false;
  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _refresh());
  }

  Future<void> _refresh() async {
    if (_loading || !mounted) return;
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final shared = await _repository.getSharedLocation(widget.incidentId);
      final location = Map<String, dynamic>.from(shared['location'] as Map);
      final target = LatLng(
        (location['latitude'] as num).toDouble(),
        (location['longitude'] as num).toDouble(),
      );
      final current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      final start = LatLng(current.latitude, current.longitude);
      final uri = Uri.https(
        'router.project-osrm.org',
        '/route/v1/driving/${start.longitude},${start.latitude};${target.longitude},${target.latitude}',
        {'overview': 'full', 'geometries': 'geojson'},
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw Exception('Routing service is temporarily unavailable.');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final routes = data['routes'] as List? ?? [];
      if (routes.isEmpty) {
        throw Exception('No driving route is available for this location.');
      }
      final geometry = Map<String, dynamic>.from(
        routes.first['geometry'] as Map,
      );
      final coordinates = geometry['coordinates'] as List;
      final points = coordinates.map((item) {
        final pair = item as List;
        return LatLng((pair[1] as num).toDouble(), (pair[0] as num).toDouble());
      }).toList();
      if (!mounted) return;
      setState(() {
        _origin = start;
        _destination = target;
        _route = points;
        _accuracy = (location['accuracy_m'] as num?)?.toDouble();
        _message = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final destination = _destination;
    return Scaffold(
      appBar: AppBar(title: const Text('Responder directions')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.verified_user_outlined, color: AppTheme.brand),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    destination == null
                        ? 'Waiting for the woman to approve location sharing.'
                        : 'Location access approved. GPS accuracy at destination: ±${_accuracy?.round() ?? 0} m.',
                  ),
                ),
                IconButton(
                  onPressed: _loading ? null : _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _message!,
                style: const TextStyle(color: AppTheme.danger),
              ),
            ),
          if (_loading) const LinearProgressIndicator(),
          Expanded(
            child: destination == null || _origin == null
                ? const Center(
                    child: Text(
                      'Her exact location remains private until she approves.',
                    ),
                  )
                : FlutterMap(
                    options: MapOptions(
                      initialCenter: destination,
                      initialZoom: 14,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'in.gensolutions.her_net',
                      ),
                      if (_route.isNotEmpty)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: _route,
                              strokeWidth: 5,
                              color: AppTheme.brand,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _origin!,
                            width: 42,
                            height: 42,
                            child: const Icon(
                              Icons.navigation,
                              color: AppTheme.sky,
                              size: 34,
                            ),
                          ),
                          Marker(
                            point: destination,
                            width: 42,
                            height: 42,
                            child: const Icon(
                              Icons.location_pin,
                              color: AppTheme.brand,
                              size: 38,
                            ),
                          ),
                        ],
                      ),
                      const RichAttributionWidget(
                        attributions: [
                          TextSourceAttribution('© OpenStreetMap contributors'),
                        ],
                      ),
                    ],
                  ),
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Prototype routing uses the public OSRM demo service and is not guaranteed. Follow local emergency instructions and do not enter unsafe areas.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
