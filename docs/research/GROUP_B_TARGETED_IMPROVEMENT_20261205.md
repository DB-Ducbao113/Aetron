# Group B targeted improvement register

Owner-authorized scope dated 2026-12-05 covers WP-07 Walking steps, WP-09 false-motion suppression and unsupported WP-10 observation-window policies. Group A is closed at executable `5ce3e84`, with Round 1 integrated evidence at `d95f3ab` and Round 2 screening at `99f66da`. The selection history uses the existing sixteen WP/function rows. [Selection history](INITIAL_ALGORITHM_SELECTION.md#owner-selection-closure-and-round-history--2026-12-05)

## Protocol and decision scope

Prioritize G08 sitting 77/290 positive trials with 986 false steps and standing 78/290 with 976 false steps. Diagnose detector, adapter and Record responsibilities before considering a replacement. Reuse the A1 comparison, T7b screens, WP-07 full/split reproduction, WP-10 cadence comparison and Round 1 integrated Benchmark 1A. The new experiment asks which source stages admit nuisance signals and whether accepted frequencies distinguish them from genuine Walking. Its population is all 799 exposed Walking trials in OxfordWPD, Cambridge, PedEval and ShakeUnlock. It uses the existing archive and reference hashes, with no outcome-based exclusions. [A1 evidence](wp0709_a1_motion_evaluation_20261205.json) · [T7b screen](wp0709_candidate_screen_20261205.json) · [WP-07 reproduction](wp07_method_selection_receipt.json) · [WP-10 evidence](wp10_method_selection_receipt.json)

Eligible adoption needs source-complete procedures at their published operating point, compatible available inputs, causal delivery and permitted artifact use. Compare matched counts, nuisance trials/steps, genuine Walking retention, step MAE, cadence error/support and distance availability. Verify component behavior before integration, then run affected integration/regression checks and affected Benchmark 1A. A materially changed configuration triggers one full integrated Benchmark 1A. The owner authorizes retaining the current method when evidence supplies no suitable improvement. The historical A1 target of ≤24/290 nuisance-positive trials is retained in its receipt as history. This pass uses the specific failure and trade-offs to make its decision, with no new numerical target or fitting.

WP-08 Native Running, WP-10 native cadence/count-time arithmetic, WP-11 Pratama Eq. 3/native distance and WP-14 exclusive source ownership retain their verified scopes. No new cadence estimator may claim native scalar equivalence from IMU data, and no motion cue may retroactively suppress an indivisible step batch without matching its observation support. [Scoped contracts](GROUP_B_COMPONENT_LOCK_20261205.md) · [Shared motion dependency](SC_A4_SHARED_MOTION_DEPENDENCY_20261205.md)

## Failure mechanisms

Forest normalizes acceleration magnitude and resamples XYZ to 10 Hz. Within each chunk, ≥0.3 g peak-to-peak amplitude admits one-second epochs, CWT/peak rules admit 1.4–2.3 Hz oscillations, and continuity requires three seconds. Periodic phone handling can satisfy all three tests without body displacement. Both nuisance postures occupy every one of the 19 accepted frequency bins also observed in genuine Walking. A frequency-bin veto would also remove observed genuine Walking epochs. These observations supply no published rule for separating the outcomes. The source continuity tolerance is 20 bins while the eligible band spans 18 bin intervals, so its frequency-tolerance limb adds no discrimination between two already eligible peaks. Temporal continuity still removes isolated epochs. Source parameters retain their original values. [Pinned author code](https://github.com/onnela-lab/forest/blob/45fb41038bd46c25d9e6a4442aa74fa03b501317/src/forest/oak/base.py) · [New stage receipt](group_b_targeted_diagnosis_20261205.json)

| Cohort | Trials | One-second epochs | Amplitude-admitted | Spectral-admitted | Continuity-admitted |
|---|---:|---:|---:|---:|---:|
| Sitting shake | 290 | 7,025 | 3,395 | 954 | 667 |
| Standing shake | 290 | 6,028 | 3,431 | 972 | 666 |
| OxfordWPD Walking | 12 | 2,411 | 2,353 | 2,195 | 2,155 |
| Cambridge Walking | 117 | 5,345 | 4,967 | 4,063 | 3,771 |
| PedEval Walking | 90 | 63,410 | 32,116 | 29,347 | 27,407 |

This diagnostic executes unmodified author `find_walking` with observation wrappers on whole-clip preprocessing followed by fixed 100-sample chunks. It retains the first sample at each duplicate capture timestamp, matching the live adapter. Duplicate samples total 3 in Oxford, 2,390 in sitting and 2,363 in standing. Source stages are checked for contained epoch support. A deterministic 1.8 Hz signal passes, and a quiet signal yields zero. The signal fixture establishes algorithm behavior and carries no human-activity ground truth. The experiment adds stage attribution to prior count comparisons. It applies no runtime override and makes no new original-cohort reproduction claim.

The current 10 s partition can break genuine walking across chunk boundaries. Earlier author full-bout processing improves genuine Walking count MAE but increases standing-shake false steps from 1,312 to 1,532 in the P0 comparison. Earlier adapter gap resets/flush reduce standing steps to 1,208, and the integrated lifecycle retains 976. The new source-stage diagnostic also retains nuisance before these boundaries. Restoring arbitrary-length offline context therefore supplies no immediate G08 solution. Source and integrated totals have different lifecycle and rounding support. [Existing full/split and adapter comparison](WP07_METHOD_SELECTION.md) · [A1 cascade](wp0709_a1_motion_evaluation_20261205.json)

Record's Walking stationary-GNSS suppression requires independently supported GNSS coverage of the batch. ShakeUnlock supplies acceleration without that GNSS evidence, so this suppression cannot resolve these trials. Foreground Apple motion flags have incompatible support for delayed Oak/native batches under the verified SC-A4 boundary. Reusing Oak's pre-CWT quiet observation as a second veto adds no independent nuisance evidence to an epoch that already passed the same amplitude screen. [Adapter](../../lib/core/services/sensor/research_walking_step_sensor_adapter.dart) · [Record admission](../../lib/features/workout/presentation/screens/record/record_providers.dart) · [SC-A4 evidence](SC_A4_SHARED_MOTION_DEPENDENCY_20261205.md)

WP-10's 6 s horizon, 1.5 s warm-up and 4 s timeout directly affect count-only cadence values and coverage. A 10 s Oak batch is an aggregate whose callback arrival cannot recover individual step timing. Oak supplies the final epoch rate through its scalar field. Removing that field and treating a delayed count burst as an instantaneous rate changes the estimand. Native fallback may have counts without any raw IMU. The timeout is evaluated on incoming calculator calls, while stale-stream liveness uses separate receipt-time handling. These distinctions explain the unsupported policy scope and constrain potential replacements. [WP-10 method analysis](WP10_METHOD_SELECTION.md) · [Current calculator](../../lib/core/services/cadence_calculator_service.dart)

## Candidate sources, component evidence and decisions

| Candidate and scope | Source and original operating conditions | Component evidence | Integrated evidence | Decision |
|---|---|---|---|---|
| Forest full-bout processing, WP-07/09 | Straczkiewicz et al., JMIR Cancer 2023, DOI 10.2196/47646. Author `45fb410`, BSD-3-Clause, source parameters unchanged. | Reuse 509-trial full/split reproduction. New 799-trial stage attribution above. | Reuse Round 1 control. Full-bout replacement has no new integrated arm. | Retain causal adapter provisionally. Full-bout nuisance and causal context remain unresolved. |
| Verisense Patterson and Rowlands, WP-07/09 | Reuse Gu 2017 / Patterson 2020 / Rowlands 2022 source cards and original GGIR settings. | Reuse A1 exact-parameter comparison below. No repeated rejected experiment. | NOT RUN for these replacements. | Retain earlier rejection for nuisance/retention trade-offs. |
| Oxford Salvi 2018, WP-07/09 | DOI 10.1109/EMBC.2018.8513319, pinned Java/Dart comparator. | Reuse 12/12 parity and nearly universal shake positives. | NOT RUN as replacement. | Retain comparator role. |
| Robust SmartStep, WP-09 | DOI 10.1109/JSEN.2022.3169621, calibrated 100 Hz six-axis stream and author model. | Reuse 20,745/20,745 demo row parity and unresolved artifact/distribution/input/iOS prerequisites. | NOT RUN. | BLOCKED at the existing prerequisites. |
| Khedr–El-Sheimy / ADI AN-2554, WP-09 | Existing source cards require co-timed inertial/magnetic channels or wrist ADXL367/ADC profile. | Reuse source/input/artifact screening. | NOT RUN. | Retain specific blockers. |
| Native-only Walking, WP-07/09 | Existing CMPedometer platform contract, device-managed inference. | Existing host contracts verify transport and ownership. Acceleration-only archives cannot invoke the native classifier. | Physical nuisance comparison NOT TESTED. | DEVICE_EVIDENCE. No inferred false-motion improvement from platform documentation. |
| Rodríguez et al. 2018, WP-07/09 | Original classifier described below, DOI 10.3390/s18093157. | New original-publication/input screen. Six-axis data and released trained parameters are prerequisites. | NOT RUN. | BLOCKED for this three-axis cohort and current live seam. |
| RRACE, WP-10 | Original spectral method described below, DOI 10.1016/j.pmcj.2013.09.006. | New source/estimand screen. Raw acceleration spectrum does not specify a count-packet window or inactivity rule. | NOT RUN. | DIAGNOSTIC_ONLY for a raw-IMU cadence role. No replacement selected for the count-only policy. |
| Lee, Choi and Lee 2015, WP-07/09 | DOI 10.3390/s151027230, adaptive peak-valley motion detector. | Source §5.5 explicitly leaves static pose-change walking recognition unresolved. Earlier screen retained. | NOT RUN. | No new G08 experiment justified by this source. |

Rodríguez, Casado, Iglesias, Regueiro and Nieto, *Robust Step Counting for Inertial Navigation with Mobile Phones*, Sensors 18(9), 3157 (2018), uses 16 Hz acceleration and 100 Hz gyro, quaternion/EKF attitude, vertical linear acceleration, peak-valley candidates and Bayesian walking recognition. Its SVM features use 2.5 s windows with 0.5 s overlap. Eqs. 2–10 and the trained ensemble determine admission. Table 2 reports GT 13,810, peak-valley 14,744 and complete system 13,803 steps, while the complete-system confusion matrix retains 1,259 false positives. A near-equal aggregate count therefore does not establish nuisance rejection. The paper and author dataset page were searched. A pinned inference artifact with complete trained parameters and distribution terms was not established. The three-axis Aetron cohort lacks gyro. Training a replacement ensemble would exceed the fixed-source procedure of this pass. [Original publication](https://www.mdpi.com/1424-8220/18/9/3157) · [Author dataset page](https://citius.gal/es/research/datasets/walking-recognition-dataset/)

Karuei, Schneider, Stern, Chuang and MacLean, *RRACE: Robust Realtime Algorithm for Cadence Estimation*, Pervasive and Mobile Computing 13, 52–66 (2014), uses acceleration-vector magnitude, irregular-sample Lomb–Scargle/FASPER and its strongest spectral frequency. The source operating point uses a 4 s window, `hifac=0.25`, `ofac=4.0`, and defines latency as half the window. Table 3 reports error ratios of 2.8%, 3.1%, 3.6%, 5.5%, 7.9% and 11.4% for front pocket, bag, arm, belt, back pocket and hand. Those values retain their original conditions. The source supplies no sparse cumulative-counter policy or independent stationary-handling classifier. Borrowing its 4 s value for the current count window would change the method. Original-cohort reproduction was not run after this role screen. The lab-linked staging CSV timed out after 30 s, and the production-path retry timed out with a partial download. These retrieval attempts establish no reproduction result. [Original author-hosted paper](https://www.cs.ubc.ca/labs/spin/sites/default/files/local_pdfs/2014_RRACERobustRealtimeAlgorithmforCadenceEstimation.pdf) · [Author project](https://www.cs.ubc.ca/labs/spin/cadencedetect) · [Author data index](https://www.cs.ubc.ca/labs/spin/data)

Lee, Choi and Lee's *Step Detection Robust against the Dynamics of Smartphones*, Sensors 15(10), 27230–27250 (2015), reports >98.6% average accuracy for its evaluated motion/pose combinations. Section 5.5 identifies stationary pose changes as a source of false step detections and leaves integration with walking recognition to further work. That limitation matches the current target and preserves the earlier screening disposition. [Original publication](https://www.mdpi.com/1424-8220/15/10/27230)

## Matched development evidence reused

| Method and evidence scope | Sitting positive trials / false steps | Standing positive trials / false steps | Oxford step MAE, 12 | Cambridge step MAE, 117 | PedEval step MAE, 90 |
|---|---|---|---:|---:|---:|
| Current integrated `5ce3e84`, Round 1 archive | 77/290 / 986 | 78/290 / 976 | 24.00 | 18.44 | 77.39 |
| Patterson, A1 component | 86/290 / 431 | 83/290 / 513 | 77.83 | 36.97 | 140.48 |
| Rowlands, A1 component | 260/290 / 2,479 | 246/290 / 2,298 | 18.75 | 33.53 | 97.49 |

Patterson reduces total false steps while increasing nuisance-positive trials and losing genuine Walking counts. Rowlands improves Oxford MAE with much larger nuisance and worse Cambridge/PedEval results. These are existing matched-cohort component results alongside the archived integrated control. They supply no integrated replacement score. Their combined functional trade-offs support retaining the current configuration for this bounded pass. [A1 matched evidence](wp0709_a1_motion_evaluation_20261205.json)

| Current integrated cohort | Step-positive trials | Step-count MAE | Cadence MAE and support | Distance availability |
|---|---|---:|---|---|
| OxfordWPD | 12/12 | 24.00 | 19.5846 spm, 2,335/2,335 epochs | 12 unavailable |
| Cambridge | 117/117 | 18.4359 | No matched cadence reference | 117 unavailable |
| PedEval | 90/90 | 77.3889 | No matched cadence reference | 90 unavailable |
| Sitting shake | 77/290 | 3.4000 | No cadence reference | 290 unavailable |
| Standing shake | 78/290 | 3.3655 | No cadence reference | 290 unavailable |

All 219 genuine Walking trials retain positive counts, with undercount still present. Client and worker step totals agree on all 799 trials. These archives supply neither valid owner height/sex nor native distance. Their step distance is 0 m with explicit unavailable provenance, which leaves G08 FAIL visible. With eligible owner profile inputs, false Walking counts could propagate through the verified Pratama equation into distance. This is a WP-07/09 admission limitation. [Verified archive reanalysis](group_b_targeted_diagnosis_20261205.json) · [Round 1 integrated receipt](benchmark_1a_group_a_round1_20261205.json)

WP-10's existing data-enabled component replay was rerun to verify the current window contract against the known batching failure. Oak epoch cadence MAE is 19.8296 spm across 2,347 reference snapshots, while six-second count windows fed by delayed Oak publications give 80.4218 spm. On six Android-counter tracks, matched snapshot rate MAE is 6.5825 spm versus 6.6414 for the current window on the same 1,188 snapshots. These component snapshots differ from the integrated receipt's 2,335-epoch support. Their small Android difference does not establish a causal iPhone observation policy, stationary-zero timing or source availability. The five Xu flat-running count-rate checks reproduce 2.0234 spm MAE at the observer scope. [Existing WP-10 protocol and source distinction](WP10_METHOD_SELECTION.md) · [Existing A3 evidence](wp10_a3_cadence_evaluation_20261205.json)

## Decision and verification

Retain executable `5ce3e84`. This bounded Group B pass selects no runtime replacement. WP-07 remains PARTIALLY_LOCKED with the full-bout partition limitation. WP-09 remains unresolved with G08 FAIL. WP-10 native cadence/count-time arithmetic retains its verified scope, while the 6 s / 1.5 s / 4 s observation rules remain UNSOURCED — interim under Finding 10.02 and the generic legacy burst gate retains Finding 10.03. The remaining prerequisites are a compatible fixed-source nuisance discriminator with matched genuine-Walking support, and an applicable causal policy for sparse counters with zero/absence semantics. Existing native-device efficacy questions remain Benchmark 2 evidence gaps. These limitations define future work without an additional open-ended round in this pass.

The new Python stage diagnosis passed all ten source/archive/witness checks across 799 trials. Protected-scope Flutter contracts passed 29/29. Adapter/stationary/cadence regression passed 31 tests with two external-data skips, then the data-enabled WP-10 invocation passed 14/14 including both skipped evaluations. The first diagnostic attempts exposed a mixed archive schema and duplicate capture times. The runner now selects by the canonical ID prefix and explicitly preserves the first duplicate sample. Its source summation uses NumPy as in the pinned reference replay. Python compilation and diff checks passed. Independent read-only review approved the bounded checkpoint after a separate final 799-trial replay matched the receipt exactly and 27 additional wrapper fixtures matched the unwrapped author outputs. The review verified source-publication claims and inspected the Flutter logs.

No runtime file changed in this pass. Affected and full integrated Benchmark 1A were therefore not rerun. Integrated figures above reuse the hash-verified Round 1 archive. Benchmark 1B remains SEALED with zero protected payloads opened. Benchmark 2 remains NOT TESTED. Final system freeze, merge to `main` and production deployment remain outside this checkpoint.

Reproduce the new stage experiment with Python 3.11, NumPy 1.26.4, SciPy 1.13.1, pandas 2.2.3 and ssqueezepy 0.6.6, using a clean Forest checkout at the pin above and the retained Round 1 full archive. The receipt carries aggregate stages and metrics. Raw sensor data stays outside git.

```sh
python tooling/verification/integrated_benchmark/group_b_diagnosis.py \
  /private/tmp/aetron-group-a-r1/full \
  /private/tmp/aetron-group-b-forest /private/tmp/aetron-group-b-diagnosis.json

flutter test --no-pub test/group_b_dependency_contract_test.dart \
  test/wp08_running_native_contract_test.dart test/wp10_a3_cadence_contract_test.dart \
  test/wp11_d2_step_length_contract_test.dart test/wp14_a5_step_orchestration_test.dart \
  test/wp14_b8_native_transition_contract_test.dart \
  test/wp14_b8_native_transition_stop_contract_test.dart test/sc_a4_shared_motion_dependency_test.dart

flutter test --no-pub test/research_walking_step_sensor_adapter_test.dart \
  test/stationary_step_gating_test.dart test/wp10_cadence_selection_test.dart

AETRON_OXFORD_DATA=tooling/data/oxford_wpd_validation_20261118 \
AETRON_XU_DATA=tooling/data/xu_step_counting_20261118 \
WP10_WALKING_RESULT=/private/tmp/aetron-group-b-wp10-walking.json \
WP10_RUNNING_RESULT=/private/tmp/aetron-group-b-wp10-running.json \
flutter test --no-pub test/wp10_cadence_selection_test.dart
```
