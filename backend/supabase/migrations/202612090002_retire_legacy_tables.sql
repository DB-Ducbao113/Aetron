-- Retire the 5 disconnected legacy tables in strict child-to-parent order
-- without CASCADE. Refuse atomically if any table still holds rows or has
-- external FK dependencies.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';
set local search_path = pg_catalog, public;

do $$
declare
  tbl text;
  tbl_oid oid;
  row_count bigint;
  ext_fk text;
begin
  foreach tbl in array array['gps_points', 'gps_tracks', 'step_sessions', 'workouts', 'users'] loop
    tbl_oid := to_regclass('public.' || tbl);
    if tbl_oid is null then
      continue;
    end if;

    execute format('lock table public.%I in access exclusive mode', tbl);
    execute format('select count(*) from public.%I', tbl) into row_count;
    if row_count > 0 then
      raise exception 'Refusing to drop non-empty legacy table public.% (% rows): archive and clear explicitly before retirement',
        tbl, row_count;
    end if;

    select conrelid::regclass::text || '.' || conname into ext_fk
    from pg_constraint
    where contype = 'f'
      and confrelid = tbl_oid
      and conrelid not in (
        coalesce(to_regclass('public.gps_points'), 0::oid),
        coalesce(to_regclass('public.gps_tracks'), 0::oid),
        coalesce(to_regclass('public.step_sessions'), 0::oid),
        coalesce(to_regclass('public.workouts'), 0::oid),
        coalesce(to_regclass('public.users'), 0::oid)
      )
    limit 1;

    if ext_fk is not null then
      raise exception 'Unexpected external FK referencing legacy table public.%: %', tbl, ext_fk;
    end if;
  end loop;
end $$;

drop table if exists public.gps_points;
drop table if exists public.gps_tracks;
drop table if exists public.step_sessions;
drop table if exists public.workouts;
drop table if exists public.users;

notify pgrst, 'reload schema';
commit;
