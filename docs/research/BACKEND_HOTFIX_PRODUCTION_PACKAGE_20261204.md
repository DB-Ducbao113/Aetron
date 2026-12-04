# Backend hotfix production deployment package

**4 December 2026 (ICT).** Candidate `3a0bf94b9f935a96000dca850282be84a5aa8872`, [draft PR #17](https://github.com/DB-Ducbao113/Aetron/pull/17). Production source baseline `58d7812b3675c900979f6b27de2d3ebd37277420`. Run this procedure only in an approved production window after the owner has reviewed the [hosted staging receipt](HOSTED_BACKEND_HOTFIX_STAGING_20261204.md), verified production recovery from an actual backup, and explicitly authorized deployment. The staging rehearsal did not touch production.

## 1. Pin source and isolate the operation

Use Supabase CLI `2.121.0` and a shell with the existing operator credentials. Set `TARGET_REF` to the production ref authorized for the window and `release_receipts` to a private encrypted destination. Compare deployment metadata to the approved inventory. Coordinate with GitHub so only one operator path can deploy. The main-only workflow can apply a broader functions rollout than this package.

```bash
set -euo pipefail
umask 077
export SUPABASE_TELEMETRY_DISABLED=1
candidate=3a0bf94b9f935a96000dca850282be84a5aa8872
test "${TARGET_REF:?}" = xsqptdzselqyefpmdozz
test "$(supabase --version 2>/dev/null)" = 2.121.0
git fetch origin
git worktree add --detach "$release_receipts/candidate" "$candidate"
cd "$release_receipts/candidate/backend"
test "$(git rev-parse HEAD)" = "$candidate"
supabase link --project-ref "$TARGET_REF"
test "$(cat supabase/.temp/project-ref)" = "$TARGET_REF"
supabase migration list --linked > "$release_receipts/migrations-before.txt"
supabase functions list --project-ref "$TARGET_REF" -o json > "$release_receipts/functions-before.json"
supabase db push --dry-run --linked --include-all --skip-vault > "$release_receipts/dry-run.txt"
```

The last verified production ledger has 34 migrations through `202611200005`. Exactly one pending migration is expected, `202612020001_preserve_raw_gps_admission_flags.sql`. Verify Auth and Storage schemas, the migration ledger, RLS, extensions, dispatch secret presence and staging-to-production configuration differences. Verify the production Edge/Vault secret pair with the signed noop canaries described below. Where production differs from the observed baseline, reconcile and record the difference before applying anything. [Inventory commands](PRODUCTION_DEPLOYMENT_RUNBOOK.md#2-confirm-target-database-inventory-and-backup)

## 2. Verify recoverability before writes

1. Capture roles, schema, data and migration history in the private recovery destination. Also capture managed Auth and Storage customizations, Storage object bytes, and secret/configuration references under the owner-approved custody procedure. Record hashes, the backup timestamp and the responsible operator. Verify recovery at a separately authorized target with matching managed schema versions. The staging rehearsal used GoTrue v2.199.0. A destination on GoTrue v2.197.0 lacked an Auth table column from the hosted dump. Apply the required managed schema migrations before restore. Use logical dumps for float8 custody. If a scoped supplemental JSON export is part of recovery, use session-local round-trip float precision and compare the restored binary values. [Backup and restore procedure](PRODUCTION_DEPLOYMENT_RUNBOOK.md#2-confirm-target-database-inventory-and-backup) · [Supabase CLI restore guide](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)
2. Save a fresh download of each of the four actual deployed rollback bundles, gateway JWT settings, and each bundled file’s hash in separate private folders. The verified prior entrypoint hashes are:

| Function | Observed production version | Prior entrypoint SHA-256 |
| --- | --- | --- |
| `workouts-start` | 12 | `a177ed70ba377c5a5e2bacd180e17d340ab4daeec8da93134bb16a09af68a127` |
| `gps-track` | 12 | `b0d1e39cab7d14f1c8114f8dd6a0d8b0b37e4809ffeae4e2e5d6a04987e9ec66` |
| `deterministic-finalize-worker` | 15 | `0f5f1ad9388d4c63d2dce5846826225fa6044d28bcbdd42f96b43d71c92f0f7e` |
| `route-correction-worker` | 13 | `cdb3be36a4a46cf25c43faf942bf633b3bcd5b980a87da35f39048da3a921fd4` |

```bash
for fn in deterministic-finalize-worker route-correction-worker workouts-start gps-track; do
  archive="$release_receipts/rollback/$fn"
  mkdir -p "$archive"
  supabase init --workdir "$archive"
  supabase functions download "$fn" --use-api --workdir "$archive" --project-ref "$TARGET_REF"
  (
    cd "$archive"
    find supabase/functions -type f | LC_ALL=C sort | xargs shasum -a 256 > files.sha256
    shasum -a 256 -c files.sha256
  )
done
```

Retain the CLI-generated rollback config or a minimal `project_id` config for archived handlers with no import map. The candidate config references `deno.json` paths that the legacy workout endpoint downloads omit. Stage verified rollback with complete downloaded bundle trees and `--no-verify-jwt`, matching the captured setting. Each handler retains its own authentication. Reconfirm current production versions before use.

## 3. Deploy in order

1. Save prior dispatcher activity, counts and error rates. Pause dispatch and require drained running jobs, queued pg_net calls and active cron work according to the [existing drain predicate](PRODUCTION_DEPLOYMENT_RUNBOOK.md#3-pause-migrate-deploy-and-verify). Leave queued jobs in place.
2. Apply the selected migration with `supabase db push --linked --include-all --skip-vault`, save the resulting ledger and notify PostgREST to reload the schema. Verify the audit sidecar and its RLS, service-only audit view and original unique sample key. Inspect queue and workout counts and verify the baseline snapshot for scoped synthetic controls.
3. Deploy only the selected deterministic worker, selected route worker, corrected workout start and corrected GPS tracking, in this order. Verify the entrypoint and every available bundled import by downloading each version into a separate folder.

```bash
db() { supabase db query --linked --project-ref "$TARGET_REF" "$@"; }
db "notify pgrst, 'reload schema';"
for fn in deterministic-finalize-worker route-correction-worker workouts-start gps-track; do
  supabase functions deploy "$fn" --use-api --project-ref "$TARGET_REF" --no-verify-jwt
done
supabase functions list --project-ref "$TARGET_REF" -o json > "$release_receipts/functions-after.json"
```

| Candidate file | SHA-256 |
| --- | --- |
| `202612020001_preserve_raw_gps_admission_flags.sql` | `3427595ce9abcaafb7a0ece0e2e289c5793f98ef4a3c9d99462f6595712e40f0` |
| Deterministic worker entrypoint | `e076fdf721b1cae885bcaa9484627b353843653a2e21844391ab6bf91a4d7f14` |
| Route worker entrypoint | `cdb3be36a4a46cf25c43faf942bf633b3bcd5b980a87da35f39048da3a921fd4` |
| Workout start entrypoint | `82f49acec790260e0eb354dfefac1c4be3c1525f151d778658ee7f5c39fbf035` |
| GPS tracking entrypoint | `9576c6136a7644303dd571852f98dc37b56edbeafbc8787ebb0885a4e1e723a3` |

4. While dispatch is paused, run the two signed noop worker canaries from `backend/tests/workout_dispatch/signed_noop_canary.sql`. Require both real HTTP 200 results with `noop/job_not_found`. Check Auth health and each protected handler’s HTTP 401 without credentials. With designated synthetic accounts, check generated UUIDs, owner reads, cross-account rejection, malformed input, repeat GPS acknowledgements and stable durable raw counts. Confirm the production-specific configuration and sender readiness under the release gates.
5. Restore dispatch to its prior state after the canaries pass. Run fresh synthetic Walking, Running and Cycling through the normal cron path. For Cycling require exact float8 hex `3fb72f1682f4c664`, a separate 75 m audit and an unchanged 90.56225487872777 m client claim. Check deferred work, terminal duplicate enqueues and offline reconnect. Monitor initial error rate, queue depth, invalid ownership and metric discrepancies against the saved baseline before approving any further rollout. [Canary queries and resume predicate](PRODUCTION_DEPLOYMENT_RUNBOOK.md#3-pause-migrate-deploy-and-verify)

## 4. Roll back

Pause and drain dispatch again on an ownership violation, missing or duplicate durable samples, repeated server errors, incorrect metrics or a sustained queue failure. Confirm the pinned previous bundles before redeploying only affected functions with `supabase functions deploy "$fn" --use-api --workdir "$release_receipts/rollback/$fn" --project-ref "$TARGET_REF" --no-verify-jwt`. Keep the additive migration, audit sidecar and existing data.

The v12 endpoint rollback reintroduces the two HTTP 500s on those inputs. Rolling back to deterministic v15 reinstates the legacy Cycling distance fallback. Keep dispatch paused for incompatible queued claims until the corrected worker is reinstated. If data is damaged, restore the verified production backup to the approved recovery target, reconcile writes after the backup, and obtain a separate cutover decision. Historically finalized rows require separate reconciliation. [Incident rollback](PRODUCTION_DEPLOYMENT_RUNBOOK.md#4-roll-back)
