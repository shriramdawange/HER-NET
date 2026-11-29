'use client';

import { useCallback, useEffect, useMemo, useState } from "react";
import { createClient } from "@/lib/supabase/client";

type ResponderRow = {
  user_id: string;
  is_available: boolean;
  updated_at: string;
  display_name: string;
  verification: {
    user_id: string;
    status: string;
    verified_at: string | null;
    verified_by: string | null;
    notes: string | null;
    created_at: string;
  } | null;
};

type AuditRow = {
  id: string;
  actor_user_id: string | null;
  action: string;
  entity_type: string;
  entity_id: string | null;
  station_id: string | null;
  details: unknown;
  created_at: string;
};
type Person = {
  id: string;
  email: string | null;
  display_name: string | null;
  created_at: string;
  last_sign_in_at: string | null;
  email_confirmed: boolean;
};
type Station = { id:string; name:string; city:string|null; region:string|null; latitude:number; longitude:number; arrival_radius_m:number; emergency_phone:string|null; is_active:boolean; is_verified:boolean; verification_source:string|null; verified_at:string|null };
type StationCandidate = { id:string; name:string|null; city:string|null; district:string|null; region:string; latitude:number; longitude:number; osm_type:string; osm_id:number; source_url:string; review_status:string; imported_at:string };
type Membership = { user_id:string; role:string; station_id:string|null; is_active:boolean };

const formatDate = (value:string|null) => value ? new Date(value).toLocaleString() : "Never";
const shortId = (id:string) => id.slice(0,8).toUpperCase();

