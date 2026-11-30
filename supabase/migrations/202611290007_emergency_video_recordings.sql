-- HER-NET video recordings for emergency video calls.
-- Stores metadata for video recordings captured during emergency sessions.
-- Recordings are stored in the existing private `incident-evidence` Supabase Storage bucket.

create table if not exists public.video_recordings (
  id uuid primary key default gen_random_uuid(),
  emergency_id uuid not null references public.emergency_sessions(id) on delete cascade,
  owner_user_id uuid not null references auth.users(id) on delete cascade,
  object_path text not null unique,
  media_type text not null default 'video/webm',
  duration_seconds integer check (duration_seconds between 0 and 3600),
  file_size_bytes bigint check (file_size_bytes > 0 and file_size_bytes <= 52428800), -- 50 MB free-tier cap
  captured_at timestamptz not null default now(),
  jitsi_room text not null,
  sha256 text,
  created_at timestamptz not null default now()
);

create index if not exists video_recordings_emergency_idx on public.video_recordings(emergency_id);
create index if not exists video_recordings_owner_idx on public.video_recordings(owner_user_id);

alter table public.video_recordings enable row level security;

-- Owner can read and insert their own recordings
drop policy if exists "video owner can read own recordings" on public.video_recordings;
create policy "video owner can read own recordings"
  on public.video_recordings for select to authenticated
  using (owner_user_id = (select auth.uid()));

drop policy if exists "video owner can insert own recordings" on public.video_recordings;
create policy "video owner can insert own recordings"
  on public.video_recordings for insert to authenticated
  with check (owner_user_id = (select auth.uid()));

-- Super admin can read all recordings
drop policy if exists "super admins read all video recordings" on public.video_recordings;
create policy "super admins read all video recordings"
  on public.video_recordings for select to authenticated
  using ((select private.is_super_admin()));

-- Police with station access can read recordings for assigned incidents
drop policy if exists "police can read recordings for assigned incident" on public.video_recordings;
create policy "police can read recordings for assigned incident"
  on public.video_recordings for select to authenticated
  using (
    exists (
      select 1 from public.emergency_sessions s
      where s.id = emergency_id
        and (select private.can_access_incident(s.id))
    )
  );

-- Grant select and insert to authenticated (RLS policies further restrict)
grant select on public.video_recordings to authenticated;
grant insert on public.video_recordings to authenticated;

-- Add to realtime publication
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'video_recordings'
  ) then
    alter publication supabase_realtime add table public.video_recordings;
  end if;
end $$;