# Core Engine candidate configuration and freeze manifest

**2026-12-05 · DEVELOPMENT CANDIDATE — NOT FROZEN.** This inventory records the measured development runtime and its evidence. Scientific freeze, independent evaluation and production release remain blocked.

## 1. Git commit SHA

Measured executable runtime is `9f6a36ef7b2410c9138b80a6a5932bb07ff4f889`. PRE is `406d701f449913e56cd2f76d2ded38057671e0d3`. POST includes D1 `40c7da4`, D2 `b09980b` and recovery-boundary fix `78ed461`. The paired results were published at `8f299e5` and integrated at `a44c74c`. T5a/T6b documentation was published at `f553872`. T8 starts from `a7c61a8`; its evidence receipt records the verified code/document digests. [Final gate receipt](core_engine_final_gate_20261205.json) · [Coordination board](EXECUTION_COORDINATION_BOARD.md)

## 2. Algorithm versions — WP-01 through WP-16

| WP | Integrated version / method | Scope and evidence state |
|---|---|---|
| WP-01 | Platform location, native counter, capture/receipt and validity contracts | Host contracts verified; physical delivery pending |
| WP-02 | P01 kinematic admission and batch median/stay rules | Interim 02.01/.02/.04/.06/.07, T7d EVIDENCE_GAP |
| WP-03 | Default direct admitted GNSS bypasses Heading EKF/CV correction | Explicit diagnostic filter parameters retain historical provenance limits |
| WP-04 | D1 `GpsSmoothingService.forActivity` selects `acceptedGnss` for W/R/C | Integrated 40c7da4; stationary output also has WP-12 measurement responsibility |
| WP-05 | Client spherical Haversine via Geolocator, radius 6,378,137 m; worker sphere 6,371,000 m | Arithmetic verified; sparse/legacy edge rules 05.02/.05 open |
| WP-06 | Fritsch–Carlson S2 monotone cubic, eligible display gaps | Source mathematics verified; display geometry ownership |
| WP-07 | Forest Oak causal 10 s adapter, OS counter fallback | Split parity scoped; Verisense Patterson/Rowlands rejected under G08; G08 FAIL retained ([Agent A report](AGENT_A_MOTION_IMPROVEMENT_REPORT_20261205.md)) |
| WP-08 | Native OS Running count; Xu 50 Hz observational adaptation | Native authority, reset/batch/pause contracts & Defect 1 native distance fixed (`a7841f7`); Xu observer-only |
| WP-09 | GNSS stationary suppression with no eligible no-GNSS nuisance replacement | G08 FAIL; Verisense/SmartStep/ADI/Khedr blocked or rejected; native `DEVICE_EVIDENCE` |
| WP-10 | Native scalar, supported count/time (`computeInstantCadenceOrNull`), engineering `6s/1.5s/4s` freshness policy | `null` unavailable vs `0` measured zero & `270 spm` clamp removal integrated (`a7841f7`); `10.02/.03` `DEVICE_EVIDENCE` open |
| WP-11 | D2 Pratama Eq. 3 / fixed Apple cumulative-distance delta / `unavailable` | Integrated `b09980b`, recovery `78ed461`, and `a7841f7` iOS native distance Defects 1–3; `brajdic_harle_2013` & `caramaschi_dryad_2024` receipts complete |
| WP-12 | Shared accepted-fix stillness plus Record Auto-Pause/quiet timers | 12.01 BLOCKED, source/application and physical timing gaps |
| WP-13 | iOS light-free advisory fusion/HMM; platform-dependent mobile/lab IOD; NOAA/USNO context | Solar standard verified; 13.02–05 classification blocked |
| WP-14 | GNSS-first scalar ownership, step fallback and explicit outage/recovery boundaries | Host accounting guards pass; physical accuracy remains gated |
| WP-15 | Exact-ms metrics and gross MET equation with valid owner mass; six published Running ranges | W/C and legacy mapping context 15.04/.06/.08 open |
| WP-16 | Isar/raw custody, versioned claim and deterministic worker reconciliation/audit | Integrity tests pass; 16.04/.05 audit applicability open |

[Integration matrix](CORE_ENGINE_INTEGRATION_MATRIX.md) · [Reproduction evidence](ALGORITHM_REPRODUCTION_MATRIX.md) · [Selected defaults](FINAL_SELECTED_ALGORITHMS.md)

## 3. Official source references

