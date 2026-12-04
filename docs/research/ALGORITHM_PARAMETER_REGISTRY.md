# Aetron Core Engine — Algorithm Parameter Registry

**Baseline checkpoint:** `406d701f449913e56cd2f76d2ded38057671e0d3` (`origin/ekf`)  
**Governing rule:** Binding Source-Fidelity Rule ([MASTER_RESEARCH_PLAN.md](MASTER_RESEARCH_PLAN.md))  
**Status note:** Entries tagged `[TO BE REMOVED IN D1/D2]` reflect parameters present at `406d701` that are removed from canonical runtime dispatch in Steps 2–3. Entries tagged `UNSOURCED — interim` remain disclosed blockers preventing Final Core Engine Freeze.

---

## WP-02 — GPS Preprocessing

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| `maxSpeedMs` (P01 Live) | `3.5` (W) / `8.0` (R) / `22.0` (C) | m/s | `UNSOURCED — interim` (Finding 02.01) | W, R, C live admission | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:64-100` |
| `maxAccelerationMs2` (P01 Live) | `2.5` (W) / `4.5` (R) / `6.0` (C) | m/s² | `UNSOURCED — interim` (Finding 02.01) | W, R, C live admission | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:65-101` |
| `maxAccuracyMeters` (P01 Live) | `25.0` (W, R) / `30.0` (C) | m | `UNSOURCED — interim` (Finding 02.01) | W, R, C live admission | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:66-102` |
| `minSegmentMeters` (P01 Live) | `0.8` (W) / `1.2` (R) / `2.5` (C) | m | `UNSOURCED — interim` (Finding 02.01) | W, R, C live admission | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:67-103` |
| `outageGapThresholdSeconds` | `5.0` | s | `UNSOURCED — interim` (Finding 02.01/05.02) | W, R, C gap reset | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:46` |
| `acuteHeadingReversalThresholdDeg` | `140.0` (W, R) / `130.0` (C) | deg | `UNSOURCED — interim` (Finding 02.02) | W, R, C spike reversal | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:71-107` |
| `stayPointMaxDistanceMeters` / `MinDurationSeconds` | `8.0 / 10.0 / 12.0` m; `10.0` s | m, s | `UNSOURCED — interim` (Finding 02.07; Zheng uses 200 m / 20 min) | Batch stay detector | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:68-105` |
| `medianWindowSize` (P01 Batch) | `5` samples (`>= 3` neighbors, `max(12 m, 3*median, 2*acc)`) | samples | `UNSOURCED — interim` (Finding 02.06) | Offline batch cleaning | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:48` |
| Stock GPS initial accuracy ceiling | `18.0` (W) / `16.0` (R) / `20.0` (C) | m | `UNSOURCED — interim` (Finding 02.04) | W, R, C live tracking | `lib/features/workout/domain/services/workout_tracking_engine.dart:829-834` |
| Stock GPS subsequent accuracy ceiling | `50.0` (W) / `42.0` (R) / `32.0` (C) | m | `UNSOURCED — interim` (Finding 02.04) | W, R, C live tracking | `lib/features/workout/domain/services/workout_tracking_engine.dart:394` |
| Stock GPS hard speed & reversal | `80.0` (`×1.2` implied); `>120°` if `<20.0 m` | m/s, deg, m | `UNSOURCED — interim` (Finding 02.04) | W, R, C live tracking | `lib/features/workout/domain/services/workout_tracking_engine.dart:525` |

