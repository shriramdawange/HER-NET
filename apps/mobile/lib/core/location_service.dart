import 'package:geolocator/geolocator.dart';

class LocationService {
  Future<void> _ensureLocationAccess() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw Exception('Turn on Location Services to continue.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is required for this safety feature.',
      );
    }
  }

  /// A current reading for features that depend on an accurate live position.
  /// Medium accuracy is usually quicker on Android's fused provider; high
  /// accuracy is a bounded fallback, not an unbounded wait.
  Future<Position> currentPosition() async {
    await _ensureLocationAccess();
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
    }
  }

  /// SOS must not fail just because Android cannot obtain a fresh GPS fix
  /// within the normal timeout. Prefer a recent, reasonably accurate cached
  /// fix (the Home map often has one already), then try a live reading.
  /// A looser cached fallback is only used after a live lookup times out.
  Future<Position> emergencyPosition() async {
    await _ensureLocationAccess();

    final recent = await _lastKnownPosition(
      maxAge: const Duration(minutes: 5),
      maxAccuracyMeters: 300,
    );
    if (recent != null) return recent;

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      final fallback = await _lastKnownPosition(
        maxAge: const Duration(minutes: 15),
        maxAccuracyMeters: 1000,
      );
      if (fallback != null) return fallback;
    }

    throw Exception(
      'HER-NET could not get a usable location. Keep Location Services on, '
      'move near a window or outdoors, and try again. For immediate help in '
      'India, call 112.',
    );
  }

  Future<Position?> _lastKnownPosition({
    required Duration maxAge,
    required double maxAccuracyMeters,
  }) async {
    try {
      final position = await Geolocator.getLastKnownPosition();
      if (position == null) return null;
      final age = DateTime.now().difference(position.timestamp).abs();
      if (age > maxAge || position.accuracy > maxAccuracyMeters) return null;
      return position;
    } catch (_) {
      return null;
    }
  }

  Stream<Position> foregroundPositions() => Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 50,
    ),
  );
}
