-- REQ-04..06: reconcile only the catalog-confirmed duplicate structures
-- and the five checks from 202603100000_initial_schema.sql.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';
set local search_path = pg_catalog, public;

lock table public.user_profiles, public.workout_sessions, public.workouts in access exclusive mode;

-- Require the known canonical index even on installations without the duplicate.
-- Plain, non-unique, valid, live btree with precisely the canonical definition.
do $$
declare
  item record;
  canonical record;
  duplicate_oid oid := to_regclass('public.idx_workout_sessions_started_at');
begin
  for item in
    select i.*, c.relkind, c.relam, c.relname, c.reloptions, c.reltablespace,
      am.amname
    from pg_index i
    join pg_class c on c.oid=i.indexrelid
    join pg_am am on am.oid=c.relam
    where i.indexrelid in (to_regclass('public.idx_workout_sessions_user_time'),duplicate_oid)
  loop
    if not (
      item.indrelid='public.workout_sessions'::regclass
      and item.relkind='i' and item.amname='btree'
      and item.indisvalid and item.indisready and item.indislive
      and not (item.indisunique or item.indisprimary or item.indisexclusion
               or item.indisclustered or item.indisreplident or item.indcheckxmin
               or item.indnullsnotdistinct)
      and item.indimmediate and item.indnatts=2 and item.indnkeyatts=2
      and item.indpred is null and item.indexprs is null
      and pg_get_indexdef(item.indexrelid)=format(
        'CREATE INDEX %I ON public.workout_sessions USING btree (user_id, started_at DESC)',item.relname)
      and not exists(select 1 from pg_constraint where conindid=item.indexrelid)
      and not exists(select 1 from pg_depend
        where refclassid='pg_class'::regclass and refobjid=item.indexrelid)
      and not exists(select 1 from pg_depend
        where classid='pg_class'::regclass and objid=item.indexrelid
          and deptype not in ('a','n'))
    ) then
      raise exception 'Unexpected workout time index definition/dependency: %',item.relname;
    end if;
    if item.relname='idx_workout_sessions_user_time' then canonical := item; end if;
  end loop;
  if to_regclass('public.idx_workout_sessions_user_time') is null
    or not exists(select 1 from pg_index where indexrelid=to_regclass('public.idx_workout_sessions_user_time')) then
    raise exception 'Missing equivalent canonical workout time index';
  end if;
  if duplicate_oid is not null then
    if not exists(select 1 from pg_index i join pg_class c on c.oid=i.indexrelid
      where i.indexrelid=duplicate_oid
        and (i.indkey,i.indcollation,i.indclass,i.indoption,c.relam,c.reltablespace)
           =(canonical.indkey,canonical.indcollation,canonical.indclass,canonical.indoption,canonical.relam,canonical.reltablespace)
        and c.reloptions is not distinct from canonical.reloptions) then
      raise exception 'Workout time indexes are not equivalent';
    end if;
  end if;
end $$;

-- Validate every policy on the affected tables before dropping any named
-- duplicate. Canonical roles and explicit UPDATE checks must already exist in
-- the ordered baseline. The separate legacy workouts UPDATE is not a duplicate.
do $$
declare
  p record;
  target text;
  action text;
  canonical_name text;
  canonical_expr constant text := '((SELECTauth.uid()ASuid)=user_id)';
  direct_expr constant text := '(auth.uid()=user_id)';
  auth_roles constant oid[] := array['authenticated'::regrole::oid];
  expected_using text;
  expected_check text;
  legacy_name text;
  legacy_roles oid[];