export function UserAccessPage() {
  const supabase = useMemo(() => createClient(), []);
  const [users,setUsers] = useState<Person[]>([]);
  const [memberships,setMemberships] = useState<Membership[]>([]);
  const [stations,setStations] = useState<Station[]>([]);
  const [loading,setLoading] = useState(true);
  const [search,setSearch] = useState("");
  const [selected,setSelected] = useState<Person|null>(null);
  const [role,setRole] = useState("police_officer");
  const [stationId,setStationId] = useState("");
  const [busy,setBusy] = useState(false);
  const [message,setMessage] = useState<string|null>(null);
  const [error,setError] = useState<string|null>(null);

  const reload = useCallback(async () => {
    setLoading(true);
    setError(null);
    const [directory,membershipResult,stationResult] = await Promise.all([
      supabase.functions.invoke("admin-user-directory",{body:{page:1,per_page:200,search}}),
      supabase.from("admin_memberships").select("user_id,role,station_id,is_active"),
      supabase.from("police_stations").select("id,name,city,region,latitude,longitude,arrival_radius_m,emergency_phone,is_active,is_verified,verification_source,verified_at").order("name"),
    ]);
    if (directory.error) setError(directory.error.message);
    else setUsers((directory.data?.users ?? []) as Person[]);
    if (membershipResult.error) setError(membershipResult.error.message);
    else setMemberships((membershipResult.data ?? []) as Membership[]);
    if (stationResult.error) setError(stationResult.error.message);
    else setStations((stationResult.data ?? []) as Station[]);
    setLoading(false);
  },[supabase,search]);

  useEffect(() => { queueMicrotask(() => { void reload(); }); },[reload]);

  const memberByUser = new Map(memberships.map((membership) => [membership.user_id,membership]));
  const choose = (person:Person) => {
    setSelected(person);
    const membership = memberByUser.get(person.id);
    if (membership?.role === "super_admin") {
      setRole("super_admin");
      setStationId("");
    } else {
      setRole(membership?.role ?? "police_officer");
      setStationId(membership?.station_id ?? "");
    }
    setMessage(null);
  };

  const save = async () => {
    if (!selected || role === "super_admin") return;
    if (role !== "none" && !stationId) {
      setError("Select a police station for this staff account.");
      return;
    }
    setBusy(true); setError(null); setMessage(null);
    try {
      if (role === "none") {
        const {error:deleteError} = await supabase.from("admin_memberships").delete().eq("user_id",selected.id);
        if (deleteError) throw deleteError;
        setMessage("Administrative access removed.");
      } else {
        const {error:saveError} = await supabase.from("admin_memberships").upsert({
          user_id:selected.id, role, station_id:stationId, is_active:true, updated_at:new Date().toISOString(),
        },{onConflict:"user_id"});
        if (saveError) throw saveError;
        setMessage("Staff access saved. The user must sign in again to refresh their access.");
      }
      await reload();
    } catch(e) {
      setError(e instanceof Error ? e.message : "Could not update staff access.");
    } finally { setBusy(false); }
  };

  return (
    <>
      <div className="page-heading">
        <div><span className="eyebrow">SUPER-ADMIN / ACCESS CONTROL</span><h1>User access</h1><p>Review registered HER-NET accounts and provision station-scoped staff access.</p></div>
        <span className="status-badge assigned">SUPER-ADMIN ONLY</span>
      </div>
      <div className="role-note" style={{marginBottom:16}}>This creates dashboard membership only. It does not create a Supabase Auth account, change a password, or grant emergency authority. The first super-admin is bootstrapped outside this page.</div>
      <div className="management-grid">
        <section className="panel">
          <div className="panel-header">
            <div><div className="panel-title">Registered accounts</div><div className="panel-subtitle">{users.length} accounts loaded · maximum 200 per search</div></div>
            <div className="toolbar"><input className="field" value={search} onChange={(e)=>setSearch(e.target.value)} placeholder="Search email or account ID" /><button className="button button-secondary" onClick={()=>void reload()}>Refresh</button></div>
          </div>
          <div className="table-wrap">
            <table className="data-table">
              <thead><tr><th>Account</th><th>Created</th><th>Last sign-in</th><th>Access</th></tr></thead>
              <tbody>
                {loading ? <tr><td colSpan={4}>Loading account directory…</td></tr> : users.map((person) => {
                  const membership = memberByUser.get(person.id);
                  return <tr key={person.id} onClick={()=>choose(person)} style={{cursor:"pointer",background:selected?.id===person.id?"#faf8fd":undefined}}>
                    <td><div className="table-primary">{person.display_name || person.email || "HER-NET user"}</div><div className="table-secondary">{person.email ?? shortId(person.id)}</div></td>
                    <td>{formatDate(person.created_at)}</td>
                    <td>{formatDate(person.last_sign_in_at)}</td>
                    <td><span className={"status-badge " + (membership?.is_active ? "acknowledged" : "cancelled")}>{membership?.is_active ? membership.role.replaceAll("_"," ") : "Standard user"}</span></td>
                  </tr>;
                })}
              </tbody>
            </table>
          </div>
          {!loading && users.length===0 && <div className="empty-state"><strong>No matching accounts</strong>Try a different email or UUID search.</div>}
        </section>
        <aside className="panel">
          <div className="panel-header"><div><div className="panel-title">Provision staff access</div><div className="panel-subtitle">Select a registered account first</div></div></div>
          <div className="management-form">
            {selected ? <>
              <div className="role-note"><strong>{selected.display_name || selected.email || "Selected user"}</strong><br />{selected.email ?? selected.id}<br /><span className="table-secondary">{selected.id}</span></div>
              <div className="form-field">
                <label className="field-label">Dashboard role</label>
                <select className="select-field" value={role} onChange={(e)=>setRole(e.target.value)}>
                  <option value="police_officer">Police officer</option>
                  <option value="police_admin">Police administrator</option>
                  <option value="none">Remove dashboard access</option>
                  {role==="super_admin" && <option value="super_admin" disabled>Super administrator (bootstrap only)</option>}
                </select>
              </div>
              {role!=="none" && role!=="super_admin" && <div className="form-field">
                <label className="field-label">Assigned police station</label>
                <select className="select-field" value={stationId} onChange={(e)=>setStationId(e.target.value)}>
                  <option value="">Choose a station…</option>
                  {stations.filter(s=>s.is_active && s.is_verified).map(s=><option value={s.id} key={s.id}>{s.name}{s.city ? " · "+s.city : ""}</option>)}
                </select>
              </div>}
              {role==="super_admin" ? <div className="role-note">Super-admin access is created only by the project owner through the documented bootstrap procedure.</div> : null}
              <button className="button button-primary button-full" disabled={busy || role==="super_admin"} onClick={()=>void save()}>{busy?"Saving…":"Save access"}</button>
              {message && <div className="form-success">{message}</div>}
              {error && <div className="form-error">{error}</div>}
            </> : <div className="empty-state"><strong>Select an account</strong>Choose a registered account from the list to assign station access.</div>}
          </div>
        </aside>
      </div>
    </>
  );
}

