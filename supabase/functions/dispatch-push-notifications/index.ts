import { createClient } from "npm:@supabase/supabase-js@2";

type ServiceAccount = { project_id: string; client_email: string; private_key: string; token_uri?: string };
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
});
let cachedAccessToken: string | null = null;
let cachedAccessTokenExpiresAt = 0;

const base64Url = (bytes: Uint8Array) => {
  let binary = "";
  for (let i = 0; i < bytes.length; i += 1) binary += String.fromCharCode(bytes[i]);
  return btoa(binary).replaceAll("=", "").replaceAll("+", "-").replaceAll("/", "_");
};
const encodeJson = (value: unknown) => base64Url(new TextEncoder().encode(JSON.stringify(value)));

function constantTimeEquals(expected: string, actual: string): boolean {
  if (expected.length !== actual.length) return false;
  let difference = 0;
  for (let index = 0; index < expected.length; index += 1) {
    difference |= expected.charCodeAt(index) ^ actual.charCodeAt(index);
  }
  return difference === 0;
}

async function getFcmAccessToken(serviceAccount: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedAccessToken && cachedAccessTokenExpiresAt > now + 120) return cachedAccessToken;
  const tokenUri = serviceAccount.token_uri ?? "https://oauth2.googleapis.com/token";
  const header = encodeJson({ alg: "RS256", typ: "JWT" });
  const claims = encodeJson({
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: tokenUri,
    iat: now,
    exp: now + 3600,
  });
  const unsignedJwt = header + "." + claims;
  const pem = serviceAccount.private_key
    .replaceAll("-----BEGIN PRIVATE KEY-----", "")
    .replaceAll("-----END PRIVATE KEY-----", "")
    .replaceAll("\r", "")
    .replaceAll("\n", "")
    .replaceAll(" ", "");
  const privateKeyBytes = Uint8Array.from(atob(pem), (char) => char.charCodeAt(0));
  const privateKey = await crypto.subtle.importKey(
    "pkcs8",
    privateKeyBytes.buffer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", privateKey, new TextEncoder().encode(unsignedJwt),
  ));
  const assertion = unsignedJwt + "." + base64Url(signature);
  const tokenResponse = await fetch(tokenUri, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const tokenBody = await tokenResponse.json().catch(() => ({}));
  if (!tokenResponse.ok || !tokenBody.access_token) {
    console.error("FCM OAuth token request failed", tokenResponse.status, tokenBody.error ?? "unknown_error");
    throw new Error("FCM authentication failed. Check the Firebase service-account secret.");
  }
  cachedAccessToken = String(tokenBody.access_token);
  cachedAccessTokenExpiresAt = now + Number(tokenBody.expires_in ?? 3600);
  return cachedAccessToken;
}