begin
  foreach target in array array['user_profiles','workout_sessions','workouts'] loop
    if not exists(select 1 from pg_class where oid=to_regclass('public.'||target) and relrowsecurity) then
      raise exception 'Expected RLS-enabled table: %',target;
    end if;
    foreach action in array array['select','insert','update','delete'] loop
      if target='workouts' and action='update' then continue; end if;
      canonical_name := target||': '||action||' own';
      if not exists(select 1 from pg_policy where polrelid=to_regclass('public.'||target)
        and polname=canonical_name) then
        raise exception 'Missing canonical owner policy: %',canonical_name;
      end if;
    end loop;
    for p in select polname, polcmd, polpermissive, polroles,
      regexp_replace(pg_get_expr(polqual,polrelid),'[[:space:]]+','','g') as qual,
      regexp_replace(pg_get_expr(polwithcheck,polrelid),'[[:space:]]+','','g') as with_check
      from pg_policy where polrelid=to_regclass('public.'||target)
    loop
      action := case p.polcmd when 'r' then 'select' when 'a' then 'insert'
                 when 'w' then 'update' when 'd' then 'delete' end;
      canonical_name := target||': '||action||' own';
      if p.polname=canonical_name and not (target='workouts' and action='update') then
        expected_using := case when action<>'insert' then canonical_expr end;
        expected_check := case when action in ('insert','update') then canonical_expr end;
        if not (p.polpermissive and p.polroles=auth_roles
          and p.qual is not distinct from expected_using
          and p.with_check is not distinct from expected_check) then
          raise exception 'Unexpected canonical owner policy: %.%',target,p.polname;
        end if;
        continue;
      end if;
      legacy_name := case target
        when 'user_profiles' then case action
          when 'select' then 'Users can view own profile'
          when 'insert' then 'Users can insert own profile'
          when 'update' then 'Users can update own profile'
          when 'delete' then 'Users can delete own profile' end
        when 'workout_sessions' then case action
          when 'select' then 'Users can see their own workout sessions'
          when 'insert' then 'Users can insert their own workout sessions'
          when 'update' then 'Users can update their own workout sessions'
          when 'delete' then 'Users can delete their own workout sessions' end
        when 'workouts' then case action
          when 'select' then 'Users can view their own workouts'
          when 'insert' then 'Users can insert their own workouts'
          when 'update' then 'Users can update their own workouts' end
      end;
      legacy_roles := case when target='workouts' then auth_roles else array[0::oid] end;
      expected_using := case when action<>'insert' then direct_expr end;
      expected_check := case when action='insert' or (target='user_profiles' and action='update')
        then direct_expr end;
      if not coalesce(p.polname=legacy_name and p.polpermissive and p.polroles=legacy_roles
        and p.qual is not distinct from expected_using
        and p.with_check is not distinct from expected_check,false) then
        raise exception 'Unexpected legacy owner policy: %.%',target,p.polname;
      end if;
    end loop;
  end loop;
end $$;

-- Both observed helpers simply assign now() and return NEW. Only the
-- canonical helper is changed (search_path pin); retain the old function.
do $$
declare
  item record;
  helper_oid oid;
  duplicate_exists boolean;
begin
  duplicate_exists := exists(select 1 from pg_trigger where tgrelid='public.user_profiles'::regclass
    and tgname='update_user_profiles_updated_at');
  for item in select * from (values
    ('trg_user_profiles_updated_at','public.set_updated_at()'),
    ('update_user_profiles_updated_at','public.update_user_profile_updated_at()')
  ) as expected(trigger_name,helper_name)
  loop
    if item.trigger_name='update_user_profiles_updated_at' and not duplicate_exists then continue; end if;
    helper_oid := to_regprocedure(item.helper_name);
    if not exists(select 1 from pg_proc p join pg_language l on l.oid=p.prolang
      where p.oid=helper_oid and l.lanname='plpgsql' and p.prorettype='trigger'::regtype
        and p.pronargs=0 and p.prokind='f' and p.provolatile='v' and p.proparallel='u'
        and not (p.prosecdef or p.proisstrict or p.proretset or p.proleakproof)
        and (p.proconfig is null or p.proconfig=array['search_path=""'])
        and lower(regexp_replace(p.prosrc,'[[:space:]]+','','g'))='beginnew.updated_at=now();returnnew;end;') then
      raise exception 'Unexpected timestamp helper: %',item.helper_name;
    end if;
    if not exists(select 1 from pg_trigger t
      where t.tgrelid='public.user_profiles'::regclass and t.tgname=item.trigger_name
        and t.tgfoid=helper_oid and t.tgtype=19 and t.tgenabled='O' and not t.tgisinternal
        and t.tgconstraint=0 and not t.tgdeferrable and not t.tginitdeferred
        and t.tgnargs=0 and t.tgattr=''::int2vector and t.tgqual is null
        and t.tgnewtable is null and t.tgoldtable is null) then
      raise exception 'Unexpected profile timestamp trigger: %',item.trigger_name;
    end if;
  end loop;
