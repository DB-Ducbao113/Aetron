# Aetron backend hotfix verification

**4 December 2026 (ICT).** Candidate branch `hotfix/backend-production`, based on `58d7812b3675c900979f6b27de2d3ebd37277420`. Hosted hotfix acceptance and production deployment are blocked. The production checks in this checkpoint read catalog and management metadata and downloaded function bundles. All workout writes and restore operations used disposable local databases.

## Defects and authoritative metrics

| Item | Verified result |
| --- | --- |
| `workouts-start` | **PASS locally.** The production `workout_sessions.id` column is non-nullable and has no default. The initial repo migration creates a default, so the HTTP test drops it for the production-shaped control and restores it after the test. The unpatched handler returned 500. The candidate generates a UUIDv4 before insert and returns the same response fields. Walking, Running and Cycling starts persisted the authenticated owner and were hidden from the second account. |
| `gps-track` | **PASS locally.** Unpatched exact replay returned 500. The candidate uses the released mobile client's existing duplicate key `(workout_id, timestamp, latitude, longitude)` with `DO NOTHING` semantics. The original raw row is retained. The response count still acknowledges all submitted samples. Exact replay and mixed batches returned 200, distinct coordinates at the same time survived, malformed batches returned 400, unauthenticated calls 401, and a second account got 404. Omitting a timestamp still opts into server receipt time. An untimestamped replay has no stable sample key. [Supabase JS upsert](https://supabase.com/docs/reference/javascript/upsert) |
| Cycling | **PASS locally, BLOCKED hosted.** On the recreated 34-migration baseline the downloaded v15 worker persisted 75 m with `unsupported_client_contract`, retaining the 90.56225487872777 m client archive. With the selected source and migration `202612020001`, the same synthetic case kept 75 m as the raw audit and persisted the client distance with exact float8 bytes `3fb72f1682f4c664`. The route worker preserved this reconciliation and repeated signed dispatch no-oped. The result is a preserved client claim. Device accuracy and exact scientific replay require separate evidence. |
| Running | **PASS for the legacy authority contract.** Both deployed v15 and the selected worker reproduced 1 → 3 kcal from the synthetic legacy payload with 34 m, 14 moving seconds and 42 steps. With no measurement coverage and an explicit synthetic profile weight of 75 kg, 8.74 km/h selects 9 MET (code 12045). The canonical estimate is `round(9 × 75 × 14 / 3600) = 3` kcal. With no usable weight the same fixture retains the client fallback of 1 kcal. The captured hosted record had no scientific claim. This hotfix leaves legacy recomputation and qualified client-claim handling intact. [Hosted receipt at 7551891](https://github.com/DB-Ducbao113/Aetron/blob/755189175fc1b06587053ff7f87adeb7c8d54d7b/docs/research/HOSTED_SUPABASE_VERIFICATION_20261204.md) |

The only runtime edits are in the two Edge endpoints. The client, Core Engine, selected workers and migrations match the base tree. The selected migration and worker entrypoint SHA-256 digests are:

| File | SHA-256 |
| --- | --- |
| `202612020001_preserve_raw_gps_admission_flags.sql` | `3427595ce9abcaafb7a0ece0e2e289c5793f98ef4a3c9d99462f6595712e40f0` |
| `deterministic-finalize-worker/index.ts` | `e076fdf721b1cae885bcaa9484627b353843653a2e21844391ab6bf91a4d7f14` |
| `route-correction-worker/index.ts` | `cdb3be36a4a46cf25c43faf942bf633b3bcd5b980a87da35f39048da3a921fd4` |

## Local test receipts

| Check | Result |
| --- | --- |
| HTTP regressions before runtime changes | **FAIL as expected.** Both independent assertions reproduced HTTP 500 where 200 was expected. The same negatives also ran with the downloaded production v12 endpoint bundles. |
| HTTP regression suite | **PASS.** Local GoTrue, PostgREST and Deno covered both fixes, all three modes, signed worker delivery and replay, app-style shell upsert and GPS/step retries, ownership, duplicate enqueue, scientific custody and the pre-existing insight and recovery cases. The recovery test uses a local challenge. |
| Deno | **PASS.** 27 files linted, both changed files passed format check, all 10 Edge entrypoints type-checked, 153 tests passed. |
| SQL and database RLS | **PASS.** Database lint and all six SQL files passed. The incremental upgrade from the hosted 34-migration ledger to 35 applied only `202612020001`. Existing workouts, raw GPS, raw step intervals and jobs matched by count and row digest. The admission sidecar retained one owner-submitted flagged duplicate and rejected the second account before any sidecar write. |
| Dispatcher retry and real local transport | **PASS.** The isolated SQL fixture verified bounded retries and stale job recovery. A separate PostgreSQL `pg_net` run hit the actual Deno workers. A synthetic 503 consumed one dispatch attempt and zero worker attempts. Backoff suppressed an immediate resend, the second send used a fresh nonce and completed once, and replay returned a noop. The dependent route job completed once and retained the filtered-route fallback. |
| Existing mobile-client tests | **PASS.** 28 ownership, recording durability and raw upload lifecycle tests passed in Flutter. |
| Isolated database backup and restore | **PASS.** Restored nine selected Auth/workout tables into a second migrated disposable stack. Exact row digests matched for 14 users, 14 identities, 2 profiles, 31 workouts, 270 GPS records, 28 step intervals, 17 jobs, 32 processing logs and 1 admission observation. Two restored accounts could sign in. Owner refresh and retained queued work succeeded, with second-account RLS still enforced. |
| Full Flutter CI, initial run | **FAIL.** 998 passed, two failed, 16 skipped. Both failures were in existing client tests. The truncated-schema assertion now awaits the error before deleting its temporary directory. The GPS custody regression now awaits the actual flush after releasing the blocked local insert. The same scenario and assertions remain in place. [Initial GitHub Actions run](https://github.com/DB-Ducbao113/Aetron/actions/runs/47262055526) |
| Hosted hotfix and production database recovery | **BLOCKED.** Existing Supabase credentials worked. The visible projects are Aetron production and the unrelated OurMam project. Both free project slots are occupied. There are no Aetron preview branches, managed backups or PITR. The owner must designate an existing isolated target with permission to test migrations, functions and recovery, or separately authorize extra capacity. [Supabase free project limit](https://supabase.com/docs/guides/platform/billing-on-supabase#free-plan) · [Branching availability](https://supabase.com/pricing) |
| Scientific and physical gates | **G08 FAIL**, **G06/Z3 BLOCKED**, **P8 NOT TESTED**. This checkpoint adds local backend evidence. Physical verification remains with the owner. |

Clean local reproduction from `backend/` with Docker, Deno 2.9.7 and Supabase CLI 2.121.0:

```bash
set -euo pipefail
export SUPABASE_TELEMETRY_DISABLED=1
qa=.aetron-e2e-hotfix
python3 tests/prepare_http_qa.py "$qa"
trap 'supabase stop --workdir "$qa" --no-backup' EXIT
supabase db lint --local --workdir "$qa" --fail-on error
for test_file in supabase/tests/*.sql; do
  docker exec -i supabase_db_aetron-e2e-hotfix \
    psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres < "$test_file"
done
deno lint supabase/functions
deno fmt --check supabase/functions/{workouts-start,gps-track}/index.ts
deno check supabase/functions/*/index.ts
deno test --allow-env --allow-read=../test/helpers/benchmark supabase/functions
python3 tests/backend_http_e2e.py "$qa"
```

Run the dispatcher retry job from the [CI workflow](../../.github/workflows/ci.yml). Run the client check from the repository root with `flutter test test/workout_repository_sync_ownership_test.dart test/recording_durability_test.dart test/raw_tracking_upload_lifecycle_test.dart`.

## Recovery package and rollout order

The private rollback archive contains the individually downloaded function trees and SHA-256 manifests for `workouts-start` v12, `gps-track` v12, deterministic v15 and route v13. Each used `verify_jwt=false` at the gateway and handled its own authentication. All four trees type-checked and the archived manifests verified after extraction. Archive SHA-256 is `2f3d81ded51bc520abd821088d30b22cc49298160b48053c058ce1e3f17f6e1e`.

The recoverable synthetic fixture archive is `local-synthetic.pgcustom`, SHA-256 `d6c25216d3ca70006f6994eff849abd7cde2bcd80196ed4cc0b203912b1c9e0d`. It came from `pg_dump -U postgres -Fc --data-only` with explicit table selection as listed in the receipt. It restored on a freshly migrated local stack using `pg_restore -U supabase_admin --data-only --no-owner --disable-triggers --single-transaction --exit-on-error -d postgres`. This rehearsal covers scoped synthetic database records. Production recovery still requires an approved backup destination and a separate verified restore of the production backup, including Storage objects, Auth configuration and Vault references. [Supabase backup and restore](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)

Use the sequence below on an owner-approved **isolated hosted** project first. Production execution needs explicit owner authorization, acceptable hosted results, a recoverable production backup with restore verification, and the established release gates.

1. Pin the reviewed PR head with `git rev-parse HEAD` in a clean candidate worktree. Record target ref, current migration ledger, versions and UTC recovery point. Download the actual deployed rollback functions individually into private workspaces. Verify their imports and checksums. Take and restore the database and Storage backup according to the [production deployment runbook, section 2](PRODUCTION_DEPLOYMENT_RUNBOOK.md#2-confirm-target-database-inventory-and-backup).
2. Pause and drain the workout dispatcher with the predicates in [section 3](PRODUCTION_DEPLOYMENT_RUNBOOK.md#3-pause-migrate-deploy-and-verify). Inspect `supabase db push --dry-run --linked --include-all --skip-vault`. With the observed production ledger, the sole pending migration is `202612020001`. Stop if the target or the expected ledger differs.
3. Apply the migration and reload PostgREST using section 3. Verify the service-only audit view, trigger permissions and unchanged data. Then deploy the following candidate bundles from `backend/`, in order, using the recorded isolated target ref.

```bash
for fn in deterministic-finalize-worker route-correction-worker workouts-start gps-track; do
  supabase functions deploy "$fn" --project-ref "${TARGET_REF:?}" --no-verify-jwt
done
supabase functions list --project-ref "$TARGET_REF" -o json
```

4. Download and hash the deployed functions. Run the authenticated start and duplicate GPS canaries, two-account ownership and validation cases, and both signed worker noops while dispatch is paused. Check the prior dispatcher state before restoring it. Run Walking, Running and the exact Cycling control, mobile offline retry, normal dispatch, retry and route dependency. Verify one job per type, route audit, and first-write raw GPS retention. Capture status codes, row counts, float8 readbacks and function versions with secrets and fixture identifiers excluded.
5. On an ownership failure, duplicate durable row, wrong Cycling distance, repeated 5xx or sustained queue fault, halt the rollout and pause and drain dispatch. Restore only the affected verified bundle from its own rollback workspace with `supabase functions deploy "$fn" --workdir "$rollback_root/$fn" --project-ref "$TARGET_REF" --no-verify-jwt`. Keep the additive migration and queue in place. The previous endpoints reintroduce the two HTTP 500s and v15 drops recorded Cycling custody. Keep incompatible work paused pending a compatible worker. For data loss or corruption, recover to a separate authorized target and reconcile post-backup writes before considering a production cutover. Existing canonical records need a separate owner-approved reconciliation. [Rollback procedure](PRODUCTION_DEPLOYMENT_RUNBOOK.md#4-roll-back)
