import { createClient } from "npm:@supabase/supabase-js@2";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  // This function has JWT verification disabled in config because it is a server-to-server worker.
  // It is protected by a separate random secret and must never be called from the mobile app.
  const dispatchSecret = Deno.env.get("HER_NET_DISPATCH_SECRET");
  if (!dispatchSecret || req.headers.get("x-hernet-dispatch-secret") !== dispatchSecret) {
    return json({ error: "Unauthorized" }, 401);
  }

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const accountSid = Deno.env.get("TWILIO_ACCOUNT_SID");
  const authToken = Deno.env.get("TWILIO_AUTH_TOKEN");
  const fromNumber = Deno.env.get("TWILIO_FROM_NUMBER");
  if (!url || !serviceKey || !accountSid || !authToken || !fromNumber) {
    return json({ error: "Dispatcher is not configured. Set Twilio credentials and HER_NET_DISPATCH_SECRET." }, 503);
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: rows, error } = await admin.from("notification_outbox")
    .select("id, event_type, payload, attempt_count, emergency_contacts(phone_e164)")
    .eq("status", "queued")
    // Only process SMS-channel rows; never steal `fcm_push` rows owned by the FCM dispatcher.
    .not("channel", "eq", "fcm_push")
    .order("created_at", { ascending: true })
    .limit(20);
  if (error) return json({ error: "Could not read notification queue" }, 500);

  let accepted = 0;
  let failed = 0;
  for (const row of rows ?? []) {
    const contact = row.emergency_contacts as { phone_e164?: string } | null;
    const to = contact?.phone_e164;
    const payload = row.payload as { message?: string; station_name?: string };
    const message = String(payload?.message ?? "You have a new HER-NET safety notification.").slice(0, 1500);
    if (!to) {
      failed++;
      await admin.from("notification_outbox").update({
        status: "failed",
        attempt_count: (row.attempt_count ?? 0) + 1,
        last_error: "Contact has no phone number",
      }).eq("id", row.id);
      continue;
    }

    const form = new URLSearchParams({ From: fromNumber, To: to, Body: message });
    const authHeader = "Basic " + btoa(accountSid + ":" + authToken);
    const response = await fetch(
      `https://api.twilio.com/2010-04-01/Accounts/${accountSid}/Messages.json`,
      { method: "POST", headers: { Authorization: authHeader, "Content-Type": "application/x-www-form-urlencoded" }, body: form },
    );
    const provider = await response.json().catch(() => ({}));
    if (response.ok && provider.sid) {
      accepted++;
      await admin.from("notification_outbox").update({
        status: "sent",
        channel: "twilio_sms",
        provider_message_id: provider.sid,
        provider_status: provider.status ?? "accepted",
        last_error: null,
      }).eq("id", row.id);
    } else {
      failed++;
      const attempts = (row.attempt_count ?? 0) + 1;
      await admin.from("notification_outbox").update({
        status: attempts >= 5 ? "failed" : "queued",
        attempt_count: attempts,
        channel: "twilio_sms",
        last_error: String(provider.message ?? "Twilio request failed").slice(0, 500),
      }).eq("id", row.id);
    }
  }
  return json({ processed: (rows ?? []).length, accepted_by_provider: accepted, failed });
});
