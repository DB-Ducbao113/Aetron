begin;

insert into auth.users (id, aud, role, email) values
  ('db080000-0000-4000-8000-000000000001', 'authenticated', 'authenticated', 'db-opt-sql@aetron.local');
insert into public.workout_sessions (id, user_id, activity_type, mode, started_at)
values ('db080000-0000-4000-8000-000000000011', 'db080000-0000-4000-8000-000000000001', 'running', 'outdoor', now());

do $$
declare
  value jsonb;
  actual jsonb;
  session public.workout_sessions;
begin
  select * into session from public.workout_sessions where id = 'db080000-0000-4000-8000-000000000011';
  for value in select v from (values
    (null::jsonb), ('null'::jsonb), ('[]'::jsonb), ('7'::jsonb), ('"bad"'::jsonb),
    ('{"version":1,"coverage":null,"audit":null}'::jsonb),
    ('{"version":1,"filtered_route":[1],"reconstructed_route":[2],"lap_splits":[3],"audit":{}}'::jsonb)
  ) fixtures(v) loop
    session.client_research_result_json := value;
    actual := public.workout_history_client_result(session);
    if jsonb_typeof(value) = 'object' then
      if actual is distinct from value - array['filtered_route','reconstructed_route','lap_splits'] then
        raise exception 'Archive projection changed object semantics';
      end if;
    elsif actual is distinct from value then
      raise exception 'Archive projection changed malformed/null semantics';
    end if;
  end loop;
  session := jsonb_populate_record(session,
    '{"gps_analysis":{"validDistanceKm":0.7,"restDurationSec":30,"validityFlag":"verified"}}'::jsonb);
  if public.workout_history_gps_analysis(session)
     is distinct from to_jsonb(session)->'gps_analysis' then
    raise exception 'Optional legacy GPS audit projection changed';
  end if;
end $$;

set local role service_role;
insert into public.workout_ai_insights (workout_id, user_id, source, insight_json, payload_hash, cache_key)
values ('db080000-0000-4000-8000-000000000011', 'db080000-0000-4000-8000-000000000001',
        'fallback_rule', '{"headline":"first"}', 'sql-fixture-hash', null);
insert into public.workout_ai_insights (workout_id, user_id, source, insight_json, payload_hash)
values ('db080000-0000-4000-8000-000000000011', 'db080000-0000-4000-8000-000000000001',
        'fallback_rule', '{"headline":"must not replace"}', 'sql-fixture-hash')
on conflict (user_id, workout_id, cache_key) do nothing;

do $$ begin
  if (select count(*) from public.workout_ai_insights where payload_hash = 'sql-fixture-hash') <> 1 or
     not exists (select 1 from public.workout_ai_insights
       where cache_key = 'sql-fixture-hash' and cache_provenance = 'server'
         and insight_json->>'headline' = 'first') then
    raise exception 'Cache conflict changed canonical identity/content';
  end if;
  begin
    insert into public.workout_ai_insights (workout_id, user_id, source, insight_json, payload_hash, cache_key)
    values ('db080000-0000-4000-8000-000000000011', 'db080000-0000-4000-8000-000000000001',
            'fallback_rule', '{}', 'sql-fixture-hash', 'forged');
    raise exception 'Forged key bypassed cache deduplication';
  exception when unique_violation then null;
  end;
end $$;

reset role;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"db080000-0000-4000-8000-000000000001","role":"authenticated"}', true);
do $$ begin
  if not exists (select 1 from public.workout_ai_insights
      where payload_hash = 'sql-fixture-hash' and insight_json->>'headline' = 'first') then
    raise exception 'Owner cannot read trusted cache';
  end if;
  begin
    insert into public.workout_ai_insights (workout_id, user_id, source, insight_json, payload_hash)
    values ('db080000-0000-4000-8000-000000000011', 'db080000-0000-4000-8000-000000000001',
            'llm', '{}', 'ordinary-forgery');
    raise exception 'Ordinary owner cache insert was accepted';
  exception when insufficient_privilege then null;
  end;
end $$;

select set_config('request.jwt.claims', '{"sub":"db080000-0000-4000-8000-000000000002","role":"authenticated"}', true);
do $$ begin
  if exists (select 1 from public.workout_ai_insights where payload_hash = 'sql-fixture-hash') then
    raise exception 'Foreign owner can read cache';
  end if;
end $$;
reset role;

do $$ begin
  if exists (select 1 from pg_catalog.pg_indexes where schemaname = 'public' and indexname in (
      'idx_user_profiles_user_id', 'idx_user_goals_user_id', 'idx_user_recovery_emails_user_id')) then
    raise exception 'Redundant owner indexes remain';
  end if;
  -- Legacy installations can name an equivalent owner constraint differently.
  if (select count(distinct c.conrelid)
      from pg_catalog.pg_constraint c
      join pg_catalog.pg_attribute a on a.attrelid = c.conrelid
        and a.attname = 'user_id' and not a.attisdropped
      join pg_catalog.pg_index i on i.indexrelid = c.conindid
      where c.conrelid in ('public.user_profiles'::regclass,
        'public.user_goals'::regclass, 'public.user_recovery_emails'::regclass)
        and c.contype = 'u' and c.convalidated and not c.condeferrable
        and c.conkey = array[a.attnum]
        and i.indrelid = c.conrelid and i.indisunique and i.indisvalid and i.indisready
        and i.indimmediate
        and i.indnkeyatts = 1 and i.indkey[0] = a.attnum
        and i.indpred is null and i.indexprs is null) <> 3 then
    raise exception 'Owner uniqueness constraints missing';
  end if;
end $$;
rollback;
