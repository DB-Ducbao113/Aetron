-- REQ-01,04..06; TC-DB-10..13. Run in isolated PostgreSQL after 003.
begin;
do $$
declare metric text;
begin
  if to_regclass('public.idx_workout_sessions_started_at') is not null then
    raise exception 'RED: duplicate workout time index remains';
  end if;
  if to_regclass('public.idx_workout_sessions_user_time') is null then
    raise exception 'Canonical time index missing';
  end if;
  if exists (select 1 from pg_policies where schemaname='public' and
    ((tablename='user_profiles' and policyname like 'Users can %')
      or (tablename='workout_sessions' and policyname like 'Users can %')
      or (tablename='workouts' and policyname in ('Users can insert their own workouts','Users can view their own workouts')))) then
    raise exception 'Duplicate legacy owner policies remain';
  end if;
  if (select count(*) from pg_trigger where tgrelid='public.user_profiles'::regclass and not tgisinternal
      and tgname in ('trg_user_profiles_updated_at','update_user_profiles_updated_at')) <> 1
      or not exists(select 1 from pg_trigger where tgrelid='public.user_profiles'::regclass
         and tgname='trg_user_profiles_updated_at' and tgfoid='public.set_updated_at()'::regprocedure and tgenabled='O') then
    raise exception 'Timestamp trigger not consolidated';
  end if;
  if not exists(select 1 from pg_proc where oid='public.set_updated_at()'::regprocedure
    and proconfig=array['search_path=""'] and not prosecdef) then
    raise exception 'Timestamp helper not pinned/invoker';
  end if;
  foreach metric in array array['duration_sec','distance_km','avg_speed_kmh','steps','calories_kcal'] loop
    if not exists (select 1 from pg_constraint where conrelid='public.workout_sessions'::regclass
      and conname='workout_sessions_'||metric||'_check' and contype='c' and convalidated) then
      raise exception 'Missing validated metric check: %', metric;
    end if;
  end loop;
end $$;

insert into auth.users(id,aud,role,email) values
 ('db030000-0000-4000-8000-000000000001','authenticated','authenticated','schema-a@aetron.local'),
 ('db030000-0000-4000-8000-000000000002','authenticated','authenticated','schema-b@aetron.local');
insert into public.user_profiles(user_id,weight_kg,height_cm,date_of_birth,gender,updated_at) values
 ('db030000-0000-4000-8000-000000000001',60,170,date '2001-01-01','male','2000-01-01'),
 ('db030000-0000-4000-8000-000000000002',70,180,date '2000-01-01','female','2000-01-01');
insert into public.workout_sessions(id,user_id,activity_type,mode,started_at,duration_sec,distance_km,avg_speed_kmh,steps,calories_kcal) values
 ('db030000-0000-4000-8000-000000000011','db030000-0000-4000-8000-000000000001','running','outdoor',now(),0,0,0,0,0),
 ('db030000-0000-4000-8000-000000000022','db030000-0000-4000-8000-000000000002','walking','outdoor',now(),1,1,1,1,1);
-- The old schema can reference the legacy user mirror rather than auth.users.
-- Seed both parents only while the retired legacy tables still exist.
do $$ begin
  if to_regclass('public.users') is not null and to_regclass('public.workouts') is not null then
    execute $seed$
      insert into public.users(id,name,gender,age,weight_kg,height_cm) values
       ('db030000-0000-4000-8000-000000000001','Synthetic A','male',25,60,170),
       ('db030000-0000-4000-8000-000000000002','Synthetic B','female',26,70,180);
      insert into public.workouts(id,user_id,activity_type,started_at,distance_km) values
       ('db030000-0000-4000-8000-000000000031','db030000-0000-4000-8000-000000000001','running',now(),1),
       ('db030000-0000-4000-8000-000000000032','db030000-0000-4000-8000-000000000002','walking',now(),2);
    $seed$;
  end if;
end $$;
-- Every negative canonical metric must fail with its own named constraint.
do $$
declare metric text; violated text;
begin
  foreach metric in array array['duration_sec','distance_km','avg_speed_kmh','steps','calories_kcal'] loop
    begin
      execute format('insert into public.workout_sessions(id,user_id,activity_type,mode,started_at,%I) values (gen_random_uuid(),%L,%L,%L,now(),-1)',
         metric,'db030000-0000-4000-8000-000000000001','running','outdoor');
      raise exception 'Negative metric accepted: %',metric;
    exception when check_violation then
      get stacked diagnostics violated=constraint_name;
      if violated is distinct from 'workout_sessions_'||metric||'_check' then
        raise exception 'Wrong check for %: %',metric,violated;
      end if;
    end;
  end loop;
  -- Nullable canonical columns accept omitted/NULL metrics where schema permits.
  if not exists(select 1 from pg_attribute where attrelid='public.workout_sessions'::regclass
    and attname in ('duration_sec','distance_km','avg_speed_kmh','steps','calories_kcal') and attnotnull) then
    insert into public.workout_sessions(id,user_id,activity_type,mode,started_at,duration_sec,distance_km,avg_speed_kmh,steps,calories_kcal)
    values (gen_random_uuid(),'db030000-0000-4000-8000-000000000001','walking','outdoor',now(),null,null,null,null,null);
  end if;
