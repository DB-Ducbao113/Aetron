# Database optimization — 2026-12-08

Prepared on `integration/final-system-rc`; no hosted database migration or application deployment was performed.

## Changes

- AI insights have one canonical cache entry per owner, workout and payload hash. An insert trigger derives the key even for older clients. Concurrent insert-or-ignore requests read back the stored winner without replacing its content. Historical duplicates remain intact with unkeyed archive rows; the earliest `created_at,id` row is canonical.
- History reads retain canonical routes, laps, metrics, coverage, eligibility and optional legacy GPS analysis. A PostgreSQL computed field removes only the client archive's `filtered_route`, `reconstructed_route` and `lap_splits`, which the decoder already discards. Explicit JSON null, absent keys and malformed values retain their meanings. Clients fall back to the original full query when the new computed fields are unavailable during rollout.
- Three redundant explicit owner indexes are removed only after verifying an equivalent valid unique index: `idx_user_profiles_user_id`, `idx_user_goals_user_id`, `idx_user_recovery_emails_user_id`.

The existing `users`/`workouts` compatibility tables, profile height/age fields and Isar schema remain. Current profile code still reads/writes compatibility fields; deployed legacy data dependencies have not been cleared for removal. No incremental-sync or metric-authority change is introduced.

## Validation

Dedicated localhost Supabase stacks used PostgreSQL17.11 and PostgREST16.4. Both an exact clean replay of 41 migrations and a schema containing optional legacy `gps_analysis` were exercised. Nine SQL suites passed; rollback/reapply preserved all original insight columns; a missing equivalent unique index caused an atomic rejection. Eight simultaneous writes, including calls through the actual Edge cache helper, converged on the same stored ID. Three pre-existing duplicate insights retained all original content.

The long-route synthetic response decreased from 264,778 to 132,675 UTF-8 JSON bytes (about 50%). Canonical geometry was preserved. Nine actual HTTP JSON variants and full decoded entity parity were checked, including explicit null coverage and optional GPS audit. This measures transfer size on the fixture, not production latency or database capacity.

Focused Flutter tests, Deno tests, Flutter analysis, Edge lint/type-check and a web compilation were run. The exact final counts and independent review are recorded in the local task artifacts under `tasks/2026-12-08-database-optimization/`. Database lint found no errors; two existing volatility warnings remain in `is_valid_workout_credit_contract_v1`, outside this change.

Reproduce in a disposable local workspace. To reproduce the duplicate-before-migration case, start the fixture from the parent revision's migration set before adding the new migration:

```sh
cd backend
python3 tests/prepare_http_qa.py .aetron-e2e-db-opt-review --port-prefix 577
python3 tests/database_optimization_qa.py .aetron-e2e-db-opt-review --prepare
python3 tests/database_optimization_qa.py .aetron-e2e-db-opt-review --apply --verify
```

When creating the workspace from the completed revision, the new migration is already applied; the permanent `supabase/tests/database_optimization_test.sql` runs directly against it. The `--prepare` harness intentionally rejects an already optimized schema. `--legacy-gps` with `--apply --verify` also exercises the optional manual-schema column. Synthetic local sessions are renewed without sending email. No external AI calls are required.

## Applying later

1. Inspect the target's migration state, schema drift, cache row count/size and lock activity. Save a verified restorable backup before any authorized live change. No production backup or live timing is claimed here.
2. Apply `202612080001_database_optimization.sql` before deploying the updated insight function. The transaction uses a 5-second lock timeout and 60-second statement timeout. A timeout or missing unique owner index aborts the transaction; do not bypass the guard. Larger installations may need a separately reviewed migration window/strategy.
3. Confirm the PostgREST schema reload, the two computed fields and cache unique constraint. Deploy the Edge Function, then the application. Verify own-history/detail parity, owner isolation and duplicate-request readback in that environment.

The nullable key is an operational canonical marker, not a new scientific result. Uniqueness prevents duplicate persisted cache entries; it does not guarantee that only one concurrent request invokes an external model.

## Rollback

Redeploy the previous insight function first. The mobile history reader can fall back if computed fields are removed. Keeping the additive schema is normally sufficient; if a schema rollback is required, the following sequence was rehearsed in the disposable database and preserved original insight content:

```sql
begin;
set local lock_timeout = '5s';
set local statement_timeout = '60s';
create index if not exists idx_user_profiles_user_id on public.user_profiles(user_id);
create index if not exists idx_user_goals_user_id on public.user_goals(user_id);
create index if not exists idx_user_recovery_emails_user_id on public.user_recovery_emails(user_id);
drop trigger if exists set_workout_insight_cache_key on public.workout_ai_insights;
drop function if exists public.set_workout_insight_cache_key();
alter table public.workout_ai_insights drop constraint if exists workout_ai_insights_cache_key_unique;
alter table public.workout_ai_insights drop column if exists cache_key;
drop function if exists public.workout_history_client_result(public.workout_sessions);
drop function if exists public.workout_history_gps_analysis(public.workout_sessions);
notify pgrst, 'reload schema';
commit;
```

Use the normal migration-ledger repair/forward-migration procedure for the target after an authorized rollback; do not edit historical applied migrations. No original table or user-content column is dropped by the optimization.

Sources: [PostgreSQL unique indexes](https://www.postgresql.org/docs/17/indexes-unique.html), [INSERT ON CONFLICT](https://www.postgresql.org/docs/17/sql-insert.html), [PostgREST computed fields](https://docs.postgrest.org/en/v13/references/api/computed_fields.html).
