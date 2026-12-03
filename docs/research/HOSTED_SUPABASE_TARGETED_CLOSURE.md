# Hosted Supabase targeted compatibility verification

**SV-05 root cause confirmed. Hosted correction verification remains blocked on an authorized isolated Supabase target.** The deployed deterministic worker rejected the valid `recorded_gps_distance` policy in the reported Cycling workout. Its raw-audit fallback produced **75 m**. The selected `ekf` worker reproduced the archived **90.562254879 m** using the same retained observations and reconstructed pre-finalization metrics. Production was read through the existing Supabase management session. The verification submitted no workout, dispatch, migration, or deploy to production.

## Deployed revision and schema

Supabase Management reported `deterministic-finalize-worker` **version 15**, active, updated **2026-11-20 08:59:03.611 UTC**. The downloaded entry point SHA-256 is `0f5f1ad9388d4c63d2dce5846826225fa6044d28bcbdd42f96b43d71c92f0f7e`. All five downloaded files, including shared imports and `deno.json`, matched the repository trees at `ef3be822acf57d0b84d126ec212a76d1f8cc1f4d` and `a585d788b6406efba229ac9b887cf83308ceb393` byte for byte. The entry point alone also matched `origin/main` at `48a2738`; that tree has a different Compendium helper. The hosted deployment identity is v15 plus its downloaded file hashes. Shared file contents do not identify the historical Git deployment job uniquely. The managed route worker reported version 13. [CLI function management](https://supabase.com/docs/reference/cli/introduction#supabase-functions-download)

The production database reports PostgreSQL **17.6**, 34 migration versions through `202611200005`, and the expected workout UUID, activity, mode, `float8` distance, and JSONB client archive fields. It lacks `202612020001` and `public.raw_gps_points_for_audit`. The downloaded worker reads `raw_gps_points` directly. The selected worker reads the service-only audit view, so the migration is a dependency for the worker upgrade. This schema gap is separate from the observed policy rejection. [Audit-view migration](../../backend/supabase/migrations/202612020001_preserve_raw_gps_admission_flags.sql) · [Selected worker](../../backend/supabase/functions/deterministic-finalize-worker/index.ts)

## Reported Cycling case

A query scoped to the previously authorized synthetic workout retrieved its persisted client archive, raw inputs, and worker completion audit. The archive matched the earlier account-scoped capture exactly. All 16 GPS rows matched after timestamp and float serialization normalization, and there were zero step rows. The persisted archive's envelope and audit versions were both 1, and workout identity, mode, and activity matched. The completion log and terminal row both show `unsupported_client_contract`. There was one completed deterministic attempt and metrics version 2. The signed historical HTTP request itself was not retained. The completion log and durable inputs establish the exact worker computation under replay with the downloaded source.

| Local computation driven by the retained hosted evidence | Downloaded production v15 | Selected `ekf` |
| --- | --- | --- |
| Current persisted terminal row, with its distance already rewritten | 75 m, `unsupported_client_contract`, raw validity `verified` | 75 m, `inconsistent_recording_distance`, raw validity `verified` |
| Pre-finalization fields reconstructed from the exact client archive | 75 m, `unsupported_client_contract`, raw validity `verified` | 90.562254879 m, `client_recording_distance_preserved`, validity `unverified` |

Both workers reported complete raw evidence in all four comparisons. Version 15 passes the common v1 identity checks and falls through to the legacy AEKF-only policy check. The selected implementation added the `recorded_gps_distance` branch at `ebd215d` and the bounded PostgreSQL float8 compatibility correction at `43f769a`. It preserves an eligible recording distance without certifying a reproduction of the client estimator. A plain requeue of the already-finalized hosted record leaves the terminal 75 m value inconsistent with its original archive and cannot repair this record.

Run the comparison against the downloaded source and private SQL projection. The command prints only branch outcomes and aggregate distance. It executes without network or environment access. The supplied data shape is the selected worker's computation input: a `workout` projection, `rawGpsPoints`, `rawStepIntervals`, and `userProfile`. The reconstruction is explicit in the tool. The input file and raw hosted data remain private.

```sh
deno run --cached-only --allow-read=<downloaded-functions-dir> \
  tooling/verification/post_implementation/compare_hosted_cycling_contract.ts \
  <downloaded-functions-dir>/deterministic-finalize-worker/index.ts \
  < <private-persisted-case.json>
```

Deno checked and formatted the comparison runner. The targeted worker command `deno test --cached-only --filter '/recorded_gps_distance|stored recording distance/' supabase/functions/deterministic-finalize-worker/index_test.ts` passed **4/4**, including Walking and Cycling float8 claims, explicit DB-distance rejection, and exact JSONB equality. [Aggregate evidence](system_verification_evidence/hosted-targeted-contract.json)

## Staging correction and remaining authorization

The management project and branch inventory contained one Aetron production project, no Aetron branches and no isolated Aetron test project. The repo currently marks its configured target as production. The target for the following scoped checks must have its own credentials, isolated test rows and authorization for the six protected custody inputs. Hosted test correction, all six Caramaschi custody cases, two-account RLS, retry/idempotency and canonical readback remain blocked until that environment is available. [Production deploy workflow](../../.github/workflows/deploy_supabase.yml) · [Prior disposable controls](SUPABASE_E2E_VERIFICATION.md#disposable-postgresql-postgrest-gotrue-and-deno)

1. Record the authorized isolated target identity, worker download hashes and migration inventory to pin both arms. Run the downloaded v15 implementation with its 34-migration schema and the retained test workout's pre-finalization envelope.
2. Apply `202612020001` before installing the selected deterministic worker. Verify the audit view's `service_role` access, admission custody flags and stable exact-key duplicate resolution. Keep the current owner boundaries and worker signature/nonce checks.
3. Repeat the exact synthetic Cycling control and the six Caramaschi cases using fresh stage-only workout identities. Confirm incomplete-raw deferral, next-attempt completion, one queued deterministic job, a no-op repeated dispatch, unchanged client archive, expected raw point and step counts, and exact persisted binary distance. Use two separately authenticated QA accounts to verify owner visibility through the normal client role. Read canonical results after completion and relaunch.
4. Preserve the old hosted workout as evidence. Any later production rollout and separate reconciliation of older finalized rows require explicit release authorization and a migration/worker compatibility decision.

No runtime patch was needed in `ekf` for the demonstrated rejection. The correction consists of the selected worker and its missing schema prerequisite. Release compatibility remains open until verified through the authorized hosted transport.
