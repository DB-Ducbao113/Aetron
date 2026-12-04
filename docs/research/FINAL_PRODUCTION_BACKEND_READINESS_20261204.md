# Final production backend readiness

**4 December 2026 (ICT).** Candidate `3a0bf94b9f935a96000dca850282be84a5aa8872` from [draft PR #17](https://github.com/DB-Ducbao113/Aetron/pull/17). Production source is `58d7812b3675c900979f6b27de2d3ebd37277420`. The hosted staging run at `816681f` remains the verification record for the candidate. [Hosted staging evidence](HOSTED_BACKEND_HOTFIX_STAGING_20261204.md) · [Machine-readable recovery status](system_verification_evidence/final-production-backend-20261204.json)

**Deployment follow-up.** The owner subsequently authorized the scoped rollout. Its production results are recorded in the [deployment receipt](PRODUCTION_BACKEND_HOTFIX_DEPLOYMENT_20261204.md). The table below records the pre-deployment recovery decision.

| Check | Result |
| --- | --- |
| Staging key rotation | **PASS at the prior checkpoint.** The retired staging key returned 401 and its replacement returned 200. This run reused the recorded staging result. |
| Production CLI authentication | **PASS via the default profile.** The owner's new CLI session listed the healthy production project and ran management and catalog reads. The named `aetron-production` profile still had no token. The operation used the verified default profile with an explicit production ref. |
| Encrypted production database backup | **PASS.** Captured actual application and managed schema DDL, roles, migration history, production application and Auth data, Storage metadata, and a separate encrypted operational export. Source fingerprints matched from before to after capture. The manifest verified six SQL artifacts. |
| Production Storage backup | **PASS.** Captured all object bytes and metadata. Before and after inventories matched, every object passed size and SHA-256 verification, and all bytes were served from the isolated restore with matching hashes. An initial read failed on one object. The complete retry passed. |
| Production data restore | **PASS.** Restored captured production application DDL including the legacy PostGIS, GPS and step tables absent from the migration-only clone. All 32 active COPY tables matched their archived rows. Eleven selected production fingerprints, including Auth, workouts, raw samples, jobs and migration history, matched the clone. |
| Restored Auth, history and ownership | **PASS.** All 29 inspected RLS definitions matched production. GoTrue read an existing restored account and passed local canary sign-in and refresh. The restored owner could read workout history and owned raw and job records. A different authenticated account was denied. Private avatar ownership also passed. |
| Pending jobs and recovery isolation | **PASS for the captured state.** Job-table integrity matched the backup. No queued or running jobs were present in the source snapshot. Cron stayed disabled, the pg_net queue stayed empty, and the clone had no outbound network or published ports. Production sessions and integration credentials stayed out of the active clone. Recovery services were stopped and the encrypted image was detached after verification. |
| Live read-only release preflight | **PASS.** Production Auth health returned 200. The ledger stayed at 34 versions through `202611200005`. The dry run listed only `202612020001`. RLS, the raw GPS unique key, the production Vault target, the Edge dispatch-secret name, and all four rollback bundles were verified. No production writes, migration application or function deployments were part of this run. |
| Production deployment | **HELD.** The technical backup and recovery prerequisite passed. Production rollout still requires explicit approval and the applicable release gates. G08 **FAIL**, G06/Z3 **BLOCKED**, P8 **NOT TESTED**. |

## Recovery controls and acceptance

A read-only management preflight pinned production to `xsqptdzselqyefpmdozz`. All application and Auth rows, Storage object names and bytes, catalog details, and operator logs remain in the approved local AES-256 backup image. Only sanitized receipts were published. One initial export failed during temporary database authentication while the PostgreSQL client image was loading. The serial retry after the image finished loading produced the database archives and verified their checksums.

The actual production application schema was restored before loading rows. The clone used production-matched Auth, PostgREST and Storage releases and PostgreSQL 17.6. The 32-table check compared PostgreSQL COPY data as a row-hash multiset. The PostGIS check also verified the archived custom reference entries against the locally installed extension catalog. The captured operational archive was kept encrypted and was not applied to the active recovery services. Job definitions, transport state and production session material remained inert throughout the rehearsal.

The backup volume is detached. Its recovery key remains in macOS Keychain. Production has evidence of a configured recovery delivery key name and no explicit sender name. Actual mail delivery and signed live worker canaries were outside this read-only run. [Supabase database backup and restore](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore) · [Storage object backups](https://supabase.com/docs/guides/storage/management/download-objects)

## Production rollout and rollback commands

The [pinned deployment package](BACKEND_HOTFIX_PRODUCTION_PACKAGE_20261204.md) supplies the exact Git commit, function digests, download commands and database backup procedure. The following is the call order for the separately authorized window, after production recovery passes. Use one operator path and a verified production CLI profile. Stop on unexpected target, migration inventory, versions or settings.

```bash
set -euo pipefail
export SUPABASE_TELEMETRY_DISABLED=1
target_ref=xsqptdzselqyefpmdozz
candidate=3a0bf94b9f935a96000dca850282be84a5aa8872
test "$(git rev-parse HEAD)" = "$candidate"
test "$(cat supabase/.temp/project-ref)" = "$target_ref"
production_profile=${PRODUCTION_SUPABASE_PROFILE:-supabase}
supabase_prod() { supabase --profile "$production_profile" "$@"; }
supabase_prod projects list -o json |
  jq -e --arg ref "$target_ref" 'any(.[]; .id==$ref and .status=="ACTIVE_HEALTHY")'
db() { supabase_prod db query --linked --project-ref "$target_ref" "$@"; }

supabase_prod db push --dry-run --linked --include-all --skip-vault
db -o json "select active from cron.job where jobname='dispatch-workout-processing-jobs'" > "${release_receipts:?}/dispatch-before.json"
jq -e '.rows|length==1 and (.[0].active|type=="boolean")' "$release_receipts/dispatch-before.json"
db "select cron.alter_job(jobid,active:=false) from cron.job where jobname='dispatch-workout-processing-jobs'"
drained=false
for i in $(seq 1 12); do
  if db -o json "select
    not exists(select 1 from cron.job where jobname='dispatch-workout-processing-jobs' and active)
    and not exists(select 1 from public.workout_processing_jobs where status='running')
    and not exists(select 1 from net.http_request_queue)
    and not exists(select 1 from cron.job_run_details d join cron.job j using(jobid)
                   where j.jobname='dispatch-workout-processing-jobs' and d.end_time is null
                   and d.start_time>now()-interval '2 minutes') as drained" |
    jq -e '.rows[0].drained==true' >/dev/null; then
    drained=true
    break
  fi
  sleep 5
done
test "$drained" = true
supabase_prod db push --linked --include-all --skip-vault
db "notify pgrst, 'reload schema'"
for fn in deterministic-finalize-worker route-correction-worker workouts-start gps-track; do
  supabase_prod functions deploy "$fn" --use-api --project-ref "$target_ref" --no-verify-jwt
done
supabase_prod functions list --project-ref "$target_ref" -o json > "$release_receipts/functions-after.json"
```

Confirm `202612020001` is the sole pending migration before proceeding. Verify the resulting ledger, service-only audit view, exact bundle imports and both signed worker noop canaries before restoring the previously active dispatcher. Run designated synthetic smoke tests and compare new failures and job age against the saved baseline. [SQL canaries and dispatcher resume](PRODUCTION_DEPLOYMENT_RUNBOOK.md#3-pause-migrate-deploy-and-verify)

On a rollback trigger, pause and drain dispatch using the same commands above. Check each intended bundle's private manifest before restoring that bundle. Use the archived v12 endpoint and v15/v13 worker versions only if inventory matches. Keep migration `202612020001` applied.

```bash
rollback_fn="${rollback_fn:?}"
case "$rollback_fn" in
  deterministic-finalize-worker|route-correction-worker|workouts-start|gps-track) ;;
  *) exit 1 ;;
esac
bundle="${release_receipts:?}/rollback/$rollback_fn"
( cd "$bundle" && shasum -a 256 -c files.sha256 )
supabase_prod functions deploy "$rollback_fn" --use-api --workdir "$bundle" \
  --project-ref "$target_ref" --no-verify-jwt
```

The archived endpoints reintroduce the exercised HTTP 500 behavior, and v15 drops the selected Cycling claim. Keep incompatible jobs paused and check state before resuming. For data loss, restore to the approved recovery environment and obtain a separate cutover decision after reconciling later writes. [Data rollback scope](PRODUCTION_DEPLOYMENT_RUNBOOK.md#4-roll-back)