function getTitle(eventType: string, payload: Record<string, unknown>): string {
  if (typeof payload.title === "string" && payload.title.trim()) return payload.title.slice(0, 80);
  switch (eventType) {
    case "emergency_sos": return "HER-NET SOS alert";
    case "nearby_responder_offer": return "Emergency nearby";
    case "police_station_arrival": return "Police-station arrival";
    default: return "HER-NET safety update";
  }
}
function getBody(eventType: string, payload: Record<string, unknown>): string {
  if (typeof payload.message === "string" && payload.message.trim()) return payload.message.slice(0, 240);
  switch (eventType) {
    case "emergency_sos": return "A trusted contact has activated an emergency session. Open HER-NET for authorized updates.";
    case "nearby_responder_offer": return "An approved responder has received a nearby safety request.";
    case "police_station_arrival": return "A trusted contact has checked in at a police station.";
    default: return "Open HER-NET to review a safety update.";
  }
}
function safeData(eventType: string, payload: Record<string, unknown>): Record<string, string> {
  const data: Record<string, string> = { event_type: eventType };
  for (const key of ["incident_id", "station_name", "approximate_distance_m", "arrival_at"]) {
    const value = payload[key];
    if (typeof value === "string" || typeof value === "number") data[key] = String(value);
  }
  // Exact coordinates, phone numbers and case details are intentionally excluded.
  return data;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const url = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const authorization = req.headers.get("authorization") ?? "";
  const suppliedServiceKey = authorization.match(/^Bearer\s+(.+)$/i)?.[1]?.trim() ?? "";
  if (!serviceRoleKey || !suppliedServiceKey || !constantTimeEquals(serviceRoleKey, suppliedServiceKey)) {
    return json({ error: "Unauthorized" }, 401);
  }
  const rawServiceAccount = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON");
  if (!url || !rawServiceAccount) {
    return json({ error: "FCM dispatcher is not configured. Add FCM_SERVICE_ACCOUNT_JSON." }, 503);
  }
  let serviceAccount: ServiceAccount;
  try {
    serviceAccount = JSON.parse(rawServiceAccount) as ServiceAccount;
    if (!serviceAccount.client_email || !serviceAccount.private_key || !serviceAccount.project_id) throw new Error("Missing service-account fields");
  } catch {
    return json({ error: "FCM_SERVICE_ACCOUNT_JSON is not a valid Firebase service-account JSON file." }, 503);
  }
  const projectId = Deno.env.get("FCM_PROJECT_ID") ?? serviceAccount.project_id;
  if (projectId !== serviceAccount.project_id) return json({ error: "FCM_PROJECT_ID does not match the service-account project." }, 503);

  const requestBody = await req.json().catch(() => ({}));
  const outboxIds: string[] = Array.isArray(requestBody?.outbox_ids)
    ? requestBody.outbox_ids.filter((id: unknown): id is string => typeof id === "string" && id.length <= 36)
    : [];

  const admin = createClient(url, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });

  // Process explicitly supplied `outbox_ids`. If NONE are supplied, SWEEP any
  // stuck `queued` `fcm_push` rows (e.g. a previous dispatch failed or wasn't
  // called) so alerts cannot remain stuck forever. Only `queued` rows are
  // selected; already `sent`/`failed` rows are never re-sent. A sweep can be
  // triggered server-side on a schedule; `outbox_ids`-scoped calls still work.
  let query = admin.from("notification_outbox")
    .select("id, user_id, contact_id, event_type, payload, attempt_count")
    .eq("status", "queued").eq("channel", "fcm_push")
    .order("created_at", { ascending: true }).limit(50);
  if (outboxIds.length > 0) query = query.in("id", outboxIds);
  const { data: rows, error } = await query;
  if (error) return json({ error: "Could not read notification queue." }, 500);
  if (!rows?.length) return json({ processed: 0, accepted_by_fcm: 0, failed: 0, skipped: 0, sweep: outboxIds.length === 0 });

  let accessToken: string;
  try {
    accessToken = await getFcmAccessToken(serviceAccount);
  } catch (error) {
    console.error("FCM authentication unavailable", error);
    return json({ error: "FCM authentication failed; queued notifications were not sent." }, 503);
  }

  let accepted = 0;
  let failed = 0;
  let skipped = 0;
  for (const row of rows) {
    let recipientUserId = String(row.user_id);
    if (row.contact_id) {
      const { data: contact, error: contactError } = await admin.from("emergency_contacts")
        .select("contact_user_id").eq("id", row.contact_id).eq("user_id", row.user_id).maybeSingle();
      if (contactError || !contact?.contact_user_id) {
        skipped += 1;
        await admin.from("notification_outbox").update({
          status: "failed",
          attempt_count: Number(row.attempt_count ?? 0) + 1,
          last_error: "Trusted contact is not linked to a HER-NET account. FCM requires an installed, linked app account; SMS is separate.",
          provider_status: "no_linked_app_account", last_attempt_at: new Date().toISOString(),
        }).eq("id", row.id);
        continue;
      }
      recipientUserId = String(contact.contact_user_id);
    }

    const { data: devices, error: deviceError } = await admin.from("device_push_tokens")
      .select("token").eq("user_id", recipientUserId).eq("is_active", true);
    if (deviceError || !devices?.length) {
      failed += 1;
      await admin.from("notification_outbox").update({
        status: "failed",
        attempt_count: Number(row.attempt_count ?? 0) + 1,
        last_error: "No active FCM device is registered for this HER-NET account.",
        provider_status: "no_active_device", last_attempt_at: new Date().toISOString(),
      }).eq("id", row.id);
      continue;
    }

    const payload = (row.payload ?? {}) as Record<string, unknown>;
    const data = safeData(String(row.event_type), payload);
    let acceptedForRow = 0;
    let providerMessageId: string | null = null;
    let lastError: string | null = null;
    for (const device of devices) {
      const fcmResponse = await fetch("https://fcm.googleapis.com/v1/projects/" + projectId + "/messages:send", {
        method: "POST",
        headers: { Authorization: "Bearer " + accessToken, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            token: device.token,
            notification: { title: getTitle(String(row.event_type), payload), body: getBody(String(row.event_type), payload) },
            data,
            android: { priority: "HIGH", notification: { channel_id: "hernet_safety_alerts", sound: "default" } },
          },
        }),
      });
      const provider = await fcmResponse.json().catch(() => ({}));
      if (fcmResponse.ok && provider.name) {
        acceptedForRow += 1;
        providerMessageId ??= String(provider.name);
      } else {
        const fcmDetail = provider.error?.details?.find((detail: Record<string, unknown>) =>
          String(detail["@type"] ?? "").includes("FcmError"),
        );
        lastError = String(provider.error?.message ?? "FCM send failed").slice(0, 400);
        if (fcmDetail?.errorCode === "UNREGISTERED" || fcmDetail?.errorCode === "INVALID_ARGUMENT") {
          await admin.from("device_push_tokens").update({ is_active: false })
            .eq("user_id", recipientUserId).eq("token", device.token);
        }
      }
    }
    if (acceptedForRow > 0) {
      accepted += 1;
      await admin.from("notification_outbox").update({
        status: "sent", channel: "fcm_push", provider_message_id: providerMessageId,
        provider_status: "accepted_by_fcm", sent_at: new Date().toISOString(), last_attempt_at: new Date().toISOString(), last_error: null,
      }).eq("id", row.id);
    } else {
      failed += 1;
      await admin.from("notification_outbox").update({
        status: "failed", attempt_count: Number(row.attempt_count ?? 0) + 1,
        provider_status: "rejected_by_fcm", last_attempt_at: new Date().toISOString(), last_error: lastError ?? "FCM did not accept the message.",
      }).eq("id", row.id);
    }
  }
  return json({
    processed: rows.length, accepted_by_fcm: accepted, failed, skipped,
    delivery_note: "FCM acceptance is not proof that a device displayed or a person read the notification.",
  });
});

