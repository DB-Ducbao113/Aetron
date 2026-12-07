# Aetron final integration candidate — verification record

Date: 2026-12-08 (Asia/Ho_Chi_Minh). Candidate branch: `integration/final-system-rc`.

## Source and ancestry

- Base: `27f278bb` (`fix/workout-eligibility-credit-integrity`).
- Confirmed ancestors of base: raw GPS remediation `1de8c07f`, eligibility V1 `02476863`, combined integration `a9ebd458`.
- Route `e96b190a` cherry-picked as `47f74d9a`; route `fa1e4231` cherry-picked as `b0adee14`. Both applied without conflicts.
- Isolated checkout: `/aetron/.worktrees/final-system-rc`. Original feature branches and uncommitted research worktree unchanged.
- List merged files: `git diff --name-status 27f278bb..HEAD` (22 paths at route-integration head).

## Executed checks

| Check | Result | Limit |
| --- | --- | --- |
| `flutter pub get` | PASS | Local checkout initialization |
| `flutter analyze --no-pub` | PASS, no issues | No proof of device lifecycle |
| Route four-file Flutter test selection | 19 pass | Synthetic geometry and in-memory tests |
| Full `flutter test --no-pub --reporter compact` | 1430 pass, 25 skip, 31 fail | Not a green suite; see classification |
| Core Flutter selection (raw upload/ack, eligibility, achievement, Isar recovery, account isolation, sync, history) | 101 pass | Host/unit/integration harness only |
| Deno `lint` | PASS (34 files) | Functions source under backend |
| Deno `check` deterministic worker | PASS | Compile/type checking |
| Deno `test --allow-all` | 231 pass, 0 fail | Function unit/integration logic; not deployed REST |
| `bash tooling/verification/release/mobile_schema_preflight.sh` | Correctly blocked (exit 1) | Combined release hold remains present |

The first analyzer and test commands were attempted with `--no-pub` before this new checkout had its own `.dart_tool/package_config.json`; their errors/crash were setup artifacts. Following `flutter pub get`, analyzer was clean and the selected route suite passed. No production code was modified to suppress those setup errors.

## Full Flutter failures — 31

The count equals the earlier credit-integrity run (31) but identity-by-identity comparison to the earlier raw test log has **not** been rerun in this candidate. Classifications below are based on failure names and the earlier baseline report; direct fixture inspection/independent reproductions remain needed before treating all as harmless.

| Classification | Number | Failed tests |
| --- | ---: | --- |
| Missing external dataset | 3 | `step_counting_and_cadence_benchmark_test.dart`: PedEval integrity, step total conservation, cadence error |
| Missing research fixture or model parity data | 21 | `iod_cap_alstm_parity_test.dart` (5), `p01_input_quality_benchmark_test.dart` (2), `gnss_correction_dataset_benchmark_test.dart` (2), `p02_aekf_four_pipeline_benchmark_test.dart` (1), `trajectory_preprocessing_dataset_benchmark_test.dart` (2), `deepiod_neural_classifier_test.dart` (7), `trajectory_reconstruction_benchmark_test.dart` (2) |
| Environment/device limitation | 3 | `inspect_backups_test.dart`, `isar_device_verification_test.dart`, `inspect_live_iphone_test.dart` |
| Pre-existing implementation/replay defect or unresolved fixture dependency | 4 | `wp12_record_causal_replay_test.dart`: running native cadence/no invented GPS metres; walking stationary Oak counts; selected native custody controls; manual pause |
| Integration regression shown by this run | 0 identified | The 31 failures require exact baseline identity comparison; zero is provisional |

The four WP12 recording/measurement cases are **release-significant** until reproduced or resolved with supported sensor data. Missing model/data and live database fixtures must not be suppressed or described as successful tests. The earlier report `docs/eligibility/CREDIT_INTEGRITY_VERIFICATION.md` records 31 baseline failures and no additional failures for its own candidate, not an independent comparison for this combined route candidate.

## Remaining verification gaps