export function ResponderReviewPage() {
  const supabase = useMemo(() => createClient(),[]);
  const [rows,setRows] = useState<ResponderRow[]>([]);
  const [loading,setLoading] = useState(true);
  const [busyId,setBusyId] = useState<string|null>(null);
  const [error,setError] = useState<string|null>(null);

  const reload = useCallback(async () => {
    setLoading(true);
    const [presenceResult,verificationResult] = await Promise.all([
      supabase.from("responder_presence").select("user_id,is_available,updated_at"),
      supabase.from("responder_verifications").select("user_id,status,verified_at,verified_by,notes,created_at"),
    ]);
    if (presenceResult.error) setError(presenceResult.error.message);
    if (verificationResult.error) setError(verificationResult.error.message);
    const presence = presenceResult.data ?? [];
    const verification = verificationResult.data ?? [];
    const ids = [...new Set([...presence.map(x=>x.user_id),...verification.map(x=>x.user_id)])];
    const profiles = ids.length ? await supabase.from("profiles").select("id,display_name").in("id",ids) : {data:[],error:null};
    const names = new Map((profiles.data ?? []).map(x=>[x.id,x.display_name]));
    const checks = new Map(verification.map(x=>[x.user_id,x]));
    setRows(presence.map(item=>({
      ...item,
      display_name:names.get(item.user_id) ?? "HER-NET user",
      verification:checks.get(item.user_id) ?? null,
    })) as ResponderRow[]);
    setLoading(false);
  },[supabase]);

  useEffect(()=>{queueMicrotask(()=>{void reload();});},[reload]);

  const setStatus = async (userId:string,status:"approved"|"rejected"|"pending") => {
    setBusyId(userId); setError(null);
    const {data:{user}} = await supabase.auth.getUser();
    const result = await supabase.from("responder_verifications").upsert({
      user_id:userId,
      status,
      verified_at:status==="approved" ? new Date().toISOString() : null,
      verified_by:status==="approved" ? user?.id ?? null : null,
      notes:status==="approved" ? "Approved through HER-NET super-admin console." : status==="rejected" ? "Rejected through HER-NET super-admin console." : null,
    },{onConflict:"user_id"});
    if (result.error) setError(result.error.message);
    await reload();
    setBusyId(null);
  };

  return (
    <>
      <div className="page-heading"><div><span className="eyebrow">SUPER-ADMIN / TRUST NETWORK</span><h1>Responder review</h1><p>Availability is not verification. Approve responder accounts only after the required identity and safety checks.</p></div><span className="status-badge assigned">CONTROLLED ACCESS</span></div>
      {error && <div className="form-error" style={{marginBottom:12}}>{error}</div>}
      <section className="panel">
        <div className="panel-header"><div><div className="panel-title">Responder candidates</div><div className="panel-subtitle">{rows.length} accounts with a responder-presence record</div></div><button className="button button-secondary" onClick={()=>void reload()}>Refresh</button></div>
        <div className="table-wrap">
          <table className="data-table">
            <thead><tr><th>Account</th><th>Availability</th><th>Verification</th><th>Last presence update</th><th>Action</th></tr></thead>
            <tbody>
              {loading ? <tr><td colSpan={5}>Loading responder accounts…</td></tr> : rows.map(row=>{
                const status=row.verification?.status ?? "not_reviewed";
                return <tr key={row.user_id}>
                  <td><div className="table-primary">{row.display_name}</div><div className="table-secondary">{shortId(row.user_id)}</div></td>
                  <td><span className={"status-badge "+(row.is_available?"acknowledged":"cancelled")}>{row.is_available?"Available":"Unavailable"}</span></td>
                  <td><span className={"status-badge "+(status==="approved"?"resolved":status==="rejected"?"cancelled":"assigned")}>{status.replaceAll("_"," ")}</span></td>
                  <td>{formatDate(row.updated_at)}</td>
                  <td><div className="toolbar">
                    <button className="button button-primary" disabled={busyId===row.user_id || status==="approved"} onClick={()=>void setStatus(row.user_id,"approved")}>{busyId===row.user_id?"Saving…":"Approve"}</button>
                    <button className="button button-danger" disabled={busyId===row.user_id || status==="rejected"} onClick={()=>void setStatus(row.user_id,"rejected")}>Reject</button>
                  </div></td>
                </tr>;
              })}
            </tbody>
          </table>
        </div>
        {!loading && rows.length===0 && <div className="empty-state"><strong>No responder candidates yet</strong>Accounts appear here after they create a responder-presence record.</div>}
      </section>
      <div className="role-note" style={{marginTop:14}}>This review screen records the operator decision only. It does not perform identity verification, police background checks or any official clearance by itself. Complete those checks through an authorised process before approving a real responder.</div>
    </>
  );
}

