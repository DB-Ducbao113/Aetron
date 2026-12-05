# Benchmark 1A — Paired source-fidelity replay

**Pre-registration T4a · 2026-12-04 · Paired T4b executed 2026-12-05 · Descriptive development evaluation.** Candidate status is **DEVELOPMENT CANDIDATE — NOT FROZEN**. The paired results and weakness register below record the `406d701` (`PRE`) versus `9f6a36e` (`POST`) source-fidelity comparison. Prior replays remain historical evidence. [Research plan](MASTER_RESEARCH_PLAN.md#6-evidence-and-benchmark-protocol) · [Existing replay evidence](RESEARCH_EXECUTION_STATUS.md#benchmark-1a-after-incremental-algorithm-selection--2026-12-04) · [Machine receipt](benchmark_1a_source_fidelity_20261205.json)

## Paired design

- PRE is `406d701f449913e56cd2f76d2ded38057671e0d3`. POST is the first pinned clean runtime with the published D1 (T2) and D2 (T3) changes. Verify their ancestry and disclose any other executable deltas before attributing effects.
- Prepare the exposed input once with `final_replay.py prepare`. Verify the input digest `a54e3668b2ccc08591a2025292ab676b2cabbe685be832b333b126352aa33aac`, reference digest `1ba807774baa64d649e76da5e0c2bfeba4eed38b24aa3e57427bb307f5f111ff`, and all 1,752 IDs (1,044 Walking, 680 Running, 28 Cycling). Feed identical ordered, label-free events to `final_replay.py run` in separate clean detached worktrees. The host harness exercises Record → Core Engine → Finalizer → Isar → local deterministic Deno worker. Only the evaluator joins reference labels via `final_score.py`. Record exact commands, runtime hashes, profile, terminal save and readback counts and any harness instrumentation.
- Report each mode and cohort, reference-eligible support, finite available output in each arm, common-support paired metrics, exclusions and failures. Preserve finite supported zero measurements. Treat unavailable estimates and their stored zero representation according to coverage; a missing distance lane cannot supply an accuracy result. Preserve adverse tails and report changed support even when common-support error improves. Report composition and grouping limitations (sessions may share participants, devices or routes).
- The host roster has no Apple native cumulative distance. D2 therefore predicts lost Running step-distance support where that lane was previously credited. Measure the loss and preserve the missingness. Benchmark 1B access for this comparison is zero. [Pinned exposed manifest](final_integrated_system_input_manifest.json) · [Harness instructions](../../tooling/verification/integrated_benchmark/README.md) · [Exposure ledger](INDEPENDENT_EVALUATION_REPORT.md)

## Dataset coverage matrix

W = Walking, R = Running, C = Cycling. A roster count denotes replay inputs. Accuracy support is filtered by the registered reference and mask. Component rows do not add sessions to the 1,752-pair comparison.

| Dataset | Mode | Sensors or input | Ground truth | Supported metrics | Exposure |
|---|---|---|---|---|---|
| TU Wien Walking | W | Smartphone GNSS | Matched survey-grade RTK trajectory | Position error and matched trajectory/distance diagnostics | Exposed · 10 pairs |
| TU Wien Cycling | C | Smartphone GNSS, phase/code receiver strata | Matched survey-grade RTK trajectory | Position error, reference-path distance, support by RTK stratum | Exposed · 28 pairs |
| PedROAM | W | Smartphone GNSS | Timestamp-matched reference trajectory and derived speed | Position, path distance, speed | Exposed · 4 pairs |
| Caramaschi / Dryad v6 | W | Smartphone GNSS, IMU and cumulative OS count where present | Published per-track measuring-wheel total | Terminal distance, coverage, client/worker parity. Device counts are inputs | Exposed · 203 pairs |
| Hervanta | W | Static smartphone GNSS | Static/tripod condition | False distance and stationary drift where supported | Exposed · 3 pairs |
| ULISS | W | Position and inertial channels by registered subset | Reference trajectory and separate stride annotations | Integrated path distance. Scoped position/gap and stride checks use separate component protocols | Exposed · 6 pairs |
| Oxford WPD | W | Accelerometer | Annotated step events/counts | Step MAE and matched cadence error | Exposed · 12 pairs |
| Cambridge | W | Accelerometer and available sensor streams | Reference session step counts | Step MAE, saved distance availability and reconciliation diagnostics | Exposed · 117 pairs |
| PedEval | W | Accelerometer | Step annotation for regular/irregular bouts | Step MAE and supported placement strata | Exposed · 90 pairs |
| ShakeUnlock | W/R dispatch | Accelerometer from seated and standing phone shakes | Stationary protocol with zero true steps and route distance | False-positive trials and counts, false meters, availability. R is a negative control | Exposed · 580 replay cases per dispatch |
| SHL | R dispatch | Phone inertial and available auxiliary streams | Registered activity and indoor/outdoor labels on supported epochs | Stop/move F1, environmental confusion/coverage. No matched Running position truth | Exposed · 88 pairs |
| OxIOD | R dispatch | Phone inertial trajectory recordings | Indoor evaluation context. Local trajectory lacks the required matched GNSS comparison | Observation and availability diagnostics | Exposed · 7 pairs |
| HAPT | W dispatch | Phone accelerometer and gyro | Scripted activity/postural transitions | Supported movement classification and unknown rate | Exposed · 19 pairs |
| Xu flat Running | R | Author accelerometer traces | Author reported count by trial | Xu observer count comparison. No synthetic native counts for the recorder | Exposed · 5 pairs |
| SLEDataset2 | W | Phone linear acceleration and anthropometry | Optotrak stride reference | Scoped step-length MAE/RMSE and input coverage | Exposed component · includes historical fit cohort |
| RBDS | R | Instrumented treadmill/force-plate and participant metadata | Force/contact-derived stride reference | Scoped stride/step-length error with explicit conversion/support | Exposed component · includes historical fit cohort |
| STAGA | Motion context | Author batch trajectory inputs | Registered STOP/TRIP annotations | Scoped stop/move precision, recall, F1. Batch and causal timing differ | Scoped method evidence |
| CIOD | Environment | Source-specific sensor features | Indoor/outdoor labels and source split | Scoped classification sensitivity, F1 and input coverage | Scoped method evidence, no integrated pairs |
| SnapperGPS | C lead | Receiver-specific GNSS | Candidate reference trajectory and timing | Pending protocol and receiver-domain eligibility | Registry lead, outside this roster |
| HAR-PMD | Environment lead | Phone sensor channels, channel compatibility open | Candidate context labels | Pending compatible input and reference review | Registry lead, outside this roster |
| ADVIO | Environment/position lead | Smartphone visual-inertial streams | Candidate aligned trajectory/context | Pending target availability and doorway-label review | Registry lead, outside this roster |
| Seattle | Map-matching lead | GNSS tracks and road graph | Candidate reference route | Optional offline matching under a separate protocol | Registry lead, outside this roster |

[Dataset registry](MASTER_RESEARCH_PLAN.md#b08-dataset-registry) · [Historical cohort support](FINAL_APPLICATION_BENCHMARK_CLOSURE_20261203.md) · [Caramaschi alignment](INTEGRATED_SYSTEM_BENCHMARK_PROTOCOL_20261203.md) · [SHL masks](INTEGRATED_RUNNING_SHL_PROTOCOL_20261203.md) · [Step-length evidence](WP11_METHOD_SELECTION.md)

## Endpoint criteria

Contract checks retain fixed P0 tolerances and reference resolution. Descriptive metrics use the original masks and frozen cohort definitions. Scientific superiority, equivalence, adoption and device performance retain their separate approval gates. An endpoint with no matched reference or registered margin records support and observed behavior without an acceptance verdict. [P0-C02 tolerances and decision rules](P0_ACCEPTANCE_TOLERANCES_20261201.md)

| Endpoint | Scoring and acceptance basis |
|---|---|
| Display position (WP-02–04/06) | Matched-epoch horizontal error in m, MAE/RMSE/P95/max and coverage, by cohort/mode and reference stratum. Compare paired support and report adverse tails. Preserve ordered accepted epochs and display-only reconstruction ownership. |
| Canonical distance (WP-05/11/14) | Per-session MAE/RMSE/bias in m; MAPE only when the reference is nonzero, with the nonzero denominator count and near-zero sensitivity. Report zero-reference false meters separately. Check stored-precision conservation, valid availability and no Cycling step meters. |
| Step count and nuisance (WP-07–09) | Session Step MAE/signed count error on labeled records, percentage error only for nonzero reference, and zero-reference false steps and positive trial counts. Retain missing-GNSS nuisance and true-step evidence as separate G08 inputs. |
| Cadence and step length (WP-10/11) | Matched cadence MAE/RMSE/bias in spm and step-length MAE/RMSE in m per supported reference unit, with support totals. Compare source arithmetic and units against the pinned contract. Report unavailable when cadence, stride reference or overlap is absent. |
| Stillness and environment (WP-12/13) | Report confusion counts, precision, recall, F1, unknown/abstained coverage and macro/per-class F1 where labels support it. Score transition latency only on aligned labeled transitions. Report deterministic timer and advisory-only checks separately. |
| Moving time and recovery (WP-12/14) | Time error in s where reference supports it. In other cohorts report output, ownership transitions and availability as diagnostics. Check exactly-once edge/step ownership, pause boundaries and recovery continuity. |
| Performance (WP-01/04/08–14/16) | Report host p50/p95/max of available processing and save timings with sample counts and load. End-to-end acquisition, queue and device delay limits remain provisional under P0 G08; host timings are descriptive. |
| Data integrity (WP-16) | Compare terminal Save/Isar/worker custody for every pair. Check step and times at contract precision, distance equality at 1 mm via the existing scorer, mismatch reasons, and guard G-d. |
| Energy and derived metrics (WP-15) | Check elapsed/moving-time denominator, units and availability. Profile mass/code/formula parity comes from scoped fixtures. The replay has no calorimetry reference. |

## Predeclared regression guards

All guards require matched IDs and complete terminal/readback evidence. Missing observability yields **UNVERIFIED** with its reason. Report the affected support, exact mismatch counts and a reproducible diagnostic for any failure.

| Guard | Pass condition |
|---|---|
| G-a · Step count | Client PRE/POST and worker PRE/POST totals are exactly equal on each of 1,752 pairs. |
| G-b · GNSS ownership | On sessions without step-lane contribution in either arm, GNSS-owned edge distance and corresponding canonical GNSS-only distance agree exactly at their stored precision. When a session lacks an attributable GNSS edge, mark that edge check inapplicable and retain the session in other guards. |
| G-c · Change boundary | Differences are confined to display position/derived display geometry and step-lane distance/source availability. Trace any mechanical propagation into total distance, pace, speed, coverage or reconciliation to the changed lane. Independent count, time, source custody and measurement-policy changes fail this guard. Runtime identity and host timing are reported separately. |
| G-d · Worker parity | Walking client/worker distance mismatch count at 1 mm does not exceed the historical 117 cases with the same host contract. Report both arms, reasons and new/resolved membership. Keep the separate 111-case PostgreSQL-key-projection diagnosis labeled. |

[Historical mismatch custody receipt](walking_worker_gps_custody_20261204.json)

---

## Paired execution receipt (`T4b` · 2026-12-05)

- **PRE pin:** `406d701f449913e56cd2f76d2ded38057671e0d3` (Cycling `fritschCarlsonS2` finalizer, Running `aekf_4state`, Cycling `cartesian_cv`, Walking `accepted_gnss`, historical Aetron step-length fallback).
- **POST pin:** `9f6a36ef7b2410c9138b80a6a5932bb07ff4f889` (incorporating `T2` `40c7da4`, `T3` `b09980b`, and `T3` GNSS recovery-boundary fix `78ed461` so `recoveringFromSteps` checks `state.stepDistanceMeters > 0 || state.hasUnavailableStepDistance || state.stepLengthSource != null` and finalizer `canReconstruct`/`alignment` exclude unavailable step-distance outages; zero other executable delta in `lib/`, `ios/`, or worker).
- **Protected evaluation opened:** `false` (0 Benchmark 1B payloads accessed).
- **Input & reference digests (identical for both arms):**
  - `sensor-input.jsonl`: `a54e3668b2ccc08591a2025292ab676b2cabbe685be832b333b126352aa33aac` (1,752 sessions: 1,044 Walking, 680 Running, 28 Cycling)
  - `reference.json`: `1ba807774baa64d649e76da5e0c2bfeba4eed38b24aa3e57427bb307f5f111ff`
- **Replay & scoring receipts:**
  - `PRE` host `post-results.jsonl`: `48c7e45ea659974d4012e5210fdcba4d0be213b6e2ef7ab9d02ba2c267427794` · `final_integrated_system_results.json`: `7e24bc3d821753fd9b80a0c77950c7bb731b2238aa0ba0761a82d79d8737b044` (1,752/1,752 terminal success)
  - `POST` host `post-results.jsonl`: `da7e0d016735a246eab784c368d9170b7df8a2f55cb70729e0160a73509684c1` · `final_integrated_system_results.json`: `f4b64993cb07eaec91356e27f0b9d9e9bc092c3c6c42a23ed1ac52c9c1fd9be0` (1,752/1,752 terminal success)
- **Commands executed in clean detached git worktrees:**
  - `python3 tooling/verification/integrated_benchmark/final_replay.py run /tmp/aetron_b1a_pre_input /tmp/aetron_wt_pre 406d701f449913e56cd2f76d2ded38057671e0d3 --manifest docs/research/final_integrated_system_input_manifest.json`
  - `python3 tooling/verification/integrated_benchmark/final_score.py /tmp/aetron_b1a_pre_input tooling/data/global_system_search/confirm tooling/data/global_system_search/aux /tmp/aetron_b1a_pre_scored 406d701f449913e56cd2f76d2ded38057671e0d3 --cycling-reconstruction fritschCarlsonS2`
  - `python3 tooling/verification/integrated_benchmark/final_replay.py run /tmp/aetron_b1a_post_input /tmp/aetron_wt_post 9f6a36ef7b2410c9138b80a6a5932bb07ff4f889 --manifest docs/research/final_integrated_system_input_manifest.json`
  - `python3 tooling/verification/integrated_benchmark/final_score.py /tmp/aetron_b1a_post_input tooling/data/global_system_search/confirm tooling/data/global_system_search/aux /tmp/aetron_b1a_post_scored 9f6a36ef7b2410c9138b80a6a5932bb07ff4f889 --running-filter accepted_gnss --cycling-filter accepted_gnss --cycling-reconstruction fritschCarlsonS2`
- **Host profile limitation:** `record_replay.dart.in` executes with `userProfile: null` and without Apple `CMPedometerData.distance`. Under D2, all 398 Walking sessions that previously emitted Aetron fallback step distance now record `step_distance_m = 0.0`, `step_length_source = 'unavailable'`, and `step_distance_unavailable = true`. Running step-only sessions lack native distance on host and remain `unavailable`.

## Regression guard verdicts

| Guard | Verdict | Observed result |
|---|---|---|
| `G-a · Step count` | **PASS** | 1,752 / 1,752 pairs match identically across `pre.client.steps == post.client.steps == pre.worker.steps == post.worker.steps`. |
| `G-b · GNSS ownership` | **PASS** | 286 / 286 eligible pure-GNSS sessions (zero `step_distance_m` in both arms, positive `gps_live_distance_m`) match at stored precision (`1e-12` m); 1,466 inapplicable sessions. Additionally, `gps_live_distance_m` is identical (`0` diffs) across all 1,752 pairs. |
| `G-c · Change boundary` | **PASS** | 0 unexpected field changes across all 1,752 sessions. Running (`680`): only `gps_algorithm` (`aekf_4state -> accepted_gnss`) and `epochs` (87 GPS-bearing sessions) changed. Cycling (`28`): only `gps_algorithm` (`cartesian_cv -> accepted_gnss`) and `epochs` (28) changed. Walking (`1,044`): changes confined to 398 sessions switching from legacy step-length fallback (`step_distance_m`, `client.distance_m`, `client.avg_speed_kmh`, `client.coverage` availability/alignment on 350, `worker.distance_m` on 287, `worker.reason`/`selected`/`equal_at_mm` on 350/239/111). Stored `0.0 m` on `unavailable` distance had 0 violations. |
| `G-d · Worker parity` | **PASS** | Walking client/worker 1 mm disagreements fell from `117` (`PRE`) to `6` (`POST`) (`ceiling = 117`): `111` resolved (3 Cambridge `024`/`086`/`110`, 55 ShakeUnlock sitting, 53 ShakeUnlock standing), `0` new, `6` retained (`walking/0_9`, `17_4`, `2_0`, `2_2`, `2_7`, `2_8` — Caramaschi `inconsistent_recording_distance`). |

## Mode summary & availability (1,752 paired sessions)

| Mode | Sessions | Client = Worker steps | Worker 1 mm parity (PRE → POST) | Distance availability (PRE → POST) | Auto-pause entries | Host save p50 / p95 / max ms (PRE → POST) |
|---|---|---|---|---|---|---|
| Walking | 1,044 | 1,044 → 1,044 | 927 → 1,038 | `173` avail / `398` partial / `473` unavail → `173` avail / `48` partial / `823` unavail | 1,339 → 1,339 | `25.34 / 264.18 / 721.37` → `24.01 / 238.90 / 3920.45` |
| Running | 680 | 680 → 680 | 680 → 680 | `88` avail / `592` unavail → `88` avail / `592` unavail | 0 → 0 | `44.11 / 967.86 / 4086.58` → `39.32 / 875.45 / 3615.12` |
| Cycling | 28 | 28 → 28 | 28 → 28 | `28` avail → `28` avail | 0 → 0 | `86.69 / 146.76 / 154.99` → `114.70 / 193.40 / 194.92` |

`step_length_source` audit in `POST` (`benchmark_1a_source_fidelity_20261205.json`): Walking `398` `unavailable`, `646` absent (no indoor/fallback step event reached distance accumulation); Running `680` absent (SHL outdoor GPS-only or zero-step ShakeUnlock); Cycling `28` absent. Energy (`calories`) remains `1,752/1,752` `unavailable` because `userProfile` mass is `null`.

## Endpoint results (PRE `406d701` vs POST `9f6a36e`)

### Display position (common matched RTK epochs)

| Cohort (mode) | Common / PRE / POST epochs | PRE MAE / RMSE / P95 / Max (m) | POST MAE / RMSE / P95 / Max (m) | Note |
|---|---|---|---|---|
| `TuWienBike:phase_code_masked` (C) | 2,093 / 2,093 / 2,093 | 4.399 / 5.776 / 12.231 / 33.601 | 4.388 / 5.869 / 12.154 / **50.759** | D1 direct GNSS increases RMSE (+0.094 m) and worst spike (+17.158 m) while lowering MAE/P95. |
| `TuWienBike:phase_code_native` (C) | 2,113 / 2,113 / 2,113 | 4.709 / 6.292 / 14.949 / 33.601 | 4.630 / 6.217 / 13.332 / **50.759** | Lower MAE/RMSE/P95 (-0.074 m RMSE), higher worst spike (+17.158 m). |
| `TuWienBike:phase_masked` (C) | 785 / 785 / 785 | 3.873 / 4.950 / 7.578 / 20.312 | 3.873 / 4.948 / 7.578 / 20.312 | Virtually tied (-0.001 m RMSE). |
| `TuWienBike:phase_native` (C) | 793 / 793 / 793 | 3.864 / 4.942 / 7.578 / 20.312 | 3.864 / 4.940 / 7.576 / 20.312 | Virtually tied (-0.001 m RMSE). |
| `TuWienWalk` (W) | 1,535 / 1,535 / 1,535 | 2.270 / 2.997 / 4.247 / 19.765 | 2.270 / 2.997 / 4.247 / 19.765 | Unchanged (`acceptedGnss` in both arms). |
| `PedROAM` (W) | 2,753 / 2,753 / 2,753 | 13.231 / 16.720 / 36.861 / 51.649 | 13.231 / 16.720 / 36.861 / 51.649 | Unchanged (`acceptedGnss` in both arms). |
| Running (`OxIOD`, `SHL`, `XuFlatRunning`, `ShakeUnlock`) | 0 | — | — | `gps_algorithm` switched on all 680; 87 SHL epoch streams changed; no Running position truth in Benchmark 1A. |

### Canonical distance (separating `available` / `partial_estimate` from `unavailable`)

| Cohort (mode, n) | PRE availability | POST availability | PRE avail/partial MAE / RMSE / Bias (m) | POST avail/partial MAE / RMSE / Bias (m) | Stored-all POST MAE / RMSE (when different) |
|---|---|---|---|---|---|
| `Caramaschi:integrated` (W, 146) | 110 avail, 36 partial | 110 avail, 36 partial | 44.722 / 70.078 / -16.290 (n=146) | **57.191 / 101.132 / -30.478** (n=146) | Same (all have positive GNSS). |
| `Caramaschi:partial` (W, 57) | 40 avail, 17 partial | 40 avail, 12 partial, **5 unavail** | 93.758 / 135.565 / -92.026 (n=57) | **107.877 / 159.272 / -107.157** (n=52) | 135.467 / 198.103 (n=57 incl. 5 unavail zeros). |
| `TuWienWalk` (W, 10) | 10 avail | 10 avail | 2.059 / 2.762 / +1.796 | 2.059 / 2.762 / +1.796 | Unchanged. |
| `PedROAM` (W, 4) | 4 avail | 4 avail | 54.233 / 56.446 / +54.233 | 54.233 / 56.446 / +54.233 | Unchanged. |
| `ULISS` (W, 6) | 6 avail | 6 avail | 0.793 / 0.984 / +0.348 | 0.793 / 0.984 / +0.348 | Unchanged. |
| `Hervanta` (W, 3) | 3 avail | 3 avail | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | Unchanged. |
| `TuWienBike` (C, 28) | 28 avail | 28 avail | phase_code_masked 26.957 / phase_code_native 24.485 / phase_* 2.465 | Identical (`26.957` / `24.485` / `2.465`) | Unchanged (D1 display-only on GNSS total). |
| `ShakeUnlock:sitting` (W, 290) | 55 partial, 235 unavail | **290 unavail** | 11.599 / 11.981 (n=55 false positive) | **No available distance (`0/290 > 0 m`)** | 0.000 (unavailable stored zero). |
| `ShakeUnlock:standing` (W, 290) | 53 partial, 237 unavail | **290 unavail** | 11.567 / 12.016 (n=53 false positive) | **No available distance (`0/290 > 0 m`)** | 0.000 (unavailable stored zero). |
| `Cambridge` (117), `PedEval` (90), `OxfordWPD` (12), `HAPT` (19) | partial (`18` HAPT, all `117`/`90`/`12`) | **All `unavailable`** | Zero reference truth missing for `Cambridge`/`PedEval`/`OxfordWPD` | `unavailable` (missing profile & native distance) | 350 Walking sessions lost unsourced step-distance support. |
| `SHL` (R, 88) & other R (`592`) | 88 avail, 592 unavail | 88 avail, 592 unavail | — (no SHL ref distance) | — (no SHL/OxIOD/Xu ref distance) | 592 Running sessions remain `unavailable`. |

### Steps, cadence, stillness, indoor/outdoor, and nuisance (PRE = POST)

| Endpoint | Cohort | PRE | POST | Verdict / Notes |
|---|---|---|---|---|
| Step MAE | `Cambridge` (W, 117) | 18.436 | 18.436 | Identical (`G-a PASS`). |
| Step MAE | `PedEval` (W, 90) | 77.389 | 77.389 | Identical (`G-a PASS`). |
| Step MAE | `OxfordWPD` (W, 12) | 24.0 | 24.0 | Identical (`G-a PASS`). |
| Cadence MAE / scored | `OxfordWPD` (W, 12) | 19.585 spm / 2,335 | 19.585 spm / 2,335 | Identical. |
| **Nuisance steps (`G08`)** | `ShakeUnlock:sitting` (W, 290) | **77/290 trials, 986 steps** | **77/290 trials, 986 steps** | **G08 FAIL** retained (false distance `55 -> 0` trials). |
| **Nuisance steps (`G08`)** | `ShakeUnlock:standing` (W, 290) | **78/290 trials, 976 steps** | **78/290 trials, 976 steps** | **G08 FAIL** retained (false distance `53 -> 0` trials). |
| Running negative control | `ShakeUnlock` (R, 580) | 0 trials / 0 steps / 0 m | 0 trials / 0 steps / 0 m | Native-only Running rejects Walking detector. |
| Stillness F1 | `SHL` (R, 88) | 0.1720 (TP 164, FP 1,562, FN 17, TN 78,521; cov 0.9910) | **0.1720** (identical) | Interim WP-12 GNSS stillness weakness preserved. |
| Indoor F1 | `SHL` (R, 88) | 0.0000 (TP 0, FP 0, FN 169, TN 2,026; cov 1.0000) | **0.0000** (identical) | Interim WP-13 IOD weakness preserved (169 missed indoor). |
| Moving F1 | `SHL` (R, 88) | 0.9938 (decided 0.9996, cov 0.9871) | **0.9938** (identical) | Unchanged. |
| Moving F1 | `HAPT` (W, 19) | 0.9538 (decided 1.0000, cov 0.4379) | **0.9538** (identical) | Unchanged. |

## Benchmark 1A weakness table (feeding `TARGETED_IMPROVEMENT_REGISTER.md`)

| ID | Affected cohorts / scope | Observed quantitative defect in `POST` (`9f6a36e`) | Provenance / root cause | Disposition |
|---|---|---|---|---|
| `W-G08` | `ShakeUnlock` Walking (580) | 77/290 sitting (986 steps) and 78/290 standing (976 steps) false-positive trials; G08 **FAIL** | Interim Forest Oak + Record credit chain; SmartStep deferred by missing synchronized 100 Hz gyro+accel, AGPL-3.0/GPLv3/ONNX terms, unverified mobile execution | Open blocker (`BLOCKED` pending compatible input & licensing) |
| `W-D2-LOSS` | `Caramaschi:integrated` (36 partial), `Caramaschi:partial` (17 partial -> 12 partial / 5 unavail), 350 step-only W | MAE worsens +12.469 m (`Caramaschi:integrated`: 44.722 → 57.191 m) and +14.119 m avail (`Caramaschi:partial`: 93.758 → 107.877 m); 350 Walking sessions shift to `unavailable` | Source-fidelity removal of Aetron OLS fits/cohort means under D2 (`userProfile: null` & no Apple `CMPedometerData.distance` on host) | Source-fidelity abstention with disclosed support loss; physical Pratama/native-distance verification pending |
| `W-D1-SPIKE` | `TuWienBike` `phase_code_*` (20) | Direct `accepted_gnss` max position error rises from 33.601 m to 50.759 m (+17.158 m) | Direct noisy single GNSS fix previously damped by interim Cartesian CV Q/R | Known D1 trade-off (`DEVELOPMENT CANDIDATE`) |
| `W-WP12` | `SHL` Running (88); Record `GpsSmoothingService` | SHL stillness F1 = 17.20% (1,562 false stationary epochs); `isStationary` in `GpsSmoothingService` couples into Record stationary suppression & motion accounting | Interim stationary speed/duration gates (WP-12.01) and missing compatible causal stop/move reference | `BLOCKED` |
| `W-WP13` | `SHL` Running (88) | SHL indoor F1 = 0.00% (0/169 indoor epochs detected) | Interim HMM/emission weights & missing live iOS lux/C/N0/doorway channels | `BLOCKED` |
| `W-WP10` | `OxfordWPD` (12) | Cadence MAE = 19.585 spm (2,335 epochs) | Scored detector/native cadence path requires attribution; live fallback uses 6 s / 1.5 s / 4 s / 270 spm and generic plugin admission has a 4.5 steps/s gate (T7c) | Carried to WP-10 audit (`T7c`) |
| `W-WP16` | `Caramaschi` (6) | 6 Walking client/worker distance disagreements (`inconsistent_recording_distance`) retained at 1 mm | Pre-existing client/raw GNSS discrepancy in 6 Caramaschi sessions | Retained within `G-d` (`6 <= 117`) |

---

## Agent A paired follow-up (`A8` · 2026-12-05 · `9f6a36e` vs `e53a32b`)

Re-executed all **1,752** exposed sessions sequentially using the current `B7` PostgreSQL-key-preserving `final_replay.py` controller on detached worktrees of baseline `9f6a36e` and merged Agent A + Agent B candidate `e53a32b` (`0` protected 1B payloads opened; historical `T4b` `406d701` vs `9f6a36e` records above preserved immutable). [Agent A receipt](benchmark_1a_agent_a_20261205.json)

| Check / Guard | Result (`9f6a36e` vs `e53a32b` under current `final_replay.py`) |
|---|---|
| **`G-a · Step count`** | **PASS** — `1,752 / 1,752` exact match (`arm1.client == arm2.client == arm1.worker == arm2.worker`). |
| **`G-b · GNSS ownership`** | **PASS** — `43 / 43` pure-GNSS sessions exact and `0` `gps_live_distance_m` diffs across all `1,752` pairs. |
| **`G-c · Change boundary`** | **PASS** — `0` diffs across all `1,752` sessions in `step_distance_m`, `client.*`, `worker.*`, `gps_algorithm`, `reconstruction_method`, `sources`, and `auto_pause_entries`. The sole scientific change is `24` warm-up `cadence_epochs` (`2` initial `[1s, 2s]` epochs across each of the `12` `OxfordWPD` Walking sessions) transitioning from false `[ts, 0]` to `[ts, null]` (`isCadenceAvailable = false`). Scored `OxfordWPD` post-warmup cadence (`2,335` epochs) remains `19.585 spm`. |
| **`G-d · Worker parity`** | **PASS** — `0 / 1,044` Walking client/worker 1 mm mismatches in Arm 1 AND `0 / 1,044` in Arm 2 (`146/146` `Caramaschi:integrated` + `57/57` `Caramaschi:partial` agree at 1 mm under Agent B's `B7` PostgreSQL-key projection). |
| **G08 & open host limits** | `ShakeUnlock` Walking nuisance counts remain `77/290` sitting (`986` steps, `0 m`) and `78/290` standing (`976` steps, `0 m`); `SHL` Running (`88`) remains unchanged. Physical iPhone `CMPedometerData.distance` (`A4` Bugs 1–3) remains `DEVICE_EVIDENCE` (host mocks `isDistanceAvailable = false`). |

---

## Coordinated Phase 4 characterization (`SC-A3` · 2026-12-05 · `9f6a36e` vs `02d353c`)

Single coordinated Benchmark 1A characterization executed sequentially across all **1,752** exposed sessions (`1,044` Walking, `680` Running, `28` Cycling) after completing component selection locks (`SC-B0`–`SC-B3`, `SC-A1`–`SC-A2`) and shared motion dependency closure (`SC-A4` at `02d353c983696beb4e8750a4ba61508e99232b4a`, executable runtime equivalent to `fa735368f82cff585f20645918f6b305e7409467`). Prior `T4b` (`406d701` vs `9f6a36e`), `A8` (`e53a32b`), and `B8` (`2073864`) receipts remain immutable. **Protected 1B evaluation:** `SEALED` (`0` payloads opened). **Benchmark 2:** `NOT TESTED`. **Candidate status:** **`DEVELOPMENT CANDIDATE — NOT FROZEN`**. [Machine receipt](benchmark_1a_coordinated_final_20261205.json)

### Pins, digests & regression guards
- **Control (`9f6a36ef7b2410c9138b80a6a5932bb07ff4f889`):** `post-results.jsonl` SHA-256 `d30a92b7a5012524f41f9804c4c9e5d505150a64df3058bb0deccd81f6827566` (`1,752/1,752` terminal success).
- **Candidate (`02d353c983696beb4e8750a4ba61508e99232b4a`):** `post-results.jsonl` SHA-256 `36a2bae050cc09041124119a1048de3abc00544a6f2bed8d3b9c606b740573e9`, `final_integrated_system_results.json` SHA-256 `58869c1d3237c37e2ac705bf5fd16f63a66232616df7840682f6d2def0bd08c7` (`1,752/1,752` terminal success).
- **`G-a · Step count`:** **PASS** (`1,752 / 1,752` exact client & worker step match, `0` mismatches).
- **`G-b · Credited GNSS ownership`:** **PASS** (`334 / 334` positive GNSS-only credited sessions exact, `1,752 / 1,752` `gps_live_distance_m` exact).
- **`G-c · Change boundary & custody`:** `0` raw custody diffs across all `1,752` sessions and `0` canonical client/worker distance, `steps`, `coverage`, `auto_pause_entries`, or `gps_algorithm` changes. Under the `B8`-frozen strict whitelist (`agent_b_joint_score.py`), the script flags only the two intended post-`B8` / post-`9f6a36e` changes: (1) `24` initial `[1 s, 2 s]` warm-up `cadence_epochs` (`0 -> null`) across the `12` `OxfordWPD` Walking sessions (`A3`), and (2) `26` offline display-only `timed_reconstruction` sessions plus `1` `reconstruction_method` transition (`cycling/phase/dataset_06/Google Pixel 9 Pro`: `None -> fritschCarlsonS2`, `0 -> 290` display points) produced by integrated `WP-02.06` MovingPandas `OutlierCleaner` / batch Pass 2 (`f3524a7` + `5b030eb`). Zero unexpected changes remain beyond those two verified scopes.
- **`G-d · Walking worker parity`:** **PASS** (`0 / 1,044` client/worker 1 mm mismatches in both control and candidate).

### Canonical distance evaluation by activity and dataset (`02d353c`)

Evaluated strictly on canonical distance endpoints using Aetron's predefined descriptive evaluation criteria (`MAPE < 5%`: **Good**, `5% <= MAPE <= 10%`: **Moderate**, `MAPE > 10%`: **Poor**; applied **only** to eligible `reference_m > 0` distance cohorts, reporting both `available/partial` support and `stored-all` whenever `unavailable > 0`). Zero-reference cohorts (`Hervanta`, `ShakeUnlock`) and cohorts lacking distance ground truth are separated cleanly.

| Activity | Dataset (`n`) | Availability (`avail / part / unavail`) | `avail/partial` MAE / RMSE / Bias (m) | `avail/partial` MAPE (Median APE) | `stored-all` MAE / RMSE / MAPE (when different) | Aetron MAPE Rating | Equivalent Published Comparison / Ground-Truth Scope |
|---|---|---|---|---|---|---|---|
| **Walking** | `TuWienWalk` (`10`) | `10 / 0 / 0` | `2.059 / 2.762 / +1.796` | **`1.35%`** (`1.23%`) | Same | **Good** (`< 5%`) | Source paper evaluates RTK position RMSE; against Aetron `< 5%` consumer GNSS criterion (`Good`). |
| **Walking** | `PedROAM` (`4`) | `4 / 0 / 0` | `54.233 / 56.446 / +54.233` | **`7.48%`** (`7.88%`) | Same | **Moderate** (`5%–10%`) | Source benchmark evaluates RTK trajectory RMSE rather than whole-session smartphone Haversine MAPE. |
| **Walking** | `ULISS` (`6` total; `5` w/ `ref >= 1 m`) | `6 / 0 / 0` | `0.793 / 0.984 / +0.348` (`0.878` on `n=5`) | **`1,450.94%`** (`3.37%`) unclipped; **`2.44%`** (`3.26%`) for `ref >= 1 m` | Same | **Poor** unclipped / **Good** (`n=5` `ref >= 1 m`) | Unclipped mean MAPE is dominated by near-zero `walking/ULISS/TEST_01` (`ref = 0.00423 m`, predicted `0.372 m`, `APE = 8,693.40%`). |
| **Walking** | `Caramaschi:integrated` (`146`) | `110 / 36 / 0` | `57.191 / 101.132 / -30.478` | **`15.32%`** (`7.00%`) | Same | **Poor** (`> 10%`) | **Equivalent protocol (`n=146`):** Caramaschi `distanceByApp` MAE `36.220 m`, MAPE **`10.00%`** (`Poor`, median `4.35%`) on identical wheel tracks; host Aetron executes with `userProfile: null` (D2) and no iOS `CMPedometerData.distance`. |
| **Walking** | `Caramaschi:partial` (`57`) | `40 / 12 / 5` | `107.877 / 159.272 / -107.157` (`n=52`) | **`21.14%`** (`11.55%`, `n=52`) | `135.467 / 198.103 / 28.06%` (`n=57`) | **Poor** (`> 10%`) | **Equivalent protocol (`n=52`, 5 tracks `15_0–15_4` lack `distanceByApp`):** Caramaschi `distanceByApp` MAE `60.665 m`, MAPE **`11.42%`** (`Poor`, median `3.95%`). |
| **Walking** | `Caramaschi:all_203` (`203` combined) | `150 / 48 / 5` | `70.502 / 119.180 / -50.616` (`n=198`) | **`16.85%`** (`7.89%`, `n=198`) | `79.170 / 135.556 / 18.90%` (`n=203`) | **Poor** (`> 10%`) | **Equivalent protocol (`n=198`):** Caramaschi `distanceByApp` MAE `42.640 m`, MAPE **`10.37%`** (`Poor`, median `4.09%`). |
| **Walking** | `Hervanta` (`3`) | `3 / 0 / 0` | `0.000 / 0.000 / 0.000` | `N/A` (`ref = 0 m`) | Same | `N/A` | Zero-reference stationary tripod control (`0` false meters). |
| **Walking** | `ShakeUnlock:sitting` (`290`) & `standing` (`290`) | `0 / 0 / 580` | No available distance | `N/A` (`ref = 0 m`) | `0.000 m` stored (`0/580 > 0 m`) | `N/A` | Zero-reference nuisance control (`0` false distance meters post-D2; `G08` step nuisance remains `FAIL`). |
| **Walking** | `Cambridge` (`117`), `PedEval` (`90`), `OxfordWPD` (`12`), `HAPT` (`19`) | `0 / 0 / 238` | `UNAVAILABLE` | `UNAVAILABLE` | `UNAVAILABLE` | **No Distance Truth** | **Distance ground truth `UNAVAILABLE`** in host Benchmark 1A (evaluated for steps/cadence/moving only). |
| **Running** | `SHL` (`88`), `OxIOD` (`7`), `XuFlatRunning` (`5`), `ShakeUnlock` (`580`) | `88 / 0 / 592` (`SHL` avail; others `unavail`) | `UNAVAILABLE` (`SHL` lacks distance truth; `ShakeUnlock` `0.000 m`) | `UNAVAILABLE` | `UNAVAILABLE` | **No Distance Truth** | **Distance ground truth `UNAVAILABLE`** across all 680 Running sessions in Benchmark 1A (reported explicitly rather than extrapolated). |
| **Cycling** | `TuWienBike:phase_code_masked` (`10`) | `10 / 0 / 0` | `26.957 / 44.558 / -1.688` | **`16.99%`** (`6.04%`) | Same | **Poor** (`> 10%`) | Consumer single-frequency phone GNSS vs geodetic RTK reference (original paper evaluates RTK position). |
| **Cycling** | `TuWienBike:phase_code_native` (`10`) | `10 / 0 / 0` | `24.485 / 37.964 / -4.147` | **`14.46%`** (`6.03%`) | Same | **Poor** (`> 10%`) | Same. |
| **Cycling** | `TuWienBike:phase_masked` (`4`) | `4 / 0 / 0` | `2.465 / 3.308 / +1.913` | **`5.53%`** (`4.45%`) | Same | **Moderate** (`5%–10%`) | Carrier-phase smartphone fixes approach consumer `Moderate`–`Good` boundary (median APE `4.45%`). |
| **Cycling** | `TuWienBike:phase_native` (`4`) | `4 / 0 / 0` | `2.465 / 3.308 / +1.913` | **`5.53%`** (`4.45%`) | Same | **Moderate** (`5%–10%`) | Identical (`5.53%` mean, `4.45%` median). |
| **Cycling** | `TuWienBike:all_28` (`28` combined) | `28 / 0 / 0` | `19.076 / 35.028 / -1.537` | **`12.81%`** (`6.03%`) | Same | **Poor** (`> 10%`) | Skewed upward by `phase_code_*` code-only GNSS tracks while carrier-phase tracks are `Moderate` (`5.53%`). |

### Non-distance endpoints (`02d353c` characterization, no distance MAPE ratings applied)
- **Live display position (`acceptedGnss` common matched epochs):** Identical to `B8` (`TuWienWalk` `1,535` epochs: MAE `2.270 m`, RMSE `2.997 m`, P95 `4.258 m`, max `19.765 m`; `PedROAM` `2,753` epochs: MAE `13.231 m`, RMSE `16.720 m`, P95 `36.996 m`, max `51.649 m`; `TuWienBike:phase_code_masked` `2,093`: MAE `4.388 m`, RMSE `5.869 m`, P95 `12.192 m`, max `50.759 m`; `phase_code_native` `2,113`: MAE `4.630 m`, RMSE `6.217 m`, P95 `13.375 m`, max `50.759 m`; `phase_masked` `785`: MAE `3.873 m`, RMSE `4.948 m`, P95 `7.578 m`, max `20.312 m`; `phase_native` `793`: MAE `3.864 m`, RMSE `4.940 m`, P95 `7.578 m`, max `20.312 m`).
- **Offline S2 display reconstruction (`WP-02.06` MovingPandas `OutlierCleaner` + `S2`):** `TuWienBike:phase_code_masked` mean session reconstruction RMSE `4.424 m -> 4.621 m` (`n=10`); `phase_masked` unchanged at `3.379 m` (`n=4`); `cycling/phase/dataset_06/Google Pixel 9 Pro` gained eligible S2 display reconstruction (`290` points). Zero change to canonical distance.
- **Step counts, cadence & nuisance (`G08 = FAIL`):** `Cambridge` step MAE `18.436` (`n=117`), `PedEval` step MAE `77.389` (`n=90`), `OxfordWPD` step MAE `24.0` (`n=12`) and post-warmup cadence MAE `19.585 spm` (`2,335` epochs, `24` warm-up epochs `0 -> null`), `ShakeUnlock` Walking false steps unchanged (`77/290` sitting = `986` steps / `3.40` MAE; `78/290` standing = `976` steps / `3.37` MAE; Running negative controls `0/580`).
- **Classification F1 (interim `WP-12`/`WP-13`):** `SHL` Running (`n=88`) Stillness F1 `0.1720` (`TP 164`, `FP 1,562`, `FN 17`, `TN 78,521`, coverage `0.9910`), Indoor F1 `0.0000` (`TP 0`, `FN 169`), Moving F1 `0.9938` (coverage `0.9871`); `HAPT` Walking (`n=19`) Moving F1 `0.9538` (coverage `0.4379`).
- **Host save latency (ms):** Walking (`1,044`) `p50 24.47 / p95 238.93 / max 946.14`; Running (`680`) `p50 38.00 / p95 949.94 / max 2812.30`; Cycling (`28`) `p50 99.22 / p95 159.95 / max 167.71`.

