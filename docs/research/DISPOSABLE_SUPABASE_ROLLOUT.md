# Supabase migration and worker rollout

**Disposable release rehearsal passed. Hosted verification is blocked.** The authorized account's two Free slots are occupied, and an isolated hosted target is unavailable. The rehearsal used a labeled Docker namespace with no external network. GoTrue, PostgreSQL, PostgREST and both Deno worker handlers used stage-only fixture identities. [Hosted root cause and quota](HOSTED_SUPABASE_TARGETED_CLOSURE.md) · [Rehearsal and package receipt](system_verification_evidence/disposable-rollout.json)

## Executed compatibility rehearsal

The 34-migration baseline used PostgreSQL 17.11 and stock PostgREST `extra_float_digits=0`. The Cycling input uses the retained client envelope and the same 16 GPS observations, with fresh disposable identities. Reconstruction restores distance, energy, time, speed, steps and route fields from the client archive before dispatch. A preliminary fixture retained the canonical energy value and correctly failed the selected worker's consistency gate. The completed replay corrected the fixture input and exercised the actual Deno HTTP handler through PostgREST.

| Check | Deployed v15 on the baseline schema | Selected worker after `202612020001` |
| --- | --- | --- |
| Same Cycling client claim | **75 m**, `unsupported_client_contract` | **90.56225487872777 m**, `client_recording_distance_preserved` |
| Canonical persistence | One completed job, 16 raw GPS rows, metrics version 2 | One completed job, 16 raw GPS rows, metrics version 2. PostgreSQL float8 bits matched the retained client claim. |
| Retry | Repeated signed request returned noop | Incomplete raw upload deferred the first attempt. The next attempt completed, and a repeated signed request returned noop. |
| Client readback | Owner saw the row, second account saw no row, archive equal | Owner saw the row, second account saw no row, archive equal |

Both accounts authenticated through real GoTrue password sessions. The new view existed after the migration, and only service-role read access was granted to the audit projection. All six SQL suites passed. The selected route worker rejected an unsigned request and accepted the signed noop canary. Four recorded-distance Deno checks and three route/HMAC checks passed. The prior six Caramaschi HTTP custody cases remain valid disposable evidence on the same backend sources. [Prior local six-case evidence](SUPABASE_E2E_VERIFICATION.md#disposable-postgresql-postgrest-gotrue-and-deno)

The packaged runtime contains the 35 migrations, the selected deterministic and route workers, their shared imports and Deno configuration, the Supabase configuration, the audit and ownership SQL checks, and the signed canary. It also preserves the downloaded v15 source tree as a rollback reference, separate from the candidate sources. File digests in the manifest pin both sets. The package contains no project credentials or raw recordings. [Migration](../../backend/supabase/migrations/202612020001_preserve_raw_gps_admission_flags.sql) · [Signed canary SQL](../../backend/tests/workout_dispatch/signed_noop_canary.sql)

**4 December recheck at `e8eb18d`.** All six SQL suites and all six selected-worker Caramaschi runs passed through the disposable HTTP/PostgREST path at stock precision. The worker deferred on incomplete raw GPS, completed the second attempt, and returned `job_not_found` on duplicate dispatch in all six cases. All retained the client distance and read back a version-2 terminal row, with exact database float8 and expected REST decimal rendering. The separate field gateway also passed TLS, Auth and scoped REST checks. Hosted verification stays blocked. [Latest verification](SYSTEM_VERIFICATION_FINAL.md#remaining-research-closure) · [Field gateway scope](app_validation/FIELD_BENCHMARK_ISOLATED_CUSTODY.md#isolated-profile-handoff-4-december-2026)

## Authorized isolated rollout procedure

1. Verify the isolated project identity, baseline worker digests, migration ledger and stage-only Vault dispatch settings. Pin the package manifest. For a fresh isolated environment apply the full migration chain. For an existing 34-migration environment verify that the dry run proposes the audit-view migration.
2. Save the scheduled dispatch state and pause the workout dispatcher. Drain running jobs, pending requests and active cron invocations before replacing workers. Record the queued job and canonical row counts as the rollback reference.
3. Apply `202612020001`, reload the schema cache, and verify role access to the audit view and provenance behavior at the raw GPS uniqueness boundary. Deploy the deterministic and route workers from the selected package. Confirm deployed file digests and exercise the signed no-op canaries.
4. Verify the synthetic Cycling contract, durable exact float8 value, duplicate upload behavior, two-account readback, and job retry before restoring dispatch. Hosted Caramaschi custody still requires an authorized stage and recording-scope approval. Keep the observed production UUID as historical evidence. [Hosted custody prerequisites](HOSTED_SUPABASE_TARGETED_CLOSURE.md#target-and-archive-preflight)

## Rollback

Keep the dispatcher paused and drain any in-flight requests. Restore the captured prior worker code and its worker-specific configuration while retaining the additive migration, the audit sidecar and the queue. Run the signed no-op and verify canonical rows and queued jobs against the pre-rollback snapshot. Reopening dispatch requires a worker compatible with the stage's valid client contracts. v15 is known to reject the Cycling distance policy. Leave writes that depend on canonical reconciliation queued if the restored version is v15.

The local rehearsal replaced the selected deterministic process with v15 after the migration and passed its signed no-op. The selected canonical row read back unchanged, the audit schema stayed present, and the dispatcher remained paused. Existing rows published under v15 need a separate, archive-aware correction decision because an ordinary requeue observes the distance already rewritten by the old worker. [Reconciliation evidence](HOSTED_SUPABASE_TARGETED_CLOSURE.md#reported-cycling-case)