- Platform observations follow Core Location/Core Motion and Android native sensor specifications. [Apple CLLocation](https://developer.apple.com/documentation/corelocation/cllocation) · [Apple CMPedometer](https://developer.apple.com/documentation/coremotion/cmpedometer.md) · [Android TYPE_STEP_COUNTER](https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER)
- Forest Oak uses the released Onnela Lab procedure, with the existing author pin `45fb410` and disclosed causal adapter differences. [Forest Oak publication](https://doi.org/10.2196/47646) · [Scoped fidelity and source pins](ALGORITHM_REPRODUCTION_MATRIX.md)
- Walking height prior uses Pratama §II.D Eq. 3. S2 follows Fritsch–Carlson §4 and its numerical example. [Pratama](https://doi.org/10.1109/ICSEngT.2012.6339316) · [Fritsch–Carlson](https://doi.org/10.1137/0717021)
- Energy table/formula attribution follows the 2024 Adult Compendium. Solar context follows NOAA calculations and the USNO civil boundary. [Compendium](https://doi.org/10.1016/j.jshs.2023.10.010) · [NOAA](https://gml.noaa.gov/grad/solcalc/calcdetails.html) · [USNO](https://aa.usno.navy.mil/faq/RST_defs)

The screened methods and their source/version/license/input decisions are recorded in twelve complete research cards. [Research cards](ALGORITHM_RESEARCH_CARDS_20261205.md)

## 4. Published parameters

Pratama length is `0.415 × H` for male and `0.413 × H` for female, H in metres. Apple cadence conversion is source steps/s × 60. Native cumulative distance requires available finite nonnegative monotonic values and session baselines. S2 and platform/metric constants retain their stated units and scope. All active interim parameters and historical comparator constants are inventoried with source-line anchors. [Parameter registry](ALGORITHM_PARAMETER_REGISTRY.md)

## 5. Model weights and blocked artifacts

The checked repository contains Dart/JSON DeepIOD A, B, C and C-Mobile artifacts under `lib/features/iod/data/models/`, plus C/C-Mobile asset copies under `assets/models/`. Their SHA-256 values and source-tree identity are recorded in the final gate receipt. The default iOS classifier includes Aetron CIOD-derived MLP/HMM/fusion parameters in `lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart`. These remain disclosed adaptations/interim parameters. Numerical port parity supplies scoped evidence, while original checkpoint equivalence and live-domain validity remain open.

Robust SmartStep's three author ONNX models remain blocked for adoption by rights, compatible input and iOS execution. Their unchanged author-file digests are in the screen receipt. Platform pedometer inference is supplied by the OS; its internal weights are not recorded in the app. Physical device/OS/build identity remains a required future observation. [Bundled model inventory](core_engine_final_gate_20261205.json) · [SmartStep artifacts and limitations](wp09_robust_smartstep_screen_20261204.json) · [IOD source/port scopes](DEEPIOD_METHOD_REPRODUCTION_REPORT.md)

## 6. Native interfaces

- iOS `ios/Runner/AetronStepSensorPlugin.swift` exposes availability, cumulative steps, capture timestamp, optional cadence and distance through the existing method/event channels. Core Location observations reach `lib/core/services/location_tracking_service.dart` through the geolocator bridge.
- Live Activity communication uses `ios/Runner/WorkoutLiveActivityPlugin.swift` and `ios/Runner/WorkoutLiveActivityManager.swift`, with availability/provenance supplied by Record.
- Android `android/app/src/main/kotlin/com/aetron/app/StepSensorHandler.kt` supplies the native cumulative counter contract. This adapter supplies no cumulative distance in the present implementation. Android physical validation remains outside the approved one-iPhone field scope.

[Native host evidence](ALGORITHM_REPRODUCTION_MATRIX.md) · [Physical protocol](app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md)

## 7. Runtime dispatch

All three modes use `acceptedGnss` for live display and S2 for eligible final display gaps. Walking uses Forest Oak with OS fallback; Running uses native counters with Xu telemetry; Cycling excludes pedestrian counts/meters. In step-distance lanes, Walking owner-bound height/group selects Pratama at every cadence. W without that profile and all Running require eligible native distance. Missing input records `unavailable` and zero credited step meters, retaining counts. [Dispatch table and two authority diagrams](FINAL_SELECTED_ALGORITHMS.md)

## 8. Sensor orchestration and measurement ownership

Record owns accepted GNSS and step-lane meters over their eligible source intervals. Recovery fix `78ed461` preserves the GNSS boundary even after an unavailable step-distance outage. Source switching, pause/stop, raw storage and coverage preserve the explicit support/unknown partition. S2 only contributes display geometry.

`GpsSmoothingService.isStationary` is also consumed for stationary evidence, edge suppression and motion accounting. The assertion that the entire service only affects display remains **FAIL**. The coupling predates D1 and is tracked under 12.01. [Authority finding](CORE_ENGINE_INTEGRATION_MATRIX.md#independent-t6b-pre-authority-finding) · [Paired guard receipt](benchmark_1a_source_fidelity_20261205.json)

## 9. Build configuration

The repository version is `1.0.1+2` in `pubspec.yaml`. This checkpoint records source and host verification; installed physical build, signing identity and artifact digest remain pending field execution.

`lib/core/constants/debug_config.dart` governs effective flags. Release mode disables relaxed debug location/mock playback, shadow/quality-gate experimentation and auth bypass. It enables trajectory preprocessing and S2 reconstruction. Record's release factory selects `acceptedGnss` even though the standalone historical constructor's filter setting retains its diagnostic meaning. Non-release defines include `FLOWFIT_GPS_FILTER_ALGO`, preprocessing/correction/reconstruction and shadow switches. Build provenance uses full `GIT_COMMIT_SHA` and `FLOWFIT_SOURCE_FINGERPRINT`. The paired host receipt records production GPS policy and its exact instrumentation/profile. [Build-flag checks](../../test/production_build_config_test.dart) · [Execution receipt](benchmark_1a_source_fidelity_20261205.json)

## 10. Benchmark protocol

Benchmark 1A uses identical exposed label-free input/reference hashes, 1,752 session IDs and the actual host Record → Finalizer → Isar → local worker path. PRE `406d701` and POST `9f6a36e` retain their command/runtime/scorer receipts. Original parameter/source tests, development comparisons, protected evaluation and physical outcomes retain their distinct evidence roles. [Registered 1A report](BENCHMARK_1A_REPORT.md) · [Acceptance tolerances](P0_ACCEPTANCE_TOLERANCES_20261201.md) · [Protected exposure protocol](P0_HOLDOUT_PROTOCOL_20261201.md)

## 11. Evaluation metrics

| Domain | Registered endpoint and support |
|---|---|
| Position | Matched-epoch MAE/RMSE/P95/max in m and coverage |
| Distance | Session MAE/RMSE/bias, MAPE only on nonzero reference, availability and false meters on stationary truth |
| Steps/cadence/length | Count MAE/bias/false-positive trials, supported spm error, source-compatible length error and coverage |
| Stillness/environment | Confusion counts, precision/recall/F1, class-wise/unknown support and transition delay where labeled |
| Moving time/recovery | Matched time error when supported, source transitions and no duplicate meters |
| Performance | Host p50/p95/max with load/support; physical processing/queue/reporting latency remains pending |
| Integrity/energy | Stored-unit parity, raw custody and source availability; formula/table checks, physiological reference absent |

All four regression guards pass. Steps match on all 1,752 pairs. GNSS-only ownership matches on 286 eligible pairs and GNSS live meters match across all pairs. The change-boundary guard has zero unexpected differences. Walking worker mismatches are 117 → 6, resolving 108 ShakeUnlock and three Cambridge cases by distance abstention. G08 nuisance counts remain 77/290 seated and 78/290 standing.

The loss of unsupported step distance shifts 350 Walking records to unavailable. Caramaschi integrated MAE changes 44.722 → 57.191 m. Cycling native phase-code RMSE changes 6.292 → 6.217 m, with max error 33.601 → 50.759 m. Running matched position truth remains absent. [Full results and exact support](BENCHMARK_1A_REPORT.md)

## 12. Acceptance criteria and complete open blockers

P0 fixed contract tolerances and the registered G-a–G-d guards apply at their stated precision/support. Descriptive development comparisons supply no independent adoption or physical verdict. Per-weakness termination follows §22. [P0 tolerances](P0_ACCEPTANCE_TOLERANCES_20261201.md) · [Improvement termination](TARGETED_IMPROVEMENT_REGISTER.md#improvement-termination-criteria-22)

| Open blocker | Remaining evidence |
|---|---|
| G08 FAIL / WP-07/09 | Matched nuisance, true slow-Walking and recovery input; eligible causal method; native DEVICE_EVIDENCE; SmartStep input/license/mobile gaps |
| WP-02 02.01/.02/.04/.06/.07 | Source-supported live and batch decisions, labeled errors/turns/stays and retention benefit |
| WP-05 05.02/.05 | Sparse and legacy edge/source support beyond primitive arithmetic |
| WP-08 Xu | Original free-hand protocol/input reproduction; observer-only restriction |
| WP-10 10.02/.03 | Fallback-window evidence and generic/native delivery attribution |
| WP-11/14 | Physical native distance/profile validity, owner/timing/outage support and host missingness loss |
| WP-12 12.01 | Short-stop/slow-motion labels, shared stationary responsibility and actual sensor/clock latency |
| WP-13 13.02–13.05 | Compatible iOS channels, source weights and labeled transitions |
| WP-15 15.04/.06/.08 | Walking/Cycling context and legacy/unmatched Running mapping applicability; physiological accuracy remains outside available reference |
| WP-16 16.04/.05 | Labeled raw/audit validity, including Cycling ~120 s/km behavior; six retained Caramaschi host mismatches |
| Benchmark 1B | BLOCKED; eligible protected integrated roster/freeze/protocol absent; 0 campaign protected payloads opened |
| Benchmark 2 | NOT TESTED; all 14 scenarios and 18 planned wheel trials need physical observations |
| Production / final research release | Existing scientific, hosted, signing, persistence and release gates retain their recorded scope; final authorization pending |

The research integration remains on `ekf`. Local and remote `main` refs are each compared with their respective pre-gate values in the final gate receipt. [Independent report](BENCHMARK_1B_REPORT.md) · [Physical report](BENCHMARK_2_REPORT.md) · [Execution status](RESEARCH_EXECUTION_STATUS.md) · [Final gate](core_engine_final_gate_20261205.json)
