# Deployed views

| View | Columns | Direct relation dependencies |
|---|---:|---|
| geography_columns | 7 | No application-table dependency in the inspected catalog |
| geometry_columns | 7 | No application-table dependency in the inspected catalog |
| raw_gps_points_for_audit | 13 | public.raw_gps_future_observations, public.raw_gps_points |
| v_interrupted_workout_sessions | 9 | public.raw_gps_points, public.raw_step_intervals, public.workout_sessions |
| v_monthly_sessions | 6 | public.workout_sessions |
| v_user_stats | 7 | public.workout_sessions |
| v_weekly_stats | 6 | public.workout_sessions |
| v_workout_processing_status | 33 | public.raw_gps_points, public.raw_step_intervals, public.workout_processing_jobs, public.workout_processing_logs, public.workout_sessions |
