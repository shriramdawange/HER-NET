import { createClient } from "npm:@supabase/supabase-js@2";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

Deno.serve(async (req) => {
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
  const offerId = String(body?.offer_id ?? "");
  if (!/^[0-9a-f-]{36}$/i.test(offerId)) return json({ error: "Valid offer_id is required" }, 400);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const responderId = authData.user.id;
  const { data: offer, error: offerError } = await admin.from("responder_offers")
    .select("id, emergency_id, status, expires_at")
    .eq("id", offerId)
    .eq("responder_id", responderId)
    .maybeSingle();
  if (offerError) return json({ error: "Could not load this responder offer" }, 500);
  if (!offer) return json({ error: "This offer does not belong to your account or no longer exists." }, 404);

  // Make retries safe: if the first accept succeeded but the client lost its
  // response, return the existing assignment instead of a misleading 409.
  if (offer.status === "accepted") {
    const { data: acceptedIncident } = await admin.from("emergency_sessions")
      .select("id, status")
      .eq("id", offer.emergency_id)
      .eq("status", "responder_assigned")
      .maybeSingle();
    if (acceptedIncident) {
      return json({ incident: acceptedIncident, already_accepted: true });
    }
    return json({ error: "This offer was already handled and is no longer active." }, 409);
  }

  if (offer.status !== "pending") {
    return json({ error: "This responder offer was already handled." }, 409);
  }

  const now = new Date();
  const nowIso = now.toISOString();
  if (new Date(offer.expires_at).getTime() <= now.getTime()) {
    await admin.from("responder_offers")
      .update({ status: "expired" })
      .eq("id", offer.id)
      .eq("status", "pending");
    return json({ error: "This offer expired. Refresh your requests to see current emergencies." }, 410);
  }

  // Atomically claim only an active incident. Concurrent responders cannot
  // both win this conditional update.
  const { data: claimed, error: claimError } = await admin.from("emergency_sessions")
    .update({ status: "responder_assigned" })
    .eq("id", offer.emergency_id)
    .eq("status", "active")
    .select("id, user_id, status")
    .maybeSingle();
  if (claimError) return json({ error: "Could not accept this responder offer. Please retry." }, 500);
  if (!claimed) {
    await admin.from("responder_offers")
      .update({ status: "expired" })
      .eq("id", offer.id)
      .eq("status", "pending");
    return json({ error: "Another responder has already accepted this emergency, or it has been closed." }, 409);
  }

  const { data: accepted, error: acceptError } = await admin.from("responder_offers")
    .update({ status: "accepted", accepted_at: nowIso })
    .eq("id", offer.id)
    .eq("status", "pending")
    .gt("expires_at", nowIso)
    .select("id")
    .maybeSingle();

  if (acceptError || !accepted) {
    // This request made the claim; restore it only if no accepted offer was
    // recorded for the incident in the meantime.
    const { data: otherAccepted } = await admin.from("responder_offers")
      .select("id")
      .eq("emergency_id", offer.emergency_id)
      .eq("status", "accepted")
      .limit(1);
    if (!otherAccepted?.length) {
      await admin.from("emergency_sessions")
        .update({ status: "active" })
        .eq("id", claimed.id)
        .eq("status", "responder_assigned");
    }
    return json({ error: "This offer expired while you were accepting it. Refresh your requests." }, 409);
  }

  const { error: eventError } = await admin.from("incident_events").insert({
    emergency_id: claimed.id,
    actor_user_id: responderId,
    event_type: "responder_accepted",
    details: { offer_id: offerId },
  });
  if (eventError) console.error("Could not append responder acceptance event", eventError.message);

  return json({ incident: { id: claimed.id, status: claimed.status }, already_accepted: false });
});
