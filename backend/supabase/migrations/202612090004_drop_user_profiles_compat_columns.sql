-- Phase D-2: Drop deprecated compatibility columns height_m and age from public.user_profiles.
-- Canonical biometric fields are height_cm and date_of_birth.
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';
set local search_path = pg_catalog, public;

do $$
declare
  has_height_m boolean;
  has_age boolean;
  missing_height_count bigint;
  missing_dob_count bigint;
begin
  lock table public.user_profiles in access exclusive mode;

  select exists (
    select 1 from pg_attribute
    where attrelid = 'public.user_profiles'::regclass
      and attname = 'height_m'
      and not attisdropped
  ) into has_height_m;

  select exists (
    select 1 from pg_attribute
    where attrelid = 'public.user_profiles'::regclass
      and attname = 'age'
      and not attisdropped
  ) into has_age;

  if has_height_m then
    execute 'update public.user_profiles set height_cm = round((height_m * 100.0)::numeric, 1) where height_cm is null and height_m is not null';
    execute 'select count(*) from public.user_profiles where height_m is not null and height_cm is null' into missing_height_count;
    if missing_height_count > 0 then
      raise exception 'Refusing to drop height_m: % row(s) missing canonical height_cm', missing_height_count;
    end if;
  end if;

  if has_age then
    execute 'select count(*) from public.user_profiles where age is not null and date_of_birth is null' into missing_dob_count;
    if missing_dob_count > 0 then
      raise exception 'Refusing to drop age: % row(s) missing canonical date_of_birth', missing_dob_count;
    end if;
  end if;
end $$;

alter table public.user_profiles
  drop column if exists height_m,
  drop column if exists age;

notify pgrst, 'reload schema';
commit;
