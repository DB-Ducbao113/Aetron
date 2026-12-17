-- Dispatch due inserts immediately; cron retains transport retry/recovery.
-- JWT claims survive SECURITY DEFINER calls; protect direct database callers.
create or replace function public.guard_workout_dispatch_fields()
returns trigger language plpgsql set search_path = '' as $$
begin
  if current_user in ('authenticated', 'anon') then
    if tg_op = 'INSERT' then
      new.dispatch_attempt_count := 0;
      new.dispatch_after := now();
      new.last_dispatch_request_id := null;
      new.dispatch_nonce := null;
    else
      new.dispatch_attempt_count := old.dispatch_attempt_count;
      new.dispatch_after := old.dispatch_after;
      new.last_dispatch_request_id := old.last_dispatch_request_id;
      new.dispatch_nonce := old.dispatch_nonce;
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.trigger_dispatch_workout_processing_job()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'queued' and new.dispatch_after <= now() then
    begin
      -- The dispatcher serializes sends with its advisory lock and SKIP LOCKED.
      perform public.dispatch_workout_processing_jobs(5);
    exception when others then
      -- A transport failure must never roll back the client's queued job.
      null;
    end;
  end if;
  return new;
end;
$$;

revoke execute on function public.trigger_dispatch_workout_processing_job()
  from public, anon;

drop trigger if exists dispatch_workout_processing_job_on_insert
  on public.workout_processing_jobs;
create trigger dispatch_workout_processing_job_on_insert
after insert on public.workout_processing_jobs
for each row
when (new.status = 'queued' and new.dispatch_after <= now())
execute function public.trigger_dispatch_workout_processing_job();

-- Rollback: drop this trigger, then its function; leave the cron job intact.
