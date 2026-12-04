# Aetron production deployment runbook

**Prepared 4 December 2026.** Execution is gated by the [release packet](PRODUCTION_RELEASE_PACKAGE_20261204.md). The owner must approve the exact integrated application and backend revisions before any merge, production write, store submission or rollout. Execute the rehearsal on an authorized isolated hosted project first.

## 1. Pin and sign the store candidates

The integrated application source is `5dd94c251ccb0d0ae776239f980250e49a78a407`. See the [release candidate evidence](PRODUCTION_RC_INTEGRATION_20261204.md). Repeat packaging and verification on the approved release commit. Select store version and build number after reconciling the last distributed build, maximum uploaded build per platform, bundle/application ID and signing authority from App Store Connect and Play Console. The local artifact uses the repository's `1.0.1+2` for build verification.

In a fresh detached worktree, set `RELEASE_SHA`, `RELEASE_VERSION`, `RELEASE_BUILD`, and `CLIENT_DEFINES` from the signed release record. The private build JSON contains only the production `SUPABASE_URL`, matching `SUPABASE_ANON_KEY` (publishable or legacy anon), `GOOGLE_WEB_CLIENT_ID`, `GOOGLE_IOS_CLIENT_ID`, and the full release SHA in `GIT_COMMIT_SHA` and `FLOWFIT_SOURCE_FINGERPRINT`. Verify the URL and OAuth IDs against the owner's console. For iOS check the reversed URL scheme and bundle ID. For Android check the OAuth registration against the Play app-signing certificate. Keep distribution credentials, service-role keys, dispatch secrets and any field settings outside this JSON.

```bash
set -euo pipefail
test "$(git rev-parse HEAD)" = "${RELEASE_SHA:?}"
test -z "$(git status --porcelain)"
test -s "${CLIENT_DEFINES:?}"
flutter --version
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --exclude-tags external-data

security find-identity -v -p codesigning | grep 'Apple Distribution:'
flutter build ipa --release --no-pub --export-method app-store \
  --build-name="${RELEASE_VERSION:?}" --build-number="${RELEASE_BUILD:?}" \
  --dart-define-from-file="$CLIENT_DEFINES"

# Run on the signing workstation with owner-supplied android/key.properties
# and the Play upload keystore. Keep the staging fallback unset.
test -s android/key.properties
env -u AETRON_ALLOW_DEBUG_SIGNING flutter build appbundle --release --no-pub \
  --build-name="$RELEASE_VERSION" --build-number="$RELEASE_BUILD" \
  --dart-define-from-file="$CLIENT_DEFINES"
jarsigner -verify build/app/outputs/bundle/release/app-release.aab
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```

