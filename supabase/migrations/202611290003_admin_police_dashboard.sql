-- HER-NET police and super-admin control plane.
-- The first super-admin must be bootstrapped by the project owner (see docs/ADMIN_DASHBOARD.md).
-- Ordinary users cannot grant themselves administrative roles.

create table if not exists public.admin_memberships (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('super_admin', 'police_admin', 'police_officer')),
  station_id uuid references public.police_stations(id) on delete restrict,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint admin_memberships_station_scope check (
    (role = 'super_admin' and station_id is null)
    or (role in ('police_admin', 'police_officer') and station_id is not null)
  )
);

create index if not exists admin_memberships_station_active_idx
  on public.admin_memberships(station_id, is_active, role);

create table if not exists public.incident_assignments (
  id uuid primary key default gen_random_uuid(),
  emergency_id uuid not null unique references public.emergency_sessions(id) on delete cascade,
  station_id uuid not null references public.police_stations(id) on delete restrict,
  assigned_by uuid not null references auth.users(id) on delete restrict,
  status text not null default 'assigned'
    check (status in ('assigned', 'acknowledged', 'resolved', 'cancelled')),
  assigned_at timestamptz not null default now(),
  acknowledged_at timestamptz,
  resolved_at timestamptz,
  updated_at timestamptz not null default now()
);

create index if not exists incident_assignments_station_status_idx
  on public.incident_assignments(station_id, status, assigned_at desc);

create table if not exists public.admin_audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_user_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  station_id uuid references public.police_stations(id) on delete set null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists admin_audit_logs_station_created_idx
  on public.admin_audit_logs(station_id, created_at desc);
create index if not exists admin_audit_logs_created_idx
  on public.admin_audit_logs(created_at desc);

alter table public.police_stations
  add column if not exists is_verified boolean not null default false,
  add column if not exists verification_source text,
  add column if not exists verified_at timestamptz,
  add column if not exists verified_by uuid references auth.users(id) on delete set null;

create or replace function private.is_super_admin()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.admin_memberships m
    where m.user_id = (select auth.uid())
      and m.role = 'super_admin' and m.is_active = true
  );
$$;

