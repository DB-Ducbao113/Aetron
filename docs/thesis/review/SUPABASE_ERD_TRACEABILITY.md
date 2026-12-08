# Deployed Supabase schema review

Source: read-only queries to the linked project, 2026-12-08; PostgreSQL pg_class, pg_attribute, pg_constraint and pg_indexes. The catalog contains 19 public base tables and the auth.users identity, 18 public FK constraints. No row data, credentials or project identifier was collected in this receipt. This is a deployed-schema snapshot, not a claim that all legacy tables are used by the active app.

| Child table | FK column | Referenced table | Key | Parents per child | Children per parent | Delete rule |
|---|---|---|---|---|---|---|
| gps_points | workout_id | public.workouts | id | 1 | 0..* | ON DELETE CASCADE |
| gps_tracks | workout_id | public.workouts | id | 0..1 | 0..* | ON DELETE CASCADE |
| raw_gps_future_observations | workout_id | public.workout_sessions | id | 1 | 0..* | ON DELETE CASCADE |
| raw_gps_points | workout_id | public.workout_sessions | id | 1 | 0..* | ON DELETE CASCADE |
| raw_step_intervals | workout_id | public.workout_sessions | id | 1 | 0..* | ON DELETE CASCADE |
| recovery_email_verifications | user_id | auth.users | id | 1 | 0..* | ON DELETE CASCADE |
| step_sessions | workout_id | public.workouts | id | 1 | 0..* | ON DELETE CASCADE |
| user_goals | user_id | auth.users | id | 1 | 0..1 | ON DELETE CASCADE |
| user_profiles | user_id | auth.users | id | 1 | 0..1 | ON DELETE CASCADE |
| user_recovery_emails | user_id | auth.users | id | 1 | 0..1 | ON DELETE CASCADE |
| workout_ai_insights | user_id | auth.users | id | 1 | 0..* | ON DELETE CASCADE |
| workout_ai_insights | workout_id | public.workout_sessions | id | 1 | 0..* | ON DELETE CASCADE |
| workout_processing_jobs | workout_id | public.workout_sessions | id | 1 | 0..* | ON DELETE CASCADE |
| workout_processing_logs | job_id | public.workout_processing_jobs | id | 0..1 | 0..* | ON DELETE SET NULL |
| workout_processing_logs | workout_id | public.workout_sessions | id | 1 | 0..* | ON DELETE CASCADE |
| workout_segment_audits | workout_id | public.workout_sessions | id | 1 | 0..* | ON DELETE CASCADE |
| workout_sessions | user_id | auth.users | id | 1 | 0..* | ON DELETE CASCADE |
| workouts | user_id | public.users | id | 0..1 | 0..* | ON DELETE CASCADE |

Figures: current workout = 10 FK constraints; accounts = 4; legacy = 4. The two unconnected public tables are api_rate_limits and spatial_ref_sys. The deployed public.users has no FK to auth.users. gps_tracks.workout_id and workouts.user_id are nullable. workout_processing_logs.job_id is nullable with ON DELETE SET NULL; its separate workout_id is required. Partial job uniqueness applies to queued/running status only. Raw GPS and step unique indexes enforce sample/interval keys; no uniqueness is assumed for workout_ai_insights.workout_id. Full column/constraint/index metadata: SUPABASE_SCHEMA_CATALOG.json. The migration 202612070001_raw_gps_device_metadata.sql is not assumed deployed merely because it exists in Git; compare live columns before claiming it.

## One-page ERD presentation
The public schema column, PK/FK/UQ and unique-index rosters were rechecked against the linked deployment on 2026-12-08 and matched exactly. The catalog additionally records eight views, 88 view columns and 13 direct relation dependencies. Figure 3.4 now contains all 19 public tables, the auth identity and 18 FK relationships in one key-only ERD; composite key membership is explicit. The previously proposed four physical plates were removed from the printed manuscript. Non-key attributes and original data types remain in SUPABASE_DATA_DICTIONARY.csv and catalog JSON. View dependencies are separate, in SUPABASE_VIEW_DEPENDENCIES.md. This is metadata inspection, not RLS or view execution verification.

## Final owner clarification: full-attribute one-page physical ERD
Supersedes the key-only presentation above. Figure 3.4 is generated directly from the previously verified deployed catalog, with all 174 public attributes plus auth.users.id. Every row shows the PostgreSQL type (equivalent aliases), PK/FK/single-column UQ flags and nullable marker. The 18 FK connectors terminate on actual column rows; their endpoint coordinates and cardinalities are recorded in SUPABASE_ERD_EDGE_PORTS.json. The generator asserts exact attribute coverage, exact FK coverage, correct endpoint identity and that orthogonal connectors never pass through card interiors. Composite and conditional uniqueness and eight views remain documented separately. No live schema modification or additional database query was needed for this presentation-only revision.
