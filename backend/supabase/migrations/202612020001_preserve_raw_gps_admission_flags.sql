-- Preserve admission observations before PostgREST's exact-key DO NOTHING.
-- The raw row, duplicate key and client acknowledgement contract stay intact.
create table public.raw_gps_future_observations (
  workout_id uuid not null references public.workout_sessions(id) on delete cascade,
  timestamp timestamptz not null,
  latitude double precision not null,
  longitude double precision not null,
  is_recovery boolean not null,
  primary key (workout_id, timestamp, latitude, longitude, is_recovery)
);

alter table public.raw_gps_future_observations enable row level security;
revoke all on public.raw_gps_future_observations from public, anon, authenticated;
grant select on public.raw_gps_future_observations to service_role;

create function public.preserve_raw_gps_future_observation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  source text := lower(coalesce(new.device_source, ''));
begin
  -- This write is part of the outer raw insert. Failed RLS checks roll it back.
  if strpos(source, 'future_at_receipt') > 0 then
    insert into public.raw_gps_future_observations (
      workout_id, timestamp, latitude, longitude, is_recovery
    ) values (
      new.workout_id, new.timestamp, new.latitude, new.longitude,
      strpos(source, 'recovery') > 0
    ) on conflict do nothing;
  end if;
  return new;
end;
$$;

revoke execute on function public.preserve_raw_gps_future_observation()
  from public, anon, authenticated;

create trigger preserve_raw_gps_future_observation
before insert on public.raw_gps_points
for each row execute function public.preserve_raw_gps_future_observation();

create view public.raw_gps_points_for_audit with (security_invoker = true) as
select
  p.*,
  coalesce(f.flagged, false) as has_future_at_receipt,
  coalesce(f.recovery, false) as has_future_recovery_at_receipt
from public.raw_gps_points p
left join lateral (
  select count(*) > 0 as flagged, bool_or(o.is_recovery) as recovery
  from public.raw_gps_future_observations o
  where o.workout_id = p.workout_id and o.timestamp = p.timestamp
    and o.latitude = p.latitude and o.longitude = p.longitude
) f on true;

revoke all on public.raw_gps_points_for_audit from public, anon, authenticated;
grant select on public.raw_gps_points_for_audit to service_role;
