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
  achievement_eligibility_reasons = '["outdoor_steps_and_gps_supported"]'::jsonb,
  achievement_eligibility_evidence =
    '{"credit_contract":{"version":1,"distance":true,"duration":false,"steps":false,"calories":false,"workout":true,"personal_records":false,"distance_km":1.1,"duration_sec":null,"steps_count":null,"calories_kcal":null}}'::jsonb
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

-- Running-worker snapshot race: raw upload changes an authoritative revision.
-- The first finalize attempt may not grant Valid or publish stale metrics.
insert into public.workout_sessions
 (id, user_id, activity_type, mode, started_at, ended_at,
  duration_sec, moving_time_sec, distance_km, processing_status)
values
 ('20000000-0000-4000-8000-000000000005',
  '10000000-0000-4000-8000-000000000001', 'walking', 'indoor',
  '2026-12-07 10:00:00+00', '2026-12-07 10:10:00+00',
  600, 600, 1.1, 'client_finished_pending_processing'),
 ('20000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000001', 'walking', 'indoor',
  '2026-12-07 10:00:00+00', '2026-12-07 10:10:00+00',
  600, 600, 1.1, 'client_finished_pending_processing');

update public.workout_processing_jobs
set status = 'running', attempt_count = 1,
  dispatch_nonce = '30000000-0000-4000-8000-000000000001'
where workout_id in ('20000000-0000-4000-8000-000000000005',
                     '20000000-0000-4000-8000-000000000006')
  and job_type = 'deterministic_finalize';

set local role authenticated;
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', true);

-- Exercise the SECURITY DEFINER write through an authenticated JWT whose
-- owner has already finished the session, while a job is actively running.
insert into public.raw_step_intervals
 (workout_id, interval_start, interval_end, steps_count, device_source, ingested_at)
values
 ('20000000-0000-4000-8000-000000000005',
  '2026-12-07 10:00:00+00', '2026-12-07 10:01:00+00',
  140, 'androidStepCounter', '2099-01-01 00:00:00+00'),
 ('20000000-0000-4000-8000-000000000006',
  '2026-12-07 10:00:00+00', '2026-12-07 10:01:00+00',
  140, 'androidStepCounter', '2000-01-01 00:00:00+00');

do $$ begin
  if (select count(*) from public.workout_sessions
      where id in ('20000000-0000-4000-8000-000000000005',
                   '20000000-0000-4000-8000-000000000006')
        and achievement_raw_revision = 1) <> 2 then
    raise exception 'authenticated raw-upload trigger failed to increment revisions';
  end if;
  if (select count(*) from public.workout_processing_jobs
      where workout_id = '20000000-0000-4000-8000-000000000005'
        and job_type = 'deterministic_finalize') <> 1 then
    raise exception 'raw upload created concurrent active job';
  end if;
  if has_function_privilege(current_user,
      'public.finish_workout_eligibility_processing(uuid,uuid,bigint,jsonb,text,boolean)',
      'EXECUTE') then
    raise exception 'authenticated caller can execute trusted worker finalizer';
  end if;
end $$;
reset role;
select set_config('request.jwt.claim.role', 'service_role', true);
select set_config('request.jwt.claim.sub', '', true);

do $$
declare
  j uuid;
  result text;
  payload jsonb := jsonb_build_object(
    'duration_sec', 600, 'moving_time_sec', 590, 'distance_km', 2.5,
    'avg_speed_kmh', 15.25, 'calories_kcal', 80, 'steps', 400,
    'lap_splits', '[]'::jsonb, 'data_quality_score', 95,
    'metrics_version', 2, 'filtered_route_json', '[]'::jsonb,
    'route_match_status', 'pending', 'route_distance_source', 'filtered',
    'route_match_metrics_json', '{}'::jsonb,
    'achievement_eligibility_status', 'valid',
    'achievement_eligibility_version', 1,
    'achievement_eligibility_reasons', '["indoor_platform_steps_supported"]'::jsonb,
    'achievement_eligibility_evidence',
    '{"credit_contract":{"version":1,"distance":true,"duration":true,"steps":true,"calories":false,"workout":true,"personal_records":true,"distance_km":2.5,"duration_sec":600,"steps_count":400,"calories_kcal":null}}'::jsonb,
    'segment_audits', '[{"segment_index":0,"started_at":"2026-12-07T10:00:00Z","ended_at":"2026-12-07T10:01:00Z","duration_sec":60,"distance_m":100,"avg_speed_kmh":6,"max_speed_kmh":7,"status":"valid","reason":"fixture","features":{}}]'::jsonb
  );
