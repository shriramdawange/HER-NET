-- Preserve the exact SOS activation point separately from later live GPS updates.
ALTER TABLE public.emergency_sessions
  ADD COLUMN IF NOT EXISTS initial_latitude double precision,
  ADD COLUMN IF NOT EXISTS initial_longitude double precision,
  ADD COLUMN IF NOT EXISTS initial_accuracy_m double precision,
  ADD COLUMN IF NOT EXISTS initial_location_captured_at timestamptz,
  ADD COLUMN IF NOT EXISTS initial_location_source text;

-- Historical sessions predate immutable activation coordinates. Preserve the
-- best available coordinate but label it honestly rather than claiming it was
-- captured at the original tap.
UPDATE public.emergency_sessions
SET
  initial_latitude = latitude,
  initial_longitude = longitude,
  initial_accuracy_m = accuracy_m,
  initial_location_captured_at = started_at,
  initial_location_source = 'legacy_current_position_at_migration'
WHERE initial_latitude IS NULL
   OR initial_longitude IS NULL
   OR initial_location_captured_at IS NULL
   OR initial_location_source IS NULL;

ALTER TABLE public.emergency_sessions
  ALTER COLUMN initial_location_source SET DEFAULT 'sos_activation';

CREATE TABLE IF NOT EXISTS public.incident_location_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  emergency_id uuid NOT NULL REFERENCES public.emergency_sessions(id) ON DELETE CASCADE,
  actor_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  location_type text NOT NULL CHECK (location_type IN ('sos_activation', 'live_update')),
  latitude double precision NOT NULL CHECK (latitude BETWEEN -90 AND 90),
  longitude double precision NOT NULL CHECK (longitude BETWEEN -180 AND 180),
  accuracy_m double precision,
  captured_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS incident_location_history_time_idx
  ON public.incident_location_history(emergency_id, captured_at, id);

ALTER TABLE public.incident_location_history ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.incident_location_history FROM anon;
REVOKE INSERT, UPDATE, DELETE ON public.incident_location_history FROM authenticated;
GRANT SELECT ON public.incident_location_history TO authenticated;

DROP POLICY IF EXISTS "reporter and authorized police can read incident location history"
  ON public.incident_location_history;
CREATE POLICY "reporter and authorized police can read incident location history"
ON public.incident_location_history
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.emergency_sessions s
    WHERE s.id = emergency_id
      AND (s.user_id = (SELECT auth.uid()) OR (SELECT private.can_access_incident(s.id)))
  )
);

-- The base incident snapshot trigger runs first. These zz_ triggers enrich that
-- snapshot after every base refresh so location history is never lost when
-- status, events, assignments, offers or notification outcomes change.
CREATE OR REPLACE FUNCTION private.enrich_incident_location_snapshot()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_emergency_id uuid;
  v_payload jsonb;
  v_session public.emergency_sessions;
  v_initial jsonb;
  v_history jsonb;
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

  SELECT * INTO v_session
  FROM public.emergency_sessions
  WHERE id = v_emergency_id;

  IF NOT FOUND THEN
    IF TG_OP = 'DELETE' THEN RETURN OLD; ELSE RETURN NEW; END IF;
  END IF;

  v_initial := jsonb_build_object(
    'latitude', v_session.initial_latitude,
    'longitude', v_session.initial_longitude,
    'accuracy_m', v_session.initial_accuracy_m,
    'captured_at', v_session.initial_location_captured_at,
    'source', COALESCE(v_session.initial_location_source, 'unknown')
  );

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', h.id,
    'type', h.location_type,
    'actor_user_id', h.actor_user_id,
    'latitude', h.latitude,
    'longitude', h.longitude,
    'accuracy_m', h.accuracy_m,
    'captured_at', h.captured_at
  ) ORDER BY h.captured_at, h.id), '[]'::jsonb)
  INTO v_history
  FROM public.incident_location_history h
  WHERE h.emergency_id = v_emergency_id;

  UPDATE public.incident_investigation_snapshots
  SET
    report_json = jsonb_set(
      jsonb_set(report_json, '{initial_location}', v_initial, true),
      '{location_history}', v_history, true
    ),
    version = version + 1,
    sha256 = encode(
      extensions.digest(
        convert_to(jsonb_set(
          jsonb_set(report_json, '{initial_location}', v_initial, true),
          '{location_history}', v_history, true
        )::text, 'UTF8'),
        'sha256'
      ),
      'hex'
    ),
    generated_at = now()
  WHERE emergency_id = v_emergency_id;

  IF TG_OP = 'DELETE' THEN RETURN OLD; ELSE RETURN NEW; END IF;
END;
$$;

REVOKE ALL ON FUNCTION private.enrich_incident_location_snapshot() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS zz_enrich_location_snapshot_session ON public.emergency_sessions;
CREATE TRIGGER zz_enrich_location_snapshot_session
AFTER INSERT OR UPDATE ON public.emergency_sessions
FOR EACH ROW EXECUTE FUNCTION private.enrich_incident_location_snapshot();

DROP TRIGGER IF EXISTS zz_enrich_location_snapshot_events ON public.incident_events;
CREATE TRIGGER zz_enrich_location_snapshot_events
AFTER INSERT ON public.incident_events
FOR EACH ROW EXECUTE FUNCTION private.enrich_incident_location_snapshot();

DROP TRIGGER IF EXISTS zz_enrich_location_snapshot_assignments ON public.incident_assignments;
CREATE TRIGGER zz_enrich_location_snapshot_assignments
AFTER INSERT OR UPDATE OR DELETE ON public.incident_assignments
FOR EACH ROW EXECUTE FUNCTION private.enrich_incident_location_snapshot();

DROP TRIGGER IF EXISTS zz_enrich_location_snapshot_offers ON public.responder_offers;
CREATE TRIGGER zz_enrich_location_snapshot_offers
AFTER INSERT OR UPDATE ON public.responder_offers
FOR EACH ROW EXECUTE FUNCTION private.enrich_incident_location_snapshot();

DROP TRIGGER IF EXISTS zz_enrich_location_snapshot_notifications ON public.notification_outbox;
CREATE TRIGGER zz_enrich_location_snapshot_notifications
AFTER INSERT OR UPDATE ON public.notification_outbox
FOR EACH ROW EXECUTE FUNCTION private.enrich_incident_location_snapshot();

DROP TRIGGER IF EXISTS zz_enrich_location_snapshot_evidence ON public.evidence_objects;
CREATE TRIGGER zz_enrich_location_snapshot_evidence
AFTER INSERT ON public.evidence_objects
FOR EACH ROW EXECUTE FUNCTION private.enrich_incident_location_snapshot();

DROP TRIGGER IF EXISTS zz_enrich_location_snapshot_history ON public.incident_location_history;
CREATE TRIGGER zz_enrich_location_snapshot_history
AFTER INSERT ON public.incident_location_history
FOR EACH ROW EXECUTE FUNCTION private.enrich_incident_location_snapshot();

-- Add one best-available initial location record for each historical session.
INSERT INTO public.incident_location_history (
  emergency_id, actor_user_id, location_type, latitude, longitude, accuracy_m, captured_at
)
SELECT
  s.id, s.user_id, 'sos_activation', s.initial_latitude, s.initial_longitude,
  s.initial_accuracy_m, s.initial_location_captured_at
FROM public.emergency_sessions s
WHERE s.initial_latitude IS NOT NULL
  AND s.initial_longitude IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM public.incident_location_history h
    WHERE h.emergency_id = s.id AND h.location_type = 'sos_activation'
  );

-- The history trigger enriches older JSON snapshots with explicit location provenance.
