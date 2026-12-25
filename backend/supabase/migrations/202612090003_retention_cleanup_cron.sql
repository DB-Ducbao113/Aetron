-- Scheduled retention cleanup for high-churn operational tables and stale AI cache.
-- Raw sensor tracks (raw_gps_points, raw_gps_future_observations, raw_step_intervals),
-- segment audits, workout_sessions, and user account/profile records are NEVER purged by age.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';

create or replace function public.cleanup_retention_data()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_otp_deleted integer := 0;
  v_logs_deleted integer := 0;
  v_jobs_deleted integer := 0;
  v_insights_deleted integer := 0;
begin
  -- Prevent overlapping retention runs from contending on deletes.
  if not pg_catalog.pg_try_advisory_xact_lock(20261209, 3) then
    return pg_catalog.jsonb_build_object('skipped', true);
  end if;

  -- 1. Expired or consumed recovery OTP challenges (>14 days after expiry or use).
  -- Never delete active unexpired, unconsumed OTPs.
  delete from public.recovery_email_verifications
  where (consumed_at is not null and consumed_at < pg_catalog.now() - interval '14 days')
     or (expires_at < pg_catalog.now() - interval '14 days');
  get diagnostics v_otp_deleted = row_count;

  -- 2. Processing logs (>60 days) belonging to terminal jobs or orphaned (job_id is null).
  -- Run BEFORE deleting jobs because workout_processing_logs.job_id uses ON DELETE SET NULL.
  -- Preserve logs for queued, running, and failed jobs.
  delete from public.workout_processing_logs l
  where l.created_at < pg_catalog.now() - interval '60 days'
    and (
      l.job_id is null
      or exists (
        select 1
        from public.workout_processing_jobs j
        where j.id = l.job_id
          and j.status in ('completed', 'cancelled_duplicate')
      )
    );
  get diagnostics v_logs_deleted = row_count;

  -- 3. Finished processing jobs (>60 days) in terminal success/duplicate states only.
  -- Never auto-delete queued, running, or failed jobs.
  delete from public.workout_processing_jobs
  where status in ('completed', 'cancelled_duplicate')
    and coalesce(finished_at, created_at) < pg_catalog.now() - interval '60 days';
  get diagnostics v_jobs_deleted = row_count;

  -- 4. Old AI insights (>180 days): prune legacy_unverified rows and superseded server
  -- rows while always retaining the latest server row per (user_id, workout_id).
  with latest_server as (
    select distinct on (user_id, workout_id) id
    from public.workout_ai_insights
    where cache_provenance = 'server'
    order by user_id, workout_id, created_at desc, id desc
  )
  delete from public.workout_ai_insights i
  where i.created_at < pg_catalog.now() - interval '180 days'
    and (
      i.cache_provenance = 'legacy_unverified'
      or (
        i.cache_provenance = 'server'
        and not exists (
          select 1
          from latest_server ls
          where ls.id = i.id
        )
      )
    );
  get diagnostics v_insights_deleted = row_count;

  return pg_catalog.jsonb_build_object(
    'skipped', false,
    'otp_deleted', v_otp_deleted,
    'logs_deleted', v_logs_deleted,
    'jobs_deleted', v_jobs_deleted,
    'insights_deleted', v_insights_deleted
  );
end;
$$;

revoke all on function public.cleanup_retention_data()
  from public, anon, authenticated;
grant execute on function public.cleanup_retention_data()
  to service_role;

do $$
begin
  if exists (select 1 from pg_catalog.pg_extension where extname = 'pg_cron') then
    begin
      perform cron.unschedule('cleanup-retention-data');
    exception when others then
      null;
    end;
    perform cron.schedule(
      'cleanup-retention-data',
      '47 3 * * *',
      'select public.cleanup_retention_data();'
    );
  end if;
end;
$$;

commit;
