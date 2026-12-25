-- Run after migration 202612070005 on a disposable QA database.
-- Every synthetic workout, job, audit and eligibility change rolls back.
begin;

insert into auth.users (id, instance_id, aud, role, email, encrypted_password)
values ('19000000-0000-4000-8000-000000000001',
        '00000000-0000-0000-0000-000000000000',
        'authenticated', 'authenticated', 'contract-qa@example.invalid', '');

insert into public.workout_sessions
  (id, user_id, activity_type, mode, started_at, ended_at,
   duration_sec, moving_time_sec, distance_km, processing_status)
values ('29000000-0000-4000-8000-000000000001',
        '19000000-0000-4000-8000-000000000001', 'walking', 'indoor',
        '2026-12-07T10:00:00Z', '2026-12-07T10:10:00Z',
        600, 600, 1.1, 'client_finished_pending_processing');

update public.workout_processing_jobs
set status = 'running', attempt_count = 1,
    dispatch_nonce = '39000000-0000-4000-8000-000000000001'
where workout_id = '29000000-0000-4000-8000-000000000001'
  and job_type = 'deterministic_finalize';

insert into public.workout_segment_audits
  (workout_id, segment_index, started_at, ended_at, duration_sec,
   distance_m, status, reason)
values ('29000000-0000-4000-8000-000000000001', 0,
        '2026-12-07T10:00:00Z', '2026-12-07T10:01:00Z',
        60, 42, 'valid', 'previous_committed_audit');

do $$
declare
  j uuid;
  result text;
  rejected boolean;
  i integer;
  valid_evidence jsonb := '{
    "credit_contract": {
      "version": 1,
      "distance": true, "duration": true, "steps": true,
      "calories": false, "workout": true, "personal_records": true,
      "distance_km": 2.5, "duration_sec": 600, "steps_count": 400,
      "calories_kcal": null
    }
  }'::jsonb;
  payload jsonb;
  invalid_evidence jsonb[];
