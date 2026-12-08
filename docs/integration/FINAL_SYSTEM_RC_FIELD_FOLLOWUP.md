# Final RC continuation — automatic dispatch and restored verification inputs

2026-12-08, integration/final-system-rc. Starting HEAD `43d41a92`; prior WP12 corrections, APK and archival cleanup were verified present, not repeated. No runtime algorithm, worker or production migration was changed during this continuation.

## Live isolated worker lifecycle

The existing local Supabase project `aetron-e2e-final-rc-20261208` (API port 57321, DB port 57322) now serves the actual candidate deterministic-finalize-worker and route-correction-worker through Supabase Edge Runtime 1.77.4. Worker copies were verified byte-for-byte against tracked source. Local Vault points only to that project's internal Kong endpoint; a matching generated dispatch credential is stored locally, ignored and not included in this report. No linked or hosted project was changed. `backend/tests/start_field_workers.py --check-only` verifies the local configuration and source copies without restarting the runtime; run without `--check-only` to serve a stopped local runtime. The local stack is currently running.

`python3 backend/tests/field_dispatch_http_qa.py --output /tmp/aetron_rc_real_dispatch_receipt.json` passed against authenticated synthetic inputs using the real cron schedule, pg_net and local Edge Runtime. Unsigned worker requests returned HTTP 401. Initial finalization, late-evidence reprocessing and optional route correction each completed with exactly one dispatch attempt and one worker attempt, HTTP 200, and consumed nonce. Initial raw/decided revision 0 advanced to 1; final eligibility unverified; the route worker did not fabricate matched distance. No manual dispatch RPC was used. The synthetic fixture is not physical acceptance. Final script changes tighten the local endpoint guard and forbid receipt overwrite; Python syntax and local setup checks passed.

Receipt: 17 successful cron runs observed at receipt time; synthetic workout ID `870fce25-0778-4298-bdf0-1e67a4b41932`.

- deterministic_finalize: job `9f00e89a-f260-4743-aca8-039efb5a303b`, HTTP request `1`, one dispatch and one worker attempt.
- deterministic_finalize: job `6fb0ab06-c732-4f7d-93a8-00d226b50b77`, HTTP request `2`, one dispatch and one worker attempt.
- route_correction_finalize: job `62469c94-cb9d-48b7-a932-944629b5c65b`, HTTP request `3`, one dispatch and one worker attempt.

## Scientific fixture recovery

`FINAL_SYSTEM_RC_FIXTURES.json` pins 27 ignored local files by SHA-256, exact Git blob and provenance. Historical GPS CSVs, PedEval archive, original CIOD archive recovered from `refs/archive/final-rc-20261208/stashes/1^3`; historical demographics and DeepIOD reference vectors/weights recovered from `a2fc6ffd4fd5bfb793d7039e1adcc67fc8e71600`. PedEval ZIP verified with 30 subjects and 90 reference files. The two historical GPS files are local research inputs, not the original private recovery workout archive. No data, model parameters, generated vector payloads or user backups are included in the tracked changes. The local `refs/archive/final-rc-20261208/recovered-fixtures/` namespace preserves four existing CAP-ALSTM model JSONs copied read-only from research and four new independent PyTorch parity fixtures. Original model sources unchanged.

The four original CAP-ALSTM parity vectors could not be found. `tooling/verification/rebuild_cap_alstm_parity.py` generated new reference files from the frozen checkpoint JSONs and archived 85-session CIOD data. It checked all original weights, training-only scaler against sessions 0–59, held-out 201,731 epochs in sessions 72–84, and selected 500 causal 12-epoch windows uniformly without replacement using seed 42 before inference, identically for each model. No training, test-set tuning, output selection or Dart-generated reference. PyTorch 2.5.1 / NumPy 1.26.4, CPU float32. All 2,000 comparisons passed the unchanged 1e-5 tolerance, with exact decision parity; the classifier safety check passed. These new reference vectors are not the original lost artifacts or an accuracy evaluation. `python3 tooling/verification/restore_final_rc_fixtures.py` verifies/restores local ignored files without overwriting different content and extracts/verifies the PedEval archive. A fresh clone without local archive refs/objects requires the original inputs or an authorized local archive transfer. Do not publish the data or private archive.

Restoration exposed one previously hidden paired GPS replay failure. Exact CSV SHA-256 `4352aaf43356ab1e7b5e0f4acd3ca8f20259417bde2b3f5bfbabf9c956d2a9c5` matched. The existing cycling quality gate classifies exactly 15 chronological fixes with accuracy >50 m as hard rather than soft rejections, without changing the 8,097 accepted, 49 out-of-order or 10,779 accounted records. Historical soft/hard partition 2,254/379 becomes 2,239/394. Replay test now asserts the 15 specific gate decisions, both historical-equivalent counts, exact accepted/out-of-order and equal algorithms. The missing dataset now fails explicitly instead of silently returning a successful test. No runtime threshold was changed.

## Final Flutter verification

Full regression after restoration and paired-replay correction: 1458 passed, 25 skipped, 3 failed (exit 1); compared with 1434/25/27 before this continuation. Analyzer clean after the integration-harness change. Focused CAP-ALSTM 5/5 and paired GPS replay 2/2. The three remaining tests explicitly depend on absent iPhone database/backup paths:
- `test/inspect_backups_test.dart: Inspect all iOS device Isar backup files using real Isar engine`
- `test/inspect_live_iphone_test.dart: Inspect live iPhone default.isar contents`
- `test/isar_device_verification_test.dart: Verify newly initialized phone database schema and write/read capability`

Do not fabricate these inputs, re-label them as passing, or extract production device data without permission. One physical iOS device was enumerated, but no physical recording exercise was conducted. Walking/running/cycling/indoor movement accuracy, background/restart, actual native sensor retention, original iPhone backup checks and physical eligibility remain unverified.

## Application and cleanup

The original Android field APK `build/field-rc/aetron-field-rc-170fb6a0-arm64.apk` is unchanged (SHA-256 `e1ff72d220be7b469bf2fdf34abb8dfdf5283ecea2196ce3de718977c9c4d5a8`). Prior emulator install/startup passed. Existing prefield integration harness now optionally accepts the dedicated 57321 backend, tests the actual worker revision and denies valid physical credit to mocked GPS, and records the platform accurately. Static analyzer passed, but the attempted authenticated emulator UI integration execution was blocked by the execution tool before the command ran. No UI-to-worker or offline lifecycle result is claimed for this added mode. No attempt was made to bypass the block. The synthetic REST-to-worker cron path passed independently. The field runtime APK remains pinned to 170fb6a0; new commits contain verification tooling and tests only.

Repository remains at 13 local branches, 13 remote branches (excluding origin/HEAD), 15 worktrees, 7 stashes. Prior cleanup of 8 local branches and 9 worktrees retained. Eight new local fixture archive refs preserve ignored evidence; no additional deletion of unproven references or private material. Research exact HEAD 370a4314, 25 ahead of origin, staged/unstaged binary diff hashes, 19 modified tracked files and all untracked-file hashes verified unchanged. Production hold remains unchanged and preflight is blocked. No production release, main merge, deployment or data mutation.

Decision: local software acquisition / isolated automated backend GO; physical acceptance and full mobile UI-to-worker integration NOT VERIFIED / NO-GO; production NO-GO. No unsupported completion claim.
