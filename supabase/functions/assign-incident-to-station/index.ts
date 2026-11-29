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
const isUuid = (value: string) => /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);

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

  const body = await req.json().catch(() => null);
  const incidentId = String(body?.incident_id ?? "");
  const stationId = String(body?.station_id ?? "");
  if (!isUuid(incidentId) || !isUuid(stationId)) {
    return json({ error: "Valid incident_id and station_id are required" }, 400);
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: membership, error: membershipError } = await admin
    .from("admin_memberships")
    .select("role, is_active")
    .eq("user_id", authData.user.id)
    .eq("is_active", true)
    .maybeSingle();
  if (membershipError) return json({ error: "Could not verify operator access" }, 500);
  if (membership?.role !== "super_admin") return json({ error: "Active super-admin access is required" }, 403);

  const { data: incident, error: incidentError } = await admin
    .from("emergency_sessions")
    .select("id, user_id, status")
    .eq("id", incidentId)
    .in("status", ["active", "responder_assigned"])
    .maybeSingle();
  if (incidentError) return json({ error: "Could not load the emergency session" }, 500);
  if (!incident) return json({ error: "Only an active emergency can be assigned" }, 409);

  const { data: station, error: stationError } = await admin
    .from("police_stations")
    .select("id, name, city, emergency_phone")
    .eq("id", stationId)
    .eq("is_active", true)
    .eq("is_verified", true)
    .maybeSingle();
  if (stationError) return json({ error: "Could not verify the police station" }, 500);
  if (!station) return json({ error: "Choose an active, verified police station" }, 400);

  const now = new Date().toISOString();
  const { data: assignment, error: assignmentError } = await admin
    .from("incident_assignments")
    .upsert({
      emergency_id: incident.id,
      station_id: station.id,
      assigned_by: authData.user.id,
      status: "assigned",
      assigned_at: now,
      acknowledged_at: null,
      resolved_at: null,
      updated_at: now,
    }, { onConflict: "emergency_id" })
    .select("id, status, assigned_at, acknowledged_at, resolved_at")
    .single();
  if (assignmentError || !assignment) {
    console.error("Police assignment failed", assignmentError?.message ?? "No assignment returned");
    return json({ error: "Could not save the police-station assignment" }, 500);
  }

  const { error: eventError } = await admin.from("incident_events").insert({
    emergency_id: incident.id,
    actor_user_id: authData.user.id,
    event_type: "police_station_assigned",
    details: { station_id: station.id, station_name: station.name },
  });
  if (eventError) console.error("Could not write station assignment event", eventError.message);

  // Notify the person who activated SOS and station members who have an
  // active HER-NET push device. Push payloads contain no incident coordinates.
  const { data: stationMembers, error: membersError } = await admin
    .from("admin_memberships")
    .select("user_id")
    .eq("station_id", station.id)
    .eq("is_active", true);
  if (membersError) {
    console.error("Could not resolve assigned-station members", membersError.message);
  }

  const stationMemberIds = [...new Set((stationMembers ?? [])
    .map((row) => String(row.user_id))
    .filter((id) => id !== incident.user_id))];
  let stationPushRecipientIds: string[] = [];
  if (stationMemberIds.length > 0) {
    const { data: memberDevices, error: deviceError } = await admin
      .from("device_push_tokens")
      .select("user_id")
      .in("user_id", stationMemberIds)
      .eq("is_active", true);
    if (deviceError) {
      console.error("Could not resolve station-member push devices", deviceError.message);
    } else {
      stationPushRecipientIds = [...new Set((memberDevices ?? []).map((row) => String(row.user_id)))];
    }
  }

  const notificationRows = [{
    user_id: incident.user_id,
    contact_id: null,
    event_type: "police_station_assignment",
    channel: "fcm_push",
    payload: {
      title: "Police station assigned",
      message: "Your active HER-NET incident has been assigned to " + station.name + ". Open HER-NET to see the assignment status.",
      incident_id: incident.id,
      station_name: station.name,
      recipient_type: "incident_owner",
    },
  }, ...stationPushRecipientIds.map((userId) => ({
    user_id: userId,
    contact_id: null,
    event_type: "police_station_assignment",
    channel: "fcm_push",
    payload: {
      title: "New incident assigned to your station",
      message: "A safety incident has been assigned to your police station. Open the HER-NET command center to review it.",
      incident_id: incident.id,
      station_name: station.name,
      recipient_type: "station_member",
    },
  }))];

  const { data: notifications, error: queueError } = await admin
    .from("notification_outbox")
    .insert(notificationRows)
    .select("id");

  let notificationDelivery = "not_queued";
  let notificationError: string | null = null;
  if (queueError || !notifications?.length) {
    console.error("Could not queue station assignment notifications", queueError?.message ?? "No outbox rows returned");
    notificationError = "Assignment was saved, but notification events could not be queued.";
  } else {
    const outboxIds = notifications.map((row) => String(row.id));
    try {
      const response = await fetch(url + "/functions/v1/dispatch-push-notifications", {
        method: "POST",
        headers: {
          apikey: anonKey,
          "x-hernet-internal-key": serviceKey,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ outbox_ids: outboxIds }),
      });
      const result = await response.json().catch(() => ({}));
      if (response.ok) {
        notificationDelivery = Number(result.accepted_by_fcm ?? 0) > 0
          ? "accepted_by_fcm"
          : "processed_no_acceptance";
        if (notificationDelivery === "processed_no_acceptance") {
          notificationError = "The assignment was saved, but FCM did not accept a recipient notification.";
        }
      } else {
        notificationDelivery = "queued_not_sent";
        notificationError = String(result.error ?? "Push dispatcher returned " + response.status).slice(0, 300);
        await admin.from("notification_outbox").update({
          status: "failed",
          attempt_count: 1,
          provider_status: "dispatch_failed",
          last_attempt_at: now,
          last_error: notificationError,
        }).in("id", outboxIds).eq("status", "queued");
      }
    } catch (error) {
      notificationDelivery = "queued_not_sent";
      notificationError = String(error).slice(0, 300);
      await admin.from("notification_outbox").update({
        status: "failed",
        attempt_count: 1,
        provider_status: "dispatch_failed",
        last_attempt_at: now,
        last_error: notificationError,
      }).in("id", outboxIds).eq("status", "queued");
    }
  }

  return json({
    assigned: true,
    incident_id: incident.id,
    assignment: {
      id: assignment.id,
      status: assignment.status,
      assigned_at: assignment.assigned_at,
      station_name: station.name,
      station_city: station.city,
      emergency_phone: station.emergency_phone,
    },
    notification_delivery: notificationDelivery,
    notification_error: notificationError,
    note: "Assignment is recorded in HER-NET. This response does not confirm that the station acknowledged or dispatched officers.",
  }, 200);
});
