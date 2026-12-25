-- Verify schema streamlining: 8 redundant indexes dropped, 4 covering UNIQUE
-- indexes intact, 5 legacy tables retired, and all 13 canonical business tables present.
begin;
do $$
declare
  idx_name text;
  cov_name text;
  tbl_name text;
begin
  foreach idx_name in array array[
    'idx_raw_gps_points_workout',
    'idx_raw_gps_points_workout_timestamp',
    'idx_raw_step_intervals_workout',
    'idx_raw_step_intervals_workout_start',
    'idx_workout_segment_audits_workout',
    'idx_workout_ai_insights_user_id',
    'idx_workout_ai_insights_payload_hash',
    'idx_user_profiles_date_of_birth'
  ] loop
    if to_regclass('public.' || idx_name) is not null then
      raise exception 'Redundant index still exists: public.%', idx_name;
    end if;
  end loop;

  foreach cov_name in array array[
    'idx_raw_gps_points_unique_sample',
    'idx_raw_step_intervals_unique_interval',
    'workout_segment_audits_workout_id_segment_index_key',
    'workout_ai_insights_cache_key_unique'
  ] loop
    if not exists (
      select 1 from pg_index
      where indexrelid = to_regclass('public.' || cov_name)
        and indisunique and indisvalid and indisready and indislive
    ) then
      raise exception 'Covering UNIQUE index missing or invalid: public.%', cov_name;
    end if;
  end loop;

  foreach tbl_name in array array[
    'users',
    'workouts',
    'gps_points',
    'gps_tracks',
    'step_sessions'
  ] loop
    if to_regclass('public.' || tbl_name) is not null then
      raise exception 'Legacy table still exists: public.%', tbl_name;
    end if;
  end loop;

  foreach tbl_name in array array[
    'api_rate_limits',
    'raw_gps_future_observations',
    'raw_gps_points',
    'raw_step_intervals',
    'recovery_email_verifications',
    'user_goals',
    'user_profiles',
    'user_recovery_emails',
    'workout_ai_insights',
    'workout_processing_jobs',
    'workout_processing_logs',
    'workout_segment_audits',
    'workout_sessions'
  ] loop
    if to_regclass('public.' || tbl_name) is null then
      raise exception 'Canonical business table missing: public.%', tbl_name;
    end if;
  end loop;

  if exists (
    select 1 from pg_attribute
    where attrelid = 'public.user_profiles'::regclass
      and attname in ('height_m', 'age')
      and not attisdropped
  ) then
    raise exception 'Deprecated compatibility columns still exist on public.user_profiles';
  end if;

  if (
    select count(*) from pg_attribute
    where attrelid = 'public.user_profiles'::regclass
      and attname in ('height_cm', 'date_of_birth')
      and not attisdropped
  ) <> 2 then
    raise exception 'Canonical biometric columns missing on public.user_profiles';
  end if;
end $$;
rollback;
