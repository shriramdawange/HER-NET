-- Capture reporter identity at SOS activation and maintain a hashed investigation snapshot.
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS phone_e164 text;
ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_phone_e164_format;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_phone_e164_format
  CHECK (phone_e164 IS NULL OR phone_e164 ~ '^\+[1-9][0-9]{7,14}$');

ALTER TABLE public.emergency_sessions
  ADD COLUMN IF NOT EXISTS reporter_name text,
  ADD COLUMN IF NOT EXISTS reporter_email text,
  ADD COLUMN IF NOT EXISTS reporter_phone text;

UPDATE public.profiles p
SET phone_e164 = NULLIF(u.raw_user_meta_data ->> 'phone_e164', '')
FROM auth.users u
WHERE u.id = p.id AND p.phone_e164 IS NULL;

UPDATE public.emergency_sessions s
SET
  reporter_name = COALESCE(NULLIF(p.display_name, 'HER-NET user'), NULLIF(u.raw_user_meta_data ->> 'display_name', ''), 'HER-NET user'),
  reporter_email = u.email,
  reporter_phone = COALESCE(p.phone_e164, NULLIF(u.phone, ''))
FROM auth.users u
LEFT JOIN public.profiles p ON p.id = u.id
WHERE u.id = s.user_id;

CREATE OR REPLACE FUNCTION private.handle_new_user()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  INSERT INTO public.profiles (id, display_name, phone_e164)
  VALUES (
    NEW.id,
    COALESCE(NULLIF(NEW.raw_user_meta_data ->> 'display_name', ''), 'HER-NET user'),
    NULLIF(NEW.raw_user_meta_data ->> 'phone_e164', '')
  )
  ON CONFLICT (id) DO UPDATE
  SET
    display_name = CASE WHEN public.profiles.display_name = 'HER-NET user'
      THEN EXCLUDED.display_name ELSE public.profiles.display_name END,
    phone_e164 = COALESCE(public.profiles.phone_e164, EXCLUDED.phone_e164);
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION private.handle_new_user() FROM PUBLIC, anon, authenticated;

CREATE TABLE IF NOT EXISTS public.incident_investigation_snapshots (
  emergency_id uuid PRIMARY KEY REFERENCES public.emergency_sessions(id) ON DELETE CASCADE,
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  report_json jsonb NOT NULL,
  sha256 text NOT NULL,
  is_final boolean NOT NULL DEFAULT false,
  generated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS incident_investigation_snapshots_generated_idx
  ON public.incident_investigation_snapshots(generated_at DESC);

ALTER TABLE public.incident_investigation_snapshots ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.incident_investigation_snapshots FROM anon;
REVOKE INSERT, UPDATE, DELETE ON public.incident_investigation_snapshots FROM authenticated;
GRANT SELECT ON public.incident_investigation_snapshots TO authenticated;

DROP POLICY IF EXISTS "reporter and authorized police can read investigation snapshots"
  ON public.incident_investigation_snapshots;
CREATE POLICY "reporter and authorized police can read investigation snapshots"
ON public.incident_investigation_snapshots
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.emergency_sessions s
    WHERE s.id = emergency_id
      AND (s.user_id = (SELECT auth.uid()) OR (SELECT private.can_access_incident(s.id)))
  )
);

CREATE OR REPLACE FUNCTION private.refresh_incident_investigation_snapshot()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_emergency_id uuid;
  v_payload jsonb;
  v_report jsonb;
  v_final boolean;
