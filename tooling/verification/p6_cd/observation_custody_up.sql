-- Isolated review prototype. Outside the deployed migrations directory.
begin;
create schema p6_review;
revoke all on schema p6_review from public, anon, authenticated, service_role;

create table p6_review.workout_contract (
  workout_id uuid primary key references public.workout_sessions (id) on delete cascade,
  owner_id uuid not null,
  contract_version smallint not null default 1 check (contract_version = 1),
  sealed_members jsonb,
  observation_count int not null default 0 check (observation_count between 0 and 32768),
  check (sealed_members is null or jsonb_typeof(sealed_members) = 'array')
);
create table p6_review.observation (
  event_id uuid primary key,
  workout_id uuid not null references p6_review.workout_contract (workout_id) on delete cascade,
  raw_id bigint not null,
  captured_at timestamptz not null,
  received_at timestamptz,
  latitude double precision not null,
  longitude double precision not null,
  altitude double precision,
  speed double precision,
  accuracy double precision,
  heading double precision,
  device_source text,
  clock_basis text not null,
  admission text not null,
  recovery boolean not null
);
create index p6_review_observation_workout on p6_review.observation (workout_id, raw_id);
alter table p6_review.workout_contract enable row level security;
alter table p6_review.observation enable row level security;
revoke all on all tables in schema p6_review from public, anon, authenticated, service_role;

create function p6_review.mark_creation() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  insert into p6_review.workout_contract (workout_id, owner_id) values (new.id, new.user_id);
  return new;
end;
$$;
revoke all on function p6_review.mark_creation() from public, anon, authenticated, service_role;
create trigger p6_review_after_insert
  after insert on public.workout_sessions
  for each row execute function p6_review.mark_creation();

create function p6_review.parse_instant(wire text) returns timestamptz
language plpgsql immutable set search_path = ''
as $$
begin
  if wire is null or wire !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?(Z|[+-]\d{2}:\d{2})$' then
    raise exception 'explicit UTC offset and at most six fraction digits required' using errcode = '22023';
  end if;
  return wire::timestamptz;
end;
$$;
revoke all on function p6_review.parse_instant(text) from public, anon, authenticated, service_role;

create function public.p6_review_upload_observation(
  workout uuid, observation_id uuid, capture_wire text, receipt_wire text,
  lat double precision, lon double precision, height double precision,
  ground_speed double precision, horizontal_accuracy double precision, course double precision,
  source_tag text, clock text, admission_state text, is_recovery boolean
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  context p6_review.workout_contract%rowtype;
  expected p6_review.observation%rowtype;
  previous p6_review.observation%rowtype;
  actor uuid := auth.uid();
begin
  select c.* into context
  from p6_review.workout_contract c join public.workout_sessions w on w.id = c.workout_id
  where c.workout_id = workout and c.owner_id = actor and w.user_id = actor
  for update of c;
  if not found then
    raise exception 'own modern workout required' using errcode = '42501';
  end if;

  expected.event_id := observation_id;
  expected.workout_id := workout;
  expected.captured_at := p6_review.parse_instant(capture_wire);
  if receipt_wire is not null then
    expected.received_at := p6_review.parse_instant(receipt_wire);
  end if;
  expected.latitude := lat;
  expected.longitude := lon;
  expected.altitude := height;
  expected.speed := ground_speed;
  expected.accuracy := horizontal_accuracy;
  expected.heading := course;
  expected.device_source := source_tag;
  expected.clock_basis := clock;
  expected.admission := admission_state;
  expected.recovery := is_recovery;

  if observation_id is null or lat is null or not (lat between -90 and 90)
    or lon is null or not (lon between -180 and 180)
    or exists (
      select 1 from unnest(array[height, ground_speed, horizontal_accuracy, course]) as n
      where n in ('Infinity'::float8, '-Infinity'::float8, 'NaN'::float8)
    )
    or coalesce(length(source_tag), 0) > 128 or is_recovery is null
    or clock is null or clock not in ('utc_wall_paired', 'unavailable')
    or admission_state is null or admission_state not in ('ordinary', 'future_at_receipt', 'unknown')
    or (clock = 'unavailable' and admission_state <> 'unknown')
    or (clock = 'utc_wall_paired' and (
      expected.received_at is null
      or (admission_state = 'future_at_receipt' and expected.captured_at <= expected.received_at)
      or (admission_state = 'ordinary' and expected.captured_at > expected.received_at)
    ))
  then
    raise exception 'invalid observation evidence' using errcode = '22023';
  end if;

  select o.* into previous from p6_review.observation o where o.event_id = observation_id;
  if not found then
    if context.sealed_members is not null then
      raise exception 'workout custody membership already sealed' using errcode = '55000';
    end if;
    if context.observation_count = 32768 then
      raise exception 'observation count exceeds local protocol review bound' using errcode = '54000';
    end if;
    insert into public.raw_gps_points (
      workout_id, timestamp, latitude, longitude, altitude, speed, accuracy, heading, device_source
    ) values (
      workout, expected.captured_at, lat, lon, height, ground_speed, horizontal_accuracy, course, source_tag
    ) on conflict (workout_id, timestamp, latitude, longitude) do nothing;
    select r.id into strict expected.raw_id from public.raw_gps_points r
    where (r.workout_id, r.timestamp, r.latitude, r.longitude) =
      (workout, expected.captured_at, lat, lon);
    -- A global ID reused concurrently in a different workout aborts both writes.
    insert into p6_review.observation select (expected).*;
    update p6_review.workout_contract set observation_count = observation_count + 1
    where workout_id = workout;
  else
    expected.raw_id := previous.raw_id;
    if to_jsonb(previous) is distinct from to_jsonb(expected) then
      raise exception 'observation identity conflict' using errcode = '23505';
    end if;
  end if;

  if not exists (
    select 1 from public.raw_gps_points r
    where (r.id, r.workout_id, r.timestamp, r.latitude, r.longitude) =
      (expected.raw_id, workout, expected.captured_at, lat, lon)
  ) then
    raise exception 'original raw archive row missing' using errcode = '55000';
  end if;
  return jsonb_build_object(
    'workout_id', workout, 'event_id', observation_id, 'raw_id', expected.raw_id::text,
    'capture_us', (extract(epoch from expected.captured_at) * 1000000)::bigint::text,
    'latitude', expected.latitude, 'longitude', expected.longitude
  );
end;
$$;
revoke all on function public.p6_review_upload_observation(uuid, uuid, text, text, float8, float8, float8, float8, float8, float8, text, text, text, boolean) from public, anon, authenticated, service_role;
grant execute on function public.p6_review_upload_observation(uuid, uuid, text, text, float8, float8, float8, float8, float8, float8, text, text, text, boolean) to authenticated;

create function p6_review.members(workout uuid) returns jsonb
language sql stable set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('event_id', o.event_id, 'raw_id', o.raw_id::text)
                            order by o.event_id), '[]'::jsonb)
  from p6_review.observation o where o.workout_id = workout;