## WP-03 & WP-04 — GNSS Correction & State Estimation

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| `acceptedGnss` | Identity projection (no filter parameters) | — | Apple `CLLocation` / Android `Location` contract (Target D1) | W (active), R & C (D1 target) | `lib/features/workout/domain/services/gps_smoothing_service.dart:102-112` |
| Heading EKF `processPosStd` / `SpeedStd` / `HeadingStd` | `0.6`, `1.2`, `0.5` | m/√s, m/s^1.5, rad/√s | `UNSOURCED — interim` (`[TO BE REMOVED FROM DEFAULT IN D1]`, Finding 04.02) | R only at `406d701` (diagnostic after D1) | `lib/features/workout/domain/services/gps_smoothing_service.dart:86-88` |
| Heading EKF NIS thresholds | `<= 5.991` nominal; `(5.991, 13.816]` inflate; `> 13.816` reject (`4th` critical re-anchor `2a`) | χ² (2 DoF) | Piché Eq. (7) defines χ² statistic; decision bands/inflation/4th-fix re-anchor `UNSOURCED` (`[BYPASSED IN D1]`, Findings 03.03, 03.08, 03.10) | R only at `406d701` (diagnostic after D1) | `lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart:207-282` |
| Heading EKF maneuver/deadband | `> 15°/s`, scale `min(4, 1 + 0.8*(turn/15)^2)`, `< 1.2 m/s` null heading | deg/s, m/s | `UNSOURCED` (`[BYPASSED IN D1]`, Findings 03.06, 03.07, 03.09) | R only at `406d701` | `lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart:155-205` |
| Cartesian CV `processAccelStd`, `rMinVar`, `rMaxVar`, `maxGapSec` | `1.0` m/s², `1.0` m², `2500.0` m², `5.0` s | m/s², m², s | `UNSOURCED` (`[BYPASSED IN D1]`, Finding 04.04) | C only at `406d701` (diagnostic after D1) | `lib/features/workout/domain/services/ekf/innovation_adaptive_filter.dart:78-88` |

## WP-05 — GPS Distance Estimation

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Client Haversine Earth radius | `6,378,137.0` | m | NGA WGS84 semimajor axis (via `geolocator_platform_interface` 4.2.8) | W, R, C live edges | `lib/features/workout/domain/services/workout_tracking_engine.dart:329` |
| Worker Haversine Earth radius | `6,371,000` | m | Standard mean Earth sphere radius (`R_mean`) | Backend raw GPS audit | `backend/supabase/functions/deterministic-finalize-worker/index.ts:2176` |
| Minimum accepted edge | `0.35` (W) / `0.30` (R) / `0.30` (C; `1.50` documented) | m | `UNSOURCED — interim` (Finding 05.02/05.05) | W, R, C edge admission | `lib/features/workout/domain/services/workout_tracking_engine.dart:803-809` |
| Sparse gap speed screen | `d/dt < 0.3` m/s when `dt > 5.0` s | m/s, s | Adapted from Pedrelli `doi:10.3389/fpsyt.2020.584711` A.3 (`UNSOURCED` for workout edges, Finding 05.02) | W, R, C sparse edges | `lib/features/workout/domain/services/workout_tracking_engine.dart:170-191` |

## WP-06 — Trajectory Reconstruction

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Fritsch–Carlson S2 bound | Radius squared `<= 9` (`alpha^2 + beta^2 <= 9`, Bessel endpoint/interior slopes) | dimensionless | Fritsch & Carlson (1980) `doi:10.1137/0717021` §4, Fig. 4d | W, R, C display-only gaps (`2–15 s`) | `lib/features/workout/domain/services/trajectory_reconstruction/fritsch_carlson_spline.dart:15-54` |

## WP-07, WP-08 & WP-09 — Step Detection & False Motion

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Forest Oak sampling & bout | `10` Hz (`100,000 µs`), `100` samples (`10 s`), min `3 s`, `9.80665` m/s², `0.05` Hz grid (`[1.4, 2.3]` Hz, bins `18..36`), floor `10 * Float32 eps` | Hz, s, m/s² | Onnela Lab Forest Oak (`doi:10.2196/47646`, `45fb410`) | Walking canonical steps (causal 10 s adapter) | `lib/core/services/sensor/forest_oak_step_detector.dart:12-19, 196, 275-276` |
| Xu Running Observer (non-canonical) | `50` Hz (`20,000 µs`), gap reset `250,000 µs`, block `50`, bands `1.6/1.8/3.5` Hz, peaks `10.6/11.0/11.6` m/s², contrast `0.08174224971368503` m/s² | Hz, µs, m/s² | Xu (`doi:10.3390/rs14122926` Table 1); contrast threshold is Aetron observer heuristic (Findings 08.03–08.05) | Running observer-only | `lib/core/services/sensor/xu_running_step_detector.dart:10-186` |