export function StationDirectoryPage() {
  const supabase=useMemo(()=>createClient(),[]);
  const [stations,setStations]=useState<Station[]>([]);
  const [candidates,setCandidates]=useState<StationCandidate[]>([]);
  const [workloadByStation,setWorkloadByStation]=useState<Record<string,number>>({});
  const [loading,setLoading]=useState(true);
  const [saving,setSaving]=useState(false);
  const [syncing,setSyncing]=useState(false);
  const [error,setError]=useState<string|null>(null);
  const [message,setMessage]=useState<string|null>(null);
  const [form,setForm]=useState({name:"",city:"Chhatrapati Sambhajinagar",region:"Maharashtra",latitude:"",longitude:"",radius:"150",phone:"",source:""});

  const reload=useCallback(async()=>{
    setLoading(true);
    const [stationResult,candidateResult,assignmentResult]=await Promise.all([
      supabase.from("police_stations")
        .select("id,name,city,region,latitude,longitude,arrival_radius_m,emergency_phone,is_active,is_verified,verification_source,verified_at")
        .order("name"),
      supabase.from("police_station_candidates")
        .select("id,name,city,district,region,latitude,longitude,osm_type,osm_id,source_url,review_status,imported_at")
        .neq("review_status","rejected")
        .order("district").order("name").limit(500),
      supabase.from("incident_assignments")
        .select("station_id,status")
        .in("status",["assigned","acknowledged"]),
    ]);
    if(stationResult.error)setError(stationResult.error.message);
    else setStations((stationResult.data??[]) as Station[]);
    if(candidateResult.error)setError(candidateResult.error.message);
    else setCandidates((candidateResult.data??[]) as StationCandidate[]);
    if(assignmentResult.error)setError(assignmentResult.error.message);
    else {
      const counts:Record<string,number>={};
      for(const row of assignmentResult.data??[]) {
        if(row.station_id) counts[row.station_id]=(counts[row.station_id]??0)+1;
      }
      setWorkloadByStation(counts);
    }
    setLoading(false);
  },[supabase]);

  useEffect(()=>{queueMicrotask(()=>{void reload();});},[reload]);

  const syncOpenStreetMap=async()=>{
    setSyncing(true);setError(null);setMessage(null);
    try {
      const {data,error:syncError}=await supabase.functions.invoke("sync-police-station-osm",{body:{}});
      if(syncError) throw syncError;
      const count=Number(data?.candidates_upserted??0);
      setMessage(`OSM sync completed: ${count} candidate records imported/updated. All remain unverified.`);
      await reload();
    } catch(e) {
      setError(e instanceof Error?e.message:"Could not sync OpenStreetMap station data.");
    } finally {setSyncing(false);}
  };

  const createStation=async()=>{
    const lat=Number(form.latitude),lng=Number(form.longitude),radius=Number(form.radius);
    if(!form.name.trim() || !form.source.trim() || !Number.isFinite(lat)||!Number.isFinite(lng)||lat < -90 || lat > 90 || lng < -180 || lng > 180 || !Number.isInteger(radius)||radius<50||radius>500){
      setError("Enter the official station name, an authoritative verification source, valid coordinates, and a radius between 50 and 500 metres.");return;
    }
    setSaving(true);setError(null);setMessage(null);
    const {error:insertError}=await supabase.from("police_stations").insert({
      name:form.name.trim(),city:form.city.trim()||null,region:form.region.trim()||null,
      latitude:lat,longitude:lng,arrival_radius_m:radius,
      emergency_phone:form.phone.trim()||null,
      verification_source:form.source.trim(),
      is_active:false,
      is_verified:false,
      verified_at:null,
      verified_by:null,
    });
    if(insertError)setError(insertError.message);
    else {setMessage("Station saved as pending. It cannot be used for assignment or arrival checks until verified.");setForm({...form,name:"",latitude:"",longitude:"",phone:"",source:""});await reload();}
    setSaving(false);
  };

  const verifyStation=async(station:Station)=>{
    if(!station.verification_source?.trim()){
      setError("An authoritative source reference is required before verifying this station.");
      return;
    }
    if(/openstreetmap|overpass|\bOSM\b/i.test(station.verification_source)){
      setError("OSM is discovery-only. Cross-check the station name and coordinates against an official police source before adding that official source reference.");
      return;
    }
    setSaving(true);setError(null);setMessage(null);
    const {data:{user}}=await supabase.auth.getUser();
    const {error:updateError}=await supabase.from("police_stations").update({
      is_verified:true,is_active:true,verified_at:new Date().toISOString(),verified_by:user?.id ?? null,
    }).eq("id",station.id);
    if(updateError)setError(updateError.message);else {setMessage("Station verified and activated from its recorded authoritative reference.");await reload();}
    setSaving(false);
  };

  const toggleStation=async(station:Station)=>{
    if(!station.is_verified){
      setError("Verify the official source and coordinates before activation.");
      return;
    }
    const {error:updateError}=await supabase.from("police_stations").update({is_active:!station.is_active}).eq("id",station.id);
    if(updateError)setError(updateError.message);else await reload();
  };

  const activeVerified=stations.filter(station=>station.is_active&&station.is_verified).length;
  const pendingCandidates=candidates.filter(candidate=>candidate.review_status==="pending").length;
  const mappedDistricts=new Set(candidates.map(candidate=>candidate.district).filter(Boolean)).size;

  return (
    <>
      <div className="page-heading">
        <div><span className="eyebrow">SUPER-ADMIN / DIRECTORY & INTELLIGENCE</span><h1>Police stations</h1><p>Verified directory, nearby mapped candidates and live HER-NET incident workload. Operational police availability is not provided by this feed.</p></div>
        <div className="toolbar">
          <button className="button button-secondary" onClick={()=>void reload()}>Refresh</button>
          <button className="button button-primary" disabled={syncing} onClick={()=>void syncOpenStreetMap()}>{syncing?"Syncing OSM…":"Sync Maharashtra from OSM"}</button>
        </div>
      </div>
      <div className="role-note" style={{marginBottom:16}}>OpenStreetMap points are discovery candidates only. They are never automatically promoted into the verified station directory or used for assignment / arrival geofencing. Confirm each record with the official police source before creating a verified station.</div>
      {error&&<div className="form-error" style={{marginBottom:12}}>{error}</div>}
      {message&&<div className="form-success" style={{marginBottom:12}}>{message}</div>}
      <div className="management-grid" style={{marginBottom:16}}>
        <section className="panel panel-body">
          <div className="panel-subtitle">Verified active stations</div>
          <div className="table-primary" style={{fontSize:28}}>{activeVerified}</div>
          <div className="table-secondary">Eligible for HER-NET assignment / opt-in arrival checks</div>
        </section>
        <section className="panel panel-body">
          <div className="panel-subtitle">OSM candidates awaiting review</div>
          <div className="table-primary" style={{fontSize:28}}>{pendingCandidates}</div>
          <div className="table-secondary">Community-mapped; not official confirmations</div>
        </section>
        <section className="panel panel-body">
          <div className="panel-subtitle">Districts represented in OSM data</div>
          <div className="table-primary" style={{fontSize:28}}>{mappedDistricts}</div>
          <div className="table-secondary">Only districts explicitly tagged in imported OSM entries</div>
        </section>
      </div>
      <div className="management-grid">
        <section className="panel">
          <div className="panel-header"><div><div className="panel-title">Verified station directory</div><div className="panel-subtitle">{stations.length} records · live HER-NET assignment load</div></div></div>
          <div className="table-wrap">
            <table className="data-table"><thead><tr><th>Station</th><th>Coordinates</th><th>Active HER-NET cases</th><th>Directory status</th><th>Action</th></tr></thead>
              <tbody>{loading?<tr><td colSpan={5}>Loading station directory…</td></tr>:stations.map(station=><tr key={station.id}>
                <td><div className="table-primary">{station.name}</div><div className="table-secondary">{[station.city,station.region].filter(Boolean).join(", ")}</div></td>
                <td><a href={`https://www.openstreetmap.org/?mlat=${station.latitude}&mlon=${station.longitude}#map=16/${station.latitude}/${station.longitude}`} target="_blank" rel="noreferrer">{station.latitude.toFixed(5)}, {station.longitude.toFixed(5)}</a></td>
                <td><strong>{workloadByStation[station.id]??0}</strong> <span className="table-secondary">assigned / acknowledged</span></td>
                <td><span className={"status-badge "+(station.is_verified?(station.is_active?"resolved":"acknowledged"):"cancelled")}>{station.is_verified?(station.is_active?"Verified · active":"Verified · inactive"):"Pending verification"}</span><div className="table-secondary">{station.verification_source??"No source reference"}</div>{station.verified_at&&<div className="table-secondary">Verified {formatDate(station.verified_at)}</div>}</td>
                <td>{station.is_verified
                  ? <button className="button button-secondary" onClick={()=>void toggleStation(station)}>{station.is_active?"Disable":"Activate"}</button>
                  : <button className="button button-primary" disabled={saving} onClick={()=>void verifyStation(station)}>{saving?"Saving…":"Verify & activate"}</button>}</td>
              </tr>)}</tbody>
            </table>
          </div>
          {!loading&&stations.length===0&&<div className="empty-state"><strong>No verified station records loaded</strong>Do not enable station-arrival detection until authoritative locations are verified.</div>}
        </section>
        <section className="panel">
          <div className="panel-header"><div><div className="panel-title">OpenStreetMap candidates</div><div className="panel-subtitle">{candidates.length} community-mapped entries · pending manual validation</div></div></div>
          <div className="table-wrap">
            <table className="data-table"><thead><tr><th>Mapped facility</th><th>District / city</th><th>Coordinates</th><th>Review state</th><th>Source</th></tr></thead>
              <tbody>{loading?<tr><td colSpan={5}>Loading OSM candidates…</td></tr>:candidates.map(candidate=><tr key={candidate.id}>
                <td><div className="table-primary">{candidate.name||"Unnamed police facility"}</div><div className="table-secondary">{candidate.osm_type} #{candidate.osm_id}</div></td>
                <td>{[candidate.district,candidate.city].filter(Boolean).join(" · ")||"Not tagged"}</td>
                <td>{candidate.latitude.toFixed(5)}, {candidate.longitude.toFixed(5)}</td>
                <td><span className="status-badge cancelled">{candidate.review_status==="pending"?"Pending verification":candidate.review_status}</span></td>
                <td><a href={candidate.source_url} target="_blank" rel="noreferrer">View OSM object</a><div className="table-secondary">Synced {formatDate(candidate.imported_at)}</div></td>
              </tr>)}</tbody>
            </table>
          </div>
          {!loading&&candidates.length===0&&<div className="empty-state"><strong>No OSM candidates imported yet</strong>Use “Sync Maharashtra from OSM” to fetch the current amenity=police layer.</div>}
        </section>
        <section className="panel">
          <div className="panel-header"><div><div className="panel-title">Add an official station record</div><div className="panel-subtitle">Enter coordinates and source from Maharashtra Police / government records</div></div></div>
          <div className="management-form">
            <div className="form-field"><label className="field-label">Official station name</label><input className="field" value={form.name} onChange={e=>setForm({...form,name:e.target.value})} placeholder="Police Station name" /></div>
            <div className="form-field"><label className="field-label">Official source / verification reference</label><input className="field" value={form.source} onChange={e=>setForm({...form,source:e.target.value})} placeholder="Official police directory URL or document reference" /></div>
            <div className="form-grid">
              <div className="form-field"><label className="field-label">City / District</label><input className="field" value={form.city} onChange={e=>setForm({...form,city:e.target.value})} /></div>
              <div className="form-field"><label className="field-label">State</label><input className="field" value={form.region} onChange={e=>setForm({...form,region:e.target.value})} /></div>
              <div className="form-field"><label className="field-label">Latitude</label><input className="field" value={form.latitude} onChange={e=>setForm({...form,latitude:e.target.value})} placeholder="e.g. 19.88" /></div>
              <div className="form-field"><label className="field-label">Longitude</label><input className="field" value={form.longitude} onChange={e=>setForm({...form,longitude:e.target.value})} placeholder="e.g. 75.34" /></div>
              <div className="form-field"><label className="field-label">Arrival radius (m)</label><input className="field" type="number" min="50" max="500" value={form.radius} onChange={e=>setForm({...form,radius:e.target.value})} /></div>
              <div className="form-field"><label className="field-label">Official phone (optional)</label><input className="field" value={form.phone} onChange={e=>setForm({...form,phone:e.target.value})} /></div>
            </div>
            <button className="button button-primary button-full" disabled={saving} onClick={()=>void createStation()}>{saving?"Saving…":"Add pending station record"}</button>
            <div className="role-note">New records start pending and inactive. Only verified, active stations appear in responder assignment and arrival checks. OSM-only references cannot be used as verification.</div>
          </div>
        </section>
      </div>
    </>
  );
}