- PostgreSQL migration regression and authenticated REST suite **not rerun** on an isolated candidate-specific backend. Earlier credit-integrity evidence reports 8/8 SQL suites and 27/27 authenticated REST assertions on a disposable environment; this is historical evidence only.
- No isolated backend target with independently verified schema, service-version attestation, test account and signing was provisioned for this integration candidate.
- No Android/iOS physical-device exercise, valid/unverified/invalid sample, device screenshots, route trajectories, profile-mode frame trace, or live background/reconnect/termination evidence was collected in this run.
- Original workout `855d3394-c932-4f3c-8b5e-e5b1d1d738de` private backup was **not opened or modified**. Earlier independent reconciliation records 1,682 original observations, 1,675 exact conflict identities, 7 additional receipts. Preserve every receipt in private custody, and perform duplicate identity/payload/owner/worker reconciliation in isolated infrastructure before any production approval.
- No production build/package, migration, worker deployment, production workout upload, dispatcher restart, release-gate removal or `main` merge was performed.

## Field acceptance setup — authorization and infrastructure gates

1. Create an **isolated** Supabase backend with distinct project ref, dedicated Auth users and separate storage. Verify migrations through `202612070005_workout_credit_contract_integrity.sql` in strict order (001 raw metadata, 002 eligibility, 003 lifecycle, 004 identity ack, 005 credit integrity), and check existing migrations preceding these. Verify actual REST schema cache, RLS, processing RPC, nonce/revision contract, worker code version, and old-client compatibility.
2. Build against the **verified isolated URL and key**, with distinct application ID / bundle ID and local Isar directory for testing. Do not install over the production field app; back up its original database and original GPS recovery archive first. The tracked `tooling/verification/release/package_mobile_release.sh` deliberately cannot run with the combined hold present and must not be bypassed to package production.
3. Execute the 13 physical scenarios from the acceptance specification (walk, run, real cycle, motorcycle-as-cycling, indoor walk/run, GPS loss, pause/resume, locked/background screen, offline, reconnect/raw upload, terminate/restart, late observation reprocess, account change). Record device/OS/build/schema versions, routes and gaps, screen captures, GPS custody diagnostics, reason codes, contribution flags, memory, battery and frame times, and ground-truth labels/distances where available.
4. Report valid/unverified/invalid rates, reason-code histogram and evidence coverage separately by activity/mode. Cycling has no verified independent pedal evidence; indoor stride distance and calorie credit currently lack corresponding independent eligibility contracts. Do not infer motorcycle-detection accuracy from an invalid Cycling verdict alone.

## Production migration, recovery and rollback

- Keep combined release hold active. First secure production backup, migration ledger, raw recovery archive/hash, worker and mobile versions, then pause and drain the dispatcher before any approved schema lifecycle change.
- Order schema changes before worker deployment and mobile distribution. Confirm PostgreSQL RPC/constraint and PostgREST schema cache match the worker and client, then test authenticated signed canaries and revision/claim nonce behavior prior to resuming dispatch.
- A rollback must retain additive raw columns and custody metadata; do not drop them while clients consume them. Old worker versions cannot produce the v1 bound credit contract, and older mobile binaries are not approved combined-credit rollback targets. Prefer a forward compatible fix; keep jobs pending if worker compatibility is uncertain.
- Test original workout restoration only on a separate backend: compare every one of 1,675 unique key/payload pairs at persisted precision, document seven extra original receipt events separately, retain all 1,682 local originals and their row IDs, and reconcile every acknowledgement, canonical job state, eligibility verdict and owner. Never synthesize raw points from filtered polylines.
- Abort release if a migration/catalog check, RLS/ownership, route evidence, GPS provenance, credit contract, schema/worker compatibility, or upgrade/restart scenario fails.

## Decision

**NO-GO for production deployment and NO-GO for claiming physical-device acceptance.** The code integration is clean and targeted host checks pass, but 31 full-suite failures remain, four recording replay cases require resolution, isolated SQL/REST schema and actual device acceptance are unverified. Keep the release hold active until independently checked and explicitly authorized.
