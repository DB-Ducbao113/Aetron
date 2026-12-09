-- Verify retention cleanup security properties, pg_cron registration, exact TTL
-- deletion rules, and preservation of active OTPs, failed/running jobs, latest
-- server AI insights, and raw/audit/workout records.
begin;

do $$
declare
  fn_oid oid := to_regprocedure('public.cleanup_retention_data()');
  fn_secdef boolean;
  fn_config text[];
  cron_row record;
  v_result jsonb;
  v_user_id uuid := '90000000-0000-4000-8000-000000000001';
  v_w1 uuid := '90000000-0000-4000-8000-000000000011';
  v_w2 uuid := '90000000-0000-4000-8000-000000000012';
  v_otp_old_exp uuid := '90000000-0000-4000-8000-000000000101';
  v_otp_old_con uuid := '90000000-0000-4000-8000-000000000102';
  v_otp_recent_exp uuid := '90000000-0000-4000-8000-000000000103';
  v_otp_active uuid := '90000000-0000-4000-8000-000000000104';
  v_job_comp_old uuid := '90000000-0000-4000-8000-000000000201';
  v_job_dup_old uuid := '90000000-0000-4000-8000-000000000202';
  v_job_comp_rec uuid := '90000000-0000-4000-8000-000000000203';
  v_job_failed_old uuid := '90000000-0000-4000-8000-000000000204';
  v_job_running_old uuid := '90000000-0000-4000-8000-000000000205';
  v_log_comp_old bigint;
  v_log_dup_old bigint;
  v_log_comp_rec bigint;
  v_log_failed_old bigint;
  v_log_running_old bigint;
  v_log_orphan_old bigint;
  v_log_orphan_rec bigint;
  v_ai_w1_old_sup uuid := '90000000-0000-4000-8000-000000000301';
  v_ai_w1_old_latest uuid := '90000000-0000-4000-8000-000000000302';
  v_ai_w2_old_sup uuid := '90000000-0000-4000-8000-000000000303';
  v_ai_w2_rec_latest uuid := '90000000-0000-4000-8000-000000000304';
  v_ai_legacy_old uuid := '90000000-0000-4000-8000-000000000305';
  v_ai_legacy_rec uuid := '90000000-0000-4000-8000-000000000306';
