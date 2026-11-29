import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json({ error: "Server is not configured" }, 500);

  const authorization = req.headers.get("Authorization") ?? "";
  const token = authorization.match(/^Bearer\s+(.+)$/i)?.[1]?.trim() ?? "";
  if (!token) return json({ error: "Authentication required" }, 401);

  const auth = createClient(url, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: authData, error: authError } = await auth.auth.getUser(token);
  if (authError || !authData.user) return json({ error: "Invalid session" }, 401);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: incident, error: incidentError } = await admin
    .from("emergency_sessions")
    .select("id, status, started_at")
    .eq("user_id", authData.user.id)
    .in("status", ["active", "responder_assigned"])
    .order("started_at", { ascending: false })
    .limit(1)
    .maybeSingle();

  if (incidentError) return json({ error: "Could not load your emergency status" }, 500);
  if (!incident) return json({ active: false, incident: null, station_assignment: null });

  const { data: assignment, error: assignmentError } = await admin
    .from("incident_assignments")
    .select("id, status, assigned_at, acknowledged_at, resolved_at, police_stations(name, city, emergency_phone)")
    .eq("emergency_id", incident.id)
    .maybeSingle();
  if (assignmentError) return json({ error: "Could not load the station assignment" }, 500);

  const stationValue = assignment?.police_stations;
  const station = Array.isArray(stationValue) ? stationValue[0] : stationValue;
  return json({
    active: true,
    incident: {
      id: incident.id,
      status: incident.status,
      started_at: incident.started_at,
    },
    station_assignment: assignment ? {
      id: assignment.id,
      status: assignment.status,
      assigned_at: assignment.assigned_at,
      acknowledged_at: assignment.acknowledged_at,
      resolved_at: assignment.resolved_at,
      station_name: station?.name ?? "Assigned police station",
      station_city: station?.city ?? null,
      emergency_phone: station?.emergency_phone ?? null,
    } : null,
  });
});