end $$;
insert into public.raw_gps_points(workout_id,timestamp,latitude,longitude,accuracy,heading_accuracy,speed_accuracy,altitude_accuracy,is_mocked)
values ('db030000-0000-4000-8000-000000000011',now(),10,106,-1,-1,-1,-1,true);
do $$ begin
  if not exists(select 1 from public.raw_gps_points where workout_id='db030000-0000-4000-8000-000000000011'
    and accuracy=-1 and heading_accuracy=-1 and speed_accuracy=-1 and altitude_accuracy=-1 and is_mocked) then
    raise exception 'Raw uncertainty evidence changed';
  end if;
  begin
    insert into public.user_profiles(user_id,weight_kg,height_cm,date_of_birth,gender)
    values ('db030000-0000-4000-8000-000000000001',60,170,date '2001-01-01','male');
    raise exception 'Profile owner uniqueness lost';
  exception when unique_violation then null; end;
  begin
    insert into public.workout_sessions(id,user_id,activity_type,mode,started_at)
    values ('db030000-0000-4000-8000-000000000011','db030000-0000-4000-8000-000000000001','running','outdoor',now());
    raise exception 'Session primary key lost';
  exception when unique_violation then null; end;
end $$;
set local role authenticated;
select set_config('request.jwt.claims','{"sub":"db030000-0000-4000-8000-000000000001","role":"authenticated"}',true);
select set_config('request.jwt.claim.sub','db030000-0000-4000-8000-000000000001',true);
do $$
declare n integer;
begin
  if (select count(*) from public.user_profiles where user_id in ('db030000-0000-4000-8000-000000000001','db030000-0000-4000-8000-000000000002'))<>1
    or (select count(*) from public.workout_sessions where id in ('db030000-0000-4000-8000-000000000011','db030000-0000-4000-8000-000000000022'))<>1 then
    raise exception 'Owner SELECT isolation lost';
  end if;
  update public.user_profiles set weight_kg=61 where user_id='db030000-0000-4000-8000-000000000001';
  get diagnostics n=row_count;
  if n<>1 or not exists(select 1 from public.user_profiles where user_id='db030000-0000-4000-8000-000000000001'
    and weight_kg=61 and updated_at=now()) then raise exception 'Owner update/timestamp incorrect'; end if;
  update public.user_profiles set weight_kg=80 where user_id='db030000-0000-4000-8000-000000000002';
  get diagnostics n=row_count;
  if n<>0 then raise exception 'Foreign profile UPDATE accepted'; end if;
  delete from public.workout_sessions where id='db030000-0000-4000-8000-000000000022';
  get diagnostics n=row_count;
  if n<>0 then raise exception 'Foreign session DELETE accepted'; end if;
  if to_regclass('public.workouts') is not null then
    execute $legacy_select$
      select count(*) from public.workouts
      where id in ('db030000-0000-4000-8000-000000000031','db030000-0000-4000-8000-000000000032')
    $legacy_select$ into n;
    if n <> 1 then
      raise exception 'Legacy workout SELECT isolation lost';
    end if;
    -- Fresh installations have no legacy UPDATE policy. Older installations
    -- retain that policy, including its implicit WITH CHECK semantics.
    if exists(select 1 from pg_policies where schemaname='public' and tablename='workouts'
        and policyname='Users can update their own workouts') then
      execute $legacy_upd_1$
        update public.workouts set distance_km=3 where id='db030000-0000-4000-8000-000000000031'
      $legacy_upd_1$;
      get diagnostics n=row_count;
      if n<>1 then raise exception 'Legacy owner UPDATE lost'; end if;
      execute $legacy_upd_2$
        update public.workouts set distance_km=4 where id='db030000-0000-4000-8000-000000000032'
      $legacy_upd_2$;
      get diagnostics n=row_count;
      if n<>0 then raise exception 'Legacy foreign UPDATE accepted'; end if;
      begin
        execute $legacy_upd_3$
          update public.workouts set user_id='db030000-0000-4000-8000-000000000002' where id='db030000-0000-4000-8000-000000000031'
        $legacy_upd_3$;
        raise exception 'Legacy UPDATE owner check lost';
      exception when insufficient_privilege then null; end;
    end if;
  end if;
  begin
    insert into public.workout_sessions(id,user_id,activity_type,mode,started_at)
    values (gen_random_uuid(),'db030000-0000-4000-8000-000000000002','walking','outdoor',now());
    raise exception 'Foreign session INSERT accepted';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
rollback;
