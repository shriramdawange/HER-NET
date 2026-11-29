create table if not exists public.incident_location_access (
 id uuid primary key default gen_random_uuid(),
 emergency_id uuid not null references public.emergency_sessions(id) on delete cascade,
 woman_user_id uuid not null references auth.users(id) on delete cascade,
 responder_user_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'pending' check (status in ('pending','approved','rejected','revoked')),
 requested_at timestamptz not null default now(),
 decided_at timestamptz,
 expires_at timestamptz not null default (now() + interval '30 minutes'),
 unique (emergency_id,responder_user_id)
);
create index if not exists incident_location_access_woman_idx on public.incident_location_access(woman_user_id,status,requested_at desc);
create index if not exists incident_location_access_responder_idx on public.incident_location_access(responder_user_id,status,requested_at desc);
alter table public.incident_location_access enable row level security;
revoke all on public.incident_location_access from anon, authenticated;
