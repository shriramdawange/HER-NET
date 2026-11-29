-- Scoped notification delivery monitoring for the HER-NET operations console.
-- Only active admin memberships may read or acknowledge notifications for incidents
-- within their existing super-admin or station assignment scope.

create table if not exists public.admin_notification_acknowledgements (
  outbox_id uuid not null references public.notification_outbox(id) on delete cascade,
  acknowledged_by uuid not null references auth.users(id) on delete cascade,
  acknowledged_at timestamptz not null default now(),
  primary key (outbox_id, acknowledged_by)
);

alter table public.admin_notification_acknowledgements enable row level security;
revoke all on public.admin_notification_acknowledgements from anon, authenticated;

create or replace function public.admin_notification_delivery_feed(p_limit integer default 30)
returns table (
  outbox_id uuid,
  incident_id uuid,
  event_type text,
  channel text,
  delivery_status text,
  provider_status text,
  attempt_count integer,
  last_error text,
  created_at timestamptz,
  sent_at timestamptz,
  acknowledged_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  if not exists (
    select 1 from public.admin_memberships m
    where m.user_id = (select auth.uid()) and m.is_active = true
  ) then
    raise exception 'Active HER-NET administrator access required';
  end if;

  return query
  with scoped_outbox as (
    select
      o.id,
      case
        when coalesce(o.payload ->> 'incident_id', '') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
        then (o.payload ->> 'incident_id')::uuid
        else null
      end as incident_uuid,
      o.event_type, o.channel, o.status, o.provider_status,
      o.attempt_count, o.last_error, o.created_at, o.sent_at
    from public.notification_outbox o
  )
  select
    s.id, s.incident_uuid, s.event_type, s.channel, s.status,
    s.provider_status, s.attempt_count, s.last_error, s.created_at, s.sent_at,
    ack.latest_acknowledgement
  from scoped_outbox s
  left join lateral (
    select max(a.acknowledged_at) as latest_acknowledgement
    from public.admin_notification_acknowledgements a
    where a.outbox_id = s.id
  ) ack on true
  where s.incident_uuid is not null
    and private.can_access_incident(s.incident_uuid)
  order by s.created_at desc
  limit greatest(1, least(coalesce(p_limit, 30), 100));
end;
$function$;

create or replace function public.admin_acknowledge_notification(p_outbox_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_incident_id uuid;
  v_inserted integer;
begin
  if not exists (
    select 1 from public.admin_memberships m
    where m.user_id = (select auth.uid()) and m.is_active = true
  ) then
    raise exception 'Active HER-NET administrator access required';
  end if;

  select case
    when coalesce(o.payload ->> 'incident_id', '') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    then (o.payload ->> 'incident_id')::uuid
    else null
  end into v_incident_id
  from public.notification_outbox o
  where o.id = p_outbox_id;

  if v_incident_id is null or not private.can_access_incident(v_incident_id) then
    raise exception 'Notification is not visible in your incident scope';
  end if;

  insert into public.admin_notification_acknowledgements(outbox_id, acknowledged_by)
  values (p_outbox_id, (select auth.uid()))
  on conflict (outbox_id, acknowledged_by) do nothing;

  get diagnostics v_inserted = row_count;
  if v_inserted > 0 then
    insert into public.incident_events(emergency_id, actor_user_id, event_type, details)
    values (v_incident_id, (select auth.uid()), 'notification_acknowledged',
      jsonb_build_object('outbox_id', p_outbox_id));
  end if;
  return true;
end;
$function$;

revoke all on function public.admin_notification_delivery_feed(integer) from public, anon;
revoke all on function public.admin_acknowledge_notification(uuid) from public, anon;
grant execute on function public.admin_notification_delivery_feed(integer) to authenticated;
grant execute on function public.admin_acknowledge_notification(uuid) to authenticated;
