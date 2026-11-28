-- HER-NET core schema. Apply only to a dedicated project.
-- Privileged dispatch and exact-location release are handled by Edge Functions.
create extension if not exists pgcrypto;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'HER-NET user',
  station_alerts_enabled boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(nullif(new.raw_user_meta_data ->> 'display_name', ''), 'HER-NET user'))
  on conflict (id) do nothing;
  return new;
end;
$$;
revoke all on function private.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created_hernet on auth.users;
create trigger on_auth_user_created_hernet
after insert on auth.users
for each row execute procedure private.handle_new_user();

create table if not exists public.emergency_contacts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  contact_name text not null,
  phone_e164 text not null,
  relationship text,
  contact_user_id uuid references auth.users(id) on delete set null,
  notify_on_sos boolean not null default true,
  notify_on_station_arrival boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists emergency_contacts_user_idx on public.emergency_contacts(user_id);

create table if not exists public.police_stations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  city text,
  region text,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  arrival_radius_m integer not null default 150 check (arrival_radius_m between 50 and 500),
  emergency_phone text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists police_stations_active_idx on public.police_stations(is_active);

create table if not exists public.emergency_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  status text not null default 'active'
    check (status in ('active', 'responder_assigned', 'resolved', 'cancelled')),
  trigger_type text not null default 'manual_sos',
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  accuracy_m double precision,
  started_at timestamptz not null default now(),
  ended_at timestamptz
);
create index if not exists emergency_sessions_user_time_idx
  on public.emergency_sessions(user_id, started_at desc);

create table if not exists public.responder_verifications (
  user_id uuid primary key references auth.users(id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected', 'suspended')),
  verified_at timestamptz,
  verified_by uuid references auth.users(id),
  notes text,
  created_at timestamptz not null default now()
);

create table if not exists public.responder_presence (
  user_id uuid primary key references auth.users(id) on delete cascade,
  is_available boolean not null default false,
  last_latitude double precision check (last_latitude between -90 and 90),
  last_longitude double precision check (last_longitude between -180 and 180),
  updated_at timestamptz not null default now()
);

create table if not exists public.responder_offers (
  id uuid primary key default gen_random_uuid(),
  emergency_id uuid not null references public.emergency_sessions(id) on delete cascade,
  responder_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'declined', 'expired')),
  approximate_distance_m integer not null,
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  expires_at timestamptz not null default (now() + interval '3 minutes'),
  unique (emergency_id, responder_id)
);
create index if not exists responder_offers_responder_status_idx
  on public.responder_offers(responder_id, status, created_at desc);

create table if not exists public.station_visits (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  station_id uuid not null references public.police_stations(id) on delete restrict,
  arrival_at timestamptz not null default now(),
  departure_at timestamptz,
  accuracy_m double precision,
  notification_status text not null default 'queued'
    check (notification_status in ('queued', 'sent', 'failed', 'not_configured'))
);
create unique index if not exists station_visits_one_open_visit_per_station
  on public.station_visits(user_id, station_id) where departure_at is null;
create index if not exists station_visits_user_time_idx
  on public.station_visits(user_id, arrival_at desc);

