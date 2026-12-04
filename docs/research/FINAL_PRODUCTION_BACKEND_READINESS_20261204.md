# Final production backend readiness

**4 December 2026 (ICT).** Candidate `3a0bf94b9f935a96000dca850282be84a5aa8872` from [draft PR #17](https://github.com/DB-Ducbao113/Aetron/pull/17). Production source is `58d7812b3675c900979f6b27de2d3ebd37277420`. The hosted staging run at `816681f` remains the verification record for the candidate. [Hosted staging evidence](HOSTED_BACKEND_HOTFIX_STAGING_20261204.md) · [Machine-readable recovery status](system_verification_evidence/final-production-backend-20261204.json)

| Check | Result |
| --- | --- |
| Exposed staging key | **PASS.** Management created a replacement with HTTP 201. It passed a privileged, read-only staging Auth request before retirement. Management retired the exact exposed secret with HTTP 200. The staging gateway then returned HTTP 401 for the retired key and HTTP 200 for the replacement. The replacement is stored in macOS Keychain. Publishable and legacy key IDs are unchanged, and the existing staging CLI session still lists the project. |
| Recovery authorization and workstation encryption | **PASS.** The owner approved an encrypted, network-isolated recovery on this workstation. FileVault is on for the Data volume. A dedicated AES-256 sparsebundle was confirmed encrypted and rejected an incorrect passphrase. Its recovery key is in macOS Keychain. |
| Recovery runtime isolation | **PASS.** PostgreSQL uses the encrypted mounted data directory. The database and Auth, PostgREST and Storage share a Docker network namespace with loopback only and zero published ports. Test requests to the external API and Docker host gateway failed. PostgreSQL's cron launch setting is off. All local cron jobs were disabled, and the pg_net pending queue was empty. No production signing key or SMTP provider settings were imported. |
| Recovery service and schema preparation | **PASS for the empty recovery target.** The 34 baseline migrations were applied locally. Auth, PostgREST and Storage health checks passed. A synthetic object verified the volatile Storage file backend and was removed. The persistent database and backup artifacts use the encrypted image. |
| Current production metadata and migration preflight | **BLOCKED.** The staging CLI profile returned HTTP 403 for production function and database inventory. The separate production profile is configured and still lacks a token. The prior 34-migration inventory remains historical evidence. |
| Production database and Storage backup | **BLOCKED.** The production profile must permit the source database and authenticated Storage reads. No production records or object bytes were downloaded. |
| Actual restore, Auth, RLS, histories, raw records and pending jobs | **BLOCKED on production backup.** The local service checks cannot establish actual production recovery. No production data was restored. |
| Deployment | **BLOCKED.** Recovery of a current production backup and explicit production authorization remain mandatory. G08 **FAIL**, G06/Z3 **BLOCKED**, P8 **NOT TESTED**. |

## Recovery controls and acceptance

The export path requires the named production CLI profile and checks the active project ref before connecting for database and Storage reads. Use the account authorized for `xsqptdzselqyefpmdozz`. Keep staging on its existing default profile. The preparation keeps SQL exports, object metadata, content hashes, source comparison manifests and logs on the encrypted mounted volume. Public reports carry outcomes and schema or version evidence. [Supabase project access and key management](https://supabase.com/docs/guides/platform/access-control)

Capture database roles, application and managed schemas, migration history, and the data in one logical data export for the app, Auth and Storage metadata. Keep operational scheduler and Vault data in a separate encrypted dump. Download the actual Storage object bytes alongside the database archive. Check every object's source size and SHA-256 and compare the metadata before and after the copy. Preserve full-precision database values in the logical dump. Record any managed-schema or Source Storage differences detected during capture. [Database backup and restore](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore) · [Storage object export](https://supabase.com/docs/guides/storage/management/download-objects)

Verify that the isolated runtime matches production's managed schema versions before importing its records. Use independent local JWT signing, no external SMTP, no Edge runtime and an empty pg_net transport queue. Preserve production sessions and integration material in the encrypted backup and exclude them from the active recovery services. Compare restored identity and workout tables, exact raw samples and pending job states against private source manifests. Verify owner and non-owner reads through local PostgREST. Exercise password login and refresh with a recovery canary and verify its use of the recovery-only signing key. Serve the restored Storage objects through the isolated backend and compare their bytes and access rules. Record zero outbound dispatch before and after the restore.

## Production rollout and rollback commands

The [pinned deployment package](BACKEND_HOTFIX_PRODUCTION_PACKAGE_20261204.md) supplies the exact Git commit, function digests, download commands and database backup procedure. The following is the call order for the separately authorized window, after production recovery passes. Use one operator path and the dedicated production profile. Stop on unexpected target, migration inventory, versions or settings.

```bash
set -euo pipefail
export SUPABASE_TELEMETRY_DISABLED=1
target_ref=xsqptdzselqyefpmdozz
candidate=3a0bf94b9f935a96000dca850282be84a5aa8872
test "$(git rev-parse HEAD)" = "$candidate"
test "$(cat supabase/.temp/project-ref)" = "$target_ref"
test -f "${production_profile:?}"
supabase_prod() { supabase --profile "$production_profile" "$@"; }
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
