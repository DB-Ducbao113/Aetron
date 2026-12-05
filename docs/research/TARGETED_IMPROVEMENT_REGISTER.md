# Targeted Core Engine improvement register

**T5a finalized · 2026-12-05 · DEVELOPMENT CANDIDATE — NOT FROZEN.** D1 (`40c7da4`) and D2 (`b09980b` + recovery-boundary fix `78ed461`, merged `9f6a36e`) have been measured in paired Benchmark 1A replay (`T4b` `a44c74c`). The historical observations below retain their original runtime and scope. [Selection decisions](INITIAL_ALGORITHM_SELECTION.md) · [Benchmark 1A report and guards](BENCHMARK_1A_REPORT.md) · [Benchmark 1A receipt](benchmark_1a_source_fidelity_20261205.json)

| Entry | Endpoint / responsible components | Current disposition | Completion dependency |
|---|---|---|---|
| D1 · WP-03/04 | Display position; estimator dispatch | Implemented `40c7da4`; paired Benchmark 1A measured at `9f6a36e` (`T4b`); `DEVELOPMENT CANDIDATE` | Independent accuracy & physical gates (Benchmark 2) |
| D2 · WP-11/14 | Step-lane distance and availability | Implemented `b09980b` + `78ed461`; paired Benchmark 1A measured at `9f6a36e` (`T4b`); `DEVELOPMENT CANDIDATE` | On-device iOS `CMPedometerData.distance` & profile coverage (Benchmark 2) |
| G08 · WP-07/09 | Missing-GNSS Walking nuisance | FAIL; candidate adoption BLOCKED | Compatible input, mobile/license evidence, nuisance/true-walk/recovery evaluation |
| WP-16 | Walking client/worker distance | 111 residual historical disagreements; T5b diagnosis complete | Source-supported aligned claim evidence and later T4b membership |
| WP-12 | Stop/move and Auto-Pause support | Scientific replacement BLOCKED | Compatible causal short-stop/slow-motion labels and device timing |
| WP-13 | Indoor/outdoor advice | Classifier replacement BLOCKED | Compatible iOS channels and labeled doorway/reference support |
| WP-02.01 | Kinematic GNSS admission | EVIDENCE_GAP, freeze blocker | Source-supported admission policy and matched retention/error evidence |

## D1 — Live display source fidelity

