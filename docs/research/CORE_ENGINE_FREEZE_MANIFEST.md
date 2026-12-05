# Core Engine candidate configuration and freeze manifest

**2026-12-05 · DEVELOPMENT CANDIDATE — NOT FROZEN.** This inventory records the measured development runtime and its evidence. Scientific freeze, independent evaluation and production release remain blocked.

## 1. Git commit SHA

Current integrated selection source is `02d353c983696beb4e8750a4ba61508e99232b4a` (carrying executable runtime `fa735368f82cff585f20645918f6b305e7409467` plus `SC-A4` shared-motion closure), with coordinated Phase 4 Benchmark 1A characterization recorded in [the coordinated receipt](benchmark_1a_coordinated_final_20261205.json) and [the Benchmark 1A report](BENCHMARK_1A_REPORT.md#coordinated-phase-4-characterization-sc-a3--2026-12-05--9f6a36e-vs-02d353c). Earlier paired checkpoints remain preserved as historical records (`B8` `2073864`, `T4b` `9f6a36e` vs `406d701`, `A8` `e53a32b`). [Final gate receipt](core_engine_final_gate_20261205.json) · [Coordination board](EXECUTION_COORDINATION_BOARD.md)

## 2. Algorithm versions — WP-01 through WP-16

| WP | Integrated version / method | Scope and evidence state |
|---|---|---|
| WP-01 | Platform location, native counter, capture/receipt and validity contracts | Host contracts verified; physical delivery pending |
| WP-02 | Platform validity; MovingPandas v0.23.0 `OutlierCleaner` (`02.06`, `v_max = 3 * Q_0.95`) in offline batch Pass 2; interim `02.01/.02/.04/.07` rules | `02.06` resolved by MovingPandas `OutlierCleaner` under suitability objective; live/stay `02.01/.02/.04/.07` open |
| WP-03 | Default direct admitted GNSS bypasses Heading EKF/CV correction | Explicit diagnostic filter parameters retain historical provenance limits |
| WP-04 | D1 `GpsSmoothingService.forActivity` selects `acceptedGnss` for W/R/C | Integrated40c7da4; B4 measurement evidence separated from display output |
| WP-05 | Client spherical Haversine via Geolocator, radius 6,378,137 m; worker sphere 6,371,000 m | Arithmetic verified; sparse/legacy edge rules 05.02/.05 open |
| WP-06 | Fritsch–Carlson S2 monotone cubic, eligible display gaps | Source mathematics verified; display geometry ownership |
| WP-07 | Forest Oak causal 10 s adapter, OS counter fallback | Split parity scoped; historical Verisense nuisance/functional findings retained under AgentA’s scoped decision; G08 FAIL retained ([Agent A report](AGENT_A_MOTION_IMPROVEMENT_REPORT_20261205.md)) |
| WP-08 | Native OS Running count; Xu 50 Hz observational adaptation | Native authority, reset/batch/pause contracts & Defect 1 native distance fixed (`a7841f7`); Xu observer-only |
| WP-09 | Interim GNSS stationary suppression; newly available Apple input awaits SC-A4 no-GNSS suitability/integration decision | Historical G08 FAIL; published nuisance methods retain their specific functional/license/input/artifact prerequisites; SC-A4 AgentA pending, no Apple-input rejection inferred |
| WP-10 | Native scalar, supported count/time (`computeInstantCadenceOrNull`), interim `6s/1.5s/4s` observation window/timeout rules & `15s/300ms` publication liveness | `null` unavailable vs `0` measured zero & `270 spm` clamp removal integrated (`a7841f7`); `6s/1.5s/4s` & `4.5 steps/s` stay `UNSOURCED — interim` (`10.02/.03` `EVIDENCE_GAP`/`DEVICE_EVIDENCE`) |
| WP-11 | D2 Pratama Eq. 3 / fixed Apple cumulative-distance delta / `unavailable` | Integrated `b09980b`, recovery `78ed461`, and `a7841f7` iOS native distance Defects 1–3; `brajdic_harle_2013` & `caramaschi_dryad_2024` receipts complete |
| WP-12 | fa73536 conditional foreground Apple motion input and prospective GNSS-edge cue; independent interim accepted-fix/AutoPause path retained | Platform input/edge scope LOCKED_SELECTION; full12.01 stillness/AutoPause OPEN_SELECTION; shared GroupB dependency pending |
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

The screened methods and their source/version/license/input decisions are recorded in the complete research cards, including targeted B1/B2/B4 screens. [Research cards](ALGORITHM_RESEARCH_CARDS_20261205.md)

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

B4 `b0e2bc2` separates accepted-fix measurement evidence from `GpsSmoothingService` output. Canonical Record does not consume its compatibility stationary cue; two inverted-cue tests verify distance and moving-time independence. The existing scientific thresholds remain interim 12.01, so classifier accuracy/source acceptance stays blocked. B5 input guards preserve original model matrices; B3 radius conventions are unchanged; B6 energy abstention metadata does not change MET values. [B4 receipt](wp12_b4_stillness_ownership_20261205.json) · [Campaign receipts](agent_b_targeted_improvement_20261205.json)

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

Historical T4b (`406d701` vs `9f6a36e`): all four regression guards pass. Steps match on all 1,752 pairs. GNSS-only ownership matches on 286 eligible pairs and GNSS live meters match across all pairs. The change-boundary guard has zero unexpected differences. Walking worker mismatches are 117 → 6, resolving 108 ShakeUnlock and three Cambridge cases by distance abstention. G08 nuisance counts remain 77/290 seated and 78/290 standing.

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
| WP-12 12.01 | Source-faithful short-stop/slow-motion classifier and labels plus actual sensor/clock latency; B4 architecture repaired |
| WP-13 13.02–13.05 | Compatible iOS channels, source weights and labeled transitions |
| WP-15 15.04/.06/.08 | Walking/Cycling context and legacy/unmatched Running mapping applicability; physiological accuracy remains outside available reference |
| WP-16 16.04/.05 | Labeled raw/audit validity including Cycling ~120 s/km behavior. Six historical T4b Caramaschi host mismatches are resolved in fresh corrected-transport replay; this is not accuracy evidence. |
| Benchmark 1B | BLOCKED; eligible protected integrated roster/freeze/protocol absent; 0 campaign protected payloads opened |
| Benchmark 2 | NOT TESTED; all 14 scenarios and 18 planned wheel trials need physical observations |
| Production / final research release | Existing scientific, hosted, signing, persistence and release gates retain their recorded scope; final authorization pending |

The research integration remains on `ekf`. Local and remote `main` refs are each compared with their respective pre-gate values in the final gate receipt. [Independent report](BENCHMARK_1B_REPORT.md) · [Physical report](BENCHMARK_2_REPORT.md) · [Execution status](RESEARCH_EXECUTION_STATUS.md) · [Final gate](core_engine_final_gate_20261205.json)

## B8 — Final Agent A/B integration verification

Historical B8 executable candidate `2073864` includes native stream continuity through Walking handover. Fresh `9f6a36e` control and final `2073864` POST each completed 1,752 Record/Isar/worker sessions sequentially: all four guards pass,334 positive credited-GNSS cases and all gps_live/raw-custody outputs are unchanged, only 24 Oxford warm-up cadence epochs change 0 → null, and Walking worker mismatches are 0/1,044 in both arms. SHL stillness 17.20%/indoor 0%, Cycling max 50.759 m and G08 FAIL remain. Full-source Flutter 1,077 pass/ 6 skip, analyzer 0, Swift parse exit 0, Deno 161 and Python 12 pass. DEVELOPMENT CANDIDATE — NOT FROZEN; Benchmark 1B sealed and Benchmark 2 NOT TESTED. [Handoff](AGENT_B_GNSS_MEASUREMENT_IMPROVEMENT_REPORT_20261205.md) · [Exact pins, hashes, support and guards](agent_b_b8_joint_verification_20261205.json)

## Component selection continuation (not a freeze)

Current scoped locks and genuine prerequisites are recorded in [the component register](COMPONENT_SELECTION_LOCKS_20261205.md) and [linked selection disposition](LINKED_COMPONENT_SELECTION_20261205.md). New official native GeographicLib inverse1adddeb and source batch fidelity5b030eb replace the deficient first port. Conditional Apple motion sourcefa73536 adds native/activity bridge registration, original flag/time semantics and local-only source custody; no source coefficients/thresholds were changed. All old benchmark receipts/numbers remain historical at their pins. Full Flutter1,103 pass/6 skip, analyzer0, Swift parse, unsigned iOS device and simulator buildsPASS; no physical-device efficacy or fresh1A claim. Independent35 motion/persistence checks approved. One coordinated1A awaits the explicit shared motion dependency;1B sealed, Benchmark2 NOT TESTED, G08 historical FAIL, all interim scientific scopes remain declared.

## Targeted GroupA Round1 checkpoint (2026-12-05)

Current targeted-improvement executable5ce3e84 corrects only admission input geometry/support, preserving the initial02d353c scientific configuration and all published parameters. [Round1 report](GROUP_A_TARGETED_IMPROVEMENT_20261205.md) and [single full1A receipt](benchmark_1a_group_a_round1_20261205.json) distinguish initial/historical pins, scoped invariants and adverse outcomes. This is a development-candidate engineering checkpoint; scientific/physical/release gates stay open,1B sealed,2 NOT TESTED, no main/deployment/freeze.
