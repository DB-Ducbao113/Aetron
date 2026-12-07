-- Reliable eligibility lifecycle: enqueue finished local-first sessions even
-- when the client-side job insert was skipped, and close terminal failures.
-- Run only after 202612070001_workout_achievement_eligibility.sql.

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

-- Late offline sensor uploads are normal. Once an earlier decision is
-- Unverified/Valid/Invalid, a *new* batch of evidence automatically schedules
-- reprocessing, so app restarts do not depend on an in-memory callback or RPC.
-- Statement-level transition tables coalesce a 250-row batch into one job.
create or replace function public.requeue_eligibility_after_gps_upload()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.workout_processing_jobs (workout_id, job_type, status, attempt_count)
  select distinct w.id, 'deterministic_finalize', 'queued', 0
    from new_raw_gps_rows p
    join public.workout_sessions w on w.id = p.workout_id
    where w.ended_at is not null
      and w.achievement_eligibility_status in ('unverified', 'valid', 'invalid')
      and p.ingested_at > coalesce(w.achievement_eligibility_decided_at, '-infinity'::timestamptz)
      and not exists (
        select 1 from public.workout_processing_jobs j
        where j.workout_id = w.id and j.job_type = 'deterministic_finalize'
          and j.status in ('queued', 'running')
      )
    on conflict do nothing;
  return null;
end;
$$;

create or replace function public.requeue_eligibility_after_step_upload()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.workout_processing_jobs (workout_id, job_type, status, attempt_count)
  select distinct w.id, 'deterministic_finalize', 'queued', 0
    from new_raw_step_rows p
    join public.workout_sessions w on w.id = p.workout_id
    where w.ended_at is not null
      and w.achievement_eligibility_status in ('unverified', 'valid', 'invalid')
      and p.ingested_at > coalesce(w.achievement_eligibility_decided_at, '-infinity'::timestamptz)
      and not exists (
        select 1 from public.workout_processing_jobs j
        where j.workout_id = w.id and j.job_type = 'deterministic_finalize'
          and j.status in ('queued', 'running')
      )
    on conflict do nothing;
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
  fresh_evidence boolean;
begin
  if auth.uid() is null then
    raise insufficient_privilege using message = 'Authentication required';
  end if;
  select id, user_id, ended_at, achievement_eligibility_status,
         achievement_eligibility_decided_at
    into w from public.workout_sessions where id = p_workout_id;
  if not found or w.user_id is distinct from auth.uid() or w.ended_at is null then
    raise insufficient_privilege using message = 'Workout not found or incomplete';
  end if;
  if w.achievement_eligibility_status = 'legacy' then
    return null;
  end if;
  select exists (
    select 1 from public.raw_gps_points p
    where p.workout_id = p_workout_id
      and p.ingested_at > coalesce(w.achievement_eligibility_decided_at, '-infinity'::timestamptz)
    union all
    select 1 from public.raw_step_intervals s
    where s.workout_id = p_workout_id
      and s.ingested_at > coalesce(w.achievement_eligibility_decided_at, '-infinity'::timestamptz)
  ) into fresh_evidence;
  if not fresh_evidence then return null; end if;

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
