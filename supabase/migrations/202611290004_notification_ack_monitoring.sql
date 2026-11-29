-- Notification acknowledgement + failure monitoring + Realtime for notification + responder offers.
-- Additive only. No data deleted. HER-NET is an MVP, not a certified emergency service.

-- ---------- Acknowledgement / attempt tracking on the outbox ----------
alter table public.notification_outbox
  add column if not exists acknowledged_at timestamptz,
  add column if not exists acknowledged_by uuid references auth.users(id) on delete set null,
  add column if not exists last_attempt_at timestamptz;

create index if not exists notification_outbox_ack_idx
  on public.notification_outbox(acknowledged_at);
create index if not exists notification_outbox_status_channel_idx
  on public.notification_outbox(status, channel, created_at);
create index if not exists notification_outbox_failed_idx
  on public.notification_outbox(status, last_attempt_at desc) where status = 'failed';

-- ---------- Acknowledgement RPC (recipient acknowledges receipt) ----------
-- notification_outbox has no client write policy; this SECURITY DEFINER fn is the only path.
create or replace function public.acknowledge_notification(p_notification_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_incident_id uuid;
  v_allowed boolean := false;
begin
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  select case
    when coalesce(o.payload ->> 'incident_id', '') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    then (o.payload ->> 'incident_id')::uuid
    else null
  end into v_incident_id
  from public.notification_outbox o
  where o.id = p_notification_id;

  select exists (
    select 1
    from public.notification_outbox o
    left join public.emergency_contacts c
      on c.id = o.contact_id and c.user_id = o.user_id
    where o.id = p_notification_id
      and (
        (o.contact_id is null and o.user_id = v_uid)
        or c.contact_user_id = v_uid
        or (
          v_incident_id is not null
          and exists (
            select 1 from public.admin_memberships m
            where m.user_id = v_uid and m.is_active = true
          )
          and private.can_access_incident(v_incident_id)
        )
      )
  ) into v_allowed;

  if not v_allowed then
    raise exception 'You are not an intended recipient or authorised operator for this notification';
  end if;

  update public.notification_outbox
  set acknowledged_at = coalesce(acknowledged_at, now()),
      acknowledged_by = coalesce(acknowledged_by, v_uid)
  where id = p_notification_id
    and status = 'sent';
  if not found then
    raise exception 'Only sent notifications can be acknowledged as received';
  end if;
end;
$$;
revoke all on function public.acknowledge_notification(uuid) from public, anon;
grant execute on function public.acknowledge_notification(uuid) to authenticated;

-- ---------- Failure monitoring (service/admin read; not exposed to mobile clients) ----------
create or replace view public.notification_outbox_failures as
  select id, user_id, contact_id, event_type, channel, status, provider_status,
         attempt_count, last_error, last_attempt_at, created_at, sent_at
  from public.notification_outbox
  where status = 'failed';

create or replace function public.notification_delivery_health()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_result jsonb;
begin
  if not exists (
    select 1 from public.admin_memberships m
    where m.user_id = auth.uid() and m.role = 'super_admin' and m.is_active = true
  ) then
    raise exception 'Active HER-NET super-admin access required';
  end if;

  select jsonb_build_object(
    'queued', count(*) filter (where status = 'queued'),
    'queued_fcm_push', count(*) filter (where status = 'queued' and channel = 'fcm_push'),
    'sent', count(*) filter (where status = 'sent'),
    'failed', count(*) filter (where status = 'failed'),
    'acknowledged', count(*) filter (where acknowledged_at is not null),
    'unacknowledged', count(*) filter (where acknowledged_at is null),
    'stuck_queued_older_than_15m', count(*) filter (where status = 'queued' and created_at < now() - interval '15 minutes'),
    'max_attempt_count', coalesce(max(attempt_count), 0)
  ) into v_result
  from public.notification_outbox;
  return v_result;
end;
$$;
revoke all on function public.notification_delivery_health() from public, anon;
grant execute on function public.notification_delivery_health() to authenticated;

-- Restrict failure views to server role / super admins; not for mobile clients.
revoke all on public.notification_outbox_failures from anon, authenticated;

-- ---------- Realtime publication (RLS still applies to postgres_changes) ----------
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='responder_offers') then
    alter publication supabase_realtime add table public.responder_offers;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='notification_outbox') then
    alter publication supabase_realtime add table public.notification_outbox;
  end if;
end $$;
