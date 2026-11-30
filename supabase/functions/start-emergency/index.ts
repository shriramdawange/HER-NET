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
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(aLat)) * Math.cos(rad(bLat)) * Math.sin(dLng / 2) ** 2;
  return 6371000 * 2 * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
};
async function dispatchSmsQueue(url: string, anonKey: string, outboxIds: string[]) {
  if (outboxIds.length === 0) return { status: "no_recipients", accepted_by_twilio: 0 };
  const dispatchSecret = Deno.env.get("HER_NET_DISPATCH_SECRET");
  if (!dispatchSecret) {
    return {
      status: "not_configured",
      accepted_by_twilio: 0,
      queued: outboxIds.length,
      error: "HER_NET_DISPATCH_SECRET is not configured.",
    };
  }
  try {
    const response = await fetch(url + "/functions/v1/dispatch-notifications", {
      method: "POST",
      headers: {
        apikey: anonKey,
        "x-hernet-dispatch-secret": dispatchSecret,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ outbox_ids: outboxIds }),
    });
    const result = await response.json().catch(() => ({}));
    if (!response.ok) {
      const errorMessage = String(result.error ?? "SMS dispatcher returned " + response.status).slice(0, 400);
      console.error("SMS dispatcher returned", response.status, errorMessage);
      return {
        status: response.status === 503 ? "not_configured" : "queued_not_sent",
        accepted_by_twilio: 0,
        queued: outboxIds.length,
        error: errorMessage,
      };
    }
    return {
      status: "processed",
      accepted_by_twilio: Number(result.accepted_by_twilio ?? 0),
      failed: Number(result.failed ?? 0),
      queued: 0,
    };
  } catch (error) {
    const errorMessage = String(error).slice(0, 400);
    console.error("SMS dispatcher could not be reached", errorMessage);
    return {
      status: "queued_not_sent",
      accepted_by_twilio: 0,
      queued: outboxIds.length,
      error: errorMessage,
    };
  }
}

