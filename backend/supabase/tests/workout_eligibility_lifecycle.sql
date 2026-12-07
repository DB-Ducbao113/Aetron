-- Run against an isolated DB after all migrations:
-- docker exec -i supabase_db_aetron-eligibility-qa psql -v ON_ERROR_STOP=1
--   -U postgres -d postgres < backend/supabase/tests/workout_eligibility_lifecycle.sql
-- Every fixture is inside one rollback-only transaction.
begin;

insert into auth.users (id, instance_id, aud, role, email, encrypted_password)
values
 ('10000000-0000-4000-8000-000000000001', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'eligibility-a@example.invalid', ''),
 ('10000000-0000-4000-8000-000000000002', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'eligibility-b@example.invalid', '');

insert into public.workout_sessions
 (id, user_id, activity_type, mode, started_at, ended_at,
  duration_sec, moving_time_sec, distance_km, processing_status)
values
 ('20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', 'walking', 'outdoor',
  '2026-12-07 10:00:00+00', '2026-12-07 10:10:00+00', 600, 600, 1.1, 'client_finished_pending_processing'),
 ('20000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000002', 'running', 'outdoor',
  '2026-12-07 10:00:00+00', '2026-12-07 10:10:00+00', 600, 600, 2.0, 'client_finished_pending_processing');

do $$ begin
  if (select count(*) from public.workout_processing_jobs
      where workout_id in ('20000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000002')
        and job_type = 'deterministic_finalize' and status = 'queued') <> 2 then
    raise exception 'auto-enqueue did not queue both new sessions';
  end if;
end $$;

update public.workout_sessions set ended_at = ended_at where id = '20000000-0000-4000-8000-000000000001';
do $$ begin
  if (select count(*) from public.workout_processing_jobs
      where workout_id = '20000000-0000-4000-8000-000000000001') <> 1 then
    raise exception 'duplicate auto-enqueue';
  end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', true);

do $$ declare rejected boolean := false; begin
  if (select count(*) from public.workout_sessions
      where id = '20000000-0000-4000-8000-000000000002') <> 0 then
    raise exception 'RLS exposed other owner';
  end if;
  begin
    insert into public.workout_sessions
      (id, user_id, activity_type, mode, started_at, ended_at,
       duration_sec, distance_km, achievement_eligibility_status)
    values ('20000000-0000-4000-8000-000000000003',
      '10000000-0000-4000-8000-000000000001', 'walking', 'indoor',
      '2026-12-07 11:00:00+00', '2026-12-07 11:10:00+00', 600, 1.0, 'valid');
  exception when others then
    if sqlerrm = 'achievement eligibility is server owned' then
      rejected := true;
    else
      raise;
    end if;
  end;
  if not rejected then raise exception 'client successfully forged Valid at INSERT'; end if;
end $$;

update public.workout_sessions set achievement_eligibility_status = 'valid'
where id = '20000000-0000-4000-8000-000000000001';
do $$ begin
  if (select achievement_eligibility_status from public.workout_sessions
      where id = '20000000-0000-4000-8000-000000000001') <> 'pending' then
    raise exception 'authenticated update forged Valid';
  end if;
end $$;
reset role;
select set_config('request.jwt.claim.role', 'service_role', true);
select set_config('request.jwt.claim.sub', '', true);

-- A terminal failed job turns pending into unverified, without changing distance.
update public.workout_processing_jobs set status = 'failed', attempt_count = 3
where workout_id = '20000000-0000-4000-8000-000000000001'
  and job_type = 'deterministic_finalize';
do $$ begin
  if (select achievement_eligibility_status from public.workout_sessions
      where id = '20000000-0000-4000-8000-000000000001') <> 'unverified' then
    raise exception 'terminal failure left pending';
  end if;
  if (select distance_km from public.workout_sessions
      where id = '20000000-0000-4000-8000-000000000001') <> 1.1 then
    raise exception 'eligibility mutated measured distance';
  end if;
end $$;

insert into public.raw_step_intervals
 (workout_id, interval_start, interval_end, steps_count, device_source, ingested_at)
values ('20000000-0000-4000-8000-000000000001',
  '2026-12-07 10:00:00+00', '2026-12-07 10:02:00+00', 220,
  'androidStepCounter', clock_timestamp() + interval '1 second');

do $$ begin
  if (select count(*) from public.workout_processing_jobs
    where workout_id = '20000000-0000-4000-8000-000000000001'
      and job_type = 'deterministic_finalize' and status = 'queued') <> 1 then
    raise exception 'late batch failed to enqueue exactly one active reprocessing job';
  end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000002', true);
do $$ begin
  begin
    perform public.request_workout_eligibility_recheck('20000000-0000-4000-8000-000000000001');
    raise exception 'non-owner could reprocess';
  exception when insufficient_privilege then null;
  end;
end $$;
do $$ declare rejected boolean := false; begin
  begin
    insert into public.raw_step_intervals
      (workout_id, interval_start, interval_end, steps_count, device_source)
    values ('20000000-0000-4000-8000-000000000001',
      '2026-12-07 10:02:00+00', '2026-12-07 10:03:00+00', 100, 'androidStepCounter');
  exception when insufficient_privilege then rejected := true;
  end;
  if not rejected then raise exception 'non-owner wrote raw evidence'; end if;
end $$;
select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', true);
do $$ begin
  -- Trigger has already queued the recheck; owner RPC is idempotent.
  if public.request_workout_eligibility_recheck('20000000-0000-4000-8000-000000000001') is not null then
    raise exception 'owner RPC duplicated the already-active reprocessing job';
  end if;
end $$;
reset role;
select set_config('request.jwt.claim.role', 'service_role', true);
select set_config('request.jwt.claim.sub', '', true);

-- Service decisions can reverse on a later completed worker run.
update public.workout_sessions set achievement_eligibility_status = 'valid',
  achievement_eligibility_reasons = '["outdoor_steps_and_gps_supported"]'::jsonb
where id = '20000000-0000-4000-8000-000000000001';
update public.workout_sessions set achievement_eligibility_status = 'invalid',
  achievement_eligibility_reasons = '["confirmed_activity_contradiction"]'::jsonb
where id = '20000000-0000-4000-8000-000000000001';
do $$ begin
  if (select achievement_eligibility_status from public.workout_sessions
      where id = '20000000-0000-4000-8000-000000000001') <> 'invalid' then
    raise exception 'server reprocessing reversal failed';
  end if;
end $$;

insert into public.workout_sessions
 (id, user_id, activity_type, mode, started_at, ended_at,
  duration_sec, moving_time_sec, distance_km, processing_status,
  achievement_eligibility_status)
values
 ('20000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000001', 'walking', 'indoor',
  '2026-12-07 10:00:00+00', '2026-12-07 10:10:00+00',
  600, 600, 1.1, 'client_finalized', 'legacy');
update public.workout_sessions set distance_km = 1.2,
 achievement_eligibility_status = 'invalid'
where id = '20000000-0000-4000-8000-000000000004';
do $$ begin
  if (select achievement_eligibility_status from public.workout_sessions
    where id = '20000000-0000-4000-8000-000000000004') <> 'legacy' then
    raise exception 'legacy grandfather eligibility was revoked';
  end if;
  if (select distance_km from public.workout_sessions
    where id = '20000000-0000-4000-8000-000000000004') <> 1.2 then
    raise exception 'legacy eligibility protection also suppressed measurement update';
  end if;
end $$;

rollback;
