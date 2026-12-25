-- Exact GPS identity acknowledgement without float JSON output round-trips.
-- No writes and no bypass of the existing authenticated SELECT RLS policy.
create or replace function public.verify_raw_gps_identities(
  p_workout_id uuid,
  p_identities jsonb
)
returns table (ordinal integer)
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if jsonb_typeof(p_identities) is distinct from 'array'
     or jsonb_array_length(p_identities) not between 1 and 250 then
    raise exception 'Expected 1 to 250 GPS identities' using errcode = '22023';
  end if;
  return query
    select e.ordinality::integer
    from pg_catalog.jsonb_array_elements(p_identities) with ordinality as e(value, ordinality)
    where exists (
      select 1 from public.raw_gps_points p
      where p.workout_id = p_workout_id
        and p.timestamp = (e.value->>'timestamp')::timestamptz
        and p.latitude = (e.value->>'latitude')::double precision
        and p.longitude = (e.value->>'longitude')::double precision
    );
end;
$$;

revoke all on function public.verify_raw_gps_identities(uuid, jsonb) from public, anon;
grant execute on function public.verify_raw_gps_identities(uuid, jsonb) to authenticated;
comment on function public.verify_raw_gps_identities(uuid, jsonb) is
  'Returns the 1-based input ordinals whose exact GPS identity exists under caller RLS; no coordinate serialization.';
