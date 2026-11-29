-- OSM police-station discovery layer.
-- Imported map data is a candidate directory only. It must never be used for dispatch,
-- responder assignment or station-arrival detection until separately verified.
create table if not exists public.police_station_candidates (
  id uuid primary key default gen_random_uuid(),
  osm_type text not null check (osm_type in ('node','way','relation')),
  osm_id bigint not null,
  name text,
  city text,
  district text,
  region text not null default 'Maharashtra',
  latitude double precision not null check (latitude >= -90 and latitude <= 90),
  longitude double precision not null check (longitude >= -180 and longitude <= 180),
  tags jsonb not null default '{}'::jsonb,
  source_url text not null,
  review_status text not null default 'pending'
    check (review_status in ('pending','approved','rejected')),
  imported_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (osm_type, osm_id)
);

create index if not exists police_station_candidates_location_idx
  on public.police_station_candidates(latitude, longitude);
create index if not exists police_station_candidates_district_idx
  on public.police_station_candidates(district);
create index if not exists police_station_candidates_review_idx
  on public.police_station_candidates(review_status, imported_at desc);

alter table public.police_station_candidates enable row level security;

drop policy if exists "authenticated users can read OSM station candidates"
  on public.police_station_candidates;
create policy "authenticated users can read OSM station candidates"
  on public.police_station_candidates
  for select to authenticated
  using (true);

drop policy if exists "super admins manage OSM station candidates"
  on public.police_station_candidates;
create policy "super admins manage OSM station candidates"
  on public.police_station_candidates
  for all to authenticated
  using (private.is_super_admin())
  with check (private.is_super_admin());

revoke all on public.police_station_candidates from anon;
revoke insert, update, delete on public.police_station_candidates from authenticated;
grant select on public.police_station_candidates to authenticated;

comment on table public.police_station_candidates is
  'Unverified discovery-only police station candidates imported from OpenStreetMap. Never use for dispatch or geofence/check-in until cross-checked and separately entered into public.police_stations.';
comment on column public.police_station_candidates.review_status is
  'OSM candidate review status. Not police operational availability.';