create or replace function private.has_station_access(p_station_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $
  select exists (
    select 1
    from public.admin_memberships m
    join public.police_stations s on s.id = m.station_id
    where m.user_id = (select auth.uid())
      and m.station_id = p_station_id
      and m.role in ('police_admin', 'police_officer')
      and m.is_active = true
      and s.is_active = true
      and s.is_verified = true
  );
$;

create or replace function private.can_access_incident(p_emergency_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $
  select private.is_super_admin()
    or exists (
      select 1
      from public.incident_assignments a
      join public.admin_memberships m on m.station_id = a.station_id
      join public.police_stations s on s.id = a.station_id
      where a.emergency_id = p_emergency_id
        and m.user_id = (select auth.uid())
        and m.role in ('police_admin', 'police_officer')
        and m.is_active = true
        and s.is_active = true
        and s.is_verified = true
    );
$;

create or replace function private.write_admin_audit_log()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
  v_entity_id uuid;
  v_station_id uuid;
  v_action text := lower(tg_op);
  v_details jsonb := '{}'::jsonb;
begin
  if tg_table_name = 'admin_memberships' then
    if tg_op = 'DELETE' then
      v_entity_id := old.user_id;
      v_station_id := old.station_id;
      v_details := jsonb_build_object('role', old.role, 'is_active', old.is_active);
    else
      v_entity_id := new.user_id;
      v_station_id := new.station_id;
      v_details := jsonb_build_object('role', new.role, 'is_active', new.is_active);
    end if;
  else
    if tg_op = 'DELETE' then
      v_entity_id := old.emergency_id;
      v_station_id := old.station_id;
      v_details := jsonb_build_object('status', old.status);
    else
      v_entity_id := new.emergency_id;
      v_station_id := new.station_id;
      v_details := jsonb_build_object('status', new.status, 'assignment_id', new.id);
    end if;
  end if;

  insert into public.admin_audit_logs(actor_user_id, action, entity_type, entity_id, station_id, details)
  values (
    v_actor, v_action,
    case when tg_table_name = 'admin_memberships' then 'admin_membership' else 'incident_assignment' end,
    v_entity_id, v_station_id, v_details
  );

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

revoke all on function private.is_super_admin() from public, anon;
revoke all on function private.has_station_access(uuid) from public, anon;
revoke all on function private.can_access_incident(uuid) from public, anon;
revoke all on function private.write_admin_audit_log() from public, anon, authenticated;
grant execute on function private.is_super_admin() to authenticated;
grant execute on function private.has_station_access(uuid) to authenticated;
grant execute on function private.can_access_incident(uuid) to authenticated;
grant usage on schema private to authenticated;

drop trigger if exists audit_admin_membership_changes on public.admin_memberships;
create trigger audit_admin_membership_changes
after insert or update or delete on public.admin_memberships
for each row execute function private.write_admin_audit_log();

drop trigger if exists audit_incident_assignment_changes on public.incident_assignments;
create trigger audit_incident_assignment_changes
after insert or update or delete on public.incident_assignments
for each row execute function private.write_admin_audit_log();

alter table public.admin_memberships enable row level security;
alter table public.incident_assignments enable row level security;
alter table public.admin_audit_logs enable row level security;

grant select, insert, update, delete on public.admin_memberships to authenticated;
grant select, insert, delete on public.incident_assignments to authenticated;
revoke update on public.incident_assignments from authenticated;
grant update (status, acknowledged_at, resolved_at, updated_at)
  on public.incident_assignments to authenticated;
grant select on public.admin_audit_logs to authenticated;
grant select, insert, update, delete on public.responder_verifications to authenticated;
grant select, insert, update, delete on public.police_stations to authenticated;
grant select on public.profiles to authenticated;
grant select on public.emergency_sessions to authenticated;
grant select on public.incident_events to authenticated;
grant select on public.responder_offers to authenticated;
grant select on public.responder_presence to authenticated;
grant select on public.station_visits to authenticated;

drop policy if exists "members can read own admin membership" on public.admin_memberships;
create policy "members can read own admin membership"
on public.admin_memberships for select to authenticated
using (user_id = (select auth.uid()) or (select private.is_super_admin()));

drop policy if exists "super admins manage memberships" on public.admin_memberships;
create policy "super admins manage memberships"
on public.admin_memberships for all to authenticated
using ((select private.is_super_admin()))
with check (
  (select private.is_super_admin())
  and role in ('police_admin', 'police_officer')
  and station_id is not null
  and exists (
    select 1 from public.police_stations s
    where s.id = station_id and s.is_active = true and s.is_verified = true
  )
);

drop policy if exists "super admins read all incident assignments" on public.incident_assignments;
create policy "super admins read all incident assignments"
on public.incident_assignments for select to authenticated
using ((select private.is_super_admin()));

drop policy if exists "station members read assigned incidents" on public.incident_assignments;
create policy "station members read assigned incidents"
on public.incident_assignments for select to authenticated
using ((select private.has_station_access(station_id)));

drop policy if exists "super admins assign incidents" on public.incident_assignments;
create policy "super admins assign incidents"
on public.incident_assignments for insert to authenticated
with check (
  (select private.is_super_admin())
  and assigned_by = (select auth.uid())
  and exists (
    select 1 from public.police_stations s
    where s.id = station_id and s.is_active = true and s.is_verified = true
  )
);

drop policy if exists "super admins remove assignments" on public.incident_assignments;
create policy "super admins remove assignments"
on public.incident_assignments for delete to authenticated
using ((select private.is_super_admin()));

drop policy if exists "station members update assignment status" on public.incident_assignments;
create policy "station members update assignment status"
on public.incident_assignments for update to authenticated
using ((select private.is_super_admin()) or (select private.has_station_access(station_id)))
with check (
  ((select private.is_super_admin()) or (select private.has_station_access(station_id)))
  and status in ('acknowledged', 'resolved')
);

drop policy if exists "super admins read audit logs" on public.admin_audit_logs;
create policy "super admins read audit logs"
on public.admin_audit_logs for select to authenticated
using ((select private.is_super_admin()));

drop policy if exists "station members read station audit logs" on public.admin_audit_logs;
create policy "station members read station audit logs"
on public.admin_audit_logs for select to authenticated
using (station_id is not null and (select private.has_station_access(station_id)));

drop policy if exists "super admins read all user profiles" on public.profiles;
create policy "super admins read all user profiles"
on public.profiles for select to authenticated
using ((select private.is_super_admin()));

drop policy if exists "police view profile of assigned incident owner" on public.profiles;
create policy "police view profile of assigned incident owner"
on public.profiles for select to authenticated
using (
  exists (
    select 1 from public.emergency_sessions s
    where s.user_id = profiles.id
      and (select private.can_access_incident(s.id))
  )
);

drop policy if exists "police can read assigned incident sessions" on public.emergency_sessions;
create policy "police can read assigned incident sessions"
on public.emergency_sessions for select to authenticated
using ((select private.can_access_incident(id)));

drop policy if exists "police can read events for assigned incident" on public.incident_events;
create policy "police can read events for assigned incident"
on public.incident_events for select to authenticated
using ((select private.can_access_incident(emergency_id)));

drop policy if exists "police can read responder offers for assigned incident" on public.responder_offers;
create policy "police can read responder offers for assigned incident"
on public.responder_offers for select to authenticated
using ((select private.can_access_incident(emergency_id)));

drop policy if exists "super admins manage responder verification" on public.responder_verifications;
create policy "super admins manage responder verification"
on public.responder_verifications for all to authenticated
using ((select private.is_super_admin()))
with check ((select private.is_super_admin()));

drop policy if exists "super admins read responder presence" on public.responder_presence;
create policy "super admins read responder presence"
on public.responder_presence for select to authenticated
using ((select private.is_super_admin()));

drop policy if exists "super admins manage police stations" on public.police_stations;
create policy "super admins manage police stations"
on public.police_stations for all to authenticated
using ((select private.is_super_admin()))
with check ((select private.is_super_admin()));

drop policy if exists "super admins read station visits" on public.station_visits;
create policy "super admins read station visits"
on public.station_visits for select to authenticated
using ((select private.is_super_admin()));

drop policy if exists "station members read own station visits" on public.station_visits;
create policy "station members read own station visits"
on public.station_visits for select to authenticated
using ((select private.has_station_access(station_id)));

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'emergency_sessions') then
    alter publication supabase_realtime add table public.emergency_sessions;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'incident_assignments') then
    alter publication supabase_realtime add table public.incident_assignments;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'incident_events') then
    alter publication supabase_realtime add table public.incident_events;
  end if;
