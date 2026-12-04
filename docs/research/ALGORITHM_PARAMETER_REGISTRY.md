# Aetron Core Engine — Algorithm Parameter Registry

**Runtime checkpoints:** D1 `40c7da4`, D2 `b09980b544dccf06fe413ee9c3204aeb602e203e`, measured runtime `9f6a36e` after recovery fix `78ed461`. Code line anchors below were checked on this source tree.
**Governing rule:** Binding Source-Fidelity Rule ([MASTER_RESEARCH_PLAN.md](MASTER_RESEARCH_PLAN.md))
**Status:** `DEVELOPMENT CANDIDATE — NOT FROZEN`. Entries marked `UNSOURCED — interim` remain freeze blockers. Historical and diagnostic parameters are listed separately below.

---

## WP-02 — GPS Preprocessing

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| `maxSpeedMs` (P01 Live) | `3.5` (W) / `8.0` (R) / `22.0` (C) | m/s | `UNSOURCED — interim` (Finding 02.01) | W, R, C live admission | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:64`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:82`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:100` |
| `maxAccelerationMs2` (P01 Live) | `2.5` (W) / `4.5` (R) / `6.0` (C) | m/s² | `UNSOURCED — interim` (Finding 02.01) | W, R, C live admission | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:65`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:83`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:101` |
| `maxAccuracyMeters` (P01 Live) | `25.0` (W, R) / `30.0` (C) | m | `UNSOURCED — interim` (Finding 02.01) | W, R, C live admission | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:66`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:84`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:102` |
| `minSegmentMeters` (P01 Live) | `0.8` (W) / `1.2` (R) / `2.5` (C) | m | `UNSOURCED — interim` (Finding 02.01) | W, R, C live admission | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:67`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:85`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:103` |
| `outageGapThresholdSeconds` | `5.0` | s | `UNSOURCED — interim` (Finding 02.01/05.02) | W, R, C gap reset | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:46` |
| `acuteHeadingReversalThresholdDeg` | `140.0` (W, R) / `130.0` (C) | deg | `UNSOURCED — interim` (Finding 02.02) | W, R, C spike reversal | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:71`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:107` |
| `stayPointMaxDistanceMeters` / `MinDurationSeconds` | `8.0 / 10.0 / 12.0` m; `10.0` s | m, s | `UNSOURCED — interim` (Finding 02.07; Zheng uses 200 m / 20 min) | Batch stay detector | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:68`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:86`, `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:104` |
| `medianWindowSize` (P01 Batch) | `5` samples (`>= 3` neighbors, `max(12 m, 3*median, 2*acc)`) | samples | `UNSOURCED — interim` (Finding 02.06) | Offline batch cleaning | `lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart:48` |
| Stock GPS initial accuracy ceiling | `18.0` (W) / `16.0` (R) / `20.0` (C) | m | `UNSOURCED — interim` (Finding 02.04) | W, R, C live tracking | `lib/features/workout/domain/services/workout_tracking_engine.dart:826` |
| Stock GPS subsequent accuracy ceiling | `50.0` (W) / `42.0` (R) / `32.0` (C) | m | `UNSOURCED — interim` (Finding 02.04) | W, R, C live tracking | `lib/features/workout/domain/services/workout_tracking_engine.dart:813` |
| Stock GPS hard speed & reversal | `80.0` (`×1.2` implied); `>120°` if `<20.0 m` | m/s, deg, m | `UNSOURCED — interim` (Finding 02.04) | W, R, C live tracking | `lib/features/workout/domain/services/workout_tracking_engine.dart:525` |

## WP-03 & WP-04 — GNSS Correction & State Estimation

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| `acceptedGnss` | Admitted coordinate, subject to stationary marker hold | — | Apple `CLLocation` / Android `Location` position contract; D1 `40c7da4` | W/R/C Record defaults; non-release diagnostic override available | `lib/features/workout/domain/services/gps_smoothing_service.dart:104` (factory), `lib/features/workout/domain/services/gps_smoothing_service.dart:273` (coordinate branch), `lib/features/workout/presentation/screens/record/record_providers.dart:315` (session dispatch) |

## WP-05 — GPS Distance Estimation

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Client Haversine Earth radius | `6,378,137.0` | m | NGA WGS84 semimajor axis (via `geolocator_platform_interface` 4.2.8) | W, R, C live edges | `lib/features/workout/domain/services/workout_tracking_engine.dart:391` |
| Worker Haversine Earth radius | `6,371,000` | m | Standard mean Earth sphere radius (`R_mean`) | Backend raw GPS audit | `backend/supabase/functions/deterministic-finalize-worker/index.ts:2176` |
| Minimum accepted edge | `0.35` (W) / `0.30` (R) / `0.30` (C; `1.50` documented) | m | `UNSOURCED — interim` (Finding 05.02/05.05) | W, R, C edge admission | `lib/features/workout/domain/services/workout_tracking_engine.dart:800` |
| Sparse gap speed screen | `d/dt < 0.3` m/s when `dt > 5.0` s | m/s, s | Adapted from Pedrelli `doi:10.3389/fpsyt.2020.584711` A.3 (`UNSOURCED` for workout edges, Finding 05.02) | W, R, C sparse edges | `lib/features/workout/domain/services/workout_tracking_engine.dart:173` |

## WP-06 — Trajectory Reconstruction

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Fritsch–Carlson S2 bound | Radius squared `<= 9` (`alpha^2 + beta^2 <= 9`, Bessel endpoint/interior slopes) | dimensionless | Fritsch & Carlson (1980) `doi:10.1137/0717021` §4, Fig. 4d | W, R, C display-only gaps (`2–15 s`) | `lib/features/workout/domain/services/trajectory_reconstruction/fritsch_carlson_spline.dart:15` |

## WP-07, WP-08 & WP-09 — Step Detection & False Motion

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Forest Oak sampling & bout | `10` Hz (`100,000 µs`), `100` samples (`10 s`), min `3 s`, `9.80665` m/s², `0.05` Hz grid (`[1.4, 2.3]` Hz, bins `18..36`), floor `10 * Float32 eps` | Hz, s, m/s² | Onnela Lab Forest Oak (`doi:10.2196/47646`, `45fb410`) | Walking canonical steps (causal 10 s adapter) | `lib/core/services/sensor/forest_oak_step_detector.dart:12`, `lib/core/services/sensor/forest_oak_step_detector.dart:275` |
| Xu Running Observer (non-canonical) | `50` Hz (`20,000 µs`), gap reset `250,000 µs`, block `50`, bands `1.6/1.8/3.5` Hz, peaks `10.6/11.0/11.6` m/s², contrast `0.08174224971368503` m/s² | Hz, µs, m/s² | Xu (`doi:10.3390/rs14122926` Table 1); contrast threshold is Aetron observer heuristic (Findings 08.03–08.05) | Running observer-only | `lib/core/services/sensor/xu_running_step_detector.dart:10` |

## WP-10 — Cadence Estimation

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Count-to-cadence conversion | `60 * steps / durationSec` | spm | Exact mathematical unit conversion | W, R supported interval & session average | `lib/core/services/cadence_calculator_service.dart:159` |
| Native scalar conversion | `currentCadence * 60` | spm | Apple `CMPedometerData.currentCadence` (steps/s) and unit conversion | W/R live iOS scalar | `ios/Runner/AetronStepSensorPlugin.swift:158` (source), `lib/core/services/cadence_calculator_service.dart:125` (conversion) |
| Trailing fallback window & cap | `window = 6` s, `minDuration = 1.5` s, `inactivity = 4` s, `kMaxCadenceSpm = 270.0` | s, spm | `UNSOURCED — interim` (Finding 10.02) | W, R fallback cadence | `lib/core/services/cadence_calculator_service.dart:31` |
| Generic step burst gate | `deltaCount > 5` and `rate > 4.5` steps/s; stale `15` s; emit `300` ms | steps/s, s, ms | `4.5 steps/s` `UNSOURCED — interim` (Finding 10.03); `15 s`/`300 ms` engineering | Generic plugin path (bypassed by native ordered Android/iOS batches) | `lib/core/services/step_tracking_service.dart:18`, `lib/core/services/step_tracking_service.dart:498` |

## WP-11 — Step Length & Indoor Distance

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Pratama Walking height prior | `0.415 * H` (male), `0.413 * H` (female), finite `H > 0` | m per individual step, H in m | Pratama et al. (2012) `doi:10.1109/ICSEngT.2012.6339316` §II.D Eq. (3); D2 `b09980b` | Walking valid owner-bound height/group, all cadence and step-distance lanes | `lib/features/workout/domain/services/research_walking_step_length.dart:11` (formula at 17/18), `lib/features/workout/presentation/screens/record/record_providers.dart:2115` (owner check), `lib/features/workout/presentation/screens/record/record_providers.dart:2131` (credit) |
| Apple `CMPedometerData.distance` | Available finite nonnegative cumulative meters, monotonic session baseline and batch delta | m | Apple Core Motion specification; D2 `b09980b` | Walking without eligible profile and Running, when native distance is available | `ios/Runner/AetronStepSensorPlugin.swift:46` (availability), `ios/Runner/AetronStepSensorPlugin.swift:163` (read), `ios/Runner/AetronStepSensorPlugin.swift:172` (event), `lib/core/services/sensor/native_step_sensor_adapter.dart:143` (validation/rebase), `lib/core/services/step_tracking_service.dart:562` (delta), `lib/features/workout/presentation/screens/record/record_providers.dart:2142` (credit) |
| Missing step-distance input | Add `0 m`; retain steps, source `unavailable`, sticky missing-distance flag | m / availability | Explicit missingness contract; D2 `b09980b` | W/R without eligible Pratama or native distance. Cycling adds no step meters | `lib/features/workout/presentation/screens/record/record_providers.dart:2155`, `lib/features/workout/presentation/screens/record/record_providers.dart:2174`, `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:426`, `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:668` |

## WP-12 — Stop Detection & Auto-Pause

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| GPS stationary radius & freeze | Radius `2.2` (W) / `2.6` (R) / `3.5` (C); marker freeze `1.6` (W) / `2.0` (R) / `2.5` (C); speed branch `<= 0.8` m/s, with mode/flag-dependent time condition | m, m/s | `UNSOURCED — interim` (Finding 12.01) | W/R/C shared accepted-fix stillness and marker hold; Record consumes the stationary flag for distance suppression and motion accounting | `lib/features/workout/domain/services/gps_smoothing_service.dart:160`, `lib/features/workout/domain/services/gps_smoothing_service.dart:401`, `lib/features/workout/domain/services/gps_smoothing_service.dart:413`, `lib/features/workout/presentation/screens/record/record_providers.dart:2283` |
| Auto-Pause step/indoor timers | `3 s` step fallback; `8 s` indoor watchdog | s | Aetron System Engineering policy | W/R/C Auto-Pause workflow | `lib/features/workout/presentation/screens/record/record_providers.dart:193` |

## WP-13 — Indoor/Outdoor Detection

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Civil twilight solar boundary | `-6°` geometric solar center elevation (NOAA Day ODS `1901–2099`) | deg | NOAA GML Solar Calculations & USNO Civil Twilight | W, R, C advisory daytime context | `lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart:344` |
| Android GPS-only cue | `< 5 m` outdoor, `> 5 m` indoor, `== 5 m` / invalid / iOS → `unknown` | m | DeepIOD §4.5 Eq. (34) / Table 4 (Android-only domain) | Android fallback advisory (`conf=0`) | `lib/features/iod/domain/services/iod_composite_classifier.dart:307` |
| CIOD HMM transitions & thresholds | `pStayOut = 0.985` (normal) / `0.930` (fast); `_kMagIoValThreshold = 0.200`, `_kIosMlpValThreshold = 0.700`; emission weights | prob | `UNSOURCED — interim` (Findings 13.02–13.05) | W, R, C advisory IOD classifier | `lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart:337`, `lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart:476` |

## WP-15 — Workout Metrics & Energy

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Gross energy equation | `kcal = MET * massKg * (activeSeconds / 3600)` (valid owner mass required) | kcal | Adult Compendium 2024 Workbook (`Adult Corrected METs!N4`, `doi:10.1016/j.jshs.2023.10.010`) | W, R, C terminal & live energy | `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:265` |
| Exact Compendium Running ranges | `[4.0, 4.2]→12028 (6.5)`, `[4.3, 4.8]→12029 (7.8)`, `[5.0, 5.2]→12030 (8.5)`, `[5.5, 5.8]→12045 (9.0)`, `[6.0, 6.3]→12050 (9.3)`, `[9.3, 9.6]→12115 (14.8)` mph (`1.609344 km/mi`) | mph, MET | Adult Compendium 2024 Running table (`pacompendium.com/running/`) | Running positive matched speed | `lib/features/profile/domain/entities/user_profile.dart:121` |
| Legacy midpoint speed-MET bands | W `2.0..4.95 mph`; R `3.85..13.5 mph`; C `<10..>20 mph` | mph, MET | `UNSOURCED — interim` continuous bands & missing context (Findings 15.04, 15.06, 15.08) | Legacy/unmatched speeds | `lib/features/profile/domain/entities/user_profile.dart:144` |

## WP-16 — Backend Audit

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Raw GPS audit gap & accuracy caps | `GAP = 5 s`, `HARD_GAP = 90 s`, `HIGH = 20 m`, `POOR = 50 m`, `MAX = 100 m`, `MIN_SEG = 0.75 m` | s, m | `UNSOURCED — interim` (Finding 16.04) | Backend raw audit only | `backend/supabase/functions/deterministic-finalize-worker/index.ts:132` |
| Segment pace & speed audit bands | W `300–1800 s/km`, `9 km/h`; C `180–900 s/km`, `20 m/s` (`72 km/h`) | s/km, km/h | `20 m/s` Cycling cap cited from Bergman §2.1 (`doi:10.1111/tgis.12192`); pace bands `UNSOURCED — interim` (Finding 16.05) | Backend segment audit only | `backend/supabase/functions/deterministic-finalize-worker/index.ts:1990` |

## Independent authority check after D1/D2

Smoothed coordinates feed marker/route geometry at `lib/features/workout/presentation/screens/record/record_providers.dart:2299`. The assertion that the entire service only controls display is **FAIL** on the current tree. `GpsSmoothingService.smoothAcceptedPoint` derives `isStationary` from accepted-fix displacement/speed/time at `lib/features/workout/domain/services/gps_smoothing_service.dart:160`. Record consumes that flag for stationary evidence and GNSS distance suppression at `lib/features/workout/presentation/screens/record/record_providers.dart:2283` and `lib/features/workout/presentation/screens/record/record_providers.dart:2290`. Stationary evidence enters motion accounting at `lib/features/workout/presentation/screens/record/record_providers.dart:2213`; moving time is read from that accounting at `lib/features/workout/presentation/screens/record/record_providers.dart:2592`. This shared stillness responsibility remains an explicit WP-12 limitation.

## Diagnostic GNSS parameters retained after D1

These branches remain available to explicit diagnostic callers. The W/R/C Record default selects `acceptedGnss` at `40c7da4`.

| Parameter | Value | Unit | Source / Provenance | Applicability | Code location |
|---|---|---|---|---|---|
| Heading EKF `processPosStd` / `SpeedStd` / `HeadingStd` | `0.6`, `1.2`, `0.5` | m/√s, m/s^1.5, rad/√s | `UNSOURCED — interim` (Finding 04.02) | Explicit diagnostic override after D1 | `lib/features/workout/domain/services/gps_smoothing_service.dart:85` |
| Heading EKF NIS thresholds | `<= 5.991` nominal; `(5.991, 13.816]` inflate; `> 13.816` reject (`4th` critical re-anchor `2a`) | χ² (2 DoF) | Piché Eq. (7) defines χ² statistic; decision bands/inflation/4th-fix re-anchor `UNSOURCED` (Findings 03.03, 03.08, 03.10) | Explicit diagnostic override after D1 | `lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart:36` |
| Heading EKF maneuver/deadband | `> 15°/s`, scale `min(4, 1 + 0.8*(turn/15)^2)`, `< 1.2 m/s` null heading | deg/s, m/s | `UNSOURCED` (Findings 03.06, 03.07, 03.09) | Explicit diagnostic override after D1 | `lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart:159` |
| Cartesian CV `processAccelStd`, `rMinVar`, `rMaxVar`, `maxGapSec` | `1.0` m/s², `1.0` m², `2500.0` m², `5.0` s | m/s², m², s | `UNSOURCED` (Finding 04.04) | Diagnostic Cartesian CV caller after D1 | `lib/features/workout/domain/services/ekf/innovation_adaptive_filter.dart:78` |

## Historical step-length comparators removed from runtime in D2

The historical Aetron fits, means and legacy stride rules are retained solely in `test/helpers/benchmark/legacy_step_length_comparators.dart` after `b09980b`. The D2 static check scans `lib/` for the removed coefficients/source IDs at `test/wp11_d2_step_length_contract_test.dart:755`.

| Historical parameter | Value | Unit | Source / Provenance | Present role | Comparator location |
|---|---|---|---|---|---|
| Aetron Walking OLS fit (Renaudin Eq. 8) | `a = 0.13276343484996747`, `b = 0.02165970371270505`, `c = 0.27545807799439775` (`160–188 cm`, `94–144 spm`) | m | `UNSOURCED — Aetron SLEDataset2 fit` (Finding 11.02) | Historical benchmark comparator after D2 | `test/helpers/benchmark/legacy_step_length_comparators.dart:8` |
| Aetron Running OLS fit (Renaudin Eq. 8) | `a = 0.3210564550962659`, `b = 0.7252540911327735`, `c = -1.680950042382748` (`162.7–187.2 cm`, `143–223 spm`) | m | `UNSOURCED — Aetron RBDS fit` (Finding 11.03) | Historical benchmark comparator after D2 | `test/helpers/benchmark/legacy_step_length_comparators.dart:36` |
| Dataset-mean fallback constants | W `1.8835808833567846 Hz` / `0.754066389702336 m`; R `2.868713395240551 Hz` / `1.213448418900747 m` | Hz, m | `UNSOURCED — Aetron cohort means` (Finding 11.04) | Historical benchmark comparator after D2 | `test/helpers/benchmark/legacy_step_length_comparators.dart:63` |
| Legacy stride defaults & factors | W `0.68/0.73 m`, `0.40/0.43 * H`; R `0.85/0.93 m`, `0.62/0.67 * H`; clamp `[0.50, 1.50]` | m | `UNSOURCED — legacy` (Finding 11.06) | Historical benchmark comparator after D2 | `test/helpers/benchmark/legacy_step_length_comparators.dart:105` |

## T7c — Cadence fallback and generic burst boundaries

Native source cadence and supported count/time use exact units without the fallback 270 spm ceiling. Existing fixtures preserve source 276/300 spm, count-rate 360 spm and fractional-time 96 spm. Ordered Android/Core Motion counters bypass the generic packet-rate heuristic. These scoped conversions and admission semantics are verified. [Apple source unit/optional contract](https://developer.apple.com/documentation/coremotion/cmpedometerdata/currentcadence.md) · [Android cumulative-count contract](https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER)

The fallback window retains 6 s, a 1.5 s minimum, 4 s timeout and 270 spm ceiling as **EVIDENCE_GAP** (10.02). Its retained anchor can exceed six seconds. The generic plugin/mock/unknown gate rejects deltas above five when packet-derived rate exceeds 4.5 steps/s; device batching and attribution remain **DEVICE_EVIDENCE** (10.03). D2 step distance depends on owner height or native distance availability. A changed cadence estimate or count gate would require source/input evidence and affected regression/replay. Finite/nonnegative validation, ordering, reset and duplicate handling retain their engineering scope. [Audit and policy boundaries](wp10_fallback_audit_20261205.json)

The focused cadence/lifecycle rerun passed **27 tests**, skipped **2** external Oxford/Xu checks and failed **0**. The runtime policy has no new threshold or physiological ceiling.