begin
  select id into j from public.workout_processing_jobs
  where workout_id = '20000000-0000-4000-8000-000000000005'
    and job_type = 'deterministic_finalize';
  insert into public.workout_segment_audits
    (workout_id, segment_index, started_at, ended_at, duration_sec, distance_m, status, reason)
  values ('20000000-0000-4000-8000-000000000005', 0,
    '2026-12-07 10:00:00+00', '2026-12-07 10:01:00+00', 60, 42, 'valid', 'prior_audit');
  select public.finish_workout_eligibility_processing(
    j, '30000000-0000-4000-8000-000000000001', 0, payload)
    into result;
  if result <> 'stale_requeued' then
    raise exception 'worker with stale raw snapshot did not requeue: %', result;
  end if;
  if (select achievement_eligibility_status from public.workout_sessions
      where id = '20000000-0000-4000-8000-000000000005') <> 'pending' or
     (select distance_km from public.workout_sessions
      where id = '20000000-0000-4000-8000-000000000005') <> 1.1 then
    raise exception 'stale worker published award or metrics';
  end if;
  if (select status from public.workout_processing_jobs where id = j) <> 'queued' then
    raise exception 'worker did not requeue its active job';
  end if;
  if exists (select 1 from public.workout_processing_logs
    where job_id = j and event_type = 'deterministic_finalize_completed') then
    raise exception 'stale worker wrote a completed-event log';
  end if;
  if not exists (select 1 from public.workout_segment_audits
      where workout_id = '20000000-0000-4000-8000-000000000005'
      and reason = 'prior_audit' and distance_m = 42) then
    raise exception 'stale worker replaced segment audit';
  end if;
  update public.workout_processing_jobs set status = 'running', attempt_count = 1,
    dispatch_nonce = '30000000-0000-4000-8000-000000000002'
  where id = j;
  select public.finish_workout_eligibility_processing(
    j, '30000000-0000-4000-8000-000000000001', 1, payload)
    into result;
  if result <> 'stale_claim' then raise exception 'superseded worker claim published: %', result; end if;
  select public.finish_workout_eligibility_processing(
    j, '30000000-0000-4000-8000-000000000002', 1, payload)
    into result;
  if result <> 'completed' then raise exception 'fresh worker did not finish: %', result; end if;
  if not exists (select 1 from public.workout_segment_audits
      where workout_id = '20000000-0000-4000-8000-000000000005'
      and reason = 'fixture' and distance_m = 100) then
    raise exception 'fresh worker did not publish segment audit atomically';
  end if;
  if not exists (
    select 1 from public.workout_sessions w
    join public.workout_processing_jobs j on j.workout_id = w.id
    where w.id = '20000000-0000-4000-8000-000000000005'
      and w.achievement_eligibility_status = 'valid'
      and w.achievement_decided_revision = 1
      and w.distance_km = 2.5 and j.status = 'completed'
  ) then raise exception 'atomic worker success did not publish metrics and status'; end if;
  if (select count(*) from public.workout_processing_logs
    where job_id = j and source = 'server'
      and event_type = 'deterministic_finalize_completed') <> 1 then
    raise exception 'atomic worker success did not write exactly one completion log'; end if;
end $$;

-- New raw after Completed immediately suspends the earlier award and queues a
-- new trusted run, despite the client completed-job guard.
set local role authenticated;
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000001', true);
insert into public.raw_step_intervals
 (workout_id, interval_start, interval_end, steps_count, device_source)
values ('20000000-0000-4000-8000-000000000005',
        '2026-12-07 10:01:00+00', '2026-12-07 10:02:00+00',
        145, 'androidStepCounter');
do $$ begin
  if not exists (
    select 1 from public.workout_sessions w
    where w.id = '20000000-0000-4000-8000-000000000005'
      and w.achievement_eligibility_status = 'pending'
      and w.achievement_raw_revision = 2
      and w.achievement_decided_revision = 1
  ) then raise exception 'late raw did not suspend completed award'; end if;
  if (select count(*) from public.workout_processing_jobs
    where workout_id = '20000000-0000-4000-8000-000000000005'
      and job_type = 'deterministic_finalize' and status = 'queued') <> 1 then
    raise exception 'late raw after completed did not queue trusted recheck'; end if;
  if public.request_workout_eligibility_recheck(
    '20000000-0000-4000-8000-000000000005') is not null then
    raise exception 'owner RPC duplicated trusted late-evidence job'; end if;
end $$;
reset role;
select set_config('request.jwt.claim.role', 'service_role', true);
select set_config('request.jwt.claim.sub', '', true);

-- The terminal retry branch also validates the raw revision: exhausted work
-- cannot mark Unverified against a superseded worker snapshot.
do $$
declare j uuid; result text;
begin
  select id into j from public.workout_processing_jobs
   where workout_id = '20000000-0000-4000-8000-000000000006'
     and job_type = 'deterministic_finalize';
  select public.finish_workout_eligibility_processing(
    j, '30000000-0000-4000-8000-000000000001', 0, null, 'incomplete_raw_evidence', true) into result;
  if result <> 'stale_requeued' then
    raise exception 'terminal stale worker was not requeued: %', result;
  end if;
  update public.workout_processing_jobs set status = 'running', attempt_count = 3,
    dispatch_nonce = '30000000-0000-4000-8000-000000000003'
  where id = j;
  select public.finish_workout_eligibility_processing(
    j, '30000000-0000-4000-8000-000000000003', 1, '{"raw_gps_point_count":0,"raw_step_interval_count":1}'::jsonb,
    'incomplete_raw_evidence', true) into result;
  if result <> 'failed' then raise exception 'fresh retry exhaustion failed: %', result; end if;
  if not exists (
    select 1 from public.workout_sessions
    where id = '20000000-0000-4000-8000-000000000006'
      and achievement_eligibility_status = 'unverified'
      and achievement_decided_revision = 1
      and achievement_eligibility_evidence->>'raw_step_interval_count' = '1'
  ) then raise exception 'terminal Unverified decision missing revision'; end if;
end $$;

rollback;
