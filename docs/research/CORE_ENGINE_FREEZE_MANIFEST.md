# Aetron Core Engine — Development Candidate Freeze Manifest

**Status:** **`DEVELOPMENT CANDIDATE — NOT FROZEN`**  
**Date:** 2026-12-05  
**Research Integration Branch:** `ekf`  
**Production Branch (`main`):** Untouched (zero merge, push, or deployment authorized)  
**Baseline Anchor:** `406d701f449913e56cd2f76d2ded38057671e0d3` (`32fc021` is ancestor)  
**Measured Candidate Runtime Pin:** `9f6a36ef7b2410c9138b80a6a5932bb07ff4f889` (`T2` `40c7da4` + `T3` `b09980b` + `T3` recovery-boundary fix `78ed461`)

This manifest consolidates the WP-01–16 source-fidelity Core Engine configuration on `ekf`, its verification checks, the paired Benchmark 1A evaluation (`T4b` `a44c74c`), and every open scientific, input, licensing, and physical gate preventing freeze or promotion to `main`.

---

## 1. Selected WP-01–16 Configuration Snapshot

| WP | Layer / Responsibility | Selected / Current Method on `ekf` | Primary Code Location(s) | Activity Scope | Provenance & Gate Disposition |
|---|---|---|---|---|---|
| `WP-01` | Sensor Acquisition, Time Alignment & Contracts | Platform `geolocator` + iOS `CMPedometer` (`isDistanceAvailable`, cumulative `distance`) + IMU stream + `MotionAccounting` | `ios/Runner/AetronStepSensorPlugin.swift`, `lib/core/services/sensor/native_step_sensor_adapter.dart`, `lib/core/services/location_tracking_service.dart`, `lib/core/services/step_tracking_service.dart` | W, R, C | **CONDITIONAL / ADAPTATION** (`STEP_MISSING` / clock contracts tested; no synchronized 100 Hz live gyro+accel) |
| `WP-02` | GNSS Live Admission & Batch Trajectory Cleaning | P01 kinematic thresholds (live) & `BatchTrajectoryPreprocessor` median filter (batch) | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart`, `workout_tracking_engine.dart`, `trajectory_preprocessor.dart` | W, R, C | **EVIDENCE_GAP** (interim `02.01`/`02.02`/`02.04`/`02.06` thresholds retain freeze block; `T7d`) |
| `WP-03` | GNSS Display Coordinate Smoothing | D1: `acceptedGnss` (`GpsSmoothingService.smoothAcceptedPoint`) across all activities; Heading EKF / Cartesian CV retained non-release only | `lib/features/workout/domain/services/gps_smoothing_service.dart` | W, R, C | **SELECTED (D1)** — `isStationary` shared with WP-12 evidence (`T6b-pre` finding) |
| `WP-04` | Activity State Estimator Dispatch | D1: `GpsSmoothingService.forActivity` returns `GpsFilterAlgorithm.acceptedGnss` for Walking, Running, and Cycling; audit `accepted_gnss` | `lib/features/workout/domain/services/gps_smoothing_service.dart`, `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart` | W, R, C | **SELECTED (D1)** (`40c7da4`; Cycling max error trade-off `33.601 -> 50.759 m`) |
| `WP-05` | Canonical GNSS Distance Accumulation | Accepted GNSS inter-point geodesic distance (`Geolocator.distanceBetween`, WGS-84 ellipsoid) + unresolved-edge suppression | `lib/features/workout/domain/services/workout_tracking_engine.dart`, `lib/features/workout/presentation/screens/record/record_providers.dart` | W, R, C | **RETAIN_ENGINEERING / EVIDENCE_GAP** (`T7d`: `05.02`/`05.05` ownership gaps remain open) |
| `WP-06` | Display Route Reconstruction (Offline) | Fritsch–Carlson monotone cubic S2 interpolation on eligible dense gaps (`display-only`) | `lib/features/workout/domain/services/trajectory_reconstruction/fritsch_carlson_spline.dart`, `workout_session_finalizer.dart` | W, R, C | **SELECTED** (mathematical spec verified; display-only ownership enforced) |
| `WP-07` / `WP-09` | Step Detection & Walking/Running Step Source | Walking: Forest Oak IMU primary + OS pedometer fallback; Running: native OS pedometer only (`xuRunning` observational); Cycling: 0 steps | `lib/core/services/sensor/forest_oak_step_detector.dart`, `research_walking_step_sensor_adapter.dart`, `step_tracking_service.dart` | W, R, C | **G08 FAIL / BLOCKED** (`ShakeUnlock` `77/290` sitting, `78/290` standing false steps; SmartStep blocked by input/license/`ONNX`; `T7b`) |
| `WP-08` | Step Acquisition Timing & Pause/Resume Boundary | Capture-timestamp monotonicity, pause-offset isolation, no future/pre-resume credit | `lib/core/services/step_tracking_service.dart`, `record_providers.dart` | W, R | **RETAIN_ENGINEERING** (`G-a PASS` 1,752/1,752) |
| `WP-10` | Instantaneous & Average Cadence | Platform OS pedometer cadence when available; generic-plugin fallback rate with `4.5 steps/s` burst gate | `lib/core/services/step_tracking_service.dart`, `native_step_sensor_adapter.dart` | W, R | **EVIDENCE_GAP / DEVICE_EVIDENCE** (`OxfordWPD` MAE `19.585 spm`; `10.02`/`10.03` audit in `T7c`) |
| `WP-11` | Step-Lane Distance Estimation (D2) | Walking + valid owner profile (`heightCm`, `male`/`female`): Pratama et al. (2012) Eq. (3) (`pratama_2012_eq3`); Walking w/o profile & Running: `CMPedometerData.distance` delta (`apple_cmpedometer_distance`); missing input: `0.0 m` (`unavailable`); Cycling: `0.0 m` | `lib/features/workout/domain/services/research_walking_step_length.dart`, `native_step_sensor_adapter.dart`, `record_providers.dart`, `workout_session_finalizer.dart` | W, R, C | **SELECTED (D2)** (`b09980b` + `78ed461`; Aetron OLS fits/cohort means/legacy stride removed from `lib/`) |
| `WP-12` | Stillness Detection & Auto-Pause | Interim GNSS speed/duration gate (`gps_smoothing_service.dart:160` `isStationary`) + Oak quiet-interval watchdog | `lib/features/workout/domain/services/gps_smoothing_service.dart`, `record_providers.dart` | W, R, C | **BLOCKED** (`SHL` stillness F1 `17.20%`; shared `isStationary` feeds Record distance suppression & motion accounting; `T6b-pre` & `T7d`) |
| `WP-13` | Indoor / Outdoor Classification | Advisory 3-state HMM/threshold classifier + NOAA/USNO solar elevation (no autonomous distance credit without step availability) | `lib/features/iod/...`, `workout_environment_controller.dart` | W, R, C | **BLOCKED** (`SHL` indoor F1 `0.00%`; `13.02`–`13.05` & missing lux/C/N0/doorway channels; `T7d`) |
| `WP-14` | GPS / Step / Reconstruction Orchestration & Coverage | GNSS-first recorded distance, explicit fallback boundary (`recoveringFromSteps` checks unavailable flag too), `MeasurementCoverage` availability partition | `lib/features/workout/presentation/screens/record/record_providers.dart`, `workout_session_finalizer.dart`, `measurement_coverage_contract.dart` | W, R, C | **RETAIN_ENGINEERING / CONDITIONAL** (`T3` `78ed461` restored recovery boundary on 398 missing-profile W sessions) |
| `WP-15` | Energy Expenditure & Compendium MET | Compendium MET formula over `supportedMovingMs` & valid owner mass (`kcal` `unavailable` when mass missing) | `lib/features/auth/domain/entities/user_profile.dart`, `backend/supabase/functions/_shared/compendium_met.ts`, `workout_session_finalizer.dart` | W, R, C | **STANDARD_VERIFIED / EVIDENCE_GAP** (`T7a` W/C mapping screen `EVIDENCE_GAP`, formula & non-energy checks verified) |
| `WP-16` | Deterministic Backend Worker & Custody Reconciliation | Deno finalizer worker (`recorded_gps_distance`, `step_distance_unavailable`, 3 m/s pace bounds, exact-key GPS custody) | `backend/supabase/functions/deterministic-finalize-worker/index.ts`, `route-correction-worker/...` | W, R, C | **RETAIN_ENGINEERING / OPEN AUDIT** (`T4b` `G-d` `117 -> 6`; `T5b` Cambridge 3-case trace; `16.05` pace bounds interim) |

---

## 2. Pinned Checkpoint Timeline on `ekf`

| Checkpoint | SHA | Description |
|---|---|---|
| `T0` | `406d701f449913e56cd2f76d2ded38057671e0d3` | Baseline sync (`32fc021` is ancestor); Benchmark 1A `PRE` arm |
| `T1` | `5e93b288f2e73dae3e0dbcf9d0a476df9169884b` | Initial selection pass (`INITIAL_ALGORITHM_SELECTION.md`, parameter registry, reproduction & integration matrices) |
| `T2` | `40c7da404cc77bd2b7803a6397712d80355ba34c` | D1 WP-04 `acceptedGnss` live display unification across W/R/C |
| `T4a` | `4a04f18` | Benchmark 1A pre-registration draft & regression guard specification |
| `T5b` | `1a50f4a` | WP-16 Cambridge 3-case custody mismatch trace & historical worker reproduction |
| `T6a` | `dce8177` | Benchmark 1B (`BLOCKED`) & Benchmark 2 (`NOT TESTED`) reports |
| `T5a` (draft) | `6fbc42b` | Initial Targeted Improvement Register |
| `T3` | `b09980b544dccf06fe413ee9c3204aeb602e203e` | D2 WP-11 source-fidelity step distance & iOS `CMPedometerData.distance` bridge (merged `26c90fa`, board `47c4ee0`) |
| `T6b-pre` | `cfe2cae` | Post-integration registry/matrix alignment, Master Plan links, and `isStationary` coupling finding |
| `T7a`–`T7d` | `8d09d51` / `a193ec6` | WP-15 W/C mapping screen, WP-07/09 causal & native cards, WP-10 fallback cadence audit, WP-02/05/12/13 screening |
| `T3` (fix) | `78ed461` (merged `9f6a36ef7b2410c9138b80a6a5932bb07ff4f889`) | Preserve `recoveringFromSteps` & finalizer `hasUnavailableStepDistance` boundaries when step distance is unavailable; Benchmark 1A `POST` runtime pin |
| `T4b` | `a44c74cbdad3bcc78635ecd5482ca4f1c30eb4ac` | Paired 1,752-session Benchmark 1A replay (`406d701` vs `9f6a36e`), guards `G-a..G-d` PASS, `benchmark_1a_source_fidelity_20261205.json` |
| `T5a` + `T6b` | See git history at tip | Finalized `TARGETED_IMPROVEMENT_REGISTER.md`, this `CORE_ENGINE_FREEZE_MANIFEST.md`, `RESEARCH_EXECUTION_STATUS.md`, and `MASTER_RESEARCH_PLAN.md` freeze link |

---

## 3. Verification Suite Summary (Latest Executable Runtime `9f6a36e` & `T4b` Scorer)

| Check | Command | Latest Observed Result |
|---|---|---|
| Dart/Flutter static analysis | `flutter analyze --no-pub` | **0 issues** |
| iOS Swift plugin syntax check | `xcrun swiftc -parse ios/Runner/AetronStepSensorPlugin.swift` | **exit 0** (run at `T3` before unchanged-Swift `78ed461`) |
| Flutter unit, contract & widget tests | `flutter test --no-pub --exclude-tags external-data --concurrency=2` | **1,050 passed, 6 skipped (`external-data` / gated), 0 failed** |
| Supabase Deno worker & shared suites | `cd backend/supabase/functions && deno test --allow-read --allow-env .` | **155 passed, 0 failed** |
| Benchmark 1A scorer unit tests | `python3 -m unittest discover -s tooling/verification/integrated_benchmark -p 'test_final_integrated_score.py' -v` | **5 passed, 0 failed** |

---

## 4. Paired Benchmark 1A & Regression Guard Verdicts (`T4b` · `406d701` vs `9f6a36e`)

Full results and cohort tables are recorded in [BENCHMARK_1A_REPORT.md](BENCHMARK_1A_REPORT.md) and [benchmark_1a_source_fidelity_20261205.json](benchmark_1a_source_fidelity_20261205.json). **Protected Benchmark 1B payloads accessed: `0` (`protected_evaluation_opened: false`).**

- **`G-a` Step count equality:** **PASS** (`1,752 / 1,752` pairs identical across `pre.client == post.client == pre.worker == post.worker`).
- **`G-b` GNSS edge conservation:** **PASS** (`286 / 286` eligible pure-GNSS sessions exact at `1e-12` m; `1,466` inapplicable; `gps_live_distance_m` exact across all `1,752` pairs).
- **`G-c` Change boundary:** **PASS** (`0` unexpected changes across all `1,752` sessions; diffs strictly scoped to Running/Cycling `gps_algorithm`/`epochs` under D1 and Walking step-distance/`unavailable` availability/worker policy propagation across the `398` sessions shifted under D2).
- **`G-d` Walking worker parity:** **PASS** (1 mm disagreements reduced from `117` to **`6`**, resolving `111` cases [`3` Cambridge + `108` ShakeUnlock] with `0` new cases).
- **Observed trade-offs / support loss on host replay (`userProfile: null`, no Apple native distance):**
  - Cycling `TuWienBike` `phase_code_*`: D1 direct `accepted_gnss` raised max position error from `33.601 m` to `50.759 m` (`phase_code_masked` RMSE `5.776 -> 5.869 m`, MAE `4.399 -> 4.388 m`; `phase_code_native` RMSE `6.292 -> 6.217 m`).
  - Walking `Caramaschi`: `Caramaschi:integrated` MAE changed `44.722 -> 57.191 m`; `Caramaschi:partial` avail MAE `93.758 -> 107.877 m` (`n=52`) with `5` zero-GNSS sessions becoming `unavailable`; `350` Walking sessions shifted from `partial_estimate` to `unavailable`.
  - Walking `ShakeUnlock`: false nuisance distance dropped to `0` (`55 -> 0` sitting, `53 -> 0` standing), while false steps stayed unchanged (`77/290` sitting = `986`, `78/290` standing = `976`).

---

## 5. Mandatory Freeze & Production Release Blockers (`main` Remained Untouched)

1. **`G08 FAIL`:** Stationary missing-GNSS Walking nuisance remains unmitigated (`77/290` sitting, `78/290` standing false-step trials). Robust SmartStep remains **BLOCKED** pending synchronized/calibrated 6-axis 100 Hz mobile input, resolved AGPL-3.0/GPLv3/ONNX licensing, and verified iOS CoreML/ONNX execution (`wp09_robust_smartstep_screen_20261204.json`).
2. **Interim Unsourced Parameters:** `02.01`/`02.02`/`02.04`/`02.06` (GNSS admission & batch median), `10.03` (generic plugin `4.5 steps/s` burst gate), `12.01` (GNSS stillness, SHL stillness F1 `17.20%`, plus `GpsSmoothingService.isStationary` shared measurement coupling flagged in `T6b-pre`), `13.02`–`13.05` (IOD HMM/emission weights, SHL indoor F1 `0.00%`), `15.04`/`15.08` (Compendium W/C mapping), and `16.05` (worker pace bounds).
3. **Benchmark 1B `BLOCKED`:** Protected integrated evaluation cannot open (`0` payloads opened) without an approved eligible protected integrated roster ([BENCHMARK_1B_REPORT.md](BENCHMARK_1B_REPORT.md)).
4. **Benchmark 2 `NOT TESTED`:** 14 physical iPhone scenarios and 18 measuring-wheel pilot slots await owner hardware execution ([BENCHMARK_2_REPORT.md](BENCHMARK_2_REPORT.md)), including live verification of `CMPedometerData.distance` and profile-bound Pratama Eq. (3) in the field.

Per project governance (`AGENTS.md`), no freeze sign-off, merge, push, or deployment to `main` is permitted until these blockers are resolved and authorized.
