\set ON_ERROR_STOP on
-- Run only against a fresh disposable database; never a deployed instance.
do $$ begin
  if current_database() <> 'aetron_raw_metadata_test'
     or to_regclass('public.workout_sessions') is not null then
    raise exception 'Requires fresh aetron_raw_metadata_test database';
  end if;
end $$;

create schema auth;
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create table public.workout_sessions(id uuid primary key, user_id uuid not null);
grant usage on schema auth, public to authenticated, service_role;
grant execute on function auth.uid() to authenticated, service_role;
grant select on public.workout_sessions to authenticated, service_role;
\ir ../database/raw_tracking.sql
\ir ../supabase/migrations/202607040002_raw_tracking_idempotency.sql
\ir ../supabase/migrations/202612020001_preserve_raw_gps_admission_flags.sql

insert into public.workout_sessions values
  ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-00000000000a'),
  ('00000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-00000000000b');
insert into public.raw_gps_points(workout_id, timestamp, latitude, longitude)
values ('00000000-0000-4000-8000-000000000001', '2026-12-07T00:00:00Z', 10, 106);

-- Reproduce the field incident: a client sending metadata before the schema
-- rollout cannot insert the batch, even if the new values are null.
do $$ begin
  begin
    execute 'insert into public.raw_gps_points(workout_id,timestamp,latitude,longitude,received_at,heading_accuracy,speed_accuracy,altitude_accuracy,is_mocked) values (''00000000-0000-4000-8000-000000000001'',now(),11,107,null,null,null,null,null)';
    raise exception 'Pre-migration payload unexpectedly accepted';
  exception when undefined_column then
    null;
  end;
  if (select count(*) from public.raw_gps_points) <> 1 then
    raise exception 'Failed batch changed raw evidence';
  end if;
end $$;

\ir ../supabase/migrations/202612070001_raw_gps_device_metadata.sql
\ir ../supabase/migrations/202612070004_raw_gps_identity_ack.sql
-- Re-running the additive migration preserves data and audit view grants.
\ir ../supabase/migrations/202612070001_raw_gps_device_metadata.sql
grant select, insert on public.raw_gps_points to authenticated;
grant usage on sequence public.raw_gps_points_id_seq to authenticated;
grant select on public.raw_gps_points to service_role;

do $$ begin
  if exists (select 1 from public.raw_gps_points where received_at is not null
    or heading_accuracy is not null or speed_accuracy is not null
    or altitude_accuracy is not null or is_mocked is not null) then
    raise exception 'Legacy metadata was fabricated';
  end if;
  if not has_table_privilege('service_role', 'public.raw_gps_points_for_audit', 'select')
    or has_table_privilege('anon', 'public.raw_gps_points_for_audit', 'select')
    or has_table_privilege('authenticated', 'public.raw_gps_points_for_audit', 'select') then
    raise exception 'Audit permissions changed';
  end if;
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-4000-8000-00000000000a';
insert into public.raw_gps_points(
  workout_id, timestamp, latitude, longitude, received_at,
  speed, accuracy, heading, heading_accuracy, speed_accuracy, altitude_accuracy,
  is_mocked, device_source
) values (
  '00000000-0000-4000-8000-000000000001', '2026-12-07T00:00:01Z', 10.1, 106,
  '2026-12-07T00:00:00Z', -1, -1, -1, 4, 0.5, 2, true,
  'geolocator_position_stream_future_at_receipt'
);
-- A network retry cannot duplicate a sample or replace its original receipt.
insert into public.raw_gps_points(
  workout_id, timestamp, latitude, longitude, received_at
) values (
  '00000000-0000-4000-8000-000000000001', '2026-12-07T00:00:01Z', 10.1, 106,
  '2026-12-07T00:10:00Z'
) on conflict (workout_id, timestamp, latitude, longitude) do nothing;

do $$ begin
  if (select count(*) from public.raw_gps_points) <> 2 then
    raise exception 'Retry created a duplicate';
  end if;
  if (select array_agg(ordinal order by ordinal)
      from public.verify_raw_gps_identities(
        '00000000-0000-4000-8000-000000000001',
        '[{"timestamp":"2026-12-07T00:00:01Z","latitude":10.1,"longitude":106},
          {"timestamp":"2026-12-07T00:00:01.000001Z","latitude":10.1,"longitude":106},
          {"timestamp":"2026-12-07T00:00:01Z","latitude":10.100000000001,"longitude":106},
          {"timestamp":"2026-12-07T07:00:01+07:00","latitude":10.1,"longitude":106}]'::jsonb
      )) is distinct from array[1,4] then
    raise exception 'Exact identity ordinal verification failed';
  end if;
  begin
    insert into public.raw_gps_points(workout_id, timestamp, latitude, longitude)
    values ('00000000-0000-4000-8000-000000000002', now(), 10, 106);
    raise exception 'Cross-owner insertion was allowed';
  exception when insufficient_privilege then null;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-4000-8000-00000000000b';
do $$ begin
  if exists (select 1 from public.raw_gps_points) then
    raise exception 'Cross-owner GPS data disclosure';
  end if;
  if exists (select 1 from public.verify_raw_gps_identities(
    '00000000-0000-4000-8000-000000000001',
    '[{"timestamp":"2026-12-07T00:00:01Z","latitude":10.1,"longitude":106}]'::jsonb
  )) then
    raise exception 'Cross-owner GPS acknowledgement disclosure';
  end if;
end $$;
reset role;

do $$ begin
  if not exists (
    select 1 from public.raw_gps_points_for_audit
    where latitude = 10.1 and received_at = '2026-12-07T00:00:00Z'::timestamptz
      and speed = -1 and accuracy = -1 and heading = -1
      and heading_accuracy = 4 and speed_accuracy = 0.5 and altitude_accuracy = 2
      and is_mocked and has_future_at_receipt
  ) then
    raise exception 'Raw metadata or existing future-admission flags lost';
  end if;
end $$;
select 'PASS: legacy nulls, metadata, retry idempotency, RLS and audit flags' as result;
