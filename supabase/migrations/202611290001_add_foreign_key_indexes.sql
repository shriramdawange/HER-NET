-- Cover foreign-key lookups used by joins and delete/update checks.
create index if not exists emergency_contacts_contact_user_idx
  on public.emergency_contacts(contact_user_id);
create index if not exists evidence_objects_emergency_idx
  on public.evidence_objects(emergency_id);
create index if not exists evidence_objects_owner_idx
  on public.evidence_objects(owner_user_id);
create index if not exists incident_events_actor_idx
  on public.incident_events(actor_user_id);
create index if not exists notification_outbox_contact_idx
  on public.notification_outbox(contact_id);
create index if not exists notification_outbox_user_idx
  on public.notification_outbox(user_id);
create index if not exists responder_verifications_verified_by_idx
  on public.responder_verifications(verified_by);
create index if not exists station_visits_station_idx
  on public.station_visits(station_id);
