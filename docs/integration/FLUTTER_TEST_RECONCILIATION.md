# Full Flutter regression: exact test identity reconciliation

Source baseline: `f46b4b108f959c2d564caa05ee1b261fa0780a61`; final verified candidate at comparison: `b6ce28603d2966ebcc1d065457b772c3f76e1cad`.
Flutter 3.47.1 / Dart 3.13.1 on the same macOS host, using the same cached dependencies. Baseline source was extracted with `git archive` into an ignored, isolated directory and ran `flutter pub get --offline`. Original database/field artifacts were not copied into it.

## Execution commands and evidence

| Case | Command | Pass | Fail | Skip | Total |
| --- | --- | ---: | ---: | ---: | ---: |
| Prior f46b4b10 reported full run (original private fixtures) | `flutter test --no-pub --reporter json` | 1480 | 2 | 25 | 1507 |
| f46b4b10 isolated archive rerun (private fixtures absent) | `flutter test --no-pub --reporter json` | 1454 | 28 | 25 | 1507 |
| b6ce2860 full equivalent rerun | `flutter test --no-pub --reporter json` | 1490 | 2 | 25 | 1517 |
| b6ce2860 CI filtered run | `flutter test --no-pub --reporter json --exclude-tags external-data` | 1463 | 0 | 6 | 1469 |

No test renames, removals, or assertion weakening were observed by (relative test file, full test name) comparison; modification to the existing async test fixture preserves its identity and assertions.

## Reconciliation of the apparent 38-test reduction

The reported baseline 1507 and filtered candidate 1469 differ by 38, because 10 test identities were **added** and 48 existing/default candidate identities were **excluded by tag**: `1507 + 10 - 48 = 1469`. None was deleted. The 48 include 27 otherwise successful, 19 skipped and 2 missing-original-database test cases. Filtering hides those two failures but does not resolve their evidence requirement.

The prior 1480/2/25 baseline is substantiated by the earlier `COMPREHENSIVE_PRE_INSTALLATION_AUDIT.md`. In the fresh Git archive rerun, private untracked fixtures were absent, producing additional fixture-related failures; those are not interpreted as production regressions or silently replaced. The final full rerun retains the original two failures (`inspect_backups_test.dart` and `inspect_live_iphone_test.dart`). An earlier field Isar verification used a legitimate copied device DB, which is not redistributed with a clean Git archive.

### Added test identities (10)

| Test identity | Status |
| --- | --- |
| `test/notification_navigation_test.dart` — activity notification opens the activity tab | success |
| `test/notification_navigation_test.dart` — analytics notification opens the analytics tab | success |
| `test/notification_navigation_test.dart` — empty and unknown payloads have no route | success |
| `test/notification_navigation_test.dart` — goal and OS settings notifications preserve their screens | success |
| `test/notification_navigation_test.dart` — navigation before Navigator attachment remains a no-op | success |
| `test/profile_provider_composition_test.dart` — profile datasource uses the injected authenticated backend client | success |
| `test/workout_ai_insight_json_contract_test.dart` — AI insight accepts decoded JSON usedSignals as typed string signals | success |
| `test/workout_ai_insight_json_contract_test.dart` — AI insight accepts decoded JSON used_signals as typed string signals | success |
| `test/workout_ai_insight_json_contract_test.dart` — missing signal list remains empty | success |
| `test/workout_ai_provider_composition_test.dart` — AI repository sends insights through the injected authenticated client | success |

### Removed or renamed identities (0)

None.

### Excluded by external-data filter (48)

