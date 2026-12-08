# Final system RC — execution and cleanup

2026-12-08, `integration/final-system-rc`. Follow-up to `FINAL_SYSTEM_RC_REPORT.md`; the historical report is retained.

## WP12 and regression

`7d435445`: allow P02 walking movement when positive speed resolves above its reported uncertainty; measured distance spanning earlier stationary fixes is retained but excluded from movement confirmation. Walking replay recovers 2.522921694169942 m without changing input data or measurement thresholds. Running interruption preserves eight raw observations, with eight uncertain and zero independently verified final steps. Native adapter and service receive an injectable clock (production default unchanged); deterministic replay obtains 6.75 m walking (four acceleration rejections) and 11.25 m running, excluding pause. Manual pause/resume preserves raw counts [20,7,3,2] = 32, all uncertain without independent evidence. Historical fixture expectations were corrected without inventing steps or distances.

Focused tests 130/130; analyzer clean. Full suite baseline and initial candidate both 1430 passed, 25 skipped, 31 failed with identical failed test identities. Corrected candidate: 1434 passed, 25 skipped, 27 failed; no new failures. Final post-cleanup selected regression: 171/171. Full suite predates the Android-specific build/callback commit; final analyzer, selected tests and APK smoke passed afterward. No tests were disabled or reclassified as skipped.

### Four resolved identities
- `test/wp12_record_causal_replay_test.dart: C02-manual-pause`
- `test/wp12_record_causal_replay_test.dart: QA selected native custody controls`
- `test/wp12_record_causal_replay_test.dart: Running keeps native count/cadence but does not invent metres during GPS loss`
- `test/wp12_record_causal_replay_test.dart: Walking rejects fully bracketed stationary Oak counts and keeps recovery`

### Exact remaining failures (27)

24 absent research datasets, model files or parity vectors, including PedEval; three absent iOS database/backup inputs. CAP-ALSTM is an optional research mode, while the runtime provider uses liveMobile. These failed tests are not evidence of a verified scientific result.

