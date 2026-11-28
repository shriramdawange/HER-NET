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
  const auth = createClient(url, anonKey, { global: { headers: { Authorization: `Bearer ${token}` } } });
  const { data: authData, error: authError } = await auth.auth.getUser(token);
  if (authError || !authData.user) return json({ error: "Invalid session" }, 401);

  const body = await req.json().catch(() => null);
  const offerId = String(body?.offer_id ?? "");
  if (!/^[0-9a-f-]{36}$/i.test(offerId)) return json({ error: "Valid offer_id is required" }, 400);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const responderId = authData.user.id;
  const { data: verification } = await admin.from("responder_verifications")
    .select("status").eq("user_id", responderId).maybeSingle();
  if (verification?.status !== "approved") return json({ error: "Responder verification is required" }, 403);

  const { data: offer } = await admin.from("responder_offers")
    .select("id, emergency_id, status, expires_at")
    .eq("id", offerId).eq("responder_id", responderId).maybeSingle();
  if (!offer) return json({ error: "Offer not found" }, 404);
  if (offer.status !== "pending" || new Date(offer.expires_at).getTime() < Date.now()) {
    return json({ error: "This offer has expired or was already handled" }, 409);
  }

  const { data: incident } = await admin.from("emergency_sessions")
    .select("id, latitude, longitude, accuracy_m, status")
    .eq("id", offer.emergency_id).maybeSingle();
  if (!incident || incident.status !== "active") return json({ error: "Emergency is no longer active" }, 409);

  const { data: updated, error: updateError } = await admin.from("responder_offers")
    .update({ status: "accepted", accepted_at: new Date().toISOString() })
    .eq("id", offerId).eq("responder_id", responderId).eq("status", "pending")
    .select("id").maybeSingle();
  if (updateError || !updated) return json({ error: "Another responder has already accepted this offer" }, 409);

  await admin.from("emergency_sessions").update({ status: "responder_assigned" }).eq("id", incident.id);
  await admin.from("incident_events").insert({
    emergency_id: incident.id,
    actor_user_id: responderId,
    event_type: "responder_accepted",
    details: { offer_id: offerId },
  });

  // Exact location is returned only to the verified user who owns this accepted offer.
  return json({
    accepted: true,
    incident: {
      id: incident.id,
      latitude: incident.latitude,
      longitude: incident.longitude,
      accuracy_m: incident.accuracy_m,
    },
  });
});
