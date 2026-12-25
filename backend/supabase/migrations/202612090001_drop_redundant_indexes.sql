-- Drop 8 redundant indexes (7 covered by leading keys of UNIQUE indexes,
-- 1 unused date_of_birth lookup) without affecting application queries.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';
set local search_path = pg_catalog, public;

do $$
declare
  cov record;
  idx record;
  expected_attnums int2[];
begin
  -- 1. Verify the 4 covering UNIQUE indexes exist, are live/valid/ready/immediate,
  --    non-partial, and match the exact leading key column order.
  for cov in select * from (values
    ('raw_gps_points', 'idx_raw_gps_points_unique_sample', array['workout_id', 'timestamp', 'latitude', 'longitude']),
    ('raw_step_intervals', 'idx_raw_step_intervals_unique_interval', array['workout_id', 'interval_start', 'interval_end']),
    ('workout_segment_audits', 'workout_segment_audits_workout_id_segment_index_key', array['workout_id', 'segment_index']),
    ('workout_ai_insights', 'workout_ai_insights_cache_key_unique', array['user_id', 'workout_id', 'cache_key'])
  ) as required(table_name, index_name, key_cols)
  loop
    select array_agg(a.attnum order by k.ord) into expected_attnums
    from unnest(cov.key_cols) with ordinality as k(col_name, ord)
    join pg_attribute a on a.attrelid = to_regclass('public.' || cov.table_name)
      and a.attname = k.col_name and not a.attisdropped;

    if expected_attnums is null or cardinality(expected_attnums) <> cardinality(cov.key_cols) then
      raise exception 'Missing expected covering key columns on %.%', cov.table_name, cov.index_name;
    end if;

    if not exists (
      select 1
      from pg_index i
      join pg_class c on c.oid = i.indexrelid
      join pg_am am on am.oid = c.relam
      where i.indexrelid = to_regclass('public.' || cov.index_name)
        and i.indrelid = to_regclass('public.' || cov.table_name)
        and c.relkind = 'i' and am.amname = 'btree'
        and i.indisunique and i.indisvalid and i.indisready and i.indislive and i.indimmediate
        and i.indpred is null and i.indexprs is null
        and i.indnkeyatts >= cardinality(expected_attnums)
        and (i.indkey::int2[])[0:cardinality(expected_attnums) - 1] = expected_attnums
    ) then
      raise exception 'Missing or invalid covering UNIQUE index: public.%', cov.index_name;
    end if;
  end loop;

  -- 2. Verify every target index (if present) is a plain non-unique btree
  --    index with no constraint or external catalog dependencies.
  for idx in
    select i.*, c.relkind, c.relname, am.amname
    from pg_index i
    join pg_class c on c.oid = i.indexrelid
    join pg_am am on am.oid = c.relam
    where i.indexrelid in (
      to_regclass('public.idx_raw_gps_points_workout'),
      to_regclass('public.idx_raw_gps_points_workout_timestamp'),
      to_regclass('public.idx_raw_step_intervals_workout'),
      to_regclass('public.idx_raw_step_intervals_workout_start'),
      to_regclass('public.idx_workout_segment_audits_workout'),
      to_regclass('public.idx_workout_ai_insights_user_id'),
      to_regclass('public.idx_workout_ai_insights_payload_hash'),
      to_regclass('public.idx_user_profiles_date_of_birth')
    )
  loop
    if not (
      idx.relkind = 'i' and idx.amname = 'btree'
      and not (idx.indisunique or idx.indisprimary or idx.indisexclusion)
      and not exists (select 1 from pg_constraint where conindid = idx.indexrelid)
      and not exists (
        select 1 from pg_depend
        where refclassid = 'pg_class'::regclass and refobjid = idx.indexrelid
      )
      and not exists (
        select 1 from pg_depend
        where classid = 'pg_class'::regclass and objid = idx.indexrelid
          and deptype not in ('a', 'n')
      )
    ) then
      raise exception 'Unexpected constraint or dependency on redundant index: public.%', idx.relname;
    end if;
  end loop;
end $$;

drop index if exists public.idx_raw_gps_points_workout;
drop index if exists public.idx_raw_gps_points_workout_timestamp;
drop index if exists public.idx_raw_step_intervals_workout;
drop index if exists public.idx_raw_step_intervals_workout_start;
drop index if exists public.idx_workout_segment_audits_workout;
drop index if exists public.idx_workout_ai_insights_user_id;
drop index if exists public.idx_workout_ai_insights_payload_hash;
drop index if exists public.idx_user_profiles_date_of_birth;

notify pgrst, 'reload schema';
commit;