BEGIN
  IF TG_TABLE_NAME = 'emergency_sessions' THEN
    IF TG_OP = 'DELETE' THEN v_emergency_id := OLD.id; ELSE v_emergency_id := NEW.id; END IF;
  ELSIF TG_TABLE_NAME = 'notification_outbox' THEN
    IF TG_OP = 'DELETE' THEN v_payload := OLD.payload; ELSE v_payload := NEW.payload; END IF;
    BEGIN
      v_emergency_id := NULLIF(v_payload ->> 'incident_id', '')::uuid;
    EXCEPTION WHEN invalid_text_representation THEN
      v_emergency_id := NULL;
    END;
  ELSE
    IF TG_OP = 'DELETE' THEN v_emergency_id := OLD.emergency_id; ELSE v_emergency_id := NEW.emergency_id; END IF;
  END IF;

  IF v_emergency_id IS NULL THEN
    IF TG_OP = 'DELETE' THEN RETURN OLD; ELSE RETURN NEW; END IF;
  END IF;

  SELECT jsonb_build_object(
    'schema_version', 1,
    'incident', jsonb_build_object(
      'id', s.id, 'status', s.status, 'trigger_type', s.trigger_type,
      'latitude', s.latitude, 'longitude', s.longitude, 'accuracy_m', s.accuracy_m,
      'started_at', s.started_at, 'ended_at', s.ended_at
    ),
    'reporter', jsonb_build_object(
      'user_id', s.user_id,
      'full_name', COALESCE(NULLIF(s.reporter_name, ''), NULLIF(p.display_name, 'HER-NET user'), 'HER-NET user'),
      'email', s.reporter_email,
      'phone', s.reporter_phone
    ),
    'timeline', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', e.id, 'event_type', e.event_type, 'actor_user_id', e.actor_user_id,
        'actor_name', ap.display_name, 'details', e.details, 'created_at', e.created_at
      ) ORDER BY e.created_at, e.id)
      FROM public.incident_events e
      LEFT JOIN public.profiles ap ON ap.id = e.actor_user_id
      WHERE e.emergency_id = s.id
    ), '[]'::jsonb),
    'station_assignment', COALESCE((
      SELECT jsonb_build_object(
        'assignment_id', a.id, 'station_id', a.station_id, 'station_name', st.name,
        'station_city', st.city, 'status', a.status, 'assigned_by', a.assigned_by,
        'assigned_at', a.assigned_at, 'acknowledged_at', a.acknowledged_at, 'resolved_at', a.resolved_at
      )
      FROM public.incident_assignments a
      JOIN public.police_stations st ON st.id = a.station_id
      WHERE a.emergency_id = s.id
      LIMIT 1
    ), '{}'::jsonb),
    'responder_offers', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'offer_id', o.id, 'responder_user_id', o.responder_id, 'responder_name', rp.display_name,
        'status', o.status, 'approximate_distance_m', o.approximate_distance_m,
        'created_at', o.created_at, 'accepted_at', o.accepted_at, 'expires_at', o.expires_at
      ) ORDER BY o.created_at, o.id)
      FROM public.responder_offers o
      LEFT JOIN public.profiles rp ON rp.id = o.responder_id
      WHERE o.emergency_id = s.id
    ), '[]'::jsonb),
    'notification_delivery', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'outbox_id', n.id, 'event_type', n.event_type, 'channel', n.channel,
        'status', n.status, 'provider_status', n.provider_status, 'attempt_count', n.attempt_count,
        'last_error', n.last_error, 'created_at', n.created_at, 'last_attempt_at', n.last_attempt_at,
        'sent_at', n.sent_at, 'contact_name', c.contact_name, 'contact_phone', c.phone_e164
      ) ORDER BY n.created_at, n.id)
      FROM public.notification_outbox n
      LEFT JOIN public.emergency_contacts c ON c.id = n.contact_id
      WHERE n.payload ->> 'incident_id' = s.id::text
    ), '[]'::jsonb),
    'evidence_objects', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'evidence_id', ev.id, 'media_type', ev.media_type, 'captured_at', ev.captured_at,
        'sha256', ev.sha256, 'created_at', ev.created_at
      ) ORDER BY ev.created_at, ev.id)
      FROM public.evidence_objects ev WHERE ev.emergency_id = s.id
    ), '[]'::jsonb)
  )
  INTO v_report
  FROM public.emergency_sessions s
  LEFT JOIN public.profiles p ON p.id = s.user_id
  WHERE s.id = v_emergency_id;

  IF v_report IS NULL THEN
    IF TG_OP = 'DELETE' THEN RETURN OLD; ELSE RETURN NEW; END IF;
  END IF;

  v_final := (v_report #>> '{incident,status}') IN ('resolved', 'cancelled');

  INSERT INTO public.incident_investigation_snapshots AS existing (
    emergency_id, version, report_json, sha256, is_final, generated_at
  )
  VALUES (
    v_emergency_id, 1, v_report,
    encode(extensions.digest(convert_to(v_report::text, 'UTF8'), 'sha256'), 'hex'),
    v_final, now()
  )
  ON CONFLICT (emergency_id) DO UPDATE
  SET
    version = existing.version + 1,
    report_json = EXCLUDED.report_json,
    sha256 = EXCLUDED.sha256,
    is_final = EXCLUDED.is_final,
    generated_at = EXCLUDED.generated_at;

  IF TG_OP = 'DELETE' THEN RETURN OLD; ELSE RETURN NEW; END IF;
END;
$$;
REVOKE ALL ON FUNCTION private.refresh_incident_investigation_snapshot() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS refresh_snapshot_from_emergency_session ON public.emergency_sessions;
CREATE TRIGGER refresh_snapshot_from_emergency_session
AFTER INSERT OR UPDATE ON public.emergency_sessions
FOR EACH ROW EXECUTE FUNCTION private.refresh_incident_investigation_snapshot();

DROP TRIGGER IF EXISTS refresh_snapshot_from_incident_events ON public.incident_events;
CREATE TRIGGER refresh_snapshot_from_incident_events
AFTER INSERT ON public.incident_events
FOR EACH ROW EXECUTE FUNCTION private.refresh_incident_investigation_snapshot();

DROP TRIGGER IF EXISTS refresh_snapshot_from_incident_assignments ON public.incident_assignments;
CREATE TRIGGER refresh_snapshot_from_incident_assignments
AFTER INSERT OR UPDATE OR DELETE ON public.incident_assignments
FOR EACH ROW EXECUTE FUNCTION private.refresh_incident_investigation_snapshot();

DROP TRIGGER IF EXISTS refresh_snapshot_from_responder_offers ON public.responder_offers;
CREATE TRIGGER refresh_snapshot_from_responder_offers
AFTER INSERT OR UPDATE ON public.responder_offers
FOR EACH ROW EXECUTE FUNCTION private.refresh_incident_investigation_snapshot();

DROP TRIGGER IF EXISTS refresh_snapshot_from_notification_outbox ON public.notification_outbox;
CREATE TRIGGER refresh_snapshot_from_notification_outbox
AFTER INSERT OR UPDATE ON public.notification_outbox
FOR EACH ROW EXECUTE FUNCTION private.refresh_incident_investigation_snapshot();

DROP TRIGGER IF EXISTS refresh_snapshot_from_evidence_objects ON public.evidence_objects;
CREATE TRIGGER refresh_snapshot_from_evidence_objects
AFTER INSERT ON public.evidence_objects
FOR EACH ROW EXECUTE FUNCTION private.refresh_incident_investigation_snapshot();

-- Rebuild a full, hashed snapshot for every pre-existing session.
UPDATE public.emergency_sessions SET reporter_name = reporter_name;