1. `test/deepiod_neural_classifier_test.dart: DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (AMV Neural Consensus): Strict PyTorch agreement across 500 samples`
2. `test/deepiod_neural_classifier_test.dart: DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (HAR-PMD External Benchmark): Strict failure if fixtures missing; exact PyTorch agreement on natural smartphone sensor recordings`
3. `test/deepiod_neural_classifier_test.dart: DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (Model A 8-Sensor CNN-LSTM): Strict failure if fixtures missing; exact PyTorch agreement`
4. `test/deepiod_neural_classifier_test.dart: DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (Model B 8-Sensor CNN-MHA): Strict failure if fixtures missing; exact PyTorch agreement`
5. `test/deepiod_neural_classifier_test.dart: DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (Model C 8-Sensor): Strict failure if fixtures missing; exact PyTorch agreement`
6. `test/deepiod_neural_classifier_test.dart: DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (Model C-Mobile 4-Sensor): Strict failure if fixtures missing; exact PyTorch agreement`
7. `test/deepiod_neural_classifier_test.dart: DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (Retrained Candidate Model C-Mobile): Strict failure if fixtures missing; genuine PyTorch-Dart VM agreement`
8. `test/gnss_correction_dataset_benchmark_test.dart: Aetron P02 GNSS Correction Full Ablation Benchmark Suite (6 Pipelines x 4 Datasets) DATASET 2: Authentic 7 Smartphone Sessions (595 Raw Fixes) - 6-Pipeline Ablation Matrix`
9. `test/gnss_correction_dataset_benchmark_test.dart: Aetron P02 GNSS Correction Full Ablation Benchmark Suite (6 Pipelines x 4 Datasets) DATASET 3: Historical Extended Cycling Dataset (10,779 Raw Fixes) - 6-Pipeline Ablation Matrix`
10. `test/inspect_backups_test.dart: Inspect all iOS device Isar backup files using real Isar engine`
11. `test/inspect_live_iphone_test.dart: Inspect live iPhone default.isar contents`
12. `test/iod_cap_alstm_parity_test.dart: CAP-ALSTM Python-Dart Exact Inference Parity Parity <= 1e-5 for cap_alstm_3ch_ios_lightfree_w12_wbce (500 held-out CIOD windows)`
13. `test/iod_cap_alstm_parity_test.dart: CAP-ALSTM Python-Dart Exact Inference Parity Parity <= 1e-5 for cap_alstm_4ch_mobile_w12_wbce (500 held-out CIOD windows)`
14. `test/iod_cap_alstm_parity_test.dart: CAP-ALSTM Python-Dart Exact Inference Parity Parity <= 1e-5 for cap_alstm_6ch_android_motionfree_w12_wbce (500 held-out CIOD windows)`
15. `test/iod_cap_alstm_parity_test.dart: CAP-ALSTM Python-Dart Exact Inference Parity Parity <= 1e-5 for cap_alstm_7ch_nosound_w12_wbce (500 held-out CIOD windows)`
16. `test/iod_cap_alstm_parity_test.dart: CapAlstmIodClassifier Safety & Integration Abstains on missing Light and resets on >2.5s timestamp gap`
17. `test/isar_device_verification_test.dart: Verify newly initialized phone database schema and write/read capability`
18. `test/p01_input_quality_benchmark_test.dart: Aetron P01 GPS Input Quality Benchmark & Comparative Research Suite BENCH-02: Authentic 7-Session Field Recording Dataset Replay & Provenance Audit`
19. `test/p01_input_quality_benchmark_test.dart: Aetron P01 GPS Input Quality Benchmark & Comparative Research Suite BENCH-03: Historical Large-Scale Dataset Replay (61.98 km Raw vs 56.08 km Clean Audit)`
20. `test/p02_aekf_four_pipeline_benchmark_test.dart: Aetron P02 — Research-Driven AEKF Four-Pipeline Benchmark Suite BENCH-FIELD: 4-Pipeline Evaluation on Authentic Smartphone Dataset (595 Raw Fixes)`
21. `test/step_counting_and_cadence_benchmark_test.dart: Aetron Step Counting & Cadence Public Dataset Benchmark (PedEval) 1. Verify PedEval Dataset integrity (30 subjects, 90 sessions)`
22. `test/step_counting_and_cadence_benchmark_test.dart: Aetron Step Counting & Cadence Public Dataset Benchmark (PedEval) 2. Conservation of Step Totals across all 90 sessions (0 drift)`
23. `test/step_counting_and_cadence_benchmark_test.dart: Aetron Step Counting & Cadence Public Dataset Benchmark (PedEval) 3. Cadence MAE & RMSE evaluation against video ground truth (6s window)`
24. `test/trajectory_preprocessing_dataset_benchmark_test.dart: Aetron Trajectory Preprocessing Dataset Benchmark Suite BENCH-02: Authentic Aetron 7-Session Field Recording Dataset Benchmark`
25. `test/trajectory_preprocessing_dataset_benchmark_test.dart: Aetron Trajectory Preprocessing Dataset Benchmark Suite BENCH-03: Historical Large-Scale Field Dataset Benchmark (10,779 Raw Fixes)`
26. `test/trajectory_reconstruction_benchmark_test.dart: Aetron P03 Trajectory Reconstruction Benchmark Suite BENCHMARK 2: Authentic 7 Smartphone Sessions (595 Raw Fixes)`
27. `test/trajectory_reconstruction_benchmark_test.dart: Aetron P03 Trajectory Reconstruction Benchmark Suite BENCHMARK 3: Historical Cycling Dataset (10,779 Raw Fixes across 7 Sessions)`

## Isolated backend

Docker 29.8.2; CLI 2.121.0. Local project `aetron-e2e-final-rc-20261208`, API 127.0.0.1:57321, DB port 57322. Forty of forty migration versions present. Eight of eight SQL files passed via `docker exec -i supabase_db_aetron-e2e-final-rc-20261208 psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres < FILE`. Standalone raw metadata before/after SQL assertions passed. Deno full test 231/231. From backend: `python3 tests/prepare_http_qa.py .aetron-e2e-final-rc-20261208 --port-prefix 573` (fresh directory only), then `python3 tests/backend_http_e2e.py .aetron-e2e-final-rc-20261208`. Authenticated HTTP harness passed all checks, including signed worker and replay, GPS retries, ownership, recovery and preserved measurements. No live AI/email calls.

Dedicated REST harness `integration_authenticated_rest_qa.py` used PG `supabase_db_aetron-e2e-final-rc-20261208`, DB `aetron_worker4_final_rc_20261208`, REST_SOURCE `supabase_rest_aetron-e2e-final-rc-20261208`, REST_TEMP `aetron-final-rc-isolated-rest-20261208`, `--custody-script backend/tests/raw_tracking_http_custody_test.py`. Initial pg_dump --schema-only | psql -U postgres clone failed `must be able to SET ROLE supabase_admin`; retry as supabase_admin failed `can only create extension in database postgres` for pg_cron. Recreated only the test clone, using supabase_admin and pg_dump --exclude-extension=pg_cron --exclude-schema=cron --no-publications --no-subscriptions. All REST checks then passed: 1682 synthetic observations, 1675 exact identities, no duplicate insertion, first-write metadata, RLS, revision and nonce, late-evidence credit suspension, stale worker rejection and trusted RPC authorization. The 1002 JSON identity formatting differences are diagnostics; persisted ordinal verification passed. The original private workout archive was not read. Full migration ledger including cron tested separately in the primary local DB.

