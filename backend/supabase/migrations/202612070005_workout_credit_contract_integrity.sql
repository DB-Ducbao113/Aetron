-- A Valid decision may only award explicitly supported, exactly bound metrics.
-- This migration guards every database publication path, including an obsolete
-- trusted worker, without changing the worker RPC or evidence revision fence.
-- Contract v1 does not authorize calorie credit until a supported source exists.
create or replace function public.is_valid_workout_credit_contract_v1(
  p_evidence jsonb,
  p_eligibility_version integer,
  p_distance_km double precision,
  p_duration_sec integer,
  p_steps integer
)
returns boolean language plpgsql immutable set search_path = '' as $$
declare
  c jsonb := p_evidence->'credit_contract';
begin
  if p_eligibility_version is distinct from 1
     or jsonb_typeof(c) is distinct from 'object'
     or c->'version' is distinct from '1'::jsonb
     or c->'distance' is distinct from 'true'::jsonb
     or c->'workout' is distinct from 'true'::jsonb
     or c->'calories' is distinct from 'false'::jsonb
     or jsonb_typeof(c->'duration') is distinct from 'boolean'
     or jsonb_typeof(c->'steps') is distinct from 'boolean'
     or jsonb_typeof(c->'personal_records') is distinct from 'boolean'
     or c->'calories_kcal' is distinct from 'null'::jsonb
  then
    return false;
  end if;

  -- These are JSON numbers and must match the metrics published in this same
  -- row. Compare the stored float8, not its potentially shortened JSON
  -- rendering under extra_float_digits. JSON strings still fail closed.
  if jsonb_typeof(c->'distance_km') is distinct from 'number'
     or p_distance_km is null or p_distance_km <= 0
     or p_distance_km >= 'Infinity'::double precision
  then
    return false;
  end if;
  if (c->>'distance_km')::double precision is distinct from p_distance_km then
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

  -- Personal records require both verified distance and duration permission.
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
  jsonb, integer, double precision, integer, integer) from public, anon;
grant execute on function public.is_valid_workout_credit_contract_v1(
  jsonb, integer, double precision, integer, integer) to authenticated, service_role;

-- A previously published Valid verdict with no complete contribution contract
-- becomes Unverified with explicit zero credit. Never adjust scientific metrics,
-- lifecycle revisions, processing status or grandfathered Legacy sessions.
update public.workout_sessions
set achievement_eligibility_status = 'unverified',
    achievement_eligibility_reasons = '["credit_contract_v1_missing_or_malformed"]'::jsonb,
    achievement_eligibility_evidence = jsonb_set(
      achievement_eligibility_evidence,
      '{credit_contract}',
      '{"version":1,"distance":false,"duration":false,"steps":false,"calories":false,"workout":false,"personal_records":false,"distance_km":null,"duration_sec":null,"steps_count":null,"calories_kcal":null}'::jsonb,
      true),
    achievement_eligibility_decided_at = clock_timestamp()
where achievement_eligibility_status = 'valid'
  and not public.is_valid_workout_credit_contract_v1(
    achievement_eligibility_evidence, achievement_eligibility_version,
    distance_km, duration_sec, steps);

alter table public.workout_sessions
  add constraint workout_valid_credit_contract_v1_check
  check (
    achievement_eligibility_status <> 'valid'
    or public.is_valid_workout_credit_contract_v1(
      achievement_eligibility_evidence, achievement_eligibility_version,
      distance_km, duration_sec, steps)
  );
comment on constraint workout_valid_credit_contract_v1_check on public.workout_sessions is
  'Valid eligibility requires a complete v1 contract with bound metrics. Unsupported contribution amounts must be JSON null.';
