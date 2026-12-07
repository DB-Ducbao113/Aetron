-- Additive capture contract. Apply in an isolated environment before rollout.
-- No backfill: device receipt time cannot be recovered from ingested_at.
alter table public.raw_gps_points
  add column if not exists received_at timestamptz,
  add column if not exists heading_accuracy double precision,
  add column if not exists speed_accuracy double precision,
  add column if not exists altitude_accuracy double precision,
  add column if not exists is_mocked boolean;

comment on column public.raw_gps_points.received_at is
  'Device observation receipt time; null for legacy records. Never server ingestion time.';
comment on column public.raw_gps_points.heading_accuracy is
  'Platform heading uncertainty in degrees; signed invalidity sentinels retained.';
comment on column public.raw_gps_points.speed_accuracy is
  'Platform speed uncertainty in metres per second.';
comment on column public.raw_gps_points.altitude_accuracy is
  'Platform altitude uncertainty in metres.';
comment on column public.raw_gps_points.is_mocked is
  'Geolocator platform mock-location flag; null when not recorded by older clients.';

-- Preserve existing view column order, grants, and caller RLS enforcement.
-- Appending the new columns avoids replacing any of the existing audit flags.
create or replace view public.raw_gps_points_for_audit
with (security_invoker = true) as
select
  p.id, p.workout_id, p.timestamp, p.latitude, p.longitude,
  p.altitude, p.speed, p.accuracy, p.heading, p.device_source, p.ingested_at,
  coalesce(f.flagged, false) as has_future_at_receipt,
  coalesce(f.recovery, false) as has_future_recovery_at_receipt,
  p.received_at, p.heading_accuracy, p.speed_accuracy,
  p.altitude_accuracy, p.is_mocked
from public.raw_gps_points p
left join lateral (
  select count(*) > 0 as flagged, bool_or(o.is_recovery) as recovery
  from public.raw_gps_future_observations o
  where o.workout_id = p.workout_id and o.timestamp = p.timestamp
    and o.latitude = p.latitude and o.longitude = p.longitude
) f on true;