| Test identity | Status |
| --- | --- |
| `test/brajdic_harle_paper_benchmark_test.dart` — Brajdic–Harle on labeled stationary phone shaking | skip |
| `test/brajdic_harle_paper_benchmark_test.dart` — Brajdic–Harle published traces and parameters versus Aetron step counting | skip |
| `test/brajdic_harle_paper_benchmark_test.dart` — same Brajdic–Harle WPD parameters on independent Oxford traces | skip |
| `test/deepiod_neural_classifier_test.dart` — DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (AMV Neural Consensus): Strict PyTorch agreement across 500 samples | success |
| `test/deepiod_neural_classifier_test.dart` — DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (HAR-PMD External Benchmark): Strict failure if fixtures missing; exact PyTorch agreement on natural smartphone sensor recordings | success |
| `test/deepiod_neural_classifier_test.dart` — DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (Model A 8-Sensor CNN-LSTM): Strict failure if fixtures missing; exact PyTorch agreement | success |
| `test/deepiod_neural_classifier_test.dart` — DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (Model B 8-Sensor CNN-MHA): Strict failure if fixtures missing; exact PyTorch agreement | success |
| `test/deepiod_neural_classifier_test.dart` — DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (Model C 8-Sensor): Strict failure if fixtures missing; exact PyTorch agreement | success |
| `test/deepiod_neural_classifier_test.dart` — DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (Model C-Mobile 4-Sensor): Strict failure if fixtures missing; exact PyTorch agreement | success |
| `test/deepiod_neural_classifier_test.dart` — DeepIOD Neural Classifier Tests (Sensors 2024 Reproduction) Parity Verification (Retrained Candidate Model C-Mobile): Strict failure if fixtures missing; genuine PyTorch-Dart VM agreement | success |
| `test/fritsch_carlson_paper_benchmark_test.dart` — TU Wien cycling shared masked epochs versus Fritsch–Carlson | skip |
| `test/fritsch_carlson_paper_benchmark_test.dart` — TU Wien walking shared masked epochs versus Fritsch–Carlson | skip |
| `test/gnss_correction_dataset_benchmark_test.dart` — Aetron P02 GNSS Correction Full Ablation Benchmark Suite (6 Pipelines x 4 Datasets) DATASET 2: Authentic 7 Smartphone Sessions (595 Raw Fixes) - 6-Pipeline Ablation Matrix | success |
| `test/gnss_correction_dataset_benchmark_test.dart` — Aetron P02 GNSS Correction Full Ablation Benchmark Suite (6 Pipelines x 4 Datasets) DATASET 3: Historical Extended Cycling Dataset (10,779 Raw Fixes) - 6-Pipeline Ablation Matrix | success |
| `test/gps_paired_field_replay_test.dart` — Aetron Step 2 Paired Replay Verification Local Dataset Replay on 7 Real Field GPS Sessions (When exports CSV is present) | success |
| `test/inspect_backups_test.dart` — Inspect all iOS device Isar backup files using real Isar engine | failure |
| `test/inspect_live_iphone_test.dart` — Inspect live iPhone default.isar contents | failure |
| `test/iod_cap_alstm_parity_test.dart` — CAP-ALSTM Python-Dart Exact Inference Parity Parity <= 1e-5 for cap_alstm_3ch_ios_lightfree_w12_wbce (500 held-out CIOD windows) | success |
| `test/iod_cap_alstm_parity_test.dart` — CAP-ALSTM Python-Dart Exact Inference Parity Parity <= 1e-5 for cap_alstm_4ch_mobile_w12_wbce (500 held-out CIOD windows) | success |
| `test/iod_cap_alstm_parity_test.dart` — CAP-ALSTM Python-Dart Exact Inference Parity Parity <= 1e-5 for cap_alstm_6ch_android_motionfree_w12_wbce (500 held-out CIOD windows) | success |
| `test/iod_cap_alstm_parity_test.dart` — CAP-ALSTM Python-Dart Exact Inference Parity Parity <= 1e-5 for cap_alstm_7ch_nosound_w12_wbce (500 held-out CIOD windows) | success |
| `test/iod_cap_alstm_parity_test.dart` — CapAlstmIodClassifier Safety & Integration Abstains on missing Light and resets on >2.5s timestamp gap | success |
| `test/iod_cross_platform_public_benchmark_test.dart` — Public IOD metrics include warm-up abstentions in recall and accuracy | success |
| `test/iod_cross_platform_public_benchmark_test.dart` — Public IOD replay on advio | skip |
| `test/iod_cross_platform_public_benchmark_test.dart` — Public IOD replay on ciod | skip |
| `test/iod_cross_platform_public_benchmark_test.dart` — Public IOD replay on har_pmd | skip |
| `test/iphone_raw_sync_audit_test.dart` — Compare physical recording GPS sample identities | skip |
| `test/iphone_snapshot_reconciliation_test.dart` — Inspect copied iPhone Isar and reconcile stale cloud sessions | skip |
| `test/isar_device_verification_test.dart` — Verify newly initialized phone database schema and write/read capability | success |
| `test/oxford_hapt_held_out_benchmark_test.dart` — Oxford step variants on HAPT held-out stationary activities | skip |
| `test/oxford_reference_step_detector_test.dart` — matches the original Oxford Java implementation on every author trace | skip |
| `test/oxford_reference_step_detector_test.dart` — real walking adapter on all 12 Oxford phone-validation recordings | skip |
| `test/p01_input_quality_benchmark_test.dart` — Aetron P01 GPS Input Quality Benchmark & Comparative Research Suite BENCH-02: Authentic 7-Session Field Recording Dataset Replay & Provenance Audit | success |
| `test/p01_input_quality_benchmark_test.dart` — Aetron P01 GPS Input Quality Benchmark & Comparative Research Suite BENCH-03: Historical Large-Scale Dataset Replay (61.98 km Raw vs 56.08 km Clean Audit) | success |
| `test/p02_aekf_four_pipeline_benchmark_test.dart` — Aetron P02 — Research-Driven AEKF Four-Pipeline Benchmark Suite BENCH-FIELD: 4-Pipeline Evaluation on Authentic Smartphone Dataset (595 Raw Fixes) | success |
| `test/polyline_local_cache_public_benchmark_test.dart` — local cache codec on public GPS replay output | skip |
| `test/renaudin_uliss_benchmark_test.dart` — Renaudin cadence and Aetron indoor step length against ULISS stride labels | skip |
| `test/staga_published_stop_benchmark_test.dart` — Published and causal stop detection on held-out STAGA | skip |
| `test/step_counting_and_cadence_benchmark_test.dart` — Aetron Step Counting & Cadence Public Dataset Benchmark (PedEval) 1. Verify PedEval Dataset integrity (30 subjects, 90 sessions) | success |
| `test/step_counting_and_cadence_benchmark_test.dart` — Aetron Step Counting & Cadence Public Dataset Benchmark (PedEval) 2. Conservation of Step Totals across all 90 sessions (0 drift) | success |
| `test/step_counting_and_cadence_benchmark_test.dart` — Aetron Step Counting & Cadence Public Dataset Benchmark (PedEval) 3. Cadence MAE & RMSE evaluation against video ground truth (6s window) | success |
| `test/trajectory_preprocessing_dataset_benchmark_test.dart` — Aetron Trajectory Preprocessing Dataset Benchmark Suite BENCH-02: Authentic Aetron 7-Session Field Recording Dataset Benchmark | success |
| `test/trajectory_preprocessing_dataset_benchmark_test.dart` — Aetron Trajectory Preprocessing Dataset Benchmark Suite BENCH-03: Historical Large-Scale Field Dataset Benchmark (10,779 Raw Fixes) | success |
| `test/trajectory_reconstruction_benchmark_test.dart` — Aetron P03 Trajectory Reconstruction Benchmark Suite BENCHMARK 2: Authentic 7 Smartphone Sessions (595 Raw Fixes) | success |
| `test/trajectory_reconstruction_benchmark_test.dart` — Aetron P03 Trajectory Reconstruction Benchmark Suite BENCHMARK 3: Historical Cycling Dataset (10,779 Raw Fixes across 7 Sessions) | success |
| `test/uliss_pdr_outage_benchmark_test.dart` — ULISS masked GNSS gaps use handheld acceleration and independent foot trajectory | skip |
| `test/xu_published_step_benchmark_test.dart` — Xu Sections 2–3 on all 25 constrained author traces | skip |
| `test/xu_published_step_benchmark_test.dart` — Xu Sections 2–3 on all 25 unconstrained author traces | skip |

