'use client';

import dynamic from "next/dynamic";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { createClient } from "@/lib/supabase/client";
import type { Incident, PoliceStation, AdminRole } from "./types";

const IncidentMap = dynamic(() => import("./incident-map"), {
  ssr: false,
  loading: () => <div className="empty-state">Loading live incident map…</div>,
});

type Props = { role: AdminRole; stationId: string | null };

type TimelineEvent = {
  id: string;
  event_type: string;
  created_at: string;
  actor_user_id: string | null;
  actor_name: string | null;
  details: Record<string, unknown>;
};

type LocationHistoryRow = {
  id: string;
  location_type: "sos_activation" | "live_update";
  latitude: number;
  longitude: number;
  accuracy_m: number | null;
  captured_at: string;
};

type DeliveryRow = {
  outbox_id: string;
  incident_id: string;
  event_type: string;
  channel: string;
  delivery_status: string;
  provider_status: string | null;
  attempt_count: number;
  last_error: string | null;
  created_at: string;
  sent_at: string | null;
  acknowledged_at: string | null;
};

const timeAgo = (value: string) => {
  const seconds = Math.max(0, Math.floor((Date.now() - new Date(value).getTime()) / 1000));
  if (seconds < 60) return seconds + " sec ago";
  if (seconds < 3600) return Math.floor(seconds / 60) + " min ago";
  if (seconds < 86400) return Math.floor(seconds / 3600) + " hr ago";
  return Math.floor(seconds / 86400) + " days ago";
};

const shortId = (id: string) => id.slice(0,8).toUpperCase();

