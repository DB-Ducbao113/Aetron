-- REQ-01..03; TC-DB-02..08,20; QA-SEC-02..07,09.
-- Run with psql ON_ERROR_STOP=1 in a disposable local database.
begin;

insert into auth.users(id,aud,role,email) values
 ('db090000-0000-4000-8000-000000000001','authenticated','authenticated','remediation-a@aetron.local'),
 ('db090000-0000-4000-8000-000000000002','authenticated','authenticated','remediation-b@aetron.local');
insert into public.workout_sessions(id,user_id,activity_type,mode,started_at) values
 ('db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000001','running','outdoor',now()),
 ('db090000-0000-4000-8000-000000000022','db090000-0000-4000-8000-000000000002','walking','outdoor',now());

-- First assertion reproduces the original RED without referring to a new column.
set local role authenticated;
select set_config('request.jwt.claims','{"sub":"db090000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$ begin
  begin
    insert into public.workout_ai_insights(workout_id,user_id,source,insight_json,payload_hash)
    values ('db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000001','llm','{}','remediation-red');
    raise exception 'RED: ordinary owner cache INSERT succeeded';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- Seed historical rows only in this rollback fixture, simulating pre-transition
-- rows on a fresh migrated database. The production trigger is enabled for every test.
alter table public.workout_ai_insights disable trigger set_workout_insight_cache_key;
insert into public.workout_ai_insights(id,workout_id,user_id,source,insight_json,payload_hash,cache_key)
values
 ('db090000-0000-4000-8000-000000000031','db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000001','llm','{"headline":"legacy one"}','remediation-h',null),
 ('db090000-0000-4000-8000-000000000032','db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000001','llm','{"headline":"legacy two"}','remediation-h',null),
 ('db090000-0000-4000-8000-000000000033','db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000002','llm','{"headline":"legacy mismatch"}','remediation-h',null);
alter table public.workout_ai_insights enable trigger set_workout_insight_cache_key;

-- The effective role, not a JWT claim, stamps server provenance.
do $$ begin
  begin
    insert into public.workout_ai_insights(workout_id,user_id,source,insight_json,payload_hash)
    values ('db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000001','llm','{}','remediation-operator');
    raise exception 'Non-service effective role stamped cache';
  exception when insufficient_privilege then null;
  end;
end $$;

set local role service_role;
insert into public.workout_ai_insights(id,workout_id,user_id,source,insight_json,payload_hash,cache_key,cache_provenance) values
 ('db090000-0000-4000-8000-000000000041','db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000001','fallback_rule','{"headline":"winner"}','remediation-h','forged','legacy_unverified'),
 ('db090000-0000-4000-8000-000000000042','db090000-0000-4000-8000-000000000022','db090000-0000-4000-8000-000000000002','fallback_rule','{"headline":"B"}','remediation-h',null,'server');
insert into public.workout_ai_insights(workout_id,user_id,source,insight_json,payload_hash)
values ('db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000001','llm','{"headline":"loser"}','remediation-h')
on conflict(user_id,workout_id,cache_key) do nothing;

do $$ begin
  if (select count(*) from public.workout_ai_insights where workout_id='db090000-0000-4000-8000-000000000011' and cache_provenance='server') <> 1
    or not exists(select 1 from public.workout_ai_insights where id='db090000-0000-4000-8000-000000000041'
      and cache_key='remediation-h' and insight_json->>'headline'='winner')
    or not exists(select 1 from public.workout_ai_insights where id='db090000-0000-4000-8000-000000000042'
      and cache_key='remediation-h' and cache_provenance='server') then
    raise exception 'Trusted key, provenance, winner or separation incorrect';
  end if;
  begin
    insert into public.workout_ai_insights(workout_id,user_id,source,insight_json,payload_hash,cache_key)
    values ('db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000001','llm','{}','remediation-h','forged');
    raise exception 'Duplicate key accepted';
  exception when unique_violation then null;
  end;
  begin
    insert into public.workout_ai_insights(workout_id,user_id,source,insight_json,payload_hash)
    values ('db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000002','llm','{}','remediation-mismatch');
    raise exception 'Service owner mismatch accepted';
  exception when foreign_key_violation then null;
  end;
  begin
    insert into public.workout_ai_insights(workout_id,user_id,source,insight_json,payload_hash)
    values ('db090000-0000-4000-8000-000000000099','db090000-0000-4000-8000-000000000001','llm','{}','remediation-missing');
    raise exception 'Missing workout accepted';
  exception when foreign_key_violation then null;
  end;
  begin
    update public.workout_ai_insights set user_id='db090000-0000-4000-8000-000000000002' where id='db090000-0000-4000-8000-000000000041';
    raise exception 'Service update owner mismatch accepted';
  exception when foreign_key_violation then null;
  end;
  begin
    update public.workout_ai_insights set cache_provenance='server' where id='db090000-0000-4000-8000-000000000031';
    raise exception 'Legacy promotion accepted';
  exception when check_violation then null;
  end;
  begin
    update public.workout_ai_insights set cache_provenance='legacy_unverified' where id='db090000-0000-4000-8000-000000000041';
    raise exception 'Server downgrade accepted';
  exception when check_violation then null;
  end;
  update public.workout_ai_insights set cache_key='forged' where id='db090000-0000-4000-8000-000000000031';
  if exists(select 1 from public.workout_ai_insights where id in ('db090000-0000-4000-8000-000000000031','db090000-0000-4000-8000-000000000032','db090000-0000-4000-8000-000000000033')
      and (cache_provenance <> 'legacy_unverified' or cache_key is not null)) then
    raise exception 'Legacy trust changed';
  end if;
end $$;
reset role;

-- Catalog privileges and actual DML must both reject ordinary clients.
do $$ declare actor text; privilege text; begin
  foreach actor in array array['anon','authenticated'] loop
    foreach privilege in array array['INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER'] loop
      if has_table_privilege(actor,'public.workout_ai_insights',privilege)
        or (privilege in ('INSERT','UPDATE','REFERENCES') and has_any_column_privilege(actor,'public.workout_ai_insights',privilege)) then
        raise exception 'Ordinary ACL remains: % %',actor,privilege;
      end if;
    end loop;
  end loop;
  if has_table_privilege('anon','public.workout_ai_insights','SELECT')
    or has_any_column_privilege('anon','public.workout_ai_insights','SELECT')
    or not has_table_privilege('authenticated','public.workout_ai_insights','SELECT') then
    raise exception 'Read ACL incorrect';
  end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claims','{"sub":"db090000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$ begin
  if (select count(*) from public.workout_ai_insights where workout_id='db090000-0000-4000-8000-000000000011')<>3
    or exists(select 1 from public.workout_ai_insights where id in ('db090000-0000-4000-8000-000000000033','db090000-0000-4000-8000-000000000042')) then
    raise exception 'Owner history or cross-owner RLS incorrect';
  end if;
end $$;
select set_config('request.jwt.claims','{"sub":"db090000-0000-4000-8000-000000000002","role":"service_role"}',true);
do $$ begin
  if exists(select 1 from public.workout_ai_insights where workout_id='db090000-0000-4000-8000-000000000011')
    or not exists(select 1 from public.workout_ai_insights where id='db090000-0000-4000-8000-000000000042') then
    raise exception 'Mismatched legacy row disclosed or B own row hidden';
  end if;
  begin
    insert into public.workout_ai_insights(workout_id,user_id,source,insight_json,payload_hash,cache_provenance)
    values ('db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000002','llm','{}','remediation-spoof','server');
    raise exception 'Role claim or mismatched ordinary write accepted';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- Exercise owner and anonymous mutation paths, even when they target real rows.
do $$ declare actor text; statement text; begin
  foreach actor in array array['authenticated','anon'] loop
    execute format('set local role %I',actor);
    perform set_config('request.jwt.claims','{"sub":"db090000-0000-4000-8000-000000000001","role":"authenticated"}',true);
    foreach statement in array array[
      $q$insert into public.workout_ai_insights(workout_id,user_id,source,insight_json,payload_hash,cache_provenance)
      values ('db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000001','llm','{}','remediation-upsert','server')
      on conflict(user_id,workout_id,cache_key) do update set insight_json=excluded.insight_json$q$,
      $q$update public.workout_ai_insights set insight_json='{}' where id='db090000-0000-4000-8000-000000000041'$q$,
      $q$delete from public.workout_ai_insights where id='db090000-0000-4000-8000-000000000041'$q$,
      $q$truncate public.workout_ai_insights$q$
    ] loop
      begin
        execute statement;
        raise exception 'Ordinary mutation succeeded: %',actor;
      exception when insufficient_privilege then null;
      end;
    end loop;
    reset role;
  end loop;
end $$;
set local role anon;
do $$ begin
  begin
    perform 1 from public.workout_ai_insights;
    raise exception 'Anonymous SELECT succeeded';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

do $$ begin
  if (select count(*) from public.workout_ai_insights where workout_id in ('db090000-0000-4000-8000-000000000011','db090000-0000-4000-8000-000000000022')) <> 5
    or not exists(select 1 from public.workout_ai_insights where id='db090000-0000-4000-8000-000000000041' and insight_json->>'headline'='winner') then
    raise exception 'Denied operations changed persisted fixture';
  end if;
end $$;
rollback;