$$;
revoke all on function p6_review.members(uuid) from public, anon, authenticated, service_role;

create function p6_review.complete_rows(workout uuid) returns boolean
language sql stable set search_path = ''
as $$
  select not exists (
    select 1 from p6_review.observation o
    where o.workout_id = workout and not exists (
      select 1 from public.raw_gps_points r where
      (r.id, r.workout_id, r.timestamp, r.latitude, r.longitude) =
        (o.raw_id, o.workout_id, o.captured_at, o.latitude, o.longitude)
    )
  ) and not exists (
    select 1 from public.raw_gps_points r where r.workout_id = workout
    and not exists (select 1 from p6_review.observation o
                    where o.workout_id = workout and o.raw_id = r.id)
  );
$$;
revoke all on function p6_review.complete_rows(uuid) from public, anon, authenticated, service_role;

create function public.p6_review_seal_observations(workout uuid, expected_members jsonb) returns boolean
language plpgsql security definer set search_path = ''
as $$
declare
  context p6_review.workout_contract%rowtype;
  normalized jsonb;
  actor uuid := auth.uid();
begin
  select c.* into context
  from p6_review.workout_contract c join public.workout_sessions w on w.id = c.workout_id
  where c.workout_id = workout and c.owner_id = actor and w.user_id = actor
  for update of c;
  if not found then
    raise exception 'own modern workout required' using errcode = '42501';
  end if;
  if jsonb_typeof(expected_members) is distinct from 'array' or octet_length(expected_members::text) > 4194304 then
    raise exception 'bounded membership array required' using errcode = '22023';
  end if;
  if jsonb_array_length(expected_members) > 32768 then
    raise exception 'membership exceeds local protocol review bound' using errcode = '22023';
  end if;
  select coalesce(jsonb_agg(v order by v->>'event_id'), '[]'::jsonb) into normalized
  from jsonb_array_elements(expected_members) v;
  if normalized is distinct from p6_review.members(workout) or not p6_review.complete_rows(workout)
    or (context.sealed_members is not null and context.sealed_members is distinct from normalized)
  then
    return false;
  end if;
  update p6_review.workout_contract set sealed_members = normalized where workout_id = workout;
  return true;
end;
$$;
revoke all on function public.p6_review_seal_observations(uuid, jsonb) from public, anon, authenticated, service_role;
grant execute on function public.p6_review_seal_observations(uuid, jsonb) to authenticated;

create function public.p6_review_read_custody(workout uuid) returns jsonb
language sql stable security definer set search_path = '' set timezone = 'UTC'
as $$
  select coalesce((
    select jsonb_build_object(
      'context', case when c.workout_id is null then 'legacy' else 'modern' end,
      'workout_id', w.id, 'owner_id', w.user_id, 'version', c.contract_version,
      'sealed', c.sealed_members is not null and c.owner_id = w.user_id
        and c.sealed_members = p6_review.members(w.id) and p6_review.complete_rows(w.id),
      'archive', (
        select coalesce(jsonb_agg(to_jsonb(r) || jsonb_build_object('id', r.id::text)
                                  order by r.timestamp, r.id), '[]'::jsonb)
        from public.raw_gps_points r where r.workout_id = w.id
      ),
      'observations', (
        select coalesce(jsonb_agg(to_jsonb(o) || jsonb_build_object('raw_id', o.raw_id::text)
                                  order by o.event_id), '[]'::jsonb)
        from p6_review.observation o where o.workout_id = w.id
      )
    )
    from public.workout_sessions w left join p6_review.workout_contract c on c.workout_id = w.id
    where w.id = workout
  ), jsonb_build_object('context', 'unknown'));
$$;
revoke all on function public.p6_review_read_custody(uuid) from public, anon, authenticated, service_role;
grant execute on function public.p6_review_read_custody(uuid) to service_role;
commit;