export function LiveCommandCenter({ role }: Props) {
  const supabase = useMemo(() => createClient(), []);
  const [incidents,setIncidents] = useState<Incident[]>([]);
  const [stations,setStations] = useState<PoliceStation[]>([]);
  const [timeline,setTimeline] = useState<TimelineEvent[]>([]);
  const [locationHistory,setLocationHistory] = useState<LocationHistoryRow[]>([]);
  const [deliveryRows,setDeliveryRows] = useState<DeliveryRow[]>([]);
  const [deliveryError,setDeliveryError] = useState<string | null>(null);
  const [reportBusy,setReportBusy] = useState(false);
  const [reportPreview,setReportPreview] = useState<string | null>(null);
  const [desktopPermission,setDesktopPermission] = useState<NotificationPermission>("default");
  const knownActiveIncidentIds = useRef<Set<string> | null>(null);
  const [selectedId,setSelectedId] = useState<string | null>(null);
  const [filter,setFilter] = useState("all");
  const [stationChoice,setStationChoice] = useState("");
  const [loading,setLoading] = useState(true);
  const [error,setError] = useState<string | null>(null);
  const [connected,setConnected] = useState(false);
  const [busy,setBusy] = useState(false);
  const [notice,setNotice] = useState<string | null>(null);

  const refresh = useCallback(async () => {
    const { data: sessions, error: sessionError } = await supabase
      .from("emergency_sessions")
      .select("id,user_id,status,trigger_type,latitude,longitude,accuracy_m,started_at,ended_at,reporter_name,reporter_email,reporter_phone,initial_latitude,initial_longitude,initial_accuracy_m,initial_location_captured_at,initial_location_source")
      .order("started_at", { ascending: false })
      .limit(80);

    if (sessionError) throw sessionError;

    const rows = sessions ?? [];
    const incidentIds = rows.map((row) => row.id);
    const userIds = [...new Set(rows.map((row) => row.user_id))];

    const [assignmentResult,profileResult,offerResult,stationResult] = await Promise.all([
      incidentIds.length
        ? supabase.from("incident_assignments")
            .select("id,emergency_id,station_id,status,assigned_at,police_stations(name,city)")
            .in("emergency_id", incidentIds)
        : Promise.resolve({ data: [], error: null }),
      userIds.length
        ? supabase.from("profiles").select("id,display_name").in("id", userIds)
        : Promise.resolve({ data: [], error: null }),
      incidentIds.length
        ? supabase.from("responder_offers").select("emergency_id,status").in("emergency_id", incidentIds)
        : Promise.resolve({ data: [], error: null }),
      supabase.from("police_stations").select("id,name,city,region,latitude,longitude").eq("is_active", true).eq("is_verified", true).order("name"),
    ]);

    if (assignmentResult.error) throw assignmentResult.error;
    if (profileResult.error) throw profileResult.error;
    if (offerResult.error) throw offerResult.error;
    if (stationResult.error) throw stationResult.error;

    type AssignmentRow = NonNullable<Incident["assignment"]> & {
      emergency_id: string;
      police_stations?: { name?: string; city?: string } | null;
    };
    const assignmentByIncident = new Map<string, AssignmentRow>();
    for (const assignment of assignmentResult.data ?? []) {
      assignmentByIncident.set(assignment.emergency_id, assignment as unknown as AssignmentRow);
    }
    const profileByUser = new Map<string, string>();
    for (const profile of profileResult.data ?? []) {
      profileByUser.set(profile.id, profile.display_name || "HER-NET user");
    }
    const offersByIncident = new Map<string, {total:number;accepted:number}>();
    for (const offer of offerResult.data ?? []) {
      const current = offersByIncident.get(offer.emergency_id) ?? {total:0,accepted:0};
      current.total += 1;
      if (offer.status === "accepted") current.accepted += 1;
      offersByIncident.set(offer.emergency_id,current);
    }

    const mapped: Incident[] = rows.map((row) => {
      const assignment = assignmentByIncident.get(row.id);
      const station = assignment?.police_stations as {name?:string;city?:string} | null;
      const offers = offersByIncident.get(row.id) ?? {total:0,accepted:0};
      return {
        ...row,
        profileName: row.reporter_name || profileByUser.get(row.user_id) || "HER-NET user",
        assignment: assignment ? {
          id: assignment.id,
          station_id: assignment.station_id,
          station_name: station?.name ?? "Assigned station",
          status: assignment.status,
          assigned_at: assignment.assigned_at,
        } : undefined,
        offers: offers.total,
        respondersAccepted: offers.accepted,
      };
    });

    const activeIds = new Set(mapped
      .filter((incident) => ["active","responder_assigned"].includes(incident.status))
      .map((incident) => incident.id));
    const previouslyKnown = knownActiveIncidentIds.current;
    if (previouslyKnown && typeof window !== "undefined" && "Notification" in window && Notification.permission === "granted") {
      const newlyActive = mapped.filter((incident) => activeIds.has(incident.id) && !previouslyKnown.has(incident.id));
      if (newlyActive.length > 0) {
        const firstIncidentId = newlyActive[0].id;
        const alert = new Notification("HER-NET — Active emergency", {
          body: newlyActive.length === 1
            ? "A new safety request needs operator review. Open the operations console."
            : `${newlyActive.length} new safety requests need operator review. Open the operations console.`,
          tag: "hernet-emergency-" + newlyActive.map((incident) => incident.id).join("-"),
          requireInteraction: true,
        });
        alert.onclick = () => {
          window.focus();
          setFilter("new");
          setSelectedId(firstIncidentId);
          alert.close();
        };
      }
    }
    knownActiveIncidentIds.current = activeIds;

    setIncidents(mapped);
    setStations((stationResult.data ?? []) as PoliceStation[]);
    setSelectedId((current) => current && mapped.some((item) => item.id === current)
      ? current
      : mapped[0]?.id ?? null);

    const deliveryResult = await supabase.rpc("admin_notification_delivery_feed", { p_limit: 30 });
    if (deliveryResult.error) {
      setDeliveryError(deliveryResult.error.message);
    } else {
      setDeliveryError(null);
      setDeliveryRows((deliveryResult.data ?? []) as DeliveryRow[]);
    }
  },[supabase]);


  useEffect(() => {
    if (typeof window !== "undefined" && "Notification" in window) {
      setDesktopPermission(Notification.permission);
    }
  }, []);

  useEffect(() => {
    let alive = true;
    const load = async () => {
      try {
        await refresh();
        if (alive) setError(null);
      } catch (e) {
        if (alive) setError(e instanceof Error ? e.message : "Could not load incident data.");
      } finally {
        if (alive) setLoading(false);
      }
    };
    void load();

    const pollTimer = setInterval(() => { void load(); }, 15000);
    let refreshTimer: ReturnType<typeof setTimeout> | undefined;
    const scheduleRefresh = () => {
      if (refreshTimer) clearTimeout(refreshTimer);
      refreshTimer = setTimeout(() => { void load(); }, 250);
    };
    const channel = supabase.channel("hernet-police-command-live")
      .on("postgres_changes",{event:"*",schema:"public",table:"emergency_sessions"},scheduleRefresh)
      .on("postgres_changes",{event:"*",schema:"public",table:"incident_assignments"},scheduleRefresh)
      .on("postgres_changes",{event:"*",schema:"public",table:"incident_events"},scheduleRefresh)
      .on("postgres_changes",{event:"*",schema:"public",table:"responder_offers"},scheduleRefresh)
      .subscribe((status) => {
        if (!alive) return;
        setConnected(status === "SUBSCRIBED");
        if (status === "CHANNEL_ERROR" || status === "TIMED_OUT" || status === "CLOSED") {
          setError("Realtime is unavailable. The incident queue will continue refreshing every 15 seconds.");
        }
      });

    return () => {
      alive = false;
      if (refreshTimer) clearTimeout(refreshTimer);
      clearInterval(pollTimer);
      void supabase.removeChannel(channel);
    };
  },[refresh,supabase]);

  useEffect(() => {
    let cancelled = false;
    async function run() {
      if (!selectedId) {
        if (!cancelled) {
          setTimeline([]);
          setLocationHistory([]);
        }
        return;
      }
      const { data, error } = await supabase
        .from("incident_investigation_snapshots")
        .select("report_json")
        .eq("emergency_id", selectedId)
        .single();
      if (cancelled) return;
      if (error || !data?.report_json) {
        setTimeline([]);
        setLocationHistory([]);
        return;
      }
      const report = data.report_json as {
        timeline?: unknown;
        location_history?: unknown;
      };
      setTimeline(
        Array.isArray(report.timeline)
          ? (report.timeline as TimelineEvent[])
          : [],
      );
      setLocationHistory(
        Array.isArray(report.location_history)
          ? (report.location_history as LocationHistoryRow[])
          : [],
      );
    }
    void run();
    return () => { cancelled = true; };
  },[selectedId, supabase]);

  const selected = incidents.find((incident) => incident.id === selectedId) ?? null;
  const activeIncidents = incidents.filter((incident) => ["active","responder_assigned"].includes(incident.status));
  // Keep the selected resolved session on the map for investigation while all
  // active sessions remain visible for live operations.
  const mapIncidents = selected && !activeIncidents.some((incident) => incident.id === selected.id)
    ? [...activeIncidents, selected]
    : activeIncidents;
  // Separate lifecycle buckets. `new` = active with no assignment; `acknowledged`/`assigned`
  // track `incident_assignments.status`; `resolved` = emergency resolved/cancelled OR assignment resolved/cancelled.
  const isActive = (i: Incident) => i.status === "active" || i.status === "responder_assigned";
  const isNew = (i: Incident) => isActive(i) && !i.assignment;
  const isAcknowledged = (i: Incident) => i.assignment?.status === "acknowledged";
  const isAssigned = (i: Incident) => i.assignment?.status === "assigned";
  const isResolved = (i: Incident) =>
    i.status === "resolved" || i.status === "cancelled" ||
    i.assignment?.status === "resolved" || i.assignment?.status === "cancelled";
  const counts = {
    new: incidents.filter(isNew).length,
    acknowledged: incidents.filter(isAcknowledged).length,
    assigned: incidents.filter(isAssigned).length,
    resolved: incidents.filter(isResolved).length,
  };
  const filtered = incidents
    .filter((incident) => {
      if (filter === "new") return isNew(incident);
      if (filter === "acknowledged") return isAcknowledged(incident);
      if (filter === "assigned") return isAssigned(incident);
      if (filter === "resolved") return isResolved(incident);
      return true;
    })
    // Active emergencies impossible to miss: surface them first.
    .sort((a, b) => Number(isActive(b)) - Number(isActive(a)));
  const resolvedToday = incidents.filter((incident) =>
    incident.status === "resolved" && new Date(incident.ended_at ?? incident.started_at).toDateString() === new Date().toDateString()
  ).length;
  const responderCount = incidents.reduce((sum,incident) => sum + incident.respondersAccepted,0);

  const assign = async (incident: Incident) => {
    if (role !== "super_admin" || !stationChoice) return;
    setBusy(true);
    setNotice(null);
    try {
      const { data, error: assignError } = await supabase.functions.invoke(
        "assign-incident-to-station",
        { body: { incident_id: incident.id, station_id: stationChoice } },
      );
      if (assignError) throw assignError;
      if (data?.error) throw new Error(String(data.error));
      const delivery = data?.notification_delivery;
      setNotice(
        delivery === "accepted_by_fcm"
          ? "Incident assigned. The recipient device accepted the station-assignment push."
          : "Incident assigned. The recipient app will refresh its assignment status; push delivery is not confirmed.",
      );
      await refresh();
    } catch (e) {
      setNotice(e instanceof Error ? e.message : "Could not assign incident.");
    } finally {
      setBusy(false);
    }
  };

  const updateAssignment = async (incident: Incident, nextStatus: "acknowledged" | "resolved") => {
    if (!incident.assignment) return;
    setBusy(true);
    setNotice(null);
    const now = new Date().toISOString();
    const patch: Record<string,string> = { status: nextStatus, updated_at: now };
    if (nextStatus === "acknowledged") patch.acknowledged_at = now;
    if (nextStatus === "resolved") patch.resolved_at = now;
    try {
      const { error: updateError } = await supabase.from("incident_assignments")
        .update(patch).eq("id",incident.assignment.id);
      if (updateError) throw updateError;
      setNotice(nextStatus === "acknowledged" ? "Incident acknowledged." : "Assignment marked resolved.");
      await refresh();
    } catch (e) {
      setNotice(e instanceof Error ? e.message : "Could not update incident status.");
    } finally {
      setBusy(false);
    }
  };

  const enableDesktopAlerts = async () => {
    if (typeof window === "undefined" || !("Notification" in window)) {
      setNotice("This browser does not support desktop notifications.");
      return;
    }
    const permission = await Notification.requestPermission();
    setDesktopPermission(permission);
    setNotice(permission === "granted"
      ? "Desktop emergency alerts are enabled for this browser."
      : "Desktop alerts were not enabled. Allow notifications for this site in browser settings.");
  };

  const acknowledgeNotification = async (outboxId: string) => {
    setBusy(true);
    setNotice(null);
    try {
      const { error: ackError } = await supabase.rpc("admin_acknowledge_notification", { p_outbox_id: outboxId });
      if (ackError) throw ackError;
      setNotice("Notification acknowledged in the operations audit trail.");
      await refresh();
    } catch (e) {
      setNotice(e instanceof Error ? e.message : "Could not acknowledge this notification.");
    } finally {
      setBusy(false);
    }
  };

  const statusLabel = (status:string) => status.replaceAll("_"," ");
  const activationCoordinates = (incident: Incident) => ({
    latitude: incident.initial_latitude ?? incident.latitude,
    longitude: incident.initial_longitude ?? incident.longitude,
  });
  const locationText = (incident:Incident) => {
    const point = activationCoordinates(incident);
    return point.latitude.toFixed(6) + ", " + point.longitude.toFixed(6);
  };
  const latestLocationText = (incident: Incident) =>
    incident.latitude.toFixed(6) + ", " + incident.longitude.toFixed(6);

  const viewInvestigation = async (incident: Incident) => {
    setReportBusy(true);
    setNotice(null);
    try {
      const { data, error: snapshotError } = await supabase
        .from("incident_investigation_snapshots")
        .select("version,report_json,sha256,is_final,generated_at")
        .eq("emergency_id", incident.id)
        .single();
      if (snapshotError) throw snapshotError;
      setReportPreview(JSON.stringify({
        generated_at: data.generated_at,
        snapshot_version: data.version,
        sha256: data.sha256,
        final_snapshot: data.is_final,
        report: data.report_json,
      }, null, 2));
    } catch (e) {
      setNotice(e instanceof Error ? e.message : "Could not load the investigation JSON.");
    } finally {
      setReportBusy(false);
    }
  };

  const downloadInvestigation = async (incident: Incident) => {
    setReportBusy(true);
    setNotice(null);
    try {
      const { data, error: snapshotError } = await supabase
        .from("incident_investigation_snapshots")
        .select("version,report_json,sha256,is_final,generated_at")
        .eq("emergency_id", incident.id)
        .single();
      if (snapshotError) throw snapshotError;

      const download = {
        generated_at: data.generated_at,
        snapshot_version: data.version,
        sha256: data.sha256,
        final_snapshot: data.is_final,
        report: data.report_json,
      };
      const blob = new Blob([JSON.stringify(download, null, 2)], {
        type: "application/json;charset=utf-8",
      });
      const objectUrl = URL.createObjectURL(blob);
      const anchor = document.createElement("a");
      anchor.href = objectUrl;
      anchor.download = `HER-NET-incident-${shortId(incident.id)}-v${data.version}.json`;
      document.body.appendChild(anchor);
      anchor.click();
      anchor.remove();
      window.setTimeout(() => URL.revokeObjectURL(objectUrl), 1000);
      setNotice(`Investigation JSON downloaded · snapshot v${data.version} · SHA-256 ${data.sha256}`);
    } catch (e) {
      setNotice(e instanceof Error ? e.message : "Could not download the investigation file.");
    } finally {
      setReportBusy(false);
    }
  };

  return (
    <>
      <div className="page-heading">
        <div>
          <span className="eyebrow">HER-NET / OPERATIONS</span>
          <h1>Command centre</h1>
          <p>Monitor safety sessions and coordinate station response from one live workspace.</p>
        </div>
        <div style={{display:"flex",alignItems:"center",gap:10,flexWrap:"wrap"}}>
          <button
            type="button"
            className="button button-secondary"
            onClick={() => void enableDesktopAlerts()}
            disabled={desktopPermission === "granted"}
            title={desktopPermission === "denied" ? "Allow notifications for this site in browser settings" : undefined}
          >
            {desktopPermission === "granted" ? "Desktop alerts enabled" : desktopPermission === "denied" ? "Desktop alerts blocked" : "Enable desktop alerts"}
          </button>
          <span className={"live-pill" + (connected ? "" : " offline")}><span />{connected ? "REALTIME CONNECTED" : "RECONNECTING"}</span>
        </div>
      </div>

      {error && <div className="form-error" style={{marginBottom:16}}>Data access error: {error}</div>}
      {notice && <div className="role-note" style={{marginBottom:16}}>{notice}</div>}
      {activeIncidents.length > 0 && (
        <div role="alert" aria-live="assertive" style={{marginBottom:16,padding:"16px 18px",borderRadius:14,border:"2px solid #cf3858",background:"#fff0f2",color:"#762338",display:"flex",alignItems:"center",justifyContent:"space-between",gap:16,flexWrap:"wrap"}}>
          <div>
            <strong style={{display:"block",fontSize:16}}>ACTIVE EMERGENCY — ACTION REQUIRED</strong>
            <span>{activeIncidents.length} active safety {activeIncidents.length === 1 ? "session needs" : "sessions need"} review. Acknowledge or assign each incident.</span>
          </div>
          <button className="button button-primary" onClick={() => setFilter("new")}>Review new alerts</button>
        </div>
      )}

      <section className="stats-grid" aria-live="polite" aria-label="Active emergency counts">
        <div className="stat-card alert"><div className="stat-top">Active safety sessions <span className="stat-icon">!</span></div><div className="stat-value">{activeIncidents.length}</div><div className="stat-note">Open incidents visible to your access scope</div></div>
        <div className="stat-card warning"><div className="stat-top">Awaiting station action <span className="stat-icon">⌖</span></div><div className="stat-value">{counts.new}</div><div className="stat-note">New — unassigned active sessions</div></div>
        <div className="stat-card"><div className="stat-top">Responder acceptances <span className="stat-icon">◇</span></div><div className="stat-value">{responderCount}</div><div className="stat-note">Accepted offers in the latest 80 sessions</div></div>
        <div className="stat-card success"><div className="stat-top">Resolved today <span className="stat-icon">✓</span></div><div className="stat-value">{resolvedToday}</div><div className="stat-note">Sessions marked resolved today</div></div>
      </section>

      <section className="console-grid">
        <div className="panel">
          <div className="panel-header">
            <div><div className="panel-title">Incident queue</div><div className="panel-subtitle">{filtered.length} records · changes stream live</div></div>
            <div className="toolbar">
              <select className="select-field" style={{width:130}} value={filter} onChange={(e) => setFilter(e.target.value)}>
                <option value="all">All sessions</option><option value="new">New</option><option value="acknowledged">Acknowledged</option><option value="assigned">Assigned</option><option value="resolved">Resolved</option>
              </select>
            </div>
          </div>
          {loading ? <div className="empty-state">Loading secured incident feed…</div> : filtered.length === 0 ? (
            <div className="empty-state"><strong>No incidents in this view</strong>New eligible sessions will appear here when recorded.</div>
          ) : (
            <div className="incident-list">
              {filtered.map((incident) => (
                <button key={incident.id} className={"incident-row" + (selectedId === incident.id ? " selected" : "")} onClick={() => setSelectedId(incident.id)} style={{textAlign:"left",width:"100%",background:selectedId===incident.id?"#faf9fc":"#fff",border:0}}>
                  <span className={"incident-marker " + incident.status} />
                  <span className="incident-main">
                    <span className="incident-id">HN-{shortId(incident.id)}</span>
                    <span className="incident-description" style={{display:"block"}}>{incident.profileName} · {incident.trigger_type.replaceAll("_"," ")}</span>
                    <span className="incident-meta"><span>{incident.assignment?.station_name ?? "Not assigned to a station"}</span><span>·</span><span>{incident.offers} responder offers</span></span>
                  </span>
                  <span className="incident-side"><span className={"status-badge " + incident.status}>{statusLabel(incident.status)}</span><span className="incident-time" style={{display:"block"}}>{timeAgo(incident.started_at)}</span></span>
                </button>
              ))}
            </div>
          )}
          {selected && (
            <div className="detail-panel">
              <div style={{display:"flex",justifyContent:"space-between",alignItems:"center",gap:10}}>
                <div><div className="eyebrow">SELECTED INCIDENT</div><div className="panel-title" style={{marginTop:4}}>HN-{shortId(selected.id)}</div></div>
                <span className={"status-badge " + selected.status}>{statusLabel(selected.status)}</span>
              </div>
              <div className="detail-grid">
                <div className="detail-field"><span>Reported by</span><strong>{selected.profileName}</strong></div>
                <div className="detail-field"><span>Reporter email</span><strong>{selected.reporter_email ?? "Not provided"}</strong></div>
                <div className="detail-field"><span>Reporter mobile</span><strong>{selected.reporter_phone ?? "Not provided"}</strong></div>
                <div className="detail-field"><span>Account ID</span><strong>{selected.user_id}</strong></div>
                <div className="detail-field"><span>Started</span><strong>{new Date(selected.started_at).toLocaleString()}</strong></div>
                <div className="detail-field"><span>Resolved</span><strong>{selected.ended_at ? new Date(selected.ended_at).toLocaleString() : "Still active"}</strong></div>
                <div className="detail-field">
                  <span>SOS activation location</span>
                  <strong>{locationText(selected)}</strong>
                </div>
                <div className="detail-field">
                  <span>Activation GPS accuracy</span>
                  <strong>{selected.initial_accuracy_m == null ? "Not supplied" : Math.round(selected.initial_accuracy_m) + " m"}</strong>
                </div>
                <div className="detail-field">
                  <span>Activation location source</span>
                  <strong>{selected.initial_location_source === "sos_activation" ? "Captured at SOS activation" : "Legacy record — original tap point was not stored separately"}</strong>
                </div>
                <div className="detail-field">
                  <span>Latest known location</span>
                  <strong>{latestLocationText(selected)}</strong>
                </div>
                <div className="detail-field">
                  <span>Latest GPS accuracy</span>
                  <strong>{selected.accuracy_m == null ? "Not supplied" : Math.round(selected.accuracy_m) + " m"}</strong>
                </div>
                <div className="detail-field"><span>Station assignment</span><strong>{selected.assignment?.station_name ?? "Unassigned"}</strong></div>
                <div className="detail-field"><span>Responders accepted</span><strong>{selected.respondersAccepted} of {selected.offers} offers</strong></div>
              </div>
              <div className="investigation-actions">
                <a
                  className="button button-secondary"
                  href={`https://www.google.com/maps?q=${activationCoordinates(selected).latitude},${activationCoordinates(selected).longitude}`}
                  target="_blank"
                  rel="noreferrer"
                >
                  Open incident location
                </a>
                <button
                  type="button"
                  className="button button-secondary"
                  disabled={reportBusy}
                  onClick={() => void viewInvestigation(selected)}
                >
                  View investigation JSON
                </button>
                <button
                  type="button"
                  className="button button-primary"
                  disabled={reportBusy}
                  onClick={() => void downloadInvestigation(selected)}
                >
                  {reportBusy ? "Preparing report…" : "Download investigation JSON"}
                </button>
              </div>

              {reportPreview && (
                <div role="dialog" aria-modal="true" aria-label="Investigation JSON" className="detail-panel" style={{marginTop:14,border:"1px solid var(--line)",borderRadius:12}}>
                  <div style={{display:"flex",justifyContent:"space-between",alignItems:"center",gap:12,marginBottom:10}}>
                    <strong>Investigation record · JSON</strong>
                    <button type="button" className="button button-secondary" onClick={() => setReportPreview(null)}>Close</button>
                  </div>
                  <pre className="timeline-details" style={{maxHeight:420}}>{reportPreview}</pre>
                </div>
              )}
              {role === "super_admin" && ["active","responder_assigned"].includes(selected.status) && (
                <div style={{display:"flex",gap:8,flexWrap:"wrap",marginBottom:12}}>
                  <select className="select-field" style={{maxWidth:260}} value={stationChoice} onChange={(e) => setStationChoice(e.target.value)}>
                    <option value="">Choose a police station…</option>
                    {stations.map((station) => <option value={station.id} key={station.id}>{station.name}{station.city ? " · " + station.city : ""}</option>)}
                  </select>
                  <button className="button button-primary" disabled={!stationChoice || busy} onClick={() => void assign(selected)}>{busy ? "Saving…" : selected.assignment ? "Reassign station" : "Assign to station"}</button>
                </div>
              )}

              {selected.assignment && role !== "super_admin" && (
                <div className="toolbar" style={{marginBottom:12}}>
                  {selected.assignment.status === "assigned" && <button className="button button-primary" disabled={busy} onClick={() => void updateAssignment(selected,"acknowledged")}>Acknowledge</button>}
                  {selected.assignment.status !== "resolved" && <button className="button button-secondary" disabled={busy} onClick={() => void updateAssignment(selected,"resolved")}>Mark resolved</button>}
                </div>
              )}
              {selected.assignment && role === "super_admin" && selected.assignment.status !== "resolved" && (
                <div className="toolbar" style={{marginBottom:12}}>
                  <button className="button button-secondary" disabled={busy} onClick={() => void updateAssignment(selected,"resolved")}>Mark assignment resolved</button>
                </div>
              )}

              <div className="panel-subtitle" style={{margin:"16px 0 7px"}}>Location history · {locationHistory.length} recorded point(s)</div>
              {locationHistory.length ? (
                <div className="timeline-list">
                  {locationHistory.map((point, index) => (
                    <div key={point.id} className="timeline-row">
                      <div className="timeline-heading">
                        <strong>{point.location_type === "sos_activation" ? "SOS activation point" : `Live location update ${index}`}</strong>
                        <time dateTime={point.captured_at}>{new Date(point.captured_at).toLocaleString()}</time>
                      </div>
                      <div className="incident-meta">
                        <span>{point.latitude.toFixed(6)}, {point.longitude.toFixed(6)}</span>
                        <span>·</span>
                        <span>{point.accuracy_m == null ? "Accuracy not supplied" : `±${Math.round(point.accuracy_m)} m`}</span>
                      </div>
                    </div>
                  ))}
                </div>
              ) : <div className="incident-meta">No separate GPS history is available for this incident.</div>}
              <div className="panel-subtitle" style={{margin:"16px 0 7px"}}>Full incident timeline</div>
              {timeline.length ? (
                <div className="timeline-list">
                  {timeline.map((event) => (
                    <div key={event.id} className="timeline-row">
                      <div className="timeline-heading">
                        <strong>{event.event_type.replaceAll("_"," ")}</strong>
                        <time dateTime={event.created_at}>{new Date(event.created_at).toLocaleString()}</time>
                      </div>
                      <div className="incident-meta">
                        <span>Actor: {event.actor_name ?? (event.actor_user_id ? "Account " + shortId(event.actor_user_id) : "HER-NET system")}</span>
                      </div>
                      {Object.keys(event.details ?? {}).length > 0 && (
                        <pre className="timeline-details">{JSON.stringify(event.details, null, 2)}</pre>
                      )}
                    </div>
                  ))}
                </div>
              ) : <div className="incident-meta">No additional timeline events.</div>}
            </div>
          )}
        </div>

        <div className="panel">
          <div className="panel-header"><div><div className="panel-title">Live incident map</div><div className="panel-subtitle">Only incidents visible to your station scope are plotted</div></div><span className="realtime-label">LIVE</span></div>
          <div className="map-frame">
            <IncidentMap incidents={mapIncidents} stations={stations} selectedId={selectedId} onSelect={setSelectedId} />
          </div>
          <div className="map-legend">
            <span className="legend-item"><span className="legend-dot" />Active SOS</span>
            <span className="legend-item"><span className="legend-dot assigned" />Responder assigned</span>
            <span className="legend-item"><span className="legend-dot resolved" />Resolved</span><span className="legend-item"><span className="legend-dot" style={{background:"#8a75aa"}} />Police station</span>
          </div>
          <div className="panel-body" style={{borderTop:"1px solid var(--line)"}}>
            <div className="panel-title">Your operating scope</div>
            <div className="panel-subtitle" style={{lineHeight:1.6,marginTop:7}}>
              {role === "super_admin" ? "Super-admin view: all incidents are visible. Assign incidents to a verified station to grant station-level access." : "Station-scoped view: only incidents explicitly assigned to your police station are visible. Exact coordinates are returned under database access policies."}
            </div>
          </div>
        </div>
      </section>
      <div className="panel" style={{marginTop:16}}>
        <div className="panel-header">
          <div><div className="panel-title">Notification delivery & acknowledgement</div><div className="panel-subtitle">FCM provider acceptance is not proof that a recipient saw or read the alert.</div></div>
          <button className="button button-secondary" onClick={() => void refresh()}>Refresh</button>
        </div>
        {deliveryError && <div className="form-error" style={{margin:16}}>Notification status unavailable: {deliveryError}</div>}
        {!deliveryRows.length ? <div className="empty-state">No notification attempts are visible in your incident scope.</div> : (
          <div className="incident-list">
            {deliveryRows.map((row) => (
              <div key={row.outbox_id} className="incident-row" style={{display:"flex",alignItems:"center",gap:12,flexWrap:"wrap"}}>
                <span className={"incident-marker " + (row.delivery_status === "failed" ? "active" : row.delivery_status === "sent" ? "resolved" : "responder_assigned")} />
                <div className="incident-main" style={{flex:1,minWidth:180}}>
                  <strong className="incident-id">HN-{shortId(row.incident_id)}</strong>
                  <div className="incident-description">{row.event_type.replaceAll("_"," ")} · {row.channel}</div>
                  <div className="incident-meta">{row.provider_status ?? "awaiting_dispatch"} · {timeAgo(row.created_at)} · attempt {row.attempt_count}</div>
                  {row.last_error && <div className="form-error" style={{marginTop:6}}>{row.last_error}</div>}
                </div>
                <div className="incident-side">
                  <span className={"status-badge " + (row.delivery_status === "failed" ? "active" : row.delivery_status === "sent" ? "resolved" : "responder_assigned")}>{row.delivery_status}</span>
                  <span className="incident-time">{row.acknowledged_at ? "Acknowledged" : "Awaiting operator acknowledgement"}</span>
                </div>
                {!row.acknowledged_at && row.delivery_status === "sent" && (
                  <button className="button button-secondary" disabled={busy} onClick={() => void acknowledgeNotification(row.outbox_id)}>Acknowledge</button>
                )}
              </div>
            ))}
          </div>
        )}
      </div>
      <div className="panel" style={{marginTop:16}}>
        <div className="panel-header"><div><div className="panel-title">Operational integrity</div><div className="panel-subtitle">What this console does and does not represent</div></div><span className="status-badge assigned">PILOT CONSOLE</span></div>
        <div className="panel-body" style={{display:"grid",gridTemplateColumns:"repeat(auto-fit,minmax(190px,1fr))",gap:14}}>
          <div className="detail-field"><span>Incident source</span><strong>HER-NET app sessions</strong></div>
          <div className="detail-field"><span>Police dispatch</span><strong>Not integrated / no dispatch acknowledgement</strong></div>
          <div className="detail-field"><span>Data scope</span><strong>Assigned station or super-admin scope</strong></div>
          <div className="detail-field"><span>Realtime</span><strong>{connected ? "Connected" : "Reconnecting"}</strong></div>
        </div>
      </div>
    </>
  );
}