begin
  if fn_oid is null then
    raise exception 'Missing public.cleanup_retention_data()';
  end if;

  select prosecdef, proconfig into fn_secdef, fn_config
  from pg_catalog.pg_proc
  where oid = fn_oid;

  if not fn_secdef or not (
    'search_path=""' = any(coalesce(fn_config, '{}'::text[]))
    or 'search_path=' = any(coalesce(fn_config, '{}'::text[]))
  ) then
    raise exception 'cleanup_retention_data() must be SECURITY DEFINER with search_path = ""';
  end if;

  if pg_catalog.has_function_privilege('anon', fn_oid, 'EXECUTE')
     or pg_catalog.has_function_privilege('authenticated', fn_oid, 'EXECUTE')
     or not pg_catalog.has_function_privilege('service_role', fn_oid, 'EXECUTE') then
    raise exception 'Unexpected EXECUTE privileges on cleanup_retention_data()';
  end if;

  if exists (select 1 from pg_catalog.pg_extension where extname = 'pg_cron') then
    select jobname, schedule, active, command into cron_row
    from cron.job
    where jobname = 'cleanup-retention-data';

    if not found or not cron_row.active or cron_row.schedule <> '47 3 * * *' then
      raise exception 'Missing or misconfigured cron job cleanup-retention-data';
    end if;
  end if;

  -- Seed auth user and sessions (including >365d raw GPS/steps/audits to verify preservation).
  insert into auth.users (id, aud, role, email)
  values (v_user_id, 'authenticated', 'authenticated', 'retention-test@aetron.local');

  insert into public.workout_sessions (
    id, user_id, activity_type, mode, started_at, ended_at,
    processing_status, metrics_version, achievement_eligibility_status
  ) values
    (v_w1, v_user_id, 'running', 'outdoor', now() - interval '370 days', now() - interval '369 days',
     'client_finalized', 2, 'legacy'),
    (v_w2, v_user_id, 'walking', 'indoor', now() - interval '250 days', now() - interval '249 days',
     'client_finalized', 2, 'legacy');

  insert into public.raw_gps_points (workout_id, timestamp, latitude, longitude)
  values (v_w1, now() - interval '370 days', 10.77, 106.69);

  insert into public.raw_step_intervals (workout_id, interval_start, interval_end, steps_count)
  values (v_w1, now() - interval '370 days', now() - interval '370 days' + interval '5 seconds', 12);

  insert into public.workout_segment_audits (
    workout_id, segment_index, started_at, ended_at, duration_sec, distance_m, status, reason
  ) values (
    v_w1, 0, now() - interval '370 days', now() - interval '370 days' + interval '5 seconds',
    5, 10, 'valid', 'retention_test'
  );

  -- Seed OTP challenges (2 eligible for deletion, 2 retained).
  insert into public.recovery_email_verifications (
    id, user_id, recovery_email, code_hash, expires_at, consumed_at, created_at
  ) values
    (v_otp_old_exp, v_user_id, 'r1@gmail.com', repeat('a', 64), now() - interval '20 days', null, now() - interval '21 days'),
    (v_otp_old_con, v_user_id, 'r2@gmail.com', repeat('b', 64), now() + interval '1 day', now() - interval '20 days', now() - interval '20 days'),
    (v_otp_recent_exp, v_user_id, 'r3@gmail.com', repeat('c', 64), now() - interval '5 days', null, now() - interval '6 days'),
    (v_otp_active, v_user_id, 'r4@gmail.com', repeat('d', 64), now() + interval '1 day', null, now());

  -- Seed processing jobs (2 terminal old deleted; recent completed, old failed, old running kept).
  insert into public.workout_processing_jobs (
    id, workout_id, job_type, status, attempt_count, started_at, finished_at, created_at
  ) values
    (v_job_comp_old, v_w1, 'deterministic_finalize', 'completed', 1, now() - interval '70 days', now() - interval '70 days', now() - interval '71 days'),
    (v_job_dup_old, v_w1, 'route_correction_finalize', 'cancelled_duplicate', 0, null, now() - interval '70 days', now() - interval '71 days'),
    (v_job_comp_rec, v_w1, 'deterministic_finalize', 'completed', 1, now() - interval '10 days', now() - interval '10 days', now() - interval '70 days'),
    (v_job_failed_old, v_w1, 'deterministic_finalize', 'failed', 3, now() - interval '200 days', now() - interval '200 days', now() - interval '201 days'),
    (v_job_running_old, v_w2, 'deterministic_finalize', 'running', 1, now() - interval '70 days', null, now() - interval '70 days');

  insert into public.workout_processing_logs (workout_id, job_id, event_type, message, source, created_at)
  values (v_w1, v_job_comp_old, 'test', 'comp old', 'server', now() - interval '70 days')
  returning id into v_log_comp_old;

  insert into public.workout_processing_logs (workout_id, job_id, event_type, message, source, created_at)
  values (v_w1, v_job_dup_old, 'test', 'dup old', 'server', now() - interval '70 days')
  returning id into v_log_dup_old;

  insert into public.workout_processing_logs (workout_id, job_id, event_type, message, source, created_at)
  values (v_w1, v_job_comp_rec, 'test', 'comp rec', 'server', now() - interval '10 days')
  returning id into v_log_comp_rec;

  insert into public.workout_processing_logs (workout_id, job_id, event_type, message, source, created_at)
  values (v_w1, v_job_failed_old, 'test', 'failed old', 'server', now() - interval '200 days')
  returning id into v_log_failed_old;

  insert into public.workout_processing_logs (workout_id, job_id, event_type, message, source, created_at)
  values (v_w2, v_job_running_old, 'test', 'running old', 'server', now() - interval '70 days')
  returning id into v_log_running_old;

  insert into public.workout_processing_logs (workout_id, job_id, event_type, message, source, created_at)
  values (v_w1, null, 'test', 'orphan old', 'server', now() - interval '70 days')
  returning id into v_log_orphan_old;

  insert into public.workout_processing_logs (workout_id, job_id, event_type, message, source, created_at)
  values (v_w1, null, 'test', 'orphan rec', 'server', now() - interval '10 days')
  returning id into v_log_orphan_rec;

  -- Seed server AI insights as service_role.
  execute 'set local role service_role';
  insert into public.workout_ai_insights (
    id, workout_id, user_id, source, insight_json, payload_hash, created_at
  ) values
    (v_ai_w1_old_sup, v_w1, v_user_id, 'fallback_rule', '{"h":"old-sup"}'::jsonb, 'ret-hash-w1-1', now() - interval '200 days'),
    (v_ai_w1_old_latest, v_w1, v_user_id, 'fallback_rule', '{"h":"old-latest"}'::jsonb, 'ret-hash-w1-2', now() - interval '190 days'),
    (v_ai_w2_old_sup, v_w2, v_user_id, 'fallback_rule', '{"h":"old-sup-2"}'::jsonb, 'ret-hash-w2-1', now() - interval '200 days'),
    (v_ai_w2_rec_latest, v_w2, v_user_id, 'fallback_rule', '{"h":"rec-latest"}'::jsonb, 'ret-hash-w2-2', now() - interval '10 days');
  execute 'reset role';

  -- Seed legacy_unverified rows (cannot pass trigger on fresh insert without toggling non-system trigger).
  alter table public.workout_ai_insights disable trigger set_workout_insight_cache_key;
  insert into public.workout_ai_insights (
    id, workout_id, user_id, source, insight_json, payload_hash, cache_key, cache_provenance, created_at
  ) values
    (v_ai_legacy_old, v_w1, v_user_id, 'llm', '{"h":"legacy-old"}'::jsonb, 'ret-hash-leg-1', null, 'legacy_unverified', now() - interval '200 days'),
    (v_ai_legacy_rec, v_w1, v_user_id, 'llm', '{"h":"legacy-rec"}'::jsonb, 'ret-hash-leg-2', null, 'legacy_unverified', now() - interval '30 days');
  alter table public.workout_ai_insights enable trigger set_workout_insight_cache_key;

  -- Execute cleanup_retention_data() and assert returned summary.
  v_result := public.cleanup_retention_data();
  if v_result is distinct from jsonb_build_object(
    'skipped', false,
    'otp_deleted', 2,
    'logs_deleted', 3,
    'jobs_deleted', 2,
    'insights_deleted', 3
  ) then
    raise exception 'Unexpected cleanup_retention_data() summary: %', v_result;
  end if;

  -- Verify OTP exact survivorship.
  if exists (select 1 from public.recovery_email_verifications where id in (v_otp_old_exp, v_otp_old_con))
     or (select count(*) from public.recovery_email_verifications where id in (v_otp_recent_exp, v_otp_active)) <> 2 then
    raise exception 'OTP retention mismatch';
  end if;

  -- Verify job exact survivorship (failed & running preserved!).
  if exists (select 1 from public.workout_processing_jobs where id in (v_job_comp_old, v_job_dup_old))
     or (select count(*) from public.workout_processing_jobs where id in (v_job_comp_rec, v_job_failed_old, v_job_running_old)) <> 3 then
    raise exception 'Job retention mismatch';
  end if;

  -- Verify log exact survivorship (logs for failed & running preserved!).
  if exists (select 1 from public.workout_processing_logs where id in (v_log_comp_old, v_log_dup_old, v_log_orphan_old))
     or (select count(*) from public.workout_processing_logs where id in (v_log_comp_rec, v_log_failed_old, v_log_running_old, v_log_orphan_rec)) <> 4 then
    raise exception 'Log retention mismatch';
  end if;

  -- Verify AI cache exact survivorship (latest server row even >180d kept!).
  if exists (select 1 from public.workout_ai_insights where id in (v_ai_w1_old_sup, v_ai_w2_old_sup, v_ai_legacy_old))
     or (select count(*) from public.workout_ai_insights where id in (v_ai_w1_old_latest, v_ai_w2_rec_latest, v_ai_legacy_rec)) <> 3 then
    raise exception 'AI insight retention mismatch';
  end if;

  -- Verify raw/audit/workout_sessions (>365d) are never touched.
  if (select count(*) from public.workout_sessions where id in (v_w1, v_w2)) <> 2
     or not exists (select 1 from public.raw_gps_points where workout_id = v_w1)
     or not exists (select 1 from public.raw_step_intervals where workout_id = v_w1)
     or not exists (select 1 from public.workout_segment_audits where workout_id = v_w1) then
    raise exception 'Protected raw/audit/workout rows were deleted by retention cleanup';
  end if;
end $$;

rollback;
