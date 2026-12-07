-- Reliable eligibility lifecycle: enqueue finished local-first sessions even
-- when the client-side job insert was skipped, and close terminal failures.
-- Run after 202612070001_raw_gps_device_metadata.sql and
-- 202612070002_workout_achievement_eligibility.sql.

-- The legacy scientific guard also checked the incoming JWT role. A trusted
-- SECURITY DEFINER raw-upload trigger inherits that JWT, so it must use the
-- effective database role to distinguish client writes from trusted writes.
create or replace function public.guard_scientific_workout_retry()
returns trigger language plpgsql set search_path = '' as $$
declare
  valid_artifact boolean;
  snapshot jsonb;
begin
  if current_user <> 'authenticated' then return new; end if;
  valid_artifact := coalesce(jsonb_typeof(new.client_research_result_json) = 'object'
    and new.client_research_result_json->>'session_id' = new.id::text
    and new.client_research_result_json->'version' = '1'::jsonb, false);
  if tg_op = 'UPDATE' then
    if new.id is distinct from old.id or new.user_id is distinct from old.user_id then
      raise insufficient_privilege using message = 'Workout identity is immutable';
    end if;
    if old.client_research_result_json is not null or
       (old.processing_status = 'client_finalized' and old.metrics_version >= 2) then
      if old.client_research_result_json is null and valid_artifact then
        old.client_research_result_json := new.client_research_result_json;
      end if;
      return old;
    end if;
    if old.ended_at is not null and new.ended_at is null then return old; end if;
  end if;
  if new.client_research_result_json is not null and
     (not valid_artifact or new.ended_at is null) then
    raise check_violation using message = 'Invalid client scientific artifact';
  end if;
  new.processing_status := case when new.ended_at is null then 'client_recording'
    else 'client_finished_pending_processing' end;
  new.metrics_version := 1;
  new.data_quality_score := null;
  new.matched_route_json := '[]'::jsonb;
  new.matched_distance_km := null;
  new.route_match_confidence := null;
  new.route_distance_source := 'filtered';
  if new.route_match_status is distinct from 'not_requested' then
    new.route_match_status := 'pending';
  end if;
  snapshot := new.route_match_metrics_json;
  if jsonb_typeof(snapshot) = 'object' and snapshot->'live_snapshot' = 'true'::jsonb then
    new.route_match_metrics_json := jsonb_strip_nulls(jsonb_build_object(
      'live_snapshot', true,
      'route_segment_count', snapshot->'route_segment_count',
      'route_point_count', snapshot->'route_point_count',
      'last_gps_gap_duration_sec', snapshot->'last_gps_gap_duration_sec',
      'is_gps_signal_weak', snapshot->'is_gps_signal_weak',
      'snapshot_synced_at', snapshot->'snapshot_synced_at'));
  else
    new.route_match_metrics_json := '{}'::jsonb;
  end if;
  return new;
end;
$$;

create or replace function public.enqueue_workout_eligibility_on_finish()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.ended_at is not null
     and new.achievement_eligibility_status = 'pending'
     and new.processing_status = 'client_finished_pending_processing'
     and not exists (
       select 1 from public.workout_processing_jobs j
       where j.workout_id = new.id and j.job_type = 'deterministic_finalize'
     ) then
    insert into public.workout_processing_jobs (workout_id, job_type, status, attempt_count)
      values (new.id, 'deterministic_finalize', 'queued', 0)
      on conflict do nothing;
  end if;
  return new;
end;
$$;

drop trigger if exists enqueue_workout_eligibility_on_finish on public.workout_sessions;
create trigger enqueue_workout_eligibility_on_finish
after insert or update of ended_at, processing_status on public.workout_sessions
for each row execute function public.enqueue_workout_eligibility_on_finish();

-- Also repair already-finished new-schema rows that have no processing job.
-- The legacy grandfather class is excluded from this backfill.
insert into public.workout_processing_jobs (workout_id, job_type, status, attempt_count)
select w.id, 'deterministic_finalize', 'queued', 0
from public.workout_sessions w
where w.ended_at is not null
  and w.achievement_eligibility_status = 'pending'
  and w.processing_status = 'client_finished_pending_processing'
  and not exists (
    select 1 from public.workout_processing_jobs j
    where j.workout_id = w.id and j.job_type = 'deterministic_finalize'
  )
on conflict do nothing;