create table if not exists public.incident_events (
  id uuid primary key default gen_random_uuid(),
  emergency_id uuid not null references public.emergency_sessions(id) on delete cascade,
  actor_user_id uuid references auth.users(id) on delete set null,
  event_type text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index if not exists incident_events_incident_time_idx
  on public.incident_events(emergency_id, created_at);

create table if not exists public.notification_outbox (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  contact_id uuid references public.emergency_contacts(id) on delete set null,
  event_type text not null,
  channel text not null default 'provider_not_configured',
  payload jsonb not null default '{}'::jsonb,
  status text not null default 'queued' check (status in ('queued', 'sent', 'failed')),
  created_at timestamptz not null default now(),
  sent_at timestamptz
);
create index if not exists notification_outbox_status_idx on public.notification_outbox(status, created_at);

create table if not exists public.evidence_objects (
  id uuid primary key default gen_random_uuid(),
  emergency_id uuid not null references public.emergency_sessions(id) on delete cascade,
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  object_path text not null unique,
  media_type text not null,
  captured_at timestamptz not null default now(),
  sha256 text,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.emergency_contacts enable row level security;
alter table public.police_stations enable row level security;
alter table public.emergency_sessions enable row level security;
alter table public.responder_verifications enable row level security;
alter table public.responder_presence enable row level security;
alter table public.responder_offers enable row level security;
alter table public.station_visits enable row level security;
alter table public.incident_events enable row level security;
alter table public.notification_outbox enable row level security;
alter table public.evidence_objects enable row level security;

drop policy if exists "profile owner can read" on public.profiles;
create policy "profile owner can read" on public.profiles
  for select to authenticated using (id = (select auth.uid()));
drop policy if exists "profile owner can update" on public.profiles;
create policy "profile owner can update" on public.profiles
  for update to authenticated using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

drop policy if exists "contacts owner can manage" on public.emergency_contacts;
create policy "contacts owner can manage" on public.emergency_contacts
  for all to authenticated using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists "authenticated users can read active stations" on public.police_stations;
create policy "authenticated users can read active stations" on public.police_stations
  for select to authenticated using (is_active = true);

drop policy if exists "incident owner can read sessions" on public.emergency_sessions;
create policy "incident owner can read sessions" on public.emergency_sessions
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists "user can read own responder verification" on public.responder_verifications;
create policy "user can read own responder verification" on public.responder_verifications
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists "responder can manage own presence" on public.responder_presence;
create policy "responder can manage own presence" on public.responder_presence
  for all to authenticated using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists "responder can read own offers" on public.responder_offers;
create policy "responder can read own offers" on public.responder_offers
  for select to authenticated using (responder_id = (select auth.uid()));

drop policy if exists "user can read own station visits" on public.station_visits;
create policy "user can read own station visits" on public.station_visits
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists "incident owner can read events" on public.incident_events;
create policy "incident owner can read events" on public.incident_events
  for select to authenticated using (
    exists (
      select 1 from public.emergency_sessions s
      where s.id = emergency_id and s.user_id = (select auth.uid())
    )
  );

drop policy if exists "evidence owner can read metadata" on public.evidence_objects;
create policy "evidence owner can read metadata" on public.evidence_objects
  for select to authenticated using (owner_user_id = (select auth.uid()));

-- Outbox is intentionally inaccessible to mobile clients. Edge Functions use the service role.
revoke all on public.notification_outbox from anon, authenticated;
revoke insert, update, delete on public.emergency_sessions from anon, authenticated;
revoke insert, update, delete on public.responder_offers from anon, authenticated;
revoke insert, update, delete on public.station_visits from anon, authenticated;
revoke insert, update, delete on public.incident_events from anon, authenticated;
revoke insert, update, delete on public.responder_verifications from anon, authenticated;
revoke insert, update, delete on public.evidence_objects from anon, authenticated;

grant select, update on public.profiles to authenticated;
grant select, insert, update, delete on public.emergency_contacts to authenticated;
grant select on public.police_stations to authenticated;
grant select on public.emergency_sessions to authenticated;
grant select on public.responder_verifications to authenticated;
grant select, insert, update on public.responder_presence to authenticated;
grant select on public.responder_offers to authenticated;
grant select on public.station_visits to authenticated;
grant select on public.incident_events to authenticated;
grant select on public.evidence_objects to authenticated;

insert into storage.buckets (id, name, public)
values ('incident-evidence', 'incident-evidence', false)
on conflict (id) do nothing;

drop policy if exists "evidence owner can upload into own folder" on storage.objects;
create policy "evidence owner can upload into own folder"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'incident-evidence'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);
drop policy if exists "evidence owner can read own folder" on storage.objects;
create policy "evidence owner can read own folder"
on storage.objects for select to authenticated
using (
  bucket_id = 'incident-evidence'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);