Extract the exported IPA in a private directory and run `codesign --verify --deep --strict` on its `Payload/Runner.app`. Use `codesign -dvv` and `security cms -D -i` on the app and extension to verify distribution authority, team, matching identifiers, profiles, expiration and entitlements. Confirm `get-task-allow` is false and both bundles have the selected version and build. Compare the AAB signer fingerprint with the Play Console **upload** certificate. Verify the Play-delivered build with the Play **app-signing** certificate during the upgrade test. Retain checksums, dSYMs, R8 mapping, build logs, and signer fingerprints in the release record. Use the authorized Xcode and Play Console internal validation paths only after approval. [Flutter iOS release guide](https://docs.flutter.dev/deployment/ios) · [Flutter Android release guide](https://docs.flutter.dev/deployment/android) · [Apple provisioning](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)

## 2. Confirm target, database inventory and backup

Use a fresh worktree linked to exactly one approved target. Stage must have a distinct project, Auth identities, Vault configuration and test data. From `backend/`, the commands below use Supabase CLI `2.121.0`, which was exercised during preparation. The existing main-only Actions workflow pins `2.120.0`. Use one operator path for the rollout. The existing workflow redeploys all functions and restores dispatch after its generic canaries. This runbook deploys the scoped workers and adds the versioned backup, application checks and paused failure handling.

Set `TARGET_REF` to the console-confirmed project ref and use the operator's secret manager to provision the CLI management access and database password. Run from the approved source tree. The `release_receipts` directory must be private, outside Git and on encrypted storage.

```bash
set -euo pipefail
umask 077
export SUPABASE_TELEMETRY_DISABLED=1
test "$(supabase --version 2>/dev/null | head -1)" = '2.121.0'
[[ "${TARGET_REF:?}" =~ ^[a-z0-9]{20}$ ]]
mkdir -p "${release_receipts:?}"
supabase link --project-ref "$TARGET_REF"
supabase migration list --linked > "$release_receipts/migration-before.txt"
supabase functions list --project-ref "$TARGET_REF" -o json > "$release_receipts/functions-before.json"
supabase db push --dry-run --linked --include-all --skip-vault \
  > "$release_receipts/migration-dry-run.txt"
```

Compare the complete migration ledger, extensions, managed Auth redirect/sender settings and function versions with the target's approved inventory. For the observed 34-migration production baseline the only expected pending version is `202612020001`. Stop on missing history, unmanaged DDL, extra migrations, unexpected gateway verification settings, or any project mismatch. Verify the Vault `project_url` and minimum dispatch-secret length with the boolean queries in the [workflow](../../.github/workflows/deploy_supabase.yml). Confirm the matching Edge secret by presence plus the signed noop canary. Use read-only Console evidence for provider configuration and a hosted-stage recovery email test.

Before any write, capture a recoverable database backup and the actual currently deployed function bundles, including imported files and JWT settings. In a private rollback directory with `supabase init` run the two downloads using the same explicit project ref. Record hashes and verify bundle completeness. Preserve the actual deterministic v15 and route v13 bundles if the live versions still match. Repository `main` does not uniquely identify those deployed bundles.

```bash
# Run in the private rollback workspace, away from the candidate source.
supabase functions download deterministic-finalize-worker --use-api --project-ref "$TARGET_REF"
supabase functions download route-correction-worker --use-api --project-ref "$TARGET_REF"
find supabase/functions -type f -exec shasum -a 256 {} + | sort > worker-files.sha256
```

Record a verified dashboard backup/PITR timestamp when available. If using the logical backup path, run the following from the linked **candidate** backend directory with PostgreSQL 17 client tooling. Store dumps encrypted with restricted access. Export Storage object bytes and manifest separately using the approved Storage backup process. Record Auth/SMTP/OAuth and Vault secret references in the secret manager. Backups of database rows cover Storage metadata. A restore also needs the object bytes.

```bash
supabase db dump --linked --role-only -f "$release_receipts/roles.sql"
supabase db dump --linked -f "$release_receipts/schema.sql"
supabase db dump --linked --data-only --use-copy -f "$release_receipts/data.sql"
supabase db dump --linked --schema supabase_migrations -f "$release_receipts/history-schema.sql"
supabase db dump --linked --schema supabase_migrations --data-only --use-copy \
  -f "$release_receipts/history-data.sql"
(cd "$release_receipts" && shasum -a 256 roles.sql schema.sql data.sql history-*.sql > database.sha256)
```

Confirm the selected backup covers Auth users/identities, app data, RLS, jobs, extensions and the migration ledger. Inventory custom changes to the managed Auth and Storage schemas. For a logical restore, configure `PGSERVICE=aetron-recovery` to point to an empty, separately authorized recovery project. Confirm the connection host and database against the recovery record before running any restore. Keep its dispatcher and external integrations disabled, set recovery-specific Vault URL and dispatch secrets before exercising jobs, and follow the platform Vault/key restoration procedure if preserving encrypted columns. For a dashboard backup use the platform's restore-to-new-project flow. [Supabase backups](https://supabase.com/docs/guides/platform/backups) · [Supabase CLI backup and restore](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore) · [Restore to a new project](https://supabase.com/docs/guides/platform/clone-project)

```bash
# Recovery project only. Confirm endpoint, initial schema and privileges first.
export PGSERVICE=aetron-recovery
psql -X -c '\conninfo'
(cd "$release_receipts" && shasum -a 256 -c database.sha256)
psql -X -1 -v ON_ERROR_STOP=1 -f "$release_receipts/roles.sql" \
  -f "$release_receipts/schema.sql" -c 'SET session_replication_role = replica' \
  -f "$release_receipts/data.sql"
psql -X -1 -v ON_ERROR_STOP=1 -f "$release_receipts/history-schema.sql" \
  -f "$release_receipts/history-data.sql"
```

Restore object bytes and test account ownership, counts, permissions, session refresh, objects, migration history, queue and worker configuration before recording success. Record restore time and last-restorable timestamp. The migration is additive. Use worker rollback as the first response to a worker regression.

## 3. Pause, migrate, deploy and verify

The commands below are an operator sequence for the approved window. Keep a single release operator. Save `was_active` and queue counts before pausing, then wait for no running deterministic/route jobs, no pending pg_net requests, and no active dispatcher cron invocation using the drain predicate in the workflow. The queue can accept new work while dispatch is paused. Record any growth.

```bash
db() { supabase db query --linked --project-ref "$TARGET_REF" "$@"; }
db -o json "select active from cron.job where jobname='dispatch-workout-processing-jobs';" \
  > "$release_receipts/dispatcher-before.json"
jq -er '.rows | if length == 1 and (.[0].active | type) == "boolean" then .[0].active|tostring else error("expected one dispatcher") end' \
  "$release_receipts/dispatcher-before.json"
db "select status, count(*) from public.workout_processing_jobs group by status;" \
  > "$release_receipts/queue-before.txt"
db "select cron.alter_job(jobid,active:=false) from cron.job where jobname='dispatch-workout-processing-jobs';"

drained=false
for attempt in $(seq 1 12); do
  if db -o json "select not exists(select 1 from cron.job where jobname='dispatch-workout-processing-jobs' and active)
    and not exists(select 1 from public.workout_processing_jobs where status='running')
    and not exists(select 1 from net.http_request_queue)
    and not exists(select 1 from cron.job_run_details d join cron.job j using(jobid)
      where j.jobname='dispatch-workout-processing-jobs' and d.end_time is null
      and d.start_time > now()-interval '2 minutes') as drained;" |
    jq -e '.rows[0].drained == true' >/dev/null; then
    drained=true
    break
  fi
  sleep 5
done
test "$drained" = true

supabase db push --linked --include-all --skip-vault
supabase migration list --linked > "$release_receipts/migration-after.txt"
db "notify pgrst, 'reload schema';"
db -o json "select to_regclass('public.raw_gps_points_for_audit') is not null
    and has_table_privilege('service_role','public.raw_gps_points_for_audit','SELECT')
    and not has_table_privilege('anon','public.raw_gps_points_for_audit','SELECT')
    and not has_table_privilege('authenticated','public.raw_gps_points_for_audit','SELECT')
    and (select relrowsecurity from pg_class
      where oid='public.raw_gps_future_observations'::regclass) as ready;" |
  jq -e '.rows[0].ready == true'

supabase functions deploy deterministic-finalize-worker --project-ref "$TARGET_REF"
supabase functions deploy route-correction-worker --project-ref "$TARGET_REF"
supabase functions list --project-ref "$TARGET_REF" -o json > "$release_receipts/functions-after.json"
```

Verify the deployed version and download hashes against the pinned candidate. Confirm `202612020001` is applied once, the audit trigger records both observation arrival orders without duplicating raw rows, and only the service role reads the projection. Run managed Auth health and unauthorized endpoint status checks from the [deploy workflow](../../.github/workflows/deploy_supabase.yml). Keep dispatcher paused for both signed noop canaries.

```bash
target_url="https://$TARGET_REF.supabase.co"
curl --silent --show-error --fail --max-time 20 -o /dev/null \
  -H "apikey: ${SUPABASE_ANON_KEY:?}" "$target_url/auth/v1/health"
for slug in workouts-start workouts-end gps-track generate-workout-insight \
  deterministic-finalize-worker route-correction-worker; do
  status=$(curl --silent --show-error --max-time 20 -o /dev/null -w '%{http_code}' \
    -H 'Content-Type: application/json' --data '{}' "$target_url/functions/v1/$slug")
  test "$status" = 401
done

canaries=$(db -o json --file tests/workout_dispatch/signed_noop_canary.sql)
ids=$(jq -er 'if (.rows|length)==2 and ([.rows[].request_id]|unique|length)==2
  then [.rows[].request_id|numbers|tostring]|join(",") else error("missing canaries") end' <<< "$canaries")
[[ "$ids" =~ ^[0-9]+,[0-9]+$ ]]
healthy=false
for attempt in $(seq 1 12); do
  if db -o json "select count(*)=2 and coalesce(bool_and(
    case when status_code=200 and not coalesce(timed_out,false) then
      coalesce(content::jsonb->>'status'='noop' and content::jsonb->>'reason'='job_not_found',false)
    else false end),false) as healthy from net._http_response where id in ($ids);" |
    jq -e '.rows[0].healthy == true' >/dev/null; then
    healthy=true
    break
  fi
  sleep 5
done
test "$healthy" = true

if jq -e '.rows[0].active == true' "$release_receipts/dispatcher-before.json" >/dev/null; then
  db "select cron.alter_job(jobid,active:=true)
      from cron.job where jobname='dispatch-workout-processing-jobs' and not active;"
fi
```

Proceed to the controlled workout checks under designated QA accounts. If the dispatcher was intentionally inactive, obtain explicit approval before activating it for those checks. Use the [hosted compatibility procedure](HOSTED_SUPABASE_TARGETED_CLOSURE.md) for the synthetic Cycling control and all authorized hosted custody cases. Verify both accounts and password refresh/recovery, existing History/detail and avatar visibility, offline finish, relaunch, reconnect, repeat sync and one canonical workout/one deterministic job per UUID. Inspect ownership, GPS/step counts, immutable archived client result, version-2 metrics, retry deferral and actual trajectory audit. Keep test account identifiers and trace payloads in the operator workspace. Initial production checks use synthetic owner-approved data only.

Before any phased store rollout, repeat the matrix on the store-delivered builds and compare Auth/worker HTTP errors, dispatcher lag, retry/dead-letter counts and row reconciliation against the pre-rollout baseline. Any ownership violation, missing or duplicated workout, unexpected canonical change, or sustained queue failure stops rollout. Record actual times, evidence, versions and owner approval.

## 4. Roll back

Pause the dispatcher using the same SQL and repeat the drain predicate. Halt the store rollout. Diff the queued jobs and recent canonical changes against the saved pre-rollout state. If a worker regresses, deploy its verified previous bundle from the private rollback workspace using `supabase functions deploy <worker-name> --project-ref "$TARGET_REF"` with its captured gateway setting. Leave `202612020001`, its audit sidecar and the queue in place. Verify the signed canaries, existing row counts and scope before resuming. The v15 worker rejects `recorded_gps_distance`. Keep dispatch paused for incompatible queued claims until a compatible worker is available.

An ordinary requeue of an already-finalized row can retain the wrong canonical distance. Separate historical reconciliation needs archive-aware engineering, review and owner authorization. Database loss or corruption needs a separate incident decision. Restore first to the authorized recovery project, compare newer writes and approve how to replay them before any production restore or cutover. Preserve post-backup Auth, workout, raw upload, queue and Storage changes. Pause the store rollout and ship a forward repair for installed users. Old clients cannot decode the candidate's locally cached `polyline6:` routes, and reinstalling can delete unsynced workouts.
