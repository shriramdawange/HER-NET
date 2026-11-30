import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HerNetRepository {
  HerNetRepository() : _client = Supabase.instance.client;
  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('You are signed out.');
    return id;
  }

  Future<Map<String, dynamic>> getMyProfile() async {
    return _client
        .from('profiles')
        .select('display_name, phone_e164, station_alerts_enabled')
        .eq('id', _userId)
        .single();
  }

  Future<void> updateMyProfile({
    required String displayName,
    required String phoneE164,
  }) async {
    await _client.from('profiles').update({
      'display_name': displayName.trim(),
      'phone_e164': phoneE164.trim().isEmpty ? null : phoneE164.trim(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', _userId);
  }

  Future<void> updateStationAlerts(bool enabled) async {
    await _client
        .from('profiles')
        .update({'station_alerts_enabled': enabled})
        .eq('id', _userId);
  }

  Future<Map<String, dynamic>?> getMyResponderPresence() async {
    return _client
        .from('responder_presence')
        .select('is_available, last_latitude, last_longitude, updated_at')
        .eq('user_id', _userId)
        .maybeSingle();
  }

  Future<void> updateResponderAvailability({
    required bool available,
    Position? position,
  }) async {
    await _client.from('responder_presence').upsert({
      'user_id': _userId,
      'is_available': available,
      if (position != null) 'last_latitude': position.latitude,
      if (position != null) 'last_longitude': position.longitude,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getContacts() async {
    final rows = await _client
        .from('emergency_contacts')
        .select()
        .eq('user_id', _userId)
        .order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> addContact({
    required String name,
    required String phone,
    required String relationship,
    required bool notifyOnStationArrival,
    String? linkedUserId,
  }) async {
    final linkedId = linkedUserId?.trim();
    if (linkedId != null && linkedId.isNotEmpty && linkedId == _userId) {
      throw Exception('A trusted contact must be a different HER-NET account.');
    }
    await _client.from('emergency_contacts').insert({
      'user_id': _userId,
      'contact_name': name.trim(),
      'phone_e164': phone.trim(),
      'relationship': relationship.trim().isEmpty ? null : relationship.trim(),
      'contact_user_id': linkedId == null || linkedId.isEmpty ? null : linkedId,
      'notify_on_station_arrival': notifyOnStationArrival,
      'notify_on_sos': true,
    });
  }

  Future<void> deleteContact(String id) async {
    await _client
        .from('emergency_contacts')
        .delete()
        .eq('id', id)
        .eq('user_id', _userId);
  }

  Future<Map<String, dynamic>> startEmergency(Position position) async {
    final response = await _client.functions.invoke(
      'start-emergency',
      body: {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy_m': position.accuracy,
        'trigger': 'manual_sos',
      },
    );
    if (response.status < 200 || response.status >= 300) {
      throw Exception(
        'Emergency could not be started. Use your phone emergency calling feature.',
      );
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<String> getEmergencyVideoRoom(String incidentId) async {
    final response = await _client.functions.invoke(
      'get-emergency-video-room',
      body: {'incident_id': incidentId},
    );
    if (response.status < 200 || response.status >= 300) {
      final data = response.data;
      final message = data is Map && data['error'] is String
          ? data['error'] as String
          : 'You are not authorized to join this emergency call.';
      throw Exception(message);
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    final room = data['room_name']?.toString();
    if (room == null || room.isEmpty) {
      throw Exception('The server did not return a video room.');
    }
    return room;
  }

  Future<Map<String, dynamic>> getMyActiveEmergencyStatus() async {
    final response = await _client.functions.invoke(
      'get-my-emergency-status',
      body: const {},
    );
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Could not refresh the emergency assignment status.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>?> getMyActiveSession() async {
    return _client
        .from('emergency_sessions')
        .select('id, status, started_at')
        .eq('user_id', _userId)
        .inFilter('status', ['active', 'responder_assigned'])
        .order('started_at', ascending: false)
        .limit(1)
        .maybeSingle();
  }

  Future<void> updateEmergencyLocation(
    String incidentId,
    Position position,
  ) async {
    await _client.functions.invoke(
      'update-emergency-location',
      body: {
        'incident_id': incidentId,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy_m': position.accuracy,
      },
    );
  }

  Future<void> closeEmergency(String incidentId) async {
    final response = await _client.functions.invoke(
      'close-emergency',
      body: {'incident_id': incidentId, 'outcome': 'resolved'},
    );
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Could not close the emergency session.');
    }
  }

  Future<List<Map<String, dynamic>>> getResponderOffers() async {
    final rows = await _client
        .from('responder_offers')
        .select('id, status, approximate_distance_m, created_at, expires_at')
        .eq('responder_id', _userId)
        .eq('status', 'pending')
        .gt('expires_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>> acceptResponderOffer(String offerId) async {
    final response = await _client.functions.invoke(
      'accept-responder',
      body: {'offer_id': offerId},
    );
    if (response.status < 200 || response.status >= 300) {
      final body = response.data;
      final message = body is Map && body['error'] is String
          ? body['error'] as String
          : 'This request is no longer available. Refresh your requests.';
      throw Exception(message);
    }
    final result = Map<String, dynamic>.from(response.data as Map);
    final permission = await _client.functions.invoke(
      'request-location-access',
      body: {'offer_id': offerId},
    );
    if (permission.status < 200 || permission.status >= 300) {
      throw Exception(
        'Accepted, but could not request location permission. Please retry from the incident.',
      );
    }
    result['permission_request'] = Map<String, dynamic>.from(
      permission.data as Map,
    );
    return result;
  }

  Future<List<Map<String, dynamic>>> getPendingLocationRequests(
    String incidentId,
  ) async {
    final response = await _client.functions.invoke(
      'list-location-requests',
      body: {'incident_id': incidentId},
    );
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Could not load location permission requests.');
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    return List<Map<String, dynamic>>.from(
      data['requests'] as List? ?? const [],
    );
  }

  Future<void> respondToLocationRequest(String requestId, String action) async {
    final response = await _client.functions.invoke(
      'respond-location-access',
      body: {'access_request_id': requestId, 'action': action},
    );
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Could not update location permission.');
    }
  }

  Future<Map<String, dynamic>> getSharedLocation(String incidentId) async {
    final response = await _client.functions.invoke(
      'get-shared-location',
      body: {'incident_id': incidentId},
    );
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Location is not approved or is no longer available.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> checkPoliceStationArrival(
    Position position,
  ) async {
    final response = await _client.functions.invoke(
      'station-checkin',
      body: {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy_m': position.accuracy,
      },
    );
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Station check could not be recorded.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> getStations() async {
    final rows = await _client
        .from('police_stations')
        .select(
          'id, name, city, region, latitude, longitude, arrival_radius_m, is_verified, is_active, verification_source',
        )
        .eq('is_active', true)
        .eq('is_verified', true)
        .order('name')
        .limit(200);
    return List<Map<String, dynamic>>.from(rows);
  }

  /// OpenStreetMap discovery candidates are deliberately separate from the
  /// trusted police_stations table. These records must not be used for SOS
  /// dispatch, station assignment or arrival check-in until manually verified.
  Future<List<Map<String, dynamic>>> getStationCandidates() async {
    final rows = await _client
        .from('police_station_candidates')
        .select(
          'id, name, city, district, region, latitude, longitude, osm_type, osm_id, source_url, review_status, imported_at',
        )
        .neq('review_status', 'rejected')
        .order('district')
        .order('name')
        .limit(500);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> getMyStationVisits() async {
    final rows = await _client
        .from('station_visits')
        .select(
          'id, arrival_at, notification_status, police_stations(name, city)',
        )
        .eq('user_id', _userId)
        .order('arrival_at', ascending: false)
        .limit(20);
    return List<Map<String, dynamic>>.from(rows);
  }
}
