-- REVIEW CANDIDATE ONLY. Not a tracked migration; do not run on production.
-- Verify these inferred metadata types and semantics against the actual build
-- serializer and the newer local migration history first. Test on an isolated
-- Supabase instance before generating a migration with the Supabase CLI.
-- Intentionally nullable: unknown historical metadata must not be fabricated.
BEGIN;
ALTER TABLE public.raw_gps_points
  ADD COLUMN IF NOT EXISTS received_at timestamptz,
  ADD COLUMN IF NOT EXISTS heading_accuracy double precision,
  ADD COLUMN IF NOT EXISTS speed_accuracy double precision,
  ADD COLUMN IF NOT EXISTS altitude_accuracy double precision,
  ADD COLUMN IF NOT EXISTS is_mocked boolean;

-- PostgreSQL expands p.* when the view is created. Append new fields after
-- the existing view columns, preserving the order and admission flags.
-- This definition is based on migration 202612020001; reconcile any local
-- changes to the view before applying. No ownership or grants are broadened.
CREATE OR REPLACE VIEW public.raw_gps_points_for_audit
WITH (security_invoker = true) AS
SELECT p.id, p.workout_id, p.timestamp, p.latitude, p.longitude,
       p.altitude, p.speed, p.accuracy, p.heading, p.device_source, p.ingested_at,
       coalesce(f.flagged, false) AS has_future_at_receipt,
       coalesce(f.recovery, false) AS has_future_recovery_at_receipt,
       p.received_at, p.heading_accuracy, p.speed_accuracy, p.altitude_accuracy, p.is_mocked
FROM public.raw_gps_points p
LEFT JOIN LATERAL (
  SELECT count(*) > 0 AS flagged, bool_or(o.is_recovery) AS recovery
  FROM public.raw_gps_future_observations o
  WHERE o.workout_id = p.workout_id AND o.timestamp = p.timestamp
    AND o.latitude = p.latitude AND o.longitude = p.longitude
) f ON true;
REVOKE ALL ON public.raw_gps_points_for_audit FROM public, anon, authenticated;
GRANT SELECT ON public.raw_gps_points_for_audit TO service_role;

NOTIFY pgrst, 'reload schema';
COMMIT;