end $$;

-- Preflight every metric and reject conflicting named checks, even if
-- current rows happen to satisfy them. Preserve NULL and raw uncertainty.
do $$
declare
  item record;
  expected_expr text;
  actual record;
  violations bigint;
  dirty text[] := array[]::text[];
  nonfinite bigint;
begin
  for item in select * from (values
    ('duration_sec','integer'),('distance_km','double precision'),
    ('avg_speed_kmh','double precision'),('steps','integer'),('calories_kcal','double precision')
  ) as metrics(column_name,type_name)
  loop
    if not exists(select 1 from pg_attribute where attrelid='public.workout_sessions'::regclass
      and attname=item.column_name and not attisdropped and atttypid=to_regtype(item.type_name)) then
      raise exception 'Unexpected workout metric column: %',item.column_name;
    end if;
    expected_expr := format('((%1$I IS NULL) OR (%1$I >= %2$s))',item.column_name,
      case when item.type_name='integer' then '0' else '(0)::double precision' end);
    select c.*,pg_get_expr(c.conbin,c.conrelid) as expr into actual
      from pg_constraint c where c.conrelid='public.workout_sessions'::regclass
        and c.conname='workout_sessions_'||item.column_name||'_check';
    if found and not (actual.contype='c' and actual.conislocal and actual.coninhcount=0
      and not actual.connoinherit and not actual.condeferrable and not actual.condeferred
      and actual.expr is not distinct from expected_expr) then
      raise exception 'Unexpected named workout metric check: %',item.column_name;
    end if;
    execute format('select count(*) from public.workout_sessions where %I < 0',item.column_name)
      into violations;
    if violations>0 then dirty := array_append(dirty,format('%s=%s',item.column_name,violations)); end if;
    if item.type_name='double precision' then
      execute format('select count(*) from public.workout_sessions where %I in (''NaN''::double precision,''Infinity''::double precision,''-Infinity''::double precision)',item.column_name)
        into nonfinite;
      raise notice 'Workout metric % nonfinite count: % (diagnostic only)',item.column_name,nonfinite;
    end if;
  end loop;
  if cardinality(dirty)>0 then
    raise exception 'Incompatible existing workout metric rows: %',array_to_string(dirty,', ')
      using errcode='23514';
  end if;
end $$;

-- All guards passed. Restrictive drops have no CASCADE.
drop index if exists public.idx_workout_sessions_started_at;
drop policy if exists "Users can delete own profile" on public.user_profiles;
drop policy if exists "Users can insert own profile" on public.user_profiles;
drop policy if exists "Users can update own profile" on public.user_profiles;
drop policy if exists "Users can view own profile" on public.user_profiles;
drop policy if exists "Users can delete their own workout sessions" on public.workout_sessions;
drop policy if exists "Users can insert their own workout sessions" on public.workout_sessions;
drop policy if exists "Users can see their own workout sessions" on public.workout_sessions;
drop policy if exists "Users can update their own workout sessions" on public.workout_sessions;
drop policy if exists "Users can insert their own workouts" on public.workouts;
drop policy if exists "Users can view their own workouts" on public.workouts;
drop trigger if exists update_user_profiles_updated_at on public.user_profiles;
alter function public.set_updated_at() set search_path='';

do $$
declare
  metric text;
  constraint_name text;
begin
  foreach metric in array array['duration_sec','distance_km','avg_speed_kmh','steps','calories_kcal'] loop
    constraint_name := 'workout_sessions_'||metric||'_check';
    if not exists(select 1 from pg_constraint where conrelid='public.workout_sessions'::regclass
      and conname=constraint_name) then
      execute format('alter table public.workout_sessions add constraint %I check (%I is null or %I >= 0) not valid',
        constraint_name,metric,metric);
    end if;
    execute format('alter table public.workout_sessions validate constraint %I',constraint_name);
  end loop;
end $$;

notify pgrst, 'reload schema';
commit;
