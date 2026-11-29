import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });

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
  const incidentId = String(body?.incident_id ?? "");
  const latitude = Number(body?.latitude);
  const longitude = Number(body?.longitude);
  const accuracy = Number(body?.accuracy_m ?? 0);
  if (!/^[0-9a-f-]{36}$/i.test(incidentId) ||
      !Number.isFinite(latitude) || latitude < -90 || latitude > 90 ||
      !Number.isFinite(longitude) || longitude < -180 || longitude > 180) {
    return json({ error: "Valid incident_id and coordinates are required" }, 400);
  }
  if (Number.isFinite(accuracy) && accuracy > 200) {
    return json({ accepted: false, reason: "low_location_accuracy" });
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: updated, error } = await admin.from("emergency_sessions")
    .update({
      latitude,
      longitude,
      accuracy_m: Number.isFinite(accuracy) ? accuracy : null,
    })
    .eq("id", incidentId)
    .eq("user_id", authData.user.id)
    .in("status", ["active", "responder_assigned"])
    .select("id, status")
    .maybeSingle();

  if (error || !updated) return json({ error: "Incident not found or no longer active" }, 404);

  const { error: historyError } = await admin.from("incident_location_history").insert({
    emergency_id: updated.id,
    actor_user_id: authData.user.id,
    location_type: "live_update",
    latitude,
    longitude,
    accuracy_m: Number.isFinite(accuracy) ? accuracy : null,
    captured_at: new Date().toISOString(),
  });
  if (historyError) {
    console.error("Could not append live incident location history", historyError.message);
    return json({
      accepted: true,
      history_recorded: false,
      incident_id: updated.id,
      status: updated.status,
      warning: "Live location updated, but the investigation location log could not be appended.",
    }, 202);
  }
  return json({
    accepted: true,
    history_recorded: true,
    incident_id: updated.id,
    status: updated.status,
  });
});