## Field APK

`170fb6a0c5c1c650c7ab043749f444518cbaa75b` source commit, git archive SHA256 `bcaa244425011a5e89978a52d511f6a4664c764d8385c16f95a7a3d592de78e4`. APK `build/field-rc/aetron-field-rc-170fb6a0-arm64.apk`, 106762071 bytes, SHA256 `e1ff72d220be7b469bf2fdf34abb8dfdf5283ecea2196ce3de718977c9c4d5a8`. AAPT verified `com.aetron.app.fieldrc`, Aetron Field RC label, separate callback. Production variants disabled under field environment flag. Flutter debug build with AETRON_FIELD_TEST_BUILD=true, FLOWFIT_FIELD_BENCHMARK=true, FLOWFIT_DEBUG_LOCATION=false, FLOWFIT_DEBUG_MOCK_PLAYBACK=false, FLOWFIT_DEBUG_BYPASS_AUTH=false, AETRON_ANDROID_FIELD_IDENTITY=true, revision/fingerprint pins and local anon key, SUPABASE_URL=http://127.0.0.1:57321. Separate Android storage sandbox, Isar directory, SQLite filename and session key. No production identity or data accessed. Installed and launched on emulator-5580 after adb reverse tcp:57321 tcp:57321; startup log confirms Supabase, local DB, notifications and runApp. Future AGP/Kotlin support warnings only. Isolated stack remains available locally; USB Android can use adb reverse. No physical-device recording or login acceptance claimed. Local HTTP worker checks used temporary Deno processes; QA stack excludes Edge Runtime and unattended dispatcher is not configured. GO controlled acquisition/smoke; NO-GO full physical acceptance or unattended field processing; NO-GO production.

## Cleanup

Live counts 21→13 local branches, 13→13 remote branches (excluding origin/HEAD), 24→15 worktrees, 7→7 stashes. Initial live counts differ from older inventory. Removed only clean ancestor worktrees with no ignored data or confirmed Flutter-generated test caches. Archived exact tips before non-force removal. Eight merged local branches deleted using git branch -d; no remote deletions, stash drops or history rewrite. Ignored Deno lock saved at refs/archive/final-rc-20261208/artifacts/eligibility-credit-integrity-deno-lock. Packed size 793.50→793.84 MiB; history preserved, not pruned.

### Removed worktrees
- `tree` (cos/worktrees/63e36d19b9a64381871b8c1fa29b4013/worker-7): `a9ebd4585d897dc472b22d653b1a0ef4747dbda4` → `refs/archive/final-rc-20261208/worktrees/cos/worktrees/63e36d19b9a64381871b8c1fa29b4013/worker-7`
- `tree` (cos/worktrees/6f07802637374a2ea815f0898af0fb9c/worker-5): `c63093cc7d3428b6d4ccc75b543636fe51c08169` → `refs/archive/final-rc-20261208/worktrees/cos/worktrees/6f07802637374a2ea815f0898af0fb9c/worker-5`
- `tree` (cos/worktrees/cb213e4d610c4d138d0e1f12364453a2/worker-1): `370a4314b3777a935c1b6b8cf5cbb1a72cd3c026` → `refs/archive/final-rc-20261208/worktrees/cos/worktrees/cb213e4d610c4d138d0e1f12364453a2/worker-1`
- `eligibility-credit-integrity` (fix/workout-eligibility-credit-integrity): `27f278bbf8dc514f1e6561b824e97ab2fe681c08` → `refs/archive/final-rc-20261208/worktrees/fix/workout-eligibility-credit-integrity`
- `raw-gps-legacy-upgrade` (detached): `d46d568f1280ce3f021b390c899f7faf1be6691c` → `refs/archive/final-rc-20261208/worktrees/detached/raw-gps-legacy-upgrade`
- `raw-gps-sync` (feat/raw-gps-sync): `b142e15bac44099ae8a3ead27965aa4b85ef9e94` → `refs/archive/final-rc-20261208/worktrees/feat/raw-gps-sync`
- `raw-gps-sync-baseline` (detached): `370a4314b3777a935c1b6b8cf5cbb1a72cd3c026` → `refs/archive/final-rc-20261208/worktrees/detached/raw-gps-sync-baseline`
- `raw-gps-sync-eligibility-integration` (integration/raw-gps-sync-eligibility): `a9ebd4585d897dc472b22d653b1a0ef4747dbda4` → `refs/archive/final-rc-20261208/worktrees/integration/raw-gps-sync-eligibility`
- `workout-eligibility` (feat/workout-eligibility): `02476863d4460bd022255d0b105504e2a5751908` → `refs/archive/final-rc-20261208/worktrees/feat/workout-eligibility`