### Skipped in default full suite (25)

| Test identity | Status |
| --- | --- |
| `test/brajdic_harle_paper_benchmark_test.dart` — Brajdic–Harle on labeled stationary phone shaking | skip |
| `test/brajdic_harle_paper_benchmark_test.dart` — Brajdic–Harle published traces and parameters versus Aetron step counting | skip |
| `test/brajdic_harle_paper_benchmark_test.dart` — same Brajdic–Harle WPD parameters on independent Oxford traces | skip |
| `test/fritsch_carlson_paper_benchmark_test.dart` — TU Wien cycling shared masked epochs versus Fritsch–Carlson | skip |
| `test/fritsch_carlson_paper_benchmark_test.dart` — TU Wien walking shared masked epochs versus Fritsch–Carlson | skip |
| `test/iod_ciod_live_input_benchmark_test.dart` — CIOD original labels: legacy DeepIOD adaptations and live input gate | skip |
| `test/iod_cross_platform_public_benchmark_test.dart` — Public IOD replay on advio | skip |
| `test/iod_cross_platform_public_benchmark_test.dart` — Public IOD replay on ciod | skip |
| `test/iod_cross_platform_public_benchmark_test.dart` — Public IOD replay on har_pmd | skip |
| `test/iod_workout_integration_test.dart` — CIOD source labels replay through live classifier and workout hint policy | skip |
| `test/iphone_raw_sync_audit_test.dart` — Compare physical recording GPS sample identities | skip |
| `test/iphone_snapshot_reconciliation_test.dart` — Inspect copied iPhone Isar and reconcile stale cloud sessions | skip |
| `test/oxford_hapt_held_out_benchmark_test.dart` — Oxford step variants on HAPT held-out stationary activities | skip |
| `test/oxford_reference_step_detector_test.dart` — matches the original Oxford Java implementation on every author trace | skip |
| `test/oxford_reference_step_detector_test.dart` — real walking adapter on all 12 Oxford phone-validation recordings | skip |
| `test/polyline_local_cache_public_benchmark_test.dart` — local cache codec on public GPS replay output | skip |
| `test/renaudin_uliss_benchmark_test.dart` — Renaudin cadence and Aetron indoor step length against ULISS stride labels | skip |
| `test/research/v2_locomotion/walking_oak_replay_test.dart` — Replay matched ShakeUnlock and CiTIUS through the actual Walking detector and adapter | skip |
| `test/staga_published_stop_benchmark_test.dart` — Published and causal stop detection on held-out STAGA | skip |
| `test/uliss_pdr_outage_benchmark_test.dart` — ULISS masked GNSS gaps use handheld acceleration and independent foot trajectory | skip |
| `test/widget_test.dart` — App widget can be constructed | skip |
| `test/xu_published_step_benchmark_test.dart` — Xu Sections 2–3 on all 25 constrained author traces | skip |
| `test/xu_published_step_benchmark_test.dart` — Xu Sections 2–3 on all 25 unconstrained author traces | skip |
| `test/xu_streaming_g04_contract_test.dart` — duplicate, reset, gap and terminal frontier preserve capture order | skip |
| `test/xu_streaming_g04_contract_test.dart` — paired seed-42 stationary control reports counts and demands zero fixed emissions | skip |

### Still skipped in filtered suite (6)

| Test identity | Status |
| --- | --- |
| `test/iod_ciod_live_input_benchmark_test.dart` — CIOD original labels: legacy DeepIOD adaptations and live input gate | skip |
| `test/iod_workout_integration_test.dart` — CIOD source labels replay through live classifier and workout hint policy | skip |
| `test/research/v2_locomotion/walking_oak_replay_test.dart` — Replay matched ShakeUnlock and CiTIUS through the actual Walking detector and adapter | skip |
| `test/widget_test.dart` — App widget can be constructed | skip |
| `test/xu_streaming_g04_contract_test.dart` — duplicate, reset, gap and terminal frontier preserve capture order | skip |
| `test/xu_streaming_g04_contract_test.dart` — paired seed-42 stationary control reports counts and demands zero fixed emissions | skip |

## Reproducibility and limits

The comparison parses `suite`, `testStart` and non-hidden `testDone` events from Flutter's JSON test protocol. It does not compare only test-file counts. Private source logs are kept in ignored `build/architecture-audit/reconciliation/`. Physical device sensor accuracy and the two unavailable original database assertions remain NOT VERIFIED.