The default Running Heading EKF and Cycling Cartesian CV depended on interim Q/R, gates, re-anchor and noise settings. Direct admitted GNSS provides an eligible display path using the platform position contract. The diagnostic comparators and previous mode-specific position trade-offs remain recorded in the selection evidence. D1 selects `acceptedGnss` for W/R/C display while canonical GNSS distance retains its accepted-edge owner. S2 reconstruction remains display-only. [Parameter provenance](ALGORITHM_PARAMETER_REGISTRY.md#wp-03--wp-04--gnss-correction--state-estimation) · [Direct-display comparison](gnss_direct_display_replay_20261204.json)

The implementation commit `40c7da4` records Flutter analysis with zero issues, 1,046 passing Flutter tests with six skips, and 155 passing Deno tests. These are published checks from that checkpoint. Its independent accuracy and physical performance gates remain open. The scoped Cycling comparator has an adverse phase-plus-code maximum error trade-off (50.76 m direct versus 33.60 m CV); Running lacks matched position truth. [Implementation and checks](https://github.com/DB-Ducbao113/Aetron/commit/40c7da4)

| Required paired result | PRE (`406d701`) | POST (`9f6a36e`) | State |
|---|---|---|---|
| Position MAE/RMSE/P95/max, matched support by cohort/mode | `TuWienBike:phase_code_masked` (2,093 epochs): `4.399 / 5.776 / 12.231 / 33.601 m`; `phase_code_native` (2,113): `4.709 / 6.292 / 14.949 / 33.601 m`; `phase_masked` (785): `3.873 / 4.950 / 7.578 / 20.312 m`; `phase_native` (793): `3.864 / 4.942 / 7.578 / 20.312 m`; `TuWienWalk` (1,535): `2.270 / 2.997 / 4.247 / 19.765 m`; `PedROAM` (2,753): `13.231 / 16.720 / 36.861 / 51.649 m`; Running: 0 RTK epochs | `TuWienBike:phase_code_masked` (2,093 epochs): `4.388 / 5.869 / 12.154 / 50.759 m`; `phase_code_native` (2,113): `4.630 / 6.217 / 13.332 / 50.759 m`; `phase_masked` (785): `3.873 / 4.948 / 7.578 / 20.312 m`; `phase_native` (793): `3.864 / 4.940 / 7.576 / 20.312 m`; `TuWienWalk` (1,535): unchanged; `PedROAM` (2,753): unchanged; Running: 680/680 `accepted_gnss` (`87` SHL epoch streams changed, 0 RTK truth) | Measured (`T4b`; Cycling max spike +17.158 m retained as open D1 trade-off) |
| GNSS-owned edge conservation on eligible sessions | 286 eligible pure-GNSS baselines; 1,466 inapplicable | **286 / 286 exact match** (`1e-12` m); `gps_live_distance_m` exact across all 1,752 pairs | Guard G-b **PASS** |
| Independent count/time and scope invariants | Baseline `406d701` | 1,752 / 1,752 step equality; 0 unexpected changes; shared `isStationary` WP-12 coupling flagged by `T6b-pre` | Guards G-a/G-c **PASS** |

## D2 — Step-distance source fidelity

The historical path used Aetron-fitted Walking/Running coefficients, population means and legacy stride constants. The selected replacement uses the published Pratama Eq. 3 Walking height estimate on valid owner-bound height/group input. Walking without that profile and all Running use available valid Apple cumulative pedometer distance deltas. The remaining step-distance state is `unavailable`, with zero meters credited and steps retained. Cycling excludes pedestrian-derived distance. [Selection and applicability](INITIAL_ALGORITHM_SELECTION.md) · [Original equation and candidate review](WP11_METHOD_SELECTION.md)

The decision applies across indoor and GNSS-outage lanes, independent of cadence. Provenance IDs are `pratama_2012_eq3`, `apple_cmpedometer_distance` and `unavailable`. Eligible native deltas require platform availability and finite nonnegative monotonic cumulative values with per-session baselines. Alternatives reviewed include Tian, Renaudin, Zrenner and Malisoux, whose missing per-step timing, coefficients, same-foot events or independent speed prevent their present live adoption. Historical SLEDataset2/RBDS fitting evidence retains its development role. T3 published at `b09980b` with GNSS recovery-boundary fix `78ed461` merged at `9f6a36e` (`flutter analyze --no-pub` 0 issues; `xcrun swiftc -parse` pass; Flutter `1050` pass / `6` skip / `0` fail; Deno `155` pass / `0` fail).

| Required paired result | PRE (`406d701`) | POST (`9f6a36e`) | State |
|---|---|---|---|
| Terminal distance error and availability, per mode/cohort | W: `173` avail / `398` partial / `473` unavail (`Caramaschi:integrated` MAE `44.722 m`; `Caramaschi:partial` MAE `93.758 m` n=57; `ShakeUnlock:sitting` `55/290` false m MAE `11.599 m`, `standing` `53/290` false m MAE `11.567 m`); R: `88` avail / `592` unavail; C: `28` avail | W: `173` avail / `48` partial / `823` unavail (`Caramaschi:integrated` MAE `57.191 m`; `Caramaschi:partial` avail MAE `107.877 m` n=52 / stored `135.467 m` n=57 with 5 unavail; `ShakeUnlock` `0/580 > 0 m`); R: `88` avail / `592` unavail; C: `28` avail | Measured (`T4b` `a44c74c`) |
| Step count equality on 1,752 IDs | 1,752 pairs | **1,752 / 1,752 exact** across `pre.client`, `post.client`, `pre.worker`, `post.worker` (`Cambridge` MAE `18.436`, `PedEval` `77.389`, `OxfordWPD` `24.0`, `ShakeUnlock` W `77/290` sitting = `986`, `78/290` standing = `976`) | Guard G-a **PASS** (G08 remains **FAIL**) |
| Missing-profile/no-native support loss, including Running | Null host profile & no native distance; W fallback imputed unsourced meters on `398` W; R native-only (`592` unavail) | `350` W shifted `partial_estimate -> unavailable` (`117` Cambridge, `12` OxfordWPD, `90` PedEval, `18` HAPT, `108` ShakeUnlock, `5` `Caramaschi:partial`); `398` W recorded `step_length_source: 'unavailable'`; `592` R remain `unavailable` | Support loss reported explicitly |
| Walking worker mismatch counts and new/resolved IDs | `117` disagreements (`3` Cambridge, `108` ShakeUnlock, `6` Caramaschi) | **`6` disagreements** (`0` new, `111` resolved, `6` Caramaschi `inconsistent_recording_distance` retained: `0_9`, `2_0`, `2_2`, `2_7`, `2_8`, `17_4`) | Guard G-d **PASS** (`6 <= 117`) |

## G08 — Missing-GNSS Walking nuisance

Historical ShakeUnlock runs credited nuisance steps in 77/290 seated and 78/290 standing trials. Forest Oak remains interim. These observations identify the detector/Record-credit chain as the next diagnostic scope. Preserve nuisance counts alongside genuine slow-Walking retention, pause/resume and recovery support. Source-backed count parity alone leaves the G08 failure open. [Walking closure evidence](WALKING_MOTION_TARGETED_CLOSURE_20261203.md)

Robust SmartStep is a screened alternative. The pinned author demo matched 20,745 per-row decisions with unchanged weights and the 0.0028 anomaly cutoff. It produced 171 Robust SmartStep steps while the author aggregate table records 179 against 170 video-corrected steps. The table's 20 trials have descriptive Robust SmartStep MAE 28.75 steps; full-table replay remains unestablished. The Aetron same-input control produced 157 steps and an estimated 118.388 m, with distance reference unavailable. Preserve each result's role. [Author screen and feasibility receipt](wp09_robust_smartstep_screen_20261204.json)

Adoption is **BLOCKED** by synchronized/calibrated six-axis input, licensing and target execution evidence. The current capture requests acceleration every 10 ms while advisory gyro requests 200 ms and retains magnitude without per-axis timestamp support. The author's nominal 100 Hz connector consumes calibrated co-timed rows without alignment/resampling; its demo averages 110.52 Hz. The root license is AGPL-3.0, README wording names GPLv3, and model terms remain unresolved. The three unchanged ONNX files total 6,349,822 bytes. Host static checks leave classifier mobile support unknown, all three original graphs lack a Core ML recommendation, and iOS parity/resource/timing evidence is pending. The next eligible comparison requires the supported input path and matched nuisance, true-walk and recovery references. [Pinned input, rights and mobile findings](wp09_robust_smartstep_screen_20261204.json)

## WP-16 — Client and worker distance

The historical host replay had 117 Walking discrepancies. PostgreSQL-key projection removed six identical duplicate GNSS rows in six Caramaschi cases, resolving those six and retaining 111 (55 seated-shake, 53 standing-shake, three Cambridge). Client values, worker counts/time/energy and the remaining 1,746 worker outputs matched the control. The replay-tool custody correction is published at `4fb9739`; T5b's trace and independently reproduced receipt are at `1a50f4a`. [Custody correction](walking_worker_gps_custody_20261204.json) · [T5b trace](CAMBRIDGE_WORKER_TRACE_20261204.md)

Cambridge/024 and /086 produce 3.3933 and 3.6626 m/s when their archived distance is divided by 8 and 7 supported moving seconds, above the existing 3 m/s worker ceiling. Cambridge/110 has zero supported moving time. All three agree on counts/time, have zero GNSS rows, and use an unaligned aggregate step-distance estimate. Worker outputs zero canonical meters with the archived rejection reason. The diagnostic closes root-cause tracing for these three cases. Corrective acceptance requires source-supported aligned distance ownership evidence. T4b now records all three Cambridge discrepancies resolved by unavailable-distance abstention; the original ownership trace remains historical evidence. [Machine predicates and hashes](cambridge_worker_trace_20261204.json)

## WP-12 — Stillness and Auto-Pause

Historical SHL Running stillness F1 is 17.20%. Existing GNSS stillness thresholds remain interim, while the Auto-Pause timer workflow has engineering fixtures. Alternatives include StopFinder, Spang STAGA, POSMIT and IMM. Batch/future-context requirements, long stay support, slow-Walking misclassification and missing compatible causal exercise labels leave replacement **BLOCKED**. The 3 s step fallback and 8 s watchdog need actual delivered-input/clock evidence. Use matched short stops, slow motion, outages and resume boundaries before selecting a causal replacement. [Method review](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md#wp-12--stillness-detection-and-auto-pause--1201-và-liên-hệ-0207) · [Initial selection](INITIAL_ALGORITHM_SELECTION.md)

## WP-13 — Indoor/outdoor classification

Historical SHL Running indoor F1 is 0.00%, with 169 indoor positives missed in the reported scope. NOAA/USNO solar geometry has scoped source verification. CIOD/HMM transition/emission settings and missing live iOS lux/C/N0/doorway labels leave classifier replacement **BLOCKED**. Alternatives reviewed include DeepIOD, Yoo, MagIO and CIOD. IOD remains advisory. The next eligible experiment needs a compatible observed sensor profile and independent labeled transitions with measured clock support. [Method and input review](DEEPIOD_METHOD_REPRODUCTION_REPORT.md) · [Historical integrated observations](RESEARCH_EXECUTION_STATUS.md#benchmark-1a-after-incremental-algorithm-selection--2026-12-04)

## WP-02.01 — Admission evidence gap

Interim speed, acceleration, accuracy, minimum-segment and gap thresholds govern admitted GNSS support and therefore remain a freeze-blocking **EVIDENCE_GAP** after D1. MovingPandas OutlierCleaner/IqrCleaner and TRDM were screened. Whole-trace quantile/batch fitting and unsupported causal or matched-retention benefit leave live replacement open. Required evidence includes labeled outliers/valid fixes, slow motion, turns, short stops and per-mode distance/position/coverage guards, plus the faithful method's input/support contract. The published parameter registry carries the current numerical settings and exact runtime locations. [Parameter registry](ALGORITHM_PARAMETER_REGISTRY.md#wp-02--gps-preprocessing) · [Candidate and negative findings](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md)

## Campaign status & next closure gates

Historical `T4b` (`a44c74c`) closed the D1/D2 paired cells with all four guards. Current B0–B8 integrates eligible engineering corrections and rejects unsupported replacements. B7 resolves the six duplicate-key Caramaschi host mismatches in fresh corrected-transport replay; B4 resolves the shared display-output dependency. Current final `2073864` versus `9f6a36e` has all guards PASS and zero Walking worker mismatches, while G08 FAIL, scientific 12.01, 13.02–05, WP02/05/10/15/16 applicability and native-device evidence remain open. Benchmark 1B remains **BLOCKED/sealed** and the physical roster **NOT TESTED**. [B8 handoff](AGENT_B_GNSS_MEASUREMENT_IMPROVEMENT_REPORT_20261205.md) · [Current manifest](CORE_ENGINE_FREEZE_MANIFEST.md)

## T7d — Separate live, batch, edge, stillness and iOS-IOD dispositions

| Scope | Candidate evidence | Disposition and remaining input |
|---|---|---|
| 02.01/.02/.04 live admission | MovingPandas Outlier/IQR and TRDM use complete traces | EVIDENCE_GAP for a faithful causal replacement; platform validity remains verified |
| 02.06 batch median | MovingPandas existing parity and negative matched RTK retention; TRDM modelling protocol | EVIDENCE_GAP for adopting a replacement with preserved turns/coverage |
| 02.07 batch stays | StopFinder source dwell and STAGA future-context analyses | EVIDENCE_GAP on batch stay labels and dynamic/short-static trade-offs |
| 05.02 live sparse edges | Salvi 6MWT comparator and verified geometry primitives | EVIDENCE_GAP on all-mode edge ownership and sparse support |
| 05.05 legacy/batch edges | Separate source/time/admission audit | EVIDENCE_GAP; arithmetic parity supplies no edge-selection validity |
| 12.01 causal short-stop | StopFinder/STAGA source fidelity with incompatible dwell/latency support | BLOCKED on causal workout labels and delivered sensor timing; shared stationary dependency retained |
| 13.02–13.05 iOS light-free | IODetector/DeepIOD source and input screens | BLOCKED on actual modalities, checkpoints and doorway references |

Eight 23-field cards reuse verified author pins, source comparisons and negative findings. The screen keeps source adaptive procedures distinct from independent fitting. No candidate establishes a source-faithful improvement under the present live/input/support contract. The focused host checks passed **38**, skipped **1** solar external-data case and failed **0**. The Crossref metadata request for the STAGA paper returned HTTP 429; its complete citation was verified from the publisher instead. [Cards](ALGORITHM_RESEARCH_CARDS_20261205.md) · [Branch-level receipt](wp02051213_candidate_screen_20261205.json) · [Existing source and negative evidence](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md)

## T7e — WP-16.04/.05 custody and audit-rule review

Storage identity, raw completeness, timestamp provenance and versioned client reconciliation have deterministic contract evidence. Raw gap/accuracy/segment cutoffs and pace/speed classification retain **EVIDENCE_GAP**. In the existing Cycling fixture, approximately 120 s/km (30 km/h) produces `suspicious_fast_for_cycling` and zero canonical raw distance because the pace lies below 180 s/km, even while speed lies below 72 km/h. This is a reproduced behavioral control and an unresolved applicability limitation. [Rule inventory and observed fixture](wp16_audit_rules_review_20261205.json)

The three focused worker suites passed **55 tests with 0 failures**, including the Cycling fixture, future-at-receipt exclusion and equal-stamp anchor behavior. The current Bergman DOI fetch was unavailable; its previously recorded dataset-screening scope supplies no validation of the current all-mode pace bands. A future audit replacement requires labeled legitimate/error cases, source-supported support rules and a compatibility decision for archived/modern claims. Retain raw custody, reported estimates, canonical selection and audit reasons as distinct evidence. The candidate manifest must carry both 16.04 and 16.05 as open limitations.

## Improvement Termination Criteria (§22)

This campaign ends its eligible development-improvement loop at the measured `9f6a36e` runtime and the documented T7 screens. The following reasons close the bounded investigation tasks while preserving each scientific and release blocker.

| Weakness / scope | Termination reason for this campaign | Residual status and reopening evidence |
|---|---|---|
| D1 live display provenance | Source-backed default integrated; paired G-a–G-d achieved | Cycling adverse tail remains. Reopen with eligible mode-specific source/input/position evidence |
| D2 unsourced step-length fits | Removal and published Pratama/native/abstention contract integrated; parity/guards achieved | Host distance support and some error metrics deteriorate; physical profile/native-distance evidence required |
| G08 Walking nuisance | T7b found no additional candidate passing all mandatory input/artifact/carry gates | FAIL; native efficacy DEVICE_EVIDENCE; source-faithful nuisance/slow-Walking/recovery pairs required |
| WP-02 live admission | No screened causal compatible replacement with established retention/error benefit | EVIDENCE_GAP on 02.01/.02/.04 and labeled outlier/slow-motion/turn support |
| WP-02 batch median/stays | Existing source parity and adverse/unsupported batch evidence preserved; no justified adoption | EVIDENCE_GAP on 02.06/.07, source-compatible batch references and benefit |
| WP-05 sparse/legacy edges | Arithmetic verified; original 6MWT scope cannot validate all-mode edge policy | EVIDENCE_GAP on 05.02/.05, owned timestamp/route support |
| WP-10 fallback/generic gate | Native/count-over-support scopes verified; remaining delivery/measurement policy lacks eligible evidence | EVIDENCE_GAP 10.02 and DEVICE_EVIDENCE 10.03 |
| WP-12 stillness/Auto-Pause | Source dwell alternatives fail causal sport support, and precise device/input evidence is absent | BLOCKED 12.01 source/label/device support; B4 repairs the shared-output dependency |
| WP-13 light-free IOD | No screened source model has complete compatible input/checkpoint/doorway support | BLOCKED 13.02–13.05 |
| WP-15 W/C mapping | Official rows checked; missing context prevents additional exact mapping | EVIDENCE_GAP 15.04/.08; observed surface/grade/equipment/effort conditions required |
| WP-16 audit/custody | Custody behavior reproduced; audit pace/accuracy validity remains unsupported | EVIDENCE_GAP 16.04/.05 scientific audit/Cycling 120 s/km applicability; six historical Caramaschi host mismatches resolved by B7 transport |
| Independent and physical evaluation | Protected roster/freeze and physical observations unavailable | Benchmark 1B BLOCKED, Benchmark 2 NOT TESTED, no freeze or release verdict |

All T7 changes were research documentation/receipts. The §21 trigger for a new affected runtime replay was therefore inapplicable. The measured recovery fix `78ed461` belongs to T3/T4b and is included in the completed paired evaluation. [T7a](wp15_mapping_screen_20261205.json) · [T7b](wp0709_candidate_screen_20261205.json) · [T7c](wp10_fallback_audit_20261205.json) · [T7d](wp02051213_candidate_screen_20261205.json) · [T7e](wp16_audit_rules_review_20261205.json)

## B7 — Transport correction and remaining audit scope

The six retained Caramaschi host mismatches are reproduced as duplicate-key transport mismatches. The standard replay bridge now projects identical PostgreSQL GPS keys while preserving raw/client custody; a fresh six-case `9f6a36e` Record/Isar/worker replay agrees at 1 mm. This establishes consistency, not physical accuracy. The historical T4b receipt remains unchanged; 16.04/.05 audit rules and the Cycling 120 s/km fixture retain EVIDENCE_GAP. Both joint benchmark arms must use the same corrected transport. [B7 report](WP16_B7_MEASUREMENT_INTEGRITY_20261205.md) · [B7 receipt](wp16_b7_measurement_integrity_20261205.json)

## B5 — IOD input reliability and unchanged SHL weakness

Runtime `a7fd356` rejects duplicate/reversed classifier epochs before updating its state, validates barometer input, and preserves unavailable native speed through the Apple bridge. Because geolocator erases field presence, Apple `(speed, speedAccuracy) = (0,0)` is ambiguous and now abstains, including genuine native zero/zero; distinguishable measured zero and nonzero speed are preserved. Android legacy zero-pair behavior is unchanged. This is an input/clock repair, with existing weights, thresholds and source-model limitations retained.

Both complete 88-record SHL affected replays (`9f6a36e` and `a7fd356`) use identical frozen rows and reference masks with corrected transport in both arms. Indoor remains TP=0 / FN=169 / TN=2026 / FP=0, F1=0 and coverage=100% over 2,195 labeled epochs. Outdoor F1 is 95.9962%, macro-F1 47.9981%. Stillness F1 remains 17.1998%. All canonical distance/count/time outputs and per-epoch states match; unknown observations are retained. No classification-accuracy improvement is claimed. iOS compatible source weights/channels and transition truth still block 13.02–05. [Input and paired replay receipt](wp13_b5_input_reliability_20261205.json)

## B3 — Haversine domain and distance integrity

The worker Haversine intermediate rounds above 1 for the antipodal fixture, producing a NaN primitive and a spurious `valid` segment audit. The public canonical result was already finite zero; the fix bounds the exact mathematical domain and lets the unchanged impossible-speed gate drop the leg. Client radius 6,378,137 m, worker radius 6,371,000 m, sparse/minimum-edge policies and display-only S2 remain unchanged. Six targeted mathematical/worker tests, all 161 backend tests and 24 Flutter GNSS contracts passed. Worker outputs match byte for byte across historical 1,752 archives, six fresh Caramaschi archives and the 88-record B5 archive. This closes the numerical defect, while 05.02/.05 and scientific audit limits remain open. [Source, tests and paired hashes](wp05_b3_distance_integrity_20261205.json)

## A1–A6 — Agent A motion, cadence, step length and step-source improvements

Agent A (`21b024f`, `95a972a`, `a7841f7`) executed targeted improvements across WP-07–WP-11 and step-source WP-14 while keeping all published parameters fixed and preserving `DEVELOPMENT CANDIDATE — NOT FROZEN`:

- **A1 (WP-07/09 G08):** Evaluated MIT/Apache-2.0 Verisense detectors with unchanged author parameters on Benchmark 1A `sensor-input.jsonl`. Patterson 2020 (`86/290` sitting, `83/290` standing; degraded `OxfordWPD`/`Cambridge`/`PedEval` MAE) and Rowlands 2022 (`260/290` sitting, `246/290` standing) were **REJECTED**. SmartStep/ADI/Khedr remain blocked; native OS pedometer efficacy remains `DEVICE_EVIDENCE`. **`G08 = FAIL` retained.** [A1 receipt](wp0709_a1_motion_evaluation_20261205.json)
- **A2 (WP-08):** Verified native Running step ownership (reset recovery, delayed batches, equal timestamps, pause/resume, stop boundary) and `XuRunningStepDetector` strict observational isolation in [wp08_running_native_contract_test.dart](../../test/wp08_running_native_contract_test.dart).
- **A3 (WP-10):** Separated unavailable warm-up (`null`) from measured stationary zero (`0`) via `CadenceCalculatorService.computeInstantCadenceOrNull` and `StepTrackingService._hasInstantCadence`, removed false-zero clamping above `270 spm`, and kept `6 s`/`1.5 s`/`4 s` documented as engineering policy; verified on OxfordWPD (`12` tracks) + Xu (`5` trials) and in [wp10_a3_cadence_contract_test.dart](../../test/wp10_a3_cadence_contract_test.dart). [A3 receipt](wp10_a3_cadence_evaluation_20261205.json)
- **A4/A5 (WP-11/14):** Evaluated `brajdic_harle_2013` (`27` subjects, `46` dual-phone runs confirming up to `2.99x` cross-placement accel excursion) and `caramaschi_dryad_2024` (`203` tracks, `0` height/sex metadata); fixed 3 iOS `CMPedometerData.distance` pipeline drops (`_startFallback`, `rawDelta==0`, Walking Forest Oak auxiliary native distance when `isDistanceAvailable==true`) without double-counting Pratama Eq. (3) and verified in [wp14_a5_step_orchestration_test.dart](../../test/wp14_a5_step_orchestration_test.dart) + [wp11_d2_step_length_contract_test.dart](../../test/wp11_d2_step_length_contract_test.dart). [A4 receipt](wp11_a4_step_distance_evaluation_20261205.json) · [Agent A report](AGENT_A_MOTION_IMPROVEMENT_REPORT_20261205.md)

## B4 — Accepted-fix stillness ownership

Record derives canonical stillness from `GnssStillnessService` and passes that evidence into its display producer. An inverted display cue cannot affect canonical distance or moving time: both adversarial tests detect the former coupling, and all 48 affected contracts pass. Existing accepted-GNSS defaults, step methods and lifecycle timers are preserved. Diagnostic Fixed Alpha/P02-disabled Record paths now share canonical policy; direct smoother callers retain compatibility cues.

The radii 2.2/2.6/3.5 m and 0.8 m/s remain **unsourced interim 12.01**. This boundary repair does not close classifier fidelity or the SHL 17.20% F1 weakness. Reused StopFinder/STAGA/POSMIT/IMM evidence yields no eligible short-stop replacement. Apple activity evidence requires an actual native input contract and physical short-stop/slow-motion truth; all-false flags and GNSS absence cannot establish stationary. B8 completed the affected final replay at `2073864`; SHL states/coverage and poor classifier F1 remain unchanged. [B4 evidence and exact prerequisites](wp12_b4_stillness_ownership_20261205.json) · [Apple 23-field card](ALGORITHM_RESEARCH_CARDS_20261205.md#b4-apple-motion-activity)

## B2 — Fixed author-default position comparator

The pinned author One Euro constructor defaults (`mincutoff=1 Hz`, `beta=0`, `dcutoff=1 Hz`) reproduce 30 Python vector outputs within 1e-12. The branch is a fixed cutoff at beta zero; no tuning or original cursor-benchmark equivalence is claimed. A marker post-filter on 20 TU Wien native files and all 28 registered native/masked Cycling cases preserves comparison support but worsens Walking and native Cycling error, phase-code MAE/P95 and masked RMSE. A smaller phase-code maximum (component 50.907 → 48.962 m) does not justify default adoption. `acceptedGnss` remains W/R/C default. Running truth and labeled turn/short-stop/reacquisition evidence remain unavailable. [Source, exact scope and results](wp0304_b2_position_selection_20261205.json) · [23-field card](ALGORITHM_RESEARCH_CARDS_20261205.md#b2-one-euro-author-defaults)

## B6 — Metric applicability and energy metadata

The six exact Running ranges, owner-mass snapshot, units, boundaries and exact-ms support remain unchanged. Worker energy provenance now follows qualification: an aligned GPS distance with explicitly unavailable energy retains distance/zero kcal and reports unavailable provenance. The regression fails before this fix and passes after; 50 Flutter, 69 focused and 161 full backend tests pass.

Official W/C descriptors still require unobserved surface/grade/equipment/effort conditions. Legacy out-of-range Running midpoint estimates remain interim; published-range-tagged unsupported claims abstain. Adult Compendium age19–59 applicability is not enforced in the current worker profile input. No new bins, interpolation, invented context or physiological calorie accuracy claim. [B6 evidence, source links and prerequisites](wp15_b6_metric_applicability_20261205.json)

## B8 — Final Agent A/B integration verification

Current executable candidate `2073864` includes native stream continuity through Walking handover. Fresh `9f6a36e` control and final `2073864` POST each completed 1,752 Record/Isar/worker sessions sequentially: all four guards pass,334 positive credited-GNSS cases and all gps_live/raw-custody outputs are unchanged, only 24 Oxford warm-up cadence epochs change 0 → null, and Walking worker mismatches are 0/1,044 in both arms. SHL stillness 17.20%/indoor 0%, Cycling max 50.759 m and G08 FAIL remain. Full-source Flutter 1,077 pass/ 6 skip, analyzer 0, Swift parse exit 0, Deno 161 and Python 12 pass. DEVELOPMENT CANDIDATE — NOT FROZEN; Benchmark 1B sealed and Benchmark 2 NOT TESTED. [Handoff](AGENT_B_GNSS_MEASUREMENT_IMPROVEMENT_REPORT_20261205.md) · [Exact pins, hashes, support and guards](agent_b_b8_joint_verification_20261205.json)