### Removed local branches
- `cos/worktrees/63e36d19b9a64381871b8c1fa29b4013/worker-7`: `a9ebd4585d897dc472b22d653b1a0ef4747dbda4` → `refs/archive/final-rc-20261208/branches/cos/worktrees/63e36d19b9a64381871b8c1fa29b4013/worker-7`
- `cos/worktrees/6f07802637374a2ea815f0898af0fb9c/worker-5`: `c63093cc7d3428b6d4ccc75b543636fe51c08169` → `refs/archive/final-rc-20261208/branches/cos/worktrees/6f07802637374a2ea815f0898af0fb9c/worker-5`
- `cos/worktrees/cb213e4d610c4d138d0e1f12364453a2/worker-1`: `370a4314b3777a935c1b6b8cf5cbb1a72cd3c026` → `refs/archive/final-rc-20261208/branches/cos/worktrees/cb213e4d610c4d138d0e1f12364453a2/worker-1`
- `cos/worktrees/cb213e4d610c4d138d0e1f12364453a2/worker-2`: `370a4314b3777a935c1b6b8cf5cbb1a72cd3c026` → `refs/archive/final-rc-20261208/branches/cos/worktrees/cb213e4d610c4d138d0e1f12364453a2/worker-2`
- `feat/raw-gps-sync`: `b142e15bac44099ae8a3ead27965aa4b85ef9e94` → `refs/archive/final-rc-20261208/branches/feat/raw-gps-sync`
- `feat/workout-eligibility`: `02476863d4460bd022255d0b105504e2a5751908` → `refs/archive/final-rc-20261208/branches/feat/workout-eligibility`
- `fix/workout-eligibility-credit-integrity`: `27f278bbf8dc514f1e6561b824e97ab2fe681c08` → `refs/archive/final-rc-20261208/branches/fix/workout-eligibility-credit-integrity`
- `integration/raw-gps-sync-eligibility`: `a9ebd4585d897dc472b22d653b1a0ef4747dbda4` → `refs/archive/final-rc-20261208/branches/integration/raw-gps-sync-eligibility`

### Inspected stashes (original list retained)
- `stash@{0}`: 381 changed paths, `4acc63bb5c10fe69c6fd7d9c7cff4ee4211ad286` → `refs/archive/final-rc-20261208/stashes/0`
- `stash@{1}`: 1072 changed paths, `5f74c41409d259bddf005d9cbd6351c325ff2f6a` → `refs/archive/final-rc-20261208/stashes/1`
- `stash@{2}`: 33 changed paths, `81f4bdbbda1865da6b0e8a9014b5d50c9f2493f8` → `refs/archive/final-rc-20261208/stashes/2`
- `stash@{3}`: 1 changed paths, `7e362cbfc14719e1fc5c07a1c0ba76f6d39852f7` → `refs/archive/final-rc-20261208/stashes/3`
- `stash@{4}`: 73 changed paths, `08bb66e936e9886567e3bc850867458b0df054ed` → `refs/archive/final-rc-20261208/stashes/4`
- `stash@{5}`: 1 changed paths, `248cef85002d406f7c73b09b411185a0151c012d` → `refs/archive/final-rc-20261208/stashes/5`
- `stash@{6}`: 2 changed paths, `1889d8c0e3a819b590f125e931dcc8732dfeda2e` → `refs/archive/final-rc-20261208/stashes/6`

All 24 commit archival refs verified exactly; deleted tips remain ancestors of integration HEAD. Research HEAD 370a4314b3777a935c1b6b8cf5cbb1a72cd3c026 remains 25 commits ahead of remote. Binary tracked and index diff hashes identical; 19 modified files and untracked research test hash unchanged; all other untracked owner file hashes unchanged. Research status differs only by the nine removed nested worktree directory entries. No research reset/stash/merge. Route first patch equivalent; second patch ID differs after cherry-pick, but all 19 affected files match except added eligibility notices in Details and Summary. Route worktree/branch retained for ignored APKs and Supabase metadata; raw remediation retained for ignored Supabase metadata. Dirty/nonancestor worker worktrees, thesis detached evidence, main/dev and all unique references retained. Seven stashes preserved with archive refs because unique research/experimental material is not proved redundant.

Production hold remains unchanged: mobile_schema_preflight.sh exits 1 as intended. No production mutation, merge, deployment or original app/private archive access. Physical acceptance, missing research inputs, automated field dispatcher and hosted worker/schema compatibility remain unresolved. This documentation commit does not alter the pinned APK runtime source.