-- Worker crashes and exhausted dispatcher retries also conclude Pending.
-- Do not revoke an earlier Valid/Invalid verdict merely due to retry failure.
create or replace function public.close_failed_workout_eligibility_job()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.job_type = 'deterministic_finalize'
     and new.status = 'failed'
     and old.status is distinct from 'failed' then
    update public.workout_sessions w set
      achievement_eligibility_status = 'unverified',
      achievement_eligibility_version = 1,
      achievement_eligibility_reasons = '["processing_retry_exhausted"]'::jsonb,
      achievement_eligibility_evidence = pg_catalog.jsonb_build_object(
        'source', 'workout_processing_jobs', 'job_id', new.id,
        'attempt_count', new.attempt_count),
      achievement_eligibility_decided_at = now()
    where w.id = new.workout_id
      and w.achievement_eligibility_status = 'pending'
      and not exists (
        select 1 from public.workout_processing_jobs j
        where j.workout_id = new.workout_id and j.job_type = 'deterministic_finalize'
          and j.status in ('queued', 'running') and j.id <> new.id
      );
  end if;
  return new;
end;
$$;

drop trigger if exists close_failed_workout_eligibility_job on public.workout_processing_jobs;
create trigger close_failed_workout_eligibility_job
after update of status on public.workout_processing_jobs
for each row execute function public.close_failed_workout_eligibility_job();

-- Client inserts must still reject duplicate completed jobs. Trusted trigger
-- and owner-recheck functions, however, run as their SECURITY DEFINER owner
-- and are allowed to queue a newer evidence revision.
create or replace function public.guard_completed_workout_job_retry()
returns trigger language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated' and exists (
    select 1 from public.workout_processing_jobs
    where workout_id = new.workout_id and job_type = new.job_type
      and status = 'completed'
  ) then
    raise unique_violation using message = 'Completed workout job already exists';
  end if;
  return new;
end;
$$;

-- Every committed raw INSERT advances an authoritative revision. A statement
-- touching 250 rows for one workout increments once. Serializing on the
-- workout row ensures publication and raw ingestion have a total order.
create or replace function public.record_workout_eligibility_evidence(p_workout_ids uuid[])
returns void language plpgsql security definer set search_path = '' as $$
begin
  -- Serialize with finalization without changing the recording heartbeat
  -- for open sessions. A raw transaction preceding finish is part of the
  -- first snapshot; a transaction following finish advances the revision.
  -- NO KEY UPDATE is compatible with the child FK's KEY SHARE locks.
  perform w.id from public.workout_sessions w
  where w.id = any(p_workout_ids)
  order by w.id for no key update;
  update public.workout_sessions w
  set achievement_raw_revision = w.achievement_raw_revision + 1,
      achievement_eligibility_status = case
        when w.ended_at is not null
          and w.achievement_eligibility_status in ('valid', 'invalid', 'unverified')
          then 'pending'
        else w.achievement_eligibility_status end,
      achievement_eligibility_reasons = case
        when w.ended_at is not null
          and w.achievement_eligibility_status in ('valid', 'invalid', 'unverified')
          then '["new_raw_evidence_pending"]'::jsonb
        else w.achievement_eligibility_reasons end,
      achievement_eligibility_decided_at = case
        when w.ended_at is not null
          and w.achievement_eligibility_status in ('valid', 'invalid', 'unverified')
          then null
        else w.achievement_eligibility_decided_at end
  where w.id = any(p_workout_ids) and w.ended_at is not null;

  -- A running worker will detect a changed revision and requeue its own job.
  -- Without an active worker, ensure a fresh queue entry exists. Legacy
  -- grandfather decisions never lose credit and never spawn rechecks.
  insert into public.workout_processing_jobs (workout_id, job_type, status, attempt_count)
  select w.id, 'deterministic_finalize', 'queued', 0
  from public.workout_sessions w
  where w.id = any(p_workout_ids)
    and w.ended_at is not null
    and w.achievement_eligibility_status = 'pending'
    and w.achievement_raw_revision > w.achievement_decided_revision
    and not exists (
      select 1 from public.workout_processing_jobs j
      where j.workout_id = w.id and j.job_type = 'deterministic_finalize'
        and j.status in ('queued', 'running')
    )
  on conflict do nothing;
end;
$$;
revoke all on function public.record_workout_eligibility_evidence(uuid[])
  from public, anon, authenticated;

-- Statement-level transition tables coalesce each uploaded batch into one
-- serialized raw revision per touched workout.
create or replace function public.requeue_eligibility_after_gps_upload()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform public.record_workout_eligibility_evidence(
    array(select distinct p.workout_id from new_raw_gps_rows p));
  return null;
end;
$$;

create or replace function public.requeue_eligibility_after_step_upload()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  perform public.record_workout_eligibility_evidence(
    array(select distinct p.workout_id from new_raw_step_rows p));
  return null;
end;
$$;

drop trigger if exists requeue_eligibility_after_gps_upload on public.raw_gps_points;
create trigger requeue_eligibility_after_gps_upload
after insert on public.raw_gps_points
referencing new table as new_raw_gps_rows
for each statement execute function public.requeue_eligibility_after_gps_upload();