## WP-10 — Cadence Estimation

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Count-to-cadence conversion | `60 * steps / durationSec` | spm | Exact mathematical unit conversion | W, R supported interval & session average | `lib/core/services/cadence_calculator_service.dart` |
| Native scalar conversion | `currentCadence * 60` | spm | Apple `CMPedometerData.currentCadence` (steps/s) | W, R live iOS scalar | `ios/Runner/AetronStepSensorPlugin.swift:158-159` |
| Trailing fallback window & cap | `window = 6` s, `minDuration = 1.5` s, `inactivity = 4` s, `kMaxCadenceSpm = 270.0` | s, spm | `UNSOURCED — interim` (Finding 10.02) | W, R fallback cadence | `lib/core/services/cadence_calculator_service.dart:31-42` |
| Generic step burst gate | `deltaCount > 5` and `rate > 4.5` steps/s; stale `15` s; emit `300` ms | steps/s, s, ms | `4.5 steps/s` `UNSOURCED — interim` (Finding 10.03); `15 s`/`300 ms` engineering | Generic plugin path (bypassed by native ordered Android/iOS batches) | `lib/core/services/step_tracking_service.dart:18-21, 119` |

## WP-11 — Step Length & Indoor Distance

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Pratama Walking height prior | `0.415 * H` (male), `0.413 * H` (female), `H > 0` | m | Pratama et al. (2012) `doi:10.1109/ICSEngT.2012.6339316` §II.D Eq. (3) | Walking with valid owner profile (Target D2 across all cadence/modes) | `lib/features/workout/domain/services/research_walking_step_length.dart:13-24` |
| Apple `CMPedometerData.distance` | Cumulative meters (delta >= 0) | m | Apple Core Motion specification | W (no profile) & R when `isDistanceAvailable` (Target D2) | `ios/Runner/AetronStepSensorPlugin.swift` (added in Step 3) |
| Aetron Walking OLS fit (Renaudin Eq. 8) | `a = 0.13276343484996747`, `b = 0.02165970371270505`, `c = 0.27545807799439775` (`160–188 cm`, `94–144 spm`) | m | `UNSOURCED — Aetron SLEDataset2 fit` (`[TO BE REMOVED IN D2]`, Finding 11.02) | Active at `406d701`; removed in Step 3 | `lib/features/workout/domain/services/research_walking_step_length.dart:8-10` |
| Aetron Running OLS fit (Renaudin Eq. 8) | `a = 0.3210564550962659`, `b = 0.7252540911327735`, `c = -1.680950042382748` (`162.7–187.2 cm`, `143–223 spm`) | m | `UNSOURCED — Aetron RBDS fit` (`[TO BE REMOVED IN D2]`, Finding 11.03) | Active at `406d701`; removed in Step 3 | `lib/features/workout/domain/services/research_running_step_length.dart:9-11` |
| Dataset-mean fallback constants | W `1.8835808833567846 Hz` / `0.754066389702336 m`; R `2.868713395240551 Hz` / `1.213448418900747 m` | Hz, m | `UNSOURCED — Aetron cohort means` (`[TO BE REMOVED IN D2]`, Finding 11.04) | Active at `406d701`; removed in Step 3 | `lib/features/workout/domain/services/research_step_length_fallback.dart:12-15` |
| Legacy stride defaults & factors | W `0.68/0.73 m`, `0.40/0.43 * H`; R `0.85/0.93 m`, `0.62/0.67 * H`; clamp `[0.50, 1.50]` | m | `UNSOURCED — legacy` (`[TO BE REMOVED IN D2]`, Finding 11.06) | Active fallback at `406d701`; removed in Step 3 | `lib/features/workout/presentation/screens/record/record_providers.dart:85-113` |

