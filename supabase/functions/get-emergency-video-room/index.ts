import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json({ error: "Server is not configured" }, 500);

  const authHeader = req.headers.get("Authorization") ?? "";
  const token = authHeader.toLowerCase().startsWith("bearer ") ? authHeader.slice(7).trim() : "";
  if (!token) return json({ error: "Authentication required" }, 401);

  const authClient = createClient(url, anonKey, {
    global: { headers: { Authorization: "Bearer " + token } },
  });
  const { data: authData, error: authError } = await authClient.auth.getUser(token);
  if (authError || !authData.user) return json({ error: "Invalid session" }, 401);

  const body = await req.json().catch(() => null);
  const incidentId = typeof body?.incident_id === "string" ? body.incident_id.trim() : "";
  if (!/^[0-9a-f-]{36}$/i.test(incidentId)) return json({ error: "A valid incident ID is required" }, 400);

  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: incident, error: incidentError } = await admin
    .from("emergency_sessions")
    .select("id,user_id,status")
    .eq("id", incidentId)
    .maybeSingle();
  if (incidentError) {
    console.error("Video room incident lookup failed", incidentError.message);
    return json({ error: "Could not verify this incident" }, 500);
  }
  if (!incident || !["active", "responder_assigned"].includes(String(incident.status))) {
    return json({ error: "This emergency session is no longer active" }, 410);
  }

  const userId = authData.user.id;
  let authorized = incident.user_id === userId;

  if (!authorized) {
    const { data: trustedContact, error: contactError } = await admin
      .from("emergency_contacts")
      .select("id")
      .eq("user_id", incident.user_id)
      .eq("contact_user_id", userId)
      .eq("notify_on_sos", true)
      .maybeSingle();
    if (contactError) {
      console.error("Video room trusted-contact lookup failed", contactError.message);
      return json({ error: "Could not verify trusted-contact access" }, 500);
    }
    authorized = Boolean(trustedContact);
  }

  if (!authorized) {
    const { data: acceptedOffer, error: offerError } = await admin
      .from("responder_offers")
      .select("id")
      .eq("emergency_id", incident.id)
      .eq("responder_id", userId)
      .eq("status", "accepted")
      .maybeSingle();
    if (offerError) {
      console.error("Video room responder lookup failed", offerError.message);
      return json({ error: "Could not verify responder access" }, 500);
    }
    authorized = Boolean(acceptedOffer);
  }

  if (!authorized) return json({ error: "You are not authorized to join this emergency call" }, 403);

  // Derive a high-entropy room name with a server-only HMAC key. The incident
  // UUID alone must not let a person guess the public Jitsi room.
  const hmacKey = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(serviceKey),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "HMAC",
    hmacKey,
    new TextEncoder().encode(incident.id),
  );
  const roomToken = Array.from(new Uint8Array(signature))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("")
    .slice(0, 40);

  return json({
    incident_id: incident.id,
    room_name: "hernet-" + roomToken,
    provider: "meet.jit.si",
    recording_enabled: false,
  });
});