end $$;


do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'admin_audit_logs'
  ) then
    alter publication supabase_realtime add table public.admin_audit_logs;
  end if;
end $$;


create or replace function private.log_police_station_audit()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_row public.police_stations;
begin
  if tg_op = 'DELETE' then v_row := old; else v_row := new; end if;
  insert into public.admin_audit_logs(actor_user_id, action, entity_type, entity_id, station_id, details)
  values (
    (select auth.uid()), lower(tg_op), 'police_station', v_row.id, v_row.id,
    jsonb_build_object(
      'name', v_row.name, 'is_active', v_row.is_active, 'is_verified', v_row.is_verified,
      'verification_source', v_row.verification_source, 'verified_at', v_row.verified_at,
      'verified_by', v_row.verified_by
    )
  );
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

create or replace function private.log_responder_verification_audit()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_row public.responder_verifications;
begin
  if tg_op = 'DELETE' then v_row := old; else v_row := new; end if;
  insert into public.admin_audit_logs(actor_user_id, action, entity_type, entity_id, station_id, details)
  values (
    (select auth.uid()), lower(tg_op), 'responder_verification', v_row.user_id, null,
    jsonb_build_object('status', v_row.status, 'verified_at', v_row.verified_at, 'verified_by', v_row.verified_by)
  );
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

revoke all on function private.log_police_station_audit() from public, anon, authenticated;
revoke all on function private.log_responder_verification_audit() from public, anon, authenticated;

drop trigger if exists audit_police_station_changes on public.police_stations;
create trigger audit_police_station_changes after insert or update or delete
on public.police_stations for each row execute function private.log_police_station_audit();

drop trigger if exists audit_responder_verification_changes on public.responder_verifications;
create trigger audit_responder_verification_changes after insert or update or delete
on public.responder_verifications for each row execute function private.log_responder_verification_audit();


-- Only verified active station records are visible to ordinary app accounts.
drop policy if exists "authenticated users can read active stations" on public.police_stations;
drop policy if exists "authenticated users can read verified active stations" on public.police_stations;
create policy "authenticated users can read verified active stations"
on public.police_stations for select to authenticated
using (is_active = true and is_verified = true);
