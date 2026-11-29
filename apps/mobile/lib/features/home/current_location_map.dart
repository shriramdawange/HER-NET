import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../core/app_theme.dart';

class CurrentLocationMap extends StatefulWidget {
  const CurrentLocationMap({super.key, this.height = 240});
  final double height;
  @override
  State<CurrentLocationMap> createState() => _CurrentLocationMapState();
}

class _CurrentLocationMapState extends State<CurrentLocationMap> {
  Position? _position;
  String? _error;
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _locate();
  }

  Future<void> _locate() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Turn on device location to show your position.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception(
          'Location permission is required to show your current position.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      setState(() {
        _position = position;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final position = _position;
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            if (position != null)
              FlutterMap(
                options: MapOptions(
                  initialCenter: LatLng(position.latitude, position.longitude),
                  initialZoom: 16,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'in.gensolutions.her_net',
                  ),
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: LatLng(position.latitude, position.longitude),
                        radius: position.accuracy.clamp(5, 500).toDouble(),
                        useRadiusInMeter: true,
                        color: const Color(0x331786B4),
                        borderColor: AppTheme.brand,
                        borderStrokeWidth: 1.5,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(position.latitude, position.longitude),
                        width: 44,
                        height: 44,
                        child: const Icon(
                          Icons.my_location,
                          color: AppTheme.navy,
                          size: 34,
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
              )
            else
              Container(
                color: AppTheme.canvas,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(20),
                child: _loading
                    ? const CircularProgressIndicator()
                    : Text(
                        _error ?? 'Location unavailable',
                        textAlign: TextAlign.center,
                      ),
              ),
            Positioned(
              top: 10,
              left: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  child: Text(
                    position == null
                        ? 'Your location'
                        : 'GPS accuracy ±${position.accuracy.round()} m',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: IconButton.filledTonal(
                tooltip: 'Refresh location',
                onPressed: _locate,
                icon: const Icon(Icons.my_location),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