export function AuditTrailPage() {
  const supabase=useMemo(()=>createClient(),[]);
  const [rows,setRows]=useState<AuditRow[]>([]);
  const [loading,setLoading]=useState(true);
  const [connected,setConnected]=useState(false);
  const [error,setError]=useState<string|null>(null);

  const reload=useCallback(async()=>{
    const {data,error:loadError}=await supabase.from("admin_audit_logs")
      .select("id,actor_user_id,action,entity_type,entity_id,station_id,details,created_at")
      .order("created_at",{ascending:false}).limit(100);
    if(loadError)setError(loadError.message);else setRows(data??[]);
    setLoading(false);
  },[supabase]);

  useEffect(()=>{
    queueMicrotask(()=>{void reload();});
    const channel=supabase.channel("hernet-admin-audit")
      .on("postgres_changes",{event:"INSERT",schema:"public",table:"admin_audit_logs"},()=>void reload())
      .subscribe(status=>setConnected(status==="SUBSCRIBED"));
    return()=>{void supabase.removeChannel(channel);};
  },[reload,supabase]);

  return (
    <>
      <div className="page-heading"><div><span className="eyebrow">GOVERNANCE / TRACEABILITY</span><h1>Audit trail</h1><p>Administrative access changes and incident assignment actions.</p></div><span className={"live-pill"+(connected?"":" offline")}><span/>{connected?"LIVE AUDIT FEED":"RECONNECTING"}</span></div>
      {error&&<div className="form-error" style={{marginBottom:12}}>{error}</div>}
      <section className="panel">
        <div className="panel-header"><div><div className="panel-title">Recorded admin actions</div><div className="panel-subtitle">Latest 100 records visible under your role and station scope</div></div><button className="button button-secondary" onClick={()=>void reload()}>Refresh</button></div>
        <div className="table-wrap"><table className="data-table">
          <thead><tr><th>Time</th><th>Action</th><th>Record type</th><th>Record ID</th><th>Station scope</th><th>Actor</th></tr></thead>
          <tbody>{loading?<tr><td colSpan={6}>Loading audit trail…</td></tr>:rows.map(row=><tr key={row.id}>
            <td>{new Date(row.created_at).toLocaleString()}</td>
            <td><span className="status-badge acknowledged">{row.action}</span></td>
            <td>{row.entity_type}</td>
            <td>{row.entity_id?shortId(row.entity_id):"—"}</td>
            <td>{row.station_id?shortId(row.station_id):"Platform"}</td>
            <td>{row.actor_user_id?shortId(row.actor_user_id):"System"}</td>
          </tr>)}</tbody>
        </table></div>
        {!loading&&rows.length===0&&<div className="empty-state"><strong>No administrative actions recorded</strong>New membership and incident assignment changes will appear here.</div>}
      </section>
    </>
  );
}