## WP-12 — Stop Detection & Auto-Pause

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| GPS stationary radius & freeze | Radius `2.2` (W) / `2.6` (R) / `3.5` (C); Freeze `1.6` (W) / `2.0` (R) / `2.5` (C); Speed `< 0.8` m/s | m, m/s | `UNSOURCED — interim` (Finding 12.01) | W, R, C live stillness & display hold | `lib/features/workout/domain/services/gps_smoothing_service.dart:165, 270, 403-425` |
| Auto-Pause step/indoor timers | `3 s` step fallback; `8 s` indoor watchdog | s | Aetron System Engineering policy | W, R, C Auto-Pause workflow | `lib/features/workout/presentation/screens/record/record_providers.dart` |

## WP-13 — Indoor/Outdoor Detection

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Civil twilight solar boundary | `-6°` geometric solar center elevation (NOAA Day ODS `1901–2099`) | deg | NOAA GML Solar Calculations & USNO Civil Twilight | W, R, C advisory daytime context | `lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart:341-351` |
| Android GPS-only cue | `< 5 m` outdoor, `> 5 m` indoor, `== 5 m` / invalid / iOS → `unknown` | m | DeepIOD §4.5 Eq. (34) / Table 4 (Android-only domain) | Android fallback advisory (`conf=0`) | `lib/features/iod/domain/services/iod_composite_classifier.dart:298-335` |
| CIOD HMM transitions & thresholds | `pStayOut = 0.985` (normal) / `0.930` (fast); `_kMagIoValThreshold = 0.200`, `_kIosMlpValThreshold = 0.700`; emission weights | prob | `UNSOURCED — interim` (Findings 13.02–13.05) | W, R, C advisory IOD classifier | `lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart:337, 476-477` |

## WP-15 — Workout Metrics & Energy

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Gross energy equation | `kcal = MET * massKg * (activeSeconds / 3600)` (valid owner mass required) | kcal | Adult Compendium 2024 Workbook (`Adult Corrected METs!N4`, `doi:10.1016/j.jshs.2023.10.010`) | W, R, C terminal & live energy | `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:239-287` |
| Exact Compendium Running ranges | `[4.0, 4.2]→12028 (6.5)`, `[4.3, 4.8]→12029 (7.8)`, `[5.0, 5.2]→12030 (8.5)`, `[5.5, 5.8]→12045 (9.0)`, `[6.0, 6.3]→12050 (9.3)`, `[9.3, 9.6]→12115 (14.8)` mph (`1.609344 km/mi`) | mph, MET | Adult Compendium 2024 Running table (`pacompendium.com/running/`) | Running positive matched speed | `lib/features/profile/domain/entities/user_profile.dart:121-141` |
| Legacy midpoint speed-MET bands | W `2.0..4.95 mph`; R `3.85..13.5 mph`; C `<10..>20 mph` | mph, MET | `UNSOURCED — interim` continuous bands & missing context (Findings 15.04, 15.06, 15.08) | Legacy/unmatched speeds | `lib/features/profile/domain/entities/user_profile.dart:144-194` |

## WP-16 — Backend Audit

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Raw GPS audit gap & accuracy caps | `GAP = 5 s`, `HARD_GAP = 90 s`, `HIGH = 20 m`, `POOR = 50 m`, `MAX = 100 m`, `MIN_SEG = 0.75 m` | s, m | `UNSOURCED — interim` (Finding 16.04) | Backend raw audit only | `backend/supabase/functions/deterministic-finalize-worker/index.ts:125-131` |
| Segment pace & speed audit bands | W `300–1800 s/km`, `9 km/h`; C `180–900 s/km`, `20 m/s` (`72 km/h`) | s/km, km/h | `20 m/s` Cycling cap cited from Bergman §2.1 (`doi:10.1111/tgis.12192`); pace bands `UNSOURCED — interim` (Finding 16.05) | Backend segment audit only | `backend/supabase/functions/deterministic-finalize-worker/index.ts:1985-2005` |
