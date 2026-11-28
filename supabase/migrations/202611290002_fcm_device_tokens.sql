-- User-scoped FCM device registrations. Tokens are never publicly readable.
create table if not exists public.device_push_tokens (
  user_id uuid not null references auth.users(id) on delete cascade,
  token text not null,
  platform text not null check (platform in ('android', 'ios')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, token)
);

create index if not exists device_push_tokens_user_active_idx
  on public.device_push_tokens(user_id, is_active);

alter table public.device_push_tokens enable row level security;
grant select, insert, update, delete on public.device_push_tokens to authenticated;

drop policy if exists "users manage their own push devices" on public.device_push_tokens;
create policy "users manage their own push devices"
  on public.device_push_tokens
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