begin
  select id into strict j from public.workout_processing_jobs
  where workout_id = '29000000-0000-4000-8000-000000000001'
    and job_type = 'deterministic_finalize';

  -- The API may render float8 with fewer decimal digits than JSONB.
  -- The contract binds the persisted binary64 value, not its printed form.
  perform set_config('extra_float_digits', '0', true);
  if not public.is_valid_workout_credit_contract_v1(
    jsonb_set(valid_evidence, '{credit_contract,distance_km}', '2.5123456789012345'::jsonb),
    1, '2.5123456789012345'::double precision, 600, 400
  ) then raise exception 'binary64 binding failed under shortened float rendering'; end if;
  if public.is_valid_workout_credit_contract_v1(
    jsonb_set(valid_evidence, '{credit_contract,distance_km}', '1e400'::jsonb),
    1, 2.5, 600, 400
  ) then raise exception 'overflowing distance binding accepted'; end if;
  perform set_config('extra_float_digits', '1', true);

  payload := jsonb_build_object(
    'duration_sec', 600, 'moving_time_sec', 590, 'distance_km', 2.5,
    'avg_speed_kmh', 15.25, 'calories_kcal', 80, 'steps', 400,
    'lap_splits', '[]'::jsonb, 'data_quality_score', 95,
    'metrics_version', 2, 'filtered_route_json', '[]'::jsonb,
    'route_match_status', 'pending', 'route_distance_source', 'filtered',
    'route_match_metrics_json', '{}'::jsonb,
    'achievement_eligibility_status', 'valid',
    'achievement_eligibility_version', 1,
    'achievement_eligibility_reasons', '["indoor_platform_steps_supported"]'::jsonb,
    'achievement_eligibility_evidence', valid_evidence,
    'segment_audits',
      '[{"segment_index":0,"started_at":"2026-12-07T10:00:00Z",
        "ended_at":"2026-12-07T10:01:00Z","duration_sec":60,
        "distance_m":100,"avg_speed_kmh":6,"max_speed_kmh":7,
        "status":"valid","reason":"new_atomic_audit","features":{}}]'::jsonb
  );

  -- Old worker payloads, partial contracts, wrong JSON types, inflated awards,
  -- and enabled unsupported metrics all fail the same database constraint.
  invalid_evidence := array[
    '{}'::jsonb,
    '{"credit_contract":null}'::jsonb,
    jsonb_set(valid_evidence, '{credit_contract,version}', '"1"'::jsonb),
    valid_evidence #- '{credit_contract,distance}',
    jsonb_set(valid_evidence, '{credit_contract,duration}', '"true"'::jsonb),
    jsonb_set(valid_evidence, '{credit_contract,distance}', 'false'::jsonb),
    jsonb_set(valid_evidence, '{credit_contract,workout}', 'false'::jsonb),
    jsonb_set(valid_evidence, '{credit_contract,distance_km}', '9.9'::jsonb),
    jsonb_set(valid_evidence, '{credit_contract,distance_km}', '"2.5"'::jsonb),
    jsonb_set(valid_evidence, '{credit_contract,duration_sec}', 'null'::jsonb),
    jsonb_set(valid_evidence, '{credit_contract,steps_count}', '399'::jsonb),
    jsonb_set(valid_evidence, '{credit_contract,calories}', 'true'::jsonb),
    jsonb_set(valid_evidence, '{credit_contract,calories_kcal}', '80'::jsonb),
    jsonb_set(valid_evidence, '{credit_contract,duration}', 'false'::jsonb),
    jsonb_set(
      jsonb_set(valid_evidence, '{credit_contract,duration}', 'false'::jsonb),
      '{credit_contract,duration_sec}', 'null'::jsonb),
    jsonb_set(
      jsonb_set(valid_evidence, '{credit_contract,steps}', 'false'::jsonb),
      '{credit_contract,steps_count}', '400'::jsonb),
    valid_evidence #- '{credit_contract,steps}',
    valid_evidence #- '{credit_contract,personal_records}'
  ];
  for i in 1..array_length(invalid_evidence, 1) loop
    rejected := false;
    begin
      select public.finish_workout_eligibility_processing(
        j, '39000000-0000-4000-8000-000000000001', 0,
        jsonb_set(payload, '{achievement_eligibility_evidence}', invalid_evidence[i])
      ) into result;
    exception when check_violation then
      rejected := true;
    end;
    if not rejected then
      raise exception 'malformed Valid contract variant % was accepted: %', i, result;
    end if;
    if not exists (
      select 1 from public.workout_sessions w
      join public.workout_processing_jobs q on q.workout_id = w.id
      where w.id = '29000000-0000-4000-8000-000000000001'
        and w.achievement_eligibility_status = 'pending'
        and w.distance_km = 1.1
        and w.achievement_decided_revision = 0
        and q.id = j and q.status = 'running'
        and q.dispatch_nonce = '39000000-0000-4000-8000-000000000001'
    ) or (select count(*) from public.workout_segment_audits
          where workout_id = '29000000-0000-4000-8000-000000000001'
            and reason = 'previous_committed_audit' and distance_m = 42) <> 1
      or exists (select 1 from public.workout_processing_logs
                 where job_id = j and event_type = 'deterministic_finalize_completed')
    then
      raise exception 'rejected contract % partially changed metrics, audit or job', i;
    end if;
  end loop;

  rejected := false;
  begin
    perform public.finish_workout_eligibility_processing(
      j, '39000000-0000-4000-8000-000000000001', 0,
      jsonb_set(payload, '{achievement_eligibility_version}', '2'::jsonb));
  exception when check_violation then
    rejected := true;
  end;
  if not rejected then
    raise exception 'unsupported eligibility decision version was accepted';
  end if;

  select public.finish_workout_eligibility_processing(
    j, '39000000-0000-4000-8000-000000000001', 0, payload) into result;
  if result <> 'completed' then
    raise exception 'complete, exactly bound contract was rejected: %', result;
  end if;
  if not exists (
    select 1 from public.workout_sessions w
    join public.workout_processing_jobs q on q.workout_id = w.id
    where w.id = '29000000-0000-4000-8000-000000000001'
      and w.achievement_eligibility_status = 'valid'
      and w.achievement_eligibility_evidence = valid_evidence
      and w.distance_km = 2.5 and w.duration_sec = 600
      and w.steps = 400 and w.calories_kcal = 80
      and w.achievement_decided_revision = 0
      and q.id = j and q.status = 'completed'
  ) then
    raise exception 'valid contribution contract, metrics or job not committed together';
  end if;
  if (select count(*) from public.workout_segment_audits
      where workout_id = '29000000-0000-4000-8000-000000000001'
        and reason = 'new_atomic_audit' and distance_m = 100) <> 1
     or (select count(*) from public.workout_processing_logs
         where job_id = j and event_type = 'deterministic_finalize_completed') <> 1
  then raise exception 'successful result did not atomically replace audit and log once'; end if;

  rejected := false;
  begin
    update public.workout_sessions set distance_km = 3.5
    where id = '29000000-0000-4000-8000-000000000001';
  exception when check_violation then
    rejected := true;
  end;
  if not rejected or (select distance_km from public.workout_sessions
                      where id = '29000000-0000-4000-8000-000000000001') <> 2.5
  then raise exception 'post-publication metric drift broke the bound amount'; end if;

  select public.finish_workout_eligibility_processing(
    j, '39000000-0000-4000-8000-000000000001', 0, payload) into result;
  if result <> 'not_running' then raise exception 'duplicate worker claim: %', result; end if;
  if (select count(*) from public.workout_processing_logs
      where job_id = j and event_type = 'deterministic_finalize_completed') <> 1
  then raise exception 'duplicate worker claim duplicated completion log'; end if;
end $$;

-- Late evidence revokes the earlier Valid eligibility; an unchanged evidence
-- revision cannot be published by a worker claim that pre-dates the upload.
set local role authenticated;
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claim.sub', '19000000-0000-4000-8000-000000000001', true);
insert into public.raw_step_intervals
  (workout_id, interval_start, interval_end, steps_count, device_source)
values ('29000000-0000-4000-8000-000000000001',
        '2026-12-07T10:00:00Z', '2026-12-07T10:01:00Z',
        140, 'androidStepCounter');
do $$
begin
  if not exists (
    select 1 from public.workout_sessions
    where id = '29000000-0000-4000-8000-000000000001'
      and achievement_eligibility_status = 'pending'
      and achievement_raw_revision = 1
      and achievement_decided_revision = 0
  ) then raise exception 'late raw failed to revoke a once-valid award'; end if;
  if (select count(*) from public.workout_processing_jobs
      where workout_id = '29000000-0000-4000-8000-000000000001'
        and job_type = 'deterministic_finalize' and status = 'queued') <> 1
  then raise exception 'late raw did not enqueue exactly one recheck'; end if;
end $$;
reset role;

-- Non-Valid outcomes continue to use their existing server-owned evidence
-- schema and are not accidentally blocked by the Valid-only constraint.
update public.workout_sessions
set achievement_eligibility_status = 'unverified',
    achievement_eligibility_evidence = '{}'::jsonb
where id = '29000000-0000-4000-8000-000000000001';
do $$
begin
  if (select achievement_eligibility_status from public.workout_sessions
      where id = '29000000-0000-4000-8000-000000000001') <> 'unverified'
  then raise exception 'non-valid outcome blocked by contract constraint'; end if;
end $$;

rollback;
