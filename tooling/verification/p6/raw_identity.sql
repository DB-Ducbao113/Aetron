\set ON_ERROR_STOP on

-- Synthetic prerequisites used only by the two unmodified migrations below.
create schema auth;
do $$
begin
  create role authenticated;
exception when duplicate_object then null;
end $$;
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create table public.workout_sessions (id uuid primary key, user_id uuid not null);
insert into public.workout_sessions values
  ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000011'),
  ('00000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000012');
\ir ../../../backend/supabase/migrations/202604130001_raw_tracking_tables.sql

-- Duplicate physical GPS key, using two offset spellings for the same instant.
insert into public.raw_gps_points (workout_id, timestamp, latitude, longitude, device_source) values
  ('00000000-0000-0000-0000-000000000001', '2026-01-01T00:00:20Z', 10, 106, 'first-source'),
  ('00000000-0000-0000-0000-000000000001', '2025-12-31T19:00:20-05:00', 10, 106, 'second-source');
\ir ../../../backend/supabase/migrations/202607040002_raw_tracking_idempotency.sql

-- Replay exact key (metadata differs), same stamp conflicting coordinates,
-- delay from before the acknowledged watermark, and cross-workout same key.
insert into public.raw_gps_points (workout_id, timestamp, latitude, longitude, device_source) values
  ('00000000-0000-0000-0000-000000000001', '2026-01-01T00:00:20Z', 10, 106, 'retry-source'),
  ('00000000-0000-0000-0000-000000000001', '2026-01-01T00:00:20Z', 10.00002, 106, 'conflict'),
  ('00000000-0000-0000-0000-000000000001', '2026-01-01T00:00:05Z', 10, 106, 'late'),
  ('00000000-0000-0000-0000-000000000002', '2026-01-01T00:00:20Z', 10, 106, 'other-owner')
  on conflict (workout_id, timestamp, latitude, longitude) do nothing;

-- Marker ordering is visible only when distinct rows reach the worker. Identical
-- keys behave differently: ON CONFLICT rejects a later metadata-only change.
insert into public.raw_gps_points (workout_id, timestamp, latitude, longitude, device_source) values
  ('00000000-0000-0000-0000-000000000001', '2026-01-01T00:00:30Z', 10, 106, 'geolocator_position_stream'),
  ('00000000-0000-0000-0000-000000000001', '2026-01-01T00:00:40Z', 10, 106, 'geolocator_position_stream_recovery_future_at_receipt');
insert into public.raw_gps_points (workout_id, timestamp, latitude, longitude, device_source) values
  ('00000000-0000-0000-0000-000000000001', '2026-01-01T00:00:30Z', 10, 106, 'geolocator_position_stream_recovery_future_at_receipt'),
  ('00000000-0000-0000-0000-000000000001', '2026-01-01T00:00:40Z', 10, 106, 'geolocator_position_stream')
  on conflict (workout_id, timestamp, latitude, longitude) do nothing;

select id, extract(epoch from timestamp - '2026-01-01T00:00:00Z')::int as capture_second,
  latitude, device_source from public.raw_gps_points order by id;

do $$
begin
  if (select array_agg(device_source order by id) from public.raw_gps_points) is distinct from
      array['first-source', 'conflict', 'late', 'other-owner', 'geolocator_position_stream',
            'geolocator_position_stream_recovery_future_at_receipt'] then
    raise exception 'p6 SQL identity or retry disagrees with frozen expected set';
  end if;
end $$;

grant select on public.workout_sessions, public.raw_gps_points to authenticated;
grant usage on schema auth to authenticated;
set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000011';
do $$
begin
  if (select count(*) from public.raw_gps_points) <> 5 or exists (
      select from public.raw_gps_points where device_source = 'other-owner') then
    raise exception 'p6 SQL read scope includes another owner';
  end if;
end $$;
reset role;
