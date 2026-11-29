import { createClient } from "npm:@supabase/supabase-js@2";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

function constantTimeEquals(expected: string, actual: string): boolean {
  if (expected.length !== actual.length) return false;
  let difference = 0;
  for (let index = 0; index < expected.length; index += 1) {
    difference |= expected.charCodeAt(index) ^ actual.charCodeAt(index);
  }
  return difference === 0;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const dispatchSecret = Deno.env.get("HER_NET_DISPATCH_SECRET") ?? "";
  const suppliedSecret = req.headers.get("x-hernet-dispatch-secret") ?? "";
  if (!dispatchSecret || !constantTimeEquals(dispatchSecret, suppliedSecret)) {
    return json({ error: "Unauthorized" }, 401);
  }

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const accountSid = Deno.env.get("TWILIO_ACCOUNT_SID");
  const authToken = Deno.env.get("TWILIO_AUTH_TOKEN");
  const fromNumber = Deno.env.get("TWILIO_FROM_NUMBER");
  if (!url || !serviceKey || !accountSid || !authToken || !fromNumber) {
    return json({
      error: "SMS is not configured. Add TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN, TWILIO_FROM_NUMBER and HER_NET_DISPATCH_SECRET.",
    }, 503);
  }

  const body = await req.json().catch(() => ({}));
  const outboxIds: string[] = Array.isArray(body?.outbox_ids)
    ? body.outbox_ids.filter((id: unknown): id is string =>
      typeof id === "string" && /^[0-9a-f-]{36}$/i.test(id))
    : [];
  if (outboxIds.length === 0) return json({ processed: 0, accepted_by_twilio: 0, failed: 0 });

  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: rows, error } = await admin.from("notification_outbox")
    .select("id, event_type, payload, attempt_count, emergency_contacts(phone_e164)")
    .eq("status", "queued")
    .eq("channel", "twilio_sms")
    .in("id", outboxIds)
    .order("created_at", { ascending: true })
    .limit(50);
  if (error) return json({ error: "Could not read the SMS notification queue." }, 500);

  let accepted = 0;
  let failed = 0;
  for (const row of rows ?? []) {
    const contact = row.emergency_contacts as { phone_e164?: string } | null;
    const to = contact?.phone_e164;
    const payload = (row.payload ?? {}) as { message?: string };
    const message = String(payload.message ?? "A HER-NET safety alert needs your attention.")
      .slice(0, 1500);

    if (!to) {
      failed += 1;
      await admin.from("notification_outbox").update({
        status: "failed",
        attempt_count: Number(row.attempt_count ?? 0) + 1,
        provider_status: "missing_contact_phone",
        last_error: "Contact has no phone number.",
        last_attempt_at: new Date().toISOString(),
      }).eq("id", row.id).eq("status", "queued");
      continue;
    }

    try {
      const form = new URLSearchParams({ From: fromNumber, To: to, Body: message });
      const authHeader = "Basic " + btoa(accountSid + ":" + authToken);
      const response = await fetch(
        "https://api.twilio.com/2010-04-01/Accounts/" + accountSid + "/Messages.json",
        {
          method: "POST",
          headers: {
            Authorization: authHeader,
            "Content-Type": "application/x-www-form-urlencoded",
          },
          body: form,
        },
      );
      const provider = await response.json().catch(() => ({}));
      if (response.ok && provider.sid) {
        accepted += 1;
        await admin.from("notification_outbox").update({
          status: "sent",
          channel: "twilio_sms",
          provider_message_id: String(provider.sid),
          provider_status: String(provider.status ?? "accepted"),
          last_error: null,
          last_attempt_at: new Date().toISOString(),
          sent_at: new Date().toISOString(),
        }).eq("id", row.id).eq("status", "queued");
      } else {
        failed += 1;
        const attempts = Number(row.attempt_count ?? 0) + 1;
        await admin.from("notification_outbox").update({
          status: attempts >= 5 ? "failed" : "queued",
          channel: "twilio_sms",
          attempt_count: attempts,
          provider_status: "rejected_by_twilio",
          last_attempt_at: new Date().toISOString(),
          last_error: String(provider.message ?? "Twilio request failed").slice(0, 400),
        }).eq("id", row.id).eq("status", "queued");
      }
    } catch (error) {
      failed += 1;
      const attempts = Number(row.attempt_count ?? 0) + 1;
      await admin.from("notification_outbox").update({
        status: attempts >= 5 ? "failed" : "queued",
        channel: "twilio_sms",
        attempt_count: attempts,
        provider_status: "twilio_request_error",
        last_attempt_at: new Date().toISOString(),
        last_error: String(error).slice(0, 400),
      }).eq("id", row.id).eq("status", "queued");
    }
  }

  return json({
    processed: (rows ?? []).length,
    accepted_by_twilio: accepted,
    failed,
    delivery_note: "Twilio acceptance is not proof that a recipient handset received or read the SMS.",
  });
});