drop trigger if exists requeue_eligibility_after_step_upload on public.raw_step_intervals;
create trigger requeue_eligibility_after_step_upload
after insert on public.raw_step_intervals
referencing new table as new_raw_step_rows
for each statement execute function public.requeue_eligibility_after_step_upload();

-- An owner can request re-evaluation after NEW raw evidence has arrived.
-- A repeated call with unchanged evidence never creates duplicate work.
-- Decisions remain server-owned; this RPC only queues the trusted worker.
create or replace function public.request_workout_eligibility_recheck(p_workout_id uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  w record;
  result_id uuid;
begin
  if auth.uid() is null then
    raise insufficient_privilege using message = 'Authentication required';
  end if;
  select id, user_id, ended_at, achievement_eligibility_status,
         achievement_raw_revision, achievement_decided_revision
    into w from public.workout_sessions where id = p_workout_id for no key update;
  if not found or w.user_id is distinct from auth.uid() or w.ended_at is null then
    raise insufficient_privilege using message = 'Workout not found or incomplete';
  end if;
  if w.achievement_eligibility_status = 'legacy' then
    return null;
  end if;
  if w.achievement_raw_revision <= w.achievement_decided_revision then
    return null;
  end if;

  insert into public.workout_processing_jobs (workout_id, job_type, status, attempt_count)
  values (p_workout_id, 'deterministic_finalize', 'queued', 0)
  on conflict do nothing
  returning id into result_id;
  return result_id;
end;
$$;
revoke all on function public.request_workout_eligibility_recheck(uuid) from public, anon;
grant execute on function public.request_workout_eligibility_recheck(uuid) to authenticated;

comment on function public.request_workout_eligibility_recheck(uuid) is
  'Queues an idempotent server validation recheck for the authenticated workout owner only after new raw observations.';

-- A worker's raw pages are a snapshot taken across several HTTP requests.
-- All canonical measurement and award changes must be published together
-- with completing that job, after serializing on the workout row. The revision
-- is advanced by the raw-ingestion trigger under the same workout row lock.
-- Stale workers requeue their job so late uploads during RUNNING are not lost.
create or replace function public.finish_workout_eligibility_processing(
  p_job_id uuid,
  p_claim_nonce uuid,
  p_expected_raw_revision bigint,
  p_result jsonb default null,
  p_failure_reason text default null,
  p_exhausted boolean default false
)
returns text language plpgsql security definer set search_path = '' as $$
declare
  v_workout_id uuid;
  v_raw_revision bigint;
  v_status text;
  v_claim_nonce uuid;
begin
  -- Acquire the workout lock before the job lock, matching the upload path.
  select j.workout_id into v_workout_id
    from public.workout_processing_jobs j
    where j.id = p_job_id and j.job_type = 'deterministic_finalize';
  if v_workout_id is null then return 'not_found'; end if;
  select w.achievement_raw_revision into v_raw_revision
    from public.workout_sessions w
    where w.id = v_workout_id for no key update;
  if not found then return 'not_found'; end if;
  select j.status, j.dispatch_nonce into v_status, v_claim_nonce from public.workout_processing_jobs j
    where j.id = p_job_id for update;
  if v_status is distinct from 'running' then return 'not_running'; end if;
  if p_claim_nonce is null or v_claim_nonce is distinct from p_claim_nonce then
    return 'stale_claim';
  end if;

  if v_raw_revision is distinct from p_expected_raw_revision then
    update public.workout_processing_jobs set
      status = 'queued', attempt_count = 0, dispatch_attempt_count = 0,
      dispatch_after = now(), dispatch_nonce = null, started_at = null,
      finished_at = null, error_message = 'New raw evidence requires replay.'
    where id = p_job_id;
    return 'stale_requeued';
  end if;

  if p_failure_reason is null and p_result is not null then
    if coalesce(jsonb_typeof(p_result), '') <> 'object'
       or coalesce(p_result->>'achievement_eligibility_status', '')
         not in ('valid', 'unverified', 'invalid')
       or coalesce(jsonb_typeof(p_result->'achievement_eligibility_reasons'), '') <> 'array'
       or coalesce(jsonb_typeof(p_result->'achievement_eligibility_evidence'), '') <> 'object'
       or coalesce(jsonb_typeof(p_result->'segment_audits'), '') <> 'array'
    then
      raise check_violation using message = 'Invalid trusted eligibility result';
    end if;
    -- Publish audits under the same evidence/claim fence as the metrics.
    -- A stale invocation cannot delete or replace previously committed audits.
    delete from public.workout_segment_audits where workout_id = v_workout_id;
    insert into public.workout_segment_audits (
      workout_id, segment_index, started_at, ended_at, duration_sec,
      distance_m, pace_sec_per_km, avg_speed_kmh, max_speed_kmh,
      avg_accuracy_m, status, reason, features
    )
    select v_workout_id, a.segment_index, a.started_at, a.ended_at, a.duration_sec,
      a.distance_m, a.pace_sec_per_km, a.avg_speed_kmh, a.max_speed_kmh,
      a.avg_accuracy_m, a.status, a.reason, a.features
    from pg_catalog.jsonb_to_recordset(p_result->'segment_audits') as a(
      segment_index integer, started_at timestamptz, ended_at timestamptz,
      duration_sec integer, distance_m double precision, pace_sec_per_km double precision,
      avg_speed_kmh double precision, max_speed_kmh double precision,
      avg_accuracy_m double precision, status text, reason text, features jsonb
    );
    update public.workout_sessions w set
      duration_sec = (p_result->>'duration_sec')::integer,
      moving_time_sec = (p_result->>'moving_time_sec')::integer,
      distance_km = (p_result->>'distance_km')::double precision,
      avg_speed_kmh = (p_result->>'avg_speed_kmh')::double precision,
      calories_kcal = (p_result->>'calories_kcal')::double precision,
      steps = (p_result->>'steps')::integer,
      lap_splits = p_result->'lap_splits',
      processing_status = 'client_finalized',
      data_quality_score = (p_result->>'data_quality_score')::numeric,
      metrics_version = (p_result->>'metrics_version')::integer,
      filtered_route_json = p_result->'filtered_route_json',
      route_match_status = p_result->>'route_match_status',
      route_distance_source = p_result->>'route_distance_source',
      route_match_metrics_json = p_result->'route_match_metrics_json',
      matched_route_json = '[]'::jsonb,
      matched_distance_km = null,
      route_match_confidence = null,
      achievement_eligibility_status = p_result->>'achievement_eligibility_status',
      achievement_eligibility_version =
        (p_result->>'achievement_eligibility_version')::integer,
      achievement_eligibility_reasons = p_result->'achievement_eligibility_reasons',
      achievement_eligibility_evidence = p_result->'achievement_eligibility_evidence',
      achievement_eligibility_decided_at = clock_timestamp(),
      achievement_decided_revision = v_raw_revision
    where w.id = v_workout_id;

    update public.workout_processing_jobs set status = 'completed',
      finished_at = clock_timestamp(), error_message = null, dispatch_nonce = null
    where id = p_job_id;
    insert into public.workout_processing_logs
      (workout_id, job_id, log_level, event_type, message, payload, source)
    values
      (v_workout_id, p_job_id, 'info', 'deterministic_finalize_completed',
       'Server validation and metric reconciliation completed.',
       coalesce(p_result->'log_summary', '{}'::jsonb), 'server');
    return 'completed';
  end if;

  if p_failure_reason is null or p_failure_reason = '' then
    raise check_violation using message = 'Missing worker defer reason';
  end if;
  if p_exhausted then
    update public.workout_sessions w set
      achievement_eligibility_status = 'unverified',
      achievement_eligibility_version = 1,
      achievement_eligibility_reasons = pg_catalog.jsonb_build_array(p_failure_reason),
      achievement_eligibility_evidence = pg_catalog.jsonb_build_object(
        'source', 'deterministic_finalize_worker', 'job_id', p_job_id,
        'raw_revision', v_raw_revision) ||
        coalesce(p_result, '{}'::jsonb),
      achievement_eligibility_decided_at = clock_timestamp(),
      achievement_decided_revision = v_raw_revision
    where w.id = v_workout_id and w.achievement_eligibility_status = 'pending';
    update public.workout_processing_jobs set status = 'failed',
      finished_at = clock_timestamp(), started_at = null,
      error_message = p_failure_reason, dispatch_nonce = null
    where id = p_job_id;
    return 'failed';
  end if;
  update public.workout_processing_jobs set status = 'queued',
    started_at = null, finished_at = null, error_message = p_failure_reason,
    dispatch_attempt_count = 0, dispatch_after = now(), dispatch_nonce = null
  where id = p_job_id;
  return 'deferred';
end;
$$;
revoke all on function public.finish_workout_eligibility_processing(
  uuid, uuid, bigint, jsonb, text, boolean) from public, anon, authenticated;
grant execute on function public.finish_workout_eligibility_processing(
  uuid, uuid, bigint, jsonb, text, boolean) to service_role;

comment on function public.finish_workout_eligibility_processing(
  uuid, uuid, bigint, jsonb, text, boolean) is
  'Service-role-only atomic finalization: checks raw revision and dispatch nonce, commits metrics/audits/eligibility/job or requeues stale evidence.';
