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
  if (!/^[0-9a-f-]{36}$/i.test(incidentId)) return json({ error: "Valid incident_id is required" }, 400);
  const outcome = body?.outcome === "cancelled" ? "cancelled" : "resolved";

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: updated, error } = await admin.from("emergency_sessions")
    .update({ status: outcome, ended_at: new Date().toISOString() })
    .eq("id", incidentId)
    .eq("user_id", authData.user.id)
    .in("status", ["active", "responder_assigned"])
    .select("id, status, ended_at")
    .maybeSingle();
  if (error || !updated) return json({ error: "Incident not found or already closed" }, 404);

  await admin.from("incident_location_access").update({ status: "revoked", decided_at: new Date().toISOString() })
    .eq("emergency_id", incidentId).in("status", ["pending", "approved"]);

  await admin.from("incident_events").insert({
    emergency_id: incidentId,
    actor_user_id: authData.user.id,
    event_type: outcome === "resolved" ? "user_marked_safe" : "emergency_cancelled",
    details: {},
  });
  return json({ closed: true, incident_id: updated.id, status: updated.status, ended_at: updated.ended_at });
});