async function dispatchPushQueue(url: string, anonKey: string, serviceKey: string, outboxIds: string[]) {
  if (outboxIds.length === 0) return { status: "no_recipients", accepted_by_fcm: 0 };
  try {
    const response = await fetch(url + "/functions/v1/dispatch-push-notifications", {
      method: "POST",
      headers: { apikey: anonKey, "x-hernet-internal-key": serviceKey, "Content-Type": "application/json" },
      body: JSON.stringify({ outbox_ids: outboxIds }),
    });
    const result = await response.json().catch(() => ({}));
    if (!response.ok) {
      const errorMessage = String(result.error ?? "Push dispatcher returned " + response.status).slice(0, 400);
      console.error("Push dispatcher returned", response.status, errorMessage);
      return { status: "queued_not_sent", accepted_by_fcm: 0, error: errorMessage };
    }
    return {
      status: Number(result.accepted_by_fcm ?? 0) > 0 ? "accepted_by_fcm" : "processed_no_acceptance",
      accepted_by_fcm: Number(result.accepted_by_fcm ?? 0),
      failed: Number(result.failed ?? 0),
      skipped: Number(result.skipped ?? 0),
    };
  } catch (error) {
    const errorMessage = String(error).slice(0, 400);
    console.error("Push dispatcher could not be reached", errorMessage);
    return { status: "queued_not_sent", accepted_by_fcm: 0, error: errorMessage };
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json({ error: "Server is not configured" }, 500);
  const authorization = req.headers.get("Authorization") ?? "";
  const token = authorization.toLowerCase().startsWith("bearer ") ? authorization.slice(7).trim() : "";
  if (!token) return json({ error: "Authentication required" }, 401);
  const authClient = createClient(url, anonKey, { global: { headers: { Authorization: "Bearer " + token } } });
  const { data: authData, error: authError } = await authClient.auth.getUser(token);
  if (authError || !authData.user) return json({ error: "Invalid session" }, 401);
  const body = await req.json().catch(() => null);
  const latitude = Number(body?.latitude);
  const longitude = Number(body?.longitude);
  const accuracy = Number(body?.accuracy_m ?? 0);
  const trigger = String(body?.trigger ?? "manual_sos");
  if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90 || !Number.isFinite(longitude) || longitude < -180 || longitude > 180) {
    return json({ error: "Valid latitude and longitude are required" }, 400);
  }
  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const userId = authData.user.id;
  const { data: reporterProfile, error: reporterProfileError } = await admin.from("profiles")
    .select("display_name, phone_e164")
    .eq("id", userId)
    .maybeSingle();
  if (reporterProfileError) console.error("Could not load reporter profile for incident snapshot", reporterProfileError.message);
  const metadata = (authData.user.user_metadata ?? {}) as Record<string, unknown>;
  const profileName = reporterProfile?.display_name;
  const metadataName = typeof metadata.display_name === "string" ? metadata.display_name : null;
  const reporterName = profileName && profileName !== "HER-NET user"
    ? profileName
    : metadataName ?? profileName ?? "HER-NET user";
  const metadataPhone = typeof metadata.phone_e164 === "string" ? metadata.phone_e164 : null;
  const reporterPhone = reporterProfile?.phone_e164 ?? authData.user.phone ?? metadataPhone ?? null;
  const { data: incident, error: insertError } = await admin.from("emergency_sessions").insert({
    user_id: userId,
    reporter_name: reporterName,
    reporter_email: authData.user.email ?? null,
    reporter_phone: reporterPhone,
    latitude,
    longitude,
    accuracy_m: Number.isFinite(accuracy) ? accuracy : null,
    initial_latitude: latitude,
    initial_longitude: longitude,
    initial_accuracy_m: Number.isFinite(accuracy) ? accuracy : null,
    initial_location_captured_at: new Date().toISOString(),
    initial_location_source: "sos_activation",
    trigger_type: trigger.slice(0, 40),
  }).select("id, started_at, status").single();
  if (insertError || !incident) return json({ error: "Could not create emergency session" }, 500);
  await admin.from("incident_events").insert({ emergency_id: incident.id, actor_user_id: userId, event_type: "emergency_activated", details: { trigger } });
  const { error: initialLocationError } = await admin.from("incident_location_history").insert({
    emergency_id: incident.id,
    actor_user_id: userId,
    location_type: "sos_activation",
    latitude,
    longitude,
    accuracy_m: Number.isFinite(accuracy) ? accuracy : null,
    captured_at: incident.started_at,
  });
  if (initialLocationError) {
    console.error("Could not record SOS activation location history", initialLocationError.message);
  }

  const pushOutboxIds: string[] = [];
  const smsOutboxIds: string[] = [];
  const { data: contacts, error: contactsError } = await admin.from("emergency_contacts")
    .select("id, contact_user_id").eq("user_id", userId).eq("notify_on_sos", true);
  if (contactsError) console.error("Could not read SOS contacts", contactsError.message);
  const linkedContacts = (contacts ?? []).filter((contact) => Boolean(contact.contact_user_id));
  const phoneOnlyContacts = (contacts ?? []).filter((contact) => !contact.contact_user_id);

  if (linkedContacts.length) {
    const { data: familyRows, error: queueError } = await admin.from("notification_outbox").insert(linkedContacts.map((contact) => ({
      user_id: userId, contact_id: contact.id, event_type: "emergency_sos", channel: "fcm_push",
      payload: { title: "HER-NET SOS alert", incident_id: incident.id, message: reporterName + " has activated an emergency alert. Open HER-NET now to review." },
    }))).select("id");
    if (queueError) console.error("Could not queue family push alerts", queueError.message);
    if (familyRows) pushOutboxIds.push(...familyRows.map((row) => String(row.id)));
  }

  // Phone-only contacts cannot receive FCM. Queue them on a distinct SMS
  // channel so the Twilio worker never consumes FCM rows or vice versa.
  if (phoneOnlyContacts.length) {
    const { data: smsRows, error: smsQueueError } = await admin.from("notification_outbox").insert(phoneOnlyContacts.map((contact) => ({
      user_id: userId,
      contact_id: contact.id,
      event_type: "emergency_sos",
      channel: "twilio_sms",
      payload: {
        incident_id: incident.id,
        message: "HER-NET SOS ALERT: " + reporterName + " activated an emergency alert. Please contact them immediately. Open HER-NET for authorized updates. A police dispatch is not confirmed by this message.",
      },
    }))).select("id");
    if (smsQueueError) console.error("Could not queue phone-only contact SMS alerts", smsQueueError.message);
    if (smsRows) smsOutboxIds.push(...smsRows.map((row) => String(row.id)));
  }

  // Dispatch trusted-circle SOS alerts immediately after their queue insert.
  // Do not make family notifications wait for responder discovery and matching.
  const contactPushIds = [...pushOutboxIds];
  const contactPushDispatch = await dispatchPushQueue(url, anonKey, serviceKey, contactPushIds);
  pushOutboxIds.length = 0;
  if (contactPushDispatch.status === "queued_not_sent" && contactPushIds.length > 0) {
    const { error: contactDeliveryError } = await admin.from("notification_outbox").update({
      status: "failed",
      attempt_count: 1,
      provider_status: "dispatch_failed",
      last_attempt_at: new Date().toISOString(),
      last_error: String(contactPushDispatch.error ?? "Push dispatcher could not be reached").slice(0, 400),
    }).in("id", contactPushIds).eq("status", "queued");
    if (contactDeliveryError) console.error("Could not record contact push dispatch failure", contactDeliveryError.message);
  }

  // Responder availability is account-persistent, but a location must be
  // refreshed within the last 24 hours before it can be used for an SOS match.
  // This keeps opted-in responders eligible across app restarts without using
  // indefinitely stale coordinates.
  const availabilitySince = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
  const { data: presences, error: presenceError } = await admin
    .from("responder_presence")
    .select("user_id, last_latitude, last_longitude, updated_at")
    .eq("is_available", true)
    .gte("updated_at", availabilitySince)
    .not("last_latitude", "is", null)
    .not("last_longitude", "is", null)
    .limit(500);
  if (presenceError) console.error("Could not read responder availability", presenceError.message);

  const presenceRows = (presences ?? []).filter((presence) => presence.user_id !== userId);
  const candidateUserIds = [...new Set(presenceRows.map((presence) => String(presence.user_id)))];
  let approvedResponderIds = new Set<string>();
  let activeDeviceResponderIds = new Set<string>();
  if (candidateUserIds.length > 0) {
    // Batch approval and device checks. A serial query per responder made SOS
    // dispatch slow and could offer help to signed-out or uninstalled devices.
    const [{ data: approvals, error: approvalError }, { data: devices, error: deviceError }] =
      await Promise.all([
        admin
          .from("responder_verifications")
          .select("user_id")
          .in("user_id", candidateUserIds)
          .eq("status", "approved"),
        admin
          .from("device_push_tokens")
          .select("user_id")
          .in("user_id", candidateUserIds)
          .eq("is_active", true),
      ]);
    if (approvalError) {
      console.error("Could not verify responder approvals", approvalError.message);
    } else {
      approvedResponderIds = new Set((approvals ?? []).map((row) => String(row.user_id)));
    }
    if (deviceError) {
      console.error("Could not verify responder push devices", deviceError.message);
    } else {
      activeDeviceResponderIds = new Set((devices ?? []).map((row) => String(row.user_id)));
    }
  }

  const candidates: Array<{ user_id: string; meters: number }> = [];
  for (const presence of presenceRows) {
    const responderId = String(presence.user_id);
    if (!approvedResponderIds.has(responderId)) continue;
    if (!activeDeviceResponderIds.has(responderId)) continue;
    const meters = distanceMeters(latitude, longitude, presence.last_latitude, presence.last_longitude);
    if (meters <= 5000) candidates.push({ user_id: String(presence.user_id), meters });
  }
  candidates.sort((a, b) => a.meters - b.meters);
  let radius = 500;
  let selected = candidates.filter((candidate) => candidate.meters <= radius);
  if (selected.length < 3) { radius = 2000; selected = candidates.filter((candidate) => candidate.meters <= radius); }
  if (selected.length < 5) { radius = 5000; selected = candidates; }
  selected = selected.slice(0, 50);
  if (selected.length) {
    const { error: offerError } = await admin.from("responder_offers").insert(selected.map((candidate) => ({
      emergency_id: incident.id, responder_id: candidate.user_id, approximate_distance_m: Math.round(candidate.meters),
    })));
    if (offerError) {
      console.error("Responder offer insert failed", offerError.message);
    } else {
      const { data: responderRows, error: responderQueueError } = await admin.from("notification_outbox").insert(selected.map((candidate) => ({
        user_id: candidate.user_id, contact_id: null, event_type: "nearby_responder_offer", channel: "fcm_push",
        payload: { title: "Emergency nearby", incident_id: incident.id, approximate_distance_m: Math.round(candidate.meters), message: "An approved responder has received a nearby safety request. Open HER-NET to review." },
      }))).select("id");
      if (responderQueueError) console.error("Responder push queue insert failed", responderQueueError.message);
      if (responderRows) pushOutboxIds.push(...responderRows.map((row) => String(row.id)));
    }
  }
  const responderPushDispatch = await dispatchPushQueue(url, anonKey, serviceKey, pushOutboxIds);
  const pushAccepted = Number(contactPushDispatch.accepted_by_fcm ?? 0) +
    Number(responderPushDispatch.accepted_by_fcm ?? 0);
  const pushDispatch = {
    status: pushAccepted > 0
      ? "accepted_by_fcm"
      : contactPushDispatch.status === "queued_not_sent" || responderPushDispatch.status === "queued_not_sent"
      ? "queued_not_sent"
      : contactPushDispatch.status === "no_recipients" && responderPushDispatch.status === "no_recipients"
      ? "no_recipients"
      : "processed_no_acceptance",
    accepted_by_fcm: pushAccepted,
    failed: Number(contactPushDispatch.failed ?? 0) + Number(responderPushDispatch.failed ?? 0),
    skipped: Number(contactPushDispatch.skipped ?? 0) + Number(responderPushDispatch.skipped ?? 0),
    error: contactPushDispatch.error ?? responderPushDispatch.error ?? null,
  };
  const smsDispatch = await dispatchSmsQueue(url, anonKey, smsOutboxIds);
  if (pushDispatch.status === "queued_not_sent" && pushOutboxIds.length > 0) {
    const { error: deliveryUpdateError } = await admin.from("notification_outbox").update({
      status: "failed",
      attempt_count: 1,
      provider_status: "dispatch_failed",
      last_attempt_at: new Date().toISOString(),
      last_error: String(pushDispatch.error ?? "Push dispatcher could not be reached").slice(0, 400),
    }).in("id", pushOutboxIds).eq("status", "queued");
    if (deliveryUpdateError) console.error("Could not record push dispatch failure", deliveryUpdateError.message);
  }
  return json({
    incident_id: incident.id, status: incident.status, responders_offered: selected.length, responder_radius_m: radius,
    responder_offer_note: selected.length === 0
      ? "No different approved responder with a recent available location was found within 5 km."
      : null,
    available_responders_seen: presenceRows.length,
    approved_nearby_responders: candidates.length,
    responder_location_freshness_hours: 24,
    responder_notifications_queued: selected.length, contact_notifications_queued: linkedContacts.length,
    phone_only_contacts_notified_by_push: 0,
    phone_only_contacts_queued_for_sms: smsOutboxIds.length,
    phone_only_contacts_need_sms: Math.max(
      0,
      smsOutboxIds.length - Number(smsDispatch.accepted_by_twilio ?? 0),
    ),
    sms_dispatch: smsDispatch.status,
    sms_accepted_by_twilio: smsDispatch.accepted_by_twilio ?? 0,
    sms_dispatch_failed: smsDispatch.failed ?? 0,
    sms_dispatch_error: smsDispatch.error ?? null,
    push_dispatch: pushDispatch.status, push_accepted_by_fcm: pushDispatch.accepted_by_fcm,
    push_dispatch_failed: pushDispatch.failed ?? 0, push_dispatch_skipped: pushDispatch.skipped ?? 0,
    push_dispatch_error: pushDispatch.error ?? null,
    police_dispatch: "not_configured",
  }, 201);
});
