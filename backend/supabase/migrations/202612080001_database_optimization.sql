-- Preserve historical records while making new cache writes idempotent.
-- Apply before the optimized Edge Function/mobile read projection.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';

alter table public.workout_ai_insights add column if not exists cache_key text;
lock table public.workout_ai_insights in share row exclusive mode;

-- Original IDs, hashes, generated content and timestamps are unchanged.
-- NULL keys archive old duplicates without deleting any of them.
with ranked as (
  select id, payload_hash,
         row_number() over (
           partition by user_id, workout_id, payload_hash
           order by created_at, id
         ) as position
  from public.workout_ai_insights
)
update public.workout_ai_insights i
set cache_key = ranked.payload_hash
from ranked
where i.id = ranked.id and ranked.position = 1 and i.cache_key is null;

do $$ begin
  if not exists (
    select 1 from pg_catalog.pg_constraint
    where conrelid = 'public.workout_ai_insights'::regclass
      and conname = 'workout_ai_insights_cache_key_unique'
  ) then
    alter table public.workout_ai_insights
      add constraint workout_ai_insights_cache_key_unique
      unique (user_id, workout_id, cache_key);
  end if;
end $$;

create or replace function public.set_workout_insight_cache_key()
returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.cache_key := new.payload_hash;
  elsif (new.user_id, new.workout_id, new.payload_hash)
        is distinct from (old.user_id, old.workout_id, old.payload_hash) then
    new.cache_key := new.payload_hash;
  else
    new.cache_key := old.cache_key;
  end if;
  return new;
end;
$$;
revoke all on function public.set_workout_insight_cache_key() from public, anon, authenticated;
drop trigger if exists set_workout_insight_cache_key on public.workout_ai_insights;
create trigger set_workout_insight_cache_key
before insert or update on public.workout_ai_insights
for each row execute function public.set_workout_insight_cache_key();

comment on column public.workout_ai_insights.cache_key is
  'Canonical owner/workout cache key, derived from payload_hash. NULL preserves historical duplicate rows.';

-- PostgREST computed field: retain null, missing-key and malformed-value
-- semantics, including explicit coverage:null. Canonical routes remain on the
-- workout row; only archive geometry already ignored by the client is omitted.
create or replace function public.workout_history_client_result(public.workout_sessions)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select case
    when jsonb_typeof(($1).client_research_result_json) = 'object' then
      ($1).client_research_result_json - array['filtered_route', 'reconstructed_route', 'lap_splits']
    else ($1).client_research_result_json
  end;
$$;
revoke all on function public.workout_history_client_result(public.workout_sessions) from public, anon;
grant execute on function public.workout_history_client_result(public.workout_sessions) to authenticated, service_role;

-- Some manually bootstrapped databases carry an optional legacy GPS audit.
-- Compile only the available column, rather than serializing the whole wide
-- workout row for every read or losing that audit during an explicit SELECT.
do $$ begin
  if exists (
    select 1 from pg_catalog.pg_attribute
    where attrelid = 'public.workout_sessions'::regclass
      and attname = 'gps_analysis' and not attisdropped
  ) then
    execute $function$
      create or replace function public.workout_history_gps_analysis(public.workout_sessions)
      returns jsonb language sql stable security invoker set search_path = '' as
      'select to_jsonb(($1).gps_analysis)';
    $function$;
  else
    execute $function$
      create or replace function public.workout_history_gps_analysis(public.workout_sessions)
      returns jsonb language sql stable security invoker set search_path = '' as
      'select null::jsonb';
    $function$;
  end if;
end $$;
revoke all on function public.workout_history_gps_analysis(public.workout_sessions) from public, anon;
grant execute on function public.workout_history_gps_analysis(public.workout_sessions) to authenticated, service_role;

-- Manual-bootstrap databases may have drifted from the migration baseline.
-- Never drop a lookup index unless an equivalent valid UNIQUE index exists.
do $$
declare
  item record;
begin
  for item in select * from (values
    ('user_profiles', 'idx_user_profiles_user_id'),
    ('user_goals', 'idx_user_goals_user_id'),
    ('user_recovery_emails', 'idx_user_recovery_emails_user_id')
  ) as indexes(table_name, index_name)
  loop
    if not exists (
      select 1
      from pg_catalog.pg_index i
      join pg_catalog.pg_attribute a on a.attrelid = i.indrelid
        and a.attname = 'user_id' and not a.attisdropped
      where i.indrelid = to_regclass('public.' || item.table_name)
        and i.indisunique and i.indisvalid and i.indisready
        and i.indnkeyatts = 1 and i.indkey[0] = a.attnum
        and i.indpred is null and i.indexprs is null
        and i.indexrelid <> coalesce(to_regclass('public.' || item.index_name), 0::oid)
    ) then
      raise exception 'Missing equivalent unique owner index for %', item.table_name;
    end if;
    execute format('drop index if exists public.%I', item.index_name);
  end loop;
end $$;

notify pgrst, 'reload schema';
commit;
