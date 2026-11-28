import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });

const distanceMeters = (aLat: number, aLng: number, bLat: number, bLng: number) => {
  const rad = (v: number) => (v * Math.PI) / 180;
  const dLat = rad(bLat - aLat);
  const dLng = rad(bLng - aLng);
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(rad(aLat)) * Math.cos(rad(bLat)) * Math.sin(dLng / 2) ** 2;
  return 6371000 * 2 * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json({ error: "Server is not configured" }, 500);
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "Authentication required" }, 401);

  const auth = createClient(url, anonKey);
  const { data: authData, error: authError } = await auth.auth.getUser(token);
  if (authError || !authData.user) return json({ error: "Invalid session" }, 401);
  const body = await req.json().catch(() => null);
  const latitude = Number(body?.latitude);
  const longitude = Number(body?.longitude);
  const accuracy = Number(body?.accuracy_m ?? 0);
  if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90 ||
      !Number.isFinite(longitude) || longitude < -180 || longitude > 180) {
    return json({ error: "Valid latitude and longitude are required" }, 400);
  }
  if (Number.isFinite(accuracy) && accuracy > 150) return json({ matched: false, reason: "low_location_accuracy" });

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const userId = authData.user.id;
  const { data: profile } = await admin.from("profiles")
    .select("station_alerts_enabled").eq("id", userId).single();
  if (profile?.station_alerts_enabled !== true) {
    return json({ matched: false, reason: "station_alerts_disabled" }, 403);
  }

  const { data: stations, error: stationError } = await admin.from("police_stations")
    .select("id, name, latitude, longitude, arrival_radius_m")
    .eq("is_active", true).limit(1000);
  if (stationError) return json({ error: "Station directory unavailable" }, 500);

  // Close visits after moving well beyond the station boundary (with a 100 m hysteresis).
  const { data: openVisits } = await admin.from("station_visits")
    .select("id, station_id, police_stations(latitude, longitude, arrival_radius_m)")
    .eq("user_id", userId).is("departure_at", null);
  let departuresDetected = 0;
  for (const visit of openVisits ?? []) {
    const station = visit.police_stations as { latitude: number; longitude: number; arrival_radius_m: number } | null;
    if (!station) continue;
    const meters = distanceMeters(latitude, longitude, station.latitude, station.longitude);
    if (meters > station.arrival_radius_m + 100) {
      await admin.from("station_visits").update({ departure_at: new Date().toISOString() }).eq("id", visit.id);
      departuresDetected++;
    }
  }

  const nearest = (stations ?? [])
    .map((station) => ({ ...station, meters: distanceMeters(latitude, longitude, station.latitude, station.longitude) }))
    .filter((station) => station.meters <= station.arrival_radius_m)
    .sort((a, b) => a.meters - b.meters)[0];
  if (!nearest) return json({ matched: false, departures_detected: departuresDetected });

  const { data: existing } = await admin.from("station_visits")
    .select("id").eq("user_id", userId).eq("station_id", nearest.id)
    .is("departure_at", null).maybeSingle();
  if (existing) return json({
    matched: true, already_checked_in: true, station_name: nearest.name,
    notifications_queued: 0, departures_detected: departuresDetected,
  });

  const { data: visit, error: visitError } = await admin.from("station_visits")
    .insert({
      user_id: userId,
      station_id: nearest.id,
      accuracy_m: Number.isFinite(accuracy) ? accuracy : null,
      notification_status: "queued",
    })
    .select("id, arrival_at").single();
  if (visitError || !visit) return json({ error: "Could not record station arrival" }, 500);

  const { data: contacts } = await admin.from("emergency_contacts")
    .select("id").eq("user_id", userId).eq("notify_on_station_arrival", true);
  if (contacts?.length) {
    await admin.from("notification_outbox").insert(contacts.map((contact) => ({
      user_id: userId,
      contact_id: contact.id,
      event_type: "police_station_arrival",
      channel: "provider_not_configured",
      payload: {
        station_name: nearest.name,
        arrival_at: visit.arrival_at,
        message: `The user has reached ${nearest.name}.`,
      },
    })));
  }

  return json({
    matched: true,
    already_checked_in: false,
    station_name: nearest.name,
    arrival_at: visit.arrival_at,
    notifications_queued: contacts?.length ?? 0,
    notification_delivery: "queued_not_sent",
    departures_detected: departuresDetected,
  }, 201);
});
