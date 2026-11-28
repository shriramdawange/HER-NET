-- Provider delivery metadata. A queued row is not proof of delivery.
alter table public.notification_outbox
  add column if not exists provider_message_id text,
  add column if not exists provider_status text,
  add column if not exists attempt_count integer not null default 0,
  add column if not exists last_error text;
