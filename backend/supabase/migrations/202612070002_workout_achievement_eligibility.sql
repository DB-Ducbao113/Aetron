-- Versioned server-owned eligibility; separate from scientific measurement quality.
-- Preserve existing server-finalized workout credit, while unfinished and
-- unprocessed workouts must never become eligible merely due to migration.
alter table public.workout_sessions
  add column if not exists achievement_eligibility_status text;

update public.workout_sessions
set achievement_eligibility_status = case
  when processing_status = 'client_finalized'
    and coalesce(route_match_metrics_json->>'workout_validity_status', '') <> 'unverified'
    then 'legacy'
  else 'pending'
end
where achievement_eligibility_status is null;

alter table public.workout_sessions
  alter column achievement_eligibility_status set default 'pending',
  alter column achievement_eligibility_status set not null;

alter table public.workout_sessions
  add column if not exists achievement_eligibility_version integer not null default 1,
  add column if not exists achievement_eligibility_reasons jsonb not null default '[]'::jsonb,
  add column if not exists achievement_eligibility_evidence jsonb not null default '{}'::jsonb,
  add column if not exists achievement_eligibility_decided_at timestamptz,
  -- Revision is incremented in the same transaction that ingests raw evidence.
  -- No client-supplied timestamps participate in the freshness decision.
  add column if not exists achievement_raw_revision bigint not null default 0,
  add column if not exists achievement_decided_revision bigint not null default 0;

alter table public.workout_sessions
  add constraint workout_achievement_eligibility_status_check
  check (achievement_eligibility_status in ('pending', 'valid', 'unverified', 'invalid', 'legacy'));

create or replace function public.guard_workout_achievement_eligibility()
returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and old.achievement_eligibility_status = 'legacy' then
    -- The worker may still reconcile metrics for historical sessions, but the
    -- pre-migration grandfather credit remains protected independently.
    new.achievement_eligibility_status := old.achievement_eligibility_status;
    new.achievement_eligibility_version := old.achievement_eligibility_version;
    new.achievement_eligibility_reasons := old.achievement_eligibility_reasons;
    new.achievement_eligibility_evidence := old.achievement_eligibility_evidence;
    new.achievement_eligibility_decided_at := old.achievement_eligibility_decided_at;
    if current_user = 'authenticated' then
      new.achievement_raw_revision := old.achievement_raw_revision;
      new.achievement_decided_revision := old.achievement_decided_revision;
    end if;
    return new;
  end if;
  if current_user = 'authenticated' then
    if tg_op = 'INSERT' then
      if new.achievement_eligibility_status is distinct from 'pending' or
         new.achievement_eligibility_version is distinct from 1 or
         new.achievement_eligibility_reasons is distinct from '[]'::jsonb or
         new.achievement_eligibility_evidence is distinct from '{}'::jsonb or
         new.achievement_eligibility_decided_at is not null or
         new.achievement_raw_revision is distinct from 0 or
         new.achievement_decided_revision is distinct from 0 then
        raise exception 'achievement eligibility is server owned';
      end if;
    else
      -- Authenticated UPSERTs provide INSERT defaults on conflict; retain the
      -- server verdict without breaking offline retry/synchronization.
      new.achievement_eligibility_status := old.achievement_eligibility_status;
      new.achievement_eligibility_version := old.achievement_eligibility_version;
      new.achievement_eligibility_reasons := old.achievement_eligibility_reasons;
      new.achievement_eligibility_evidence := old.achievement_eligibility_evidence;
      new.achievement_eligibility_decided_at := old.achievement_eligibility_decided_at;
      new.achievement_raw_revision := old.achievement_raw_revision;
      new.achievement_decided_revision := old.achievement_decided_revision;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists guard_workout_achievement_eligibility on public.workout_sessions;
create trigger guard_workout_achievement_eligibility
before insert or update on public.workout_sessions
for each row execute function public.guard_workout_achievement_eligibility();

comment on column public.workout_sessions.achievement_eligibility_status is
  'Server-owned achievement eligibility. legacy preserves existing pre-migration awards.';
