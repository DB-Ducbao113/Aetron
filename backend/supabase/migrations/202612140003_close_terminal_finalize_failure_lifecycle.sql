-- Terminal worker failures close the pending lifecycle under the existing
-- workout/job lock, claim nonce and raw-revision fences. No historical backfill.
-- processing_status is unconstrained text (202604130005); not_requested is
-- allowed by workout_sessions_route_match_status_check (202611180001).
-- Rollback: restore the previous RPC definition from 202612070003; terminal
-- failures already recorded remain evidence and must not be rewritten.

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
    -- Close lifecycle without publishing replacement measurements or geometry.
    update public.workout_sessions w set
      processing_status = 'processing_failed',
      route_match_status = case
        when w.route_match_status = 'pending' then 'not_requested'
        else w.route_match_status end
    where w.id = v_workout_id
      and w.processing_status = 'client_finished_pending_processing';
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
