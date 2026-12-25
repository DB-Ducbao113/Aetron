-- Additive upgrade for credit_contract v1 validation matching the upgraded
-- deterministic-finalize-worker policy:
-- - Supports indoor walking/running (steps=true with optional distance)
-- - Supports outdoor cycling (distance=true, steps=false)
-- - Supports bound canonical calories when finite and positive
-- Preserves server-only authority, exact float8 scalar binding, and
-- personal_records => duration integrity.
create or replace function public.is_valid_workout_credit_contract_v1(
  p_evidence jsonb,
  p_eligibility_version integer,
  p_distance_km double precision,
  p_duration_sec integer,
  p_steps integer,
  p_calories_kcal double precision
)
returns boolean language plpgsql immutable set search_path = '' as $$
declare
  c jsonb := p_evidence->'credit_contract';
begin
  if p_eligibility_version is distinct from 1
     or jsonb_typeof(c) is distinct from 'object'
     or c->'version' is distinct from '1'::jsonb
     or c->'workout' is distinct from 'true'::jsonb
     or jsonb_typeof(c->'distance') is distinct from 'boolean'
     or jsonb_typeof(c->'duration') is distinct from 'boolean'
     or jsonb_typeof(c->'steps') is distinct from 'boolean'
     or jsonb_typeof(c->'calories') is distinct from 'boolean'
     or jsonb_typeof(c->'personal_records') is distinct from 'boolean'
  then
    return false;
  end if;

  -- Every valid contract requires at least distance or step corroboration.
  if c->'distance' is distinct from 'true'::jsonb
     and c->'steps' is distinct from 'true'::jsonb
  then
    return false;
  end if;

  if c->'distance' = 'true'::jsonb then
    if jsonb_typeof(c->'distance_km') is distinct from 'number'
       or p_distance_km is null or p_distance_km <= 0
       or p_distance_km >= 'Infinity'::double precision
       or (c->>'distance_km')::double precision is distinct from p_distance_km
    then
      return false;
    end if;
  elsif c->'distance_km' is distinct from 'null'::jsonb then
    return false;
  end if;

  if c->'duration' = 'true'::jsonb then
    if jsonb_typeof(c->'duration_sec') is distinct from 'number'
       or c->'duration_sec' is distinct from to_jsonb(p_duration_sec)
       or p_duration_sec is null or p_duration_sec <= 0
    then
      return false;
    end if;
  elsif c->'duration_sec' is distinct from 'null'::jsonb then
    return false;
  end if;

  if c->'steps' = 'true'::jsonb then
    if jsonb_typeof(c->'steps_count') is distinct from 'number'
       or c->'steps_count' is distinct from to_jsonb(p_steps)
       or p_steps is null or p_steps <= 0
    then
      return false;
    end if;
  elsif c->'steps_count' is distinct from 'null'::jsonb then
    return false;
  end if;

  if c->'calories' = 'true'::jsonb then
    if jsonb_typeof(c->'calories_kcal') is distinct from 'number'
       or p_calories_kcal is null or p_calories_kcal <= 0
       or p_calories_kcal >= 'Infinity'::double precision
       or (c->>'calories_kcal')::double precision is distinct from p_calories_kcal
    then
      return false;
    end if;
  elsif c->'calories_kcal' is distinct from 'null'::jsonb then
    return false;
  end if;

  -- Personal records require verified duration permission.
  if c->'personal_records' = 'true'::jsonb
     and c->'duration' is distinct from 'true'::jsonb
  then
    return false;
  end if;

  return true;
exception when numeric_value_out_of_range then
  return false;
end;
$$;

revoke all on function public.is_valid_workout_credit_contract_v1(
  jsonb, integer, double precision, integer, integer, double precision)
  from public, anon;
grant execute on function public.is_valid_workout_credit_contract_v1(
  jsonb, integer, double precision, integer, integer, double precision)
  to authenticated, service_role;

alter table public.workout_sessions
  drop constraint if exists workout_valid_credit_contract_v1_check;

alter table public.workout_sessions
  add constraint workout_valid_credit_contract_v1_check
  check (
    achievement_eligibility_status <> 'valid'
    or public.is_valid_workout_credit_contract_v1(
      achievement_eligibility_evidence,
      achievement_eligibility_version,
      distance_km,
      duration_sec,
      steps,
      calories_kcal
    )
  );

comment on constraint workout_valid_credit_contract_v1_check on public.workout_sessions is
  'Valid eligibility requires a complete v1 contract with bound metrics (distance or steps, optional bound duration/calories). Unsupported contribution amounts must be JSON null.';
