# Aetron Core Engine — Algorithm Parameter Registry

**Current governing requirements — 2026-12-05:** The [owner update](UPDATED_RESEARCH_REQUIREMENTS_20261205.md) supersedes earlier absolute parameter-adjustment bans. [The refinement register](ALGORITHM_PARAMETER_REFINEMENT_REGISTER.md) records approaches A(original), B(compatible publication) and C(controlled Aetron adaptation), preserving original values/results and explicit fidelity labels. Selected executable remains `5ce3e84`. UR-D-C1 evaluated Cycling min-pace180→50s/km plus0 ablation; the candidate improved selection raw-distance MAE but failed spike-gap dependency validation(4→76m). **Retain180; no product parameter changes.** Scientific mapping/audit findings remain open. [Protocol](group_d_refinement_protocol_20261205.json) · [Result and failed experiment](group_d_refinement_result_20261205.json)

**Latest scope check (2026-12-05, Group D):** Selected executable remains `5ce3e84`; no parameter below was changed. Earlier candidate pins/anchors retain historical meaning. W/C and unmatched Running mappings15.04/.06/.08 remain `SELECTED_INTERIM`; six Running numerical ranges and gross-equation/owner-mass scopes retain their locks. Worker age/descriptor context is absent. Publisher verification now establishes Bergman §2.1's20m/s **Cycling routing-data** screen; it does not validate the all-mode pace bands, raw5/90s gaps,20/50/100m tiers or0.75m edge rule. Findings16.04/.05 remain `OPEN_SELECTION` with interim runtime behavior. [Source and actual-input review](group_d_source_screen_20261205.json) · [Bounded decision](GROUP_D_TARGETED_IMPROVEMENT_20261205.md)

**Current executable candidate:** `2073864ea409af5342ddd938c4174e17651e7180`; code anchors below refer to this source. Historical checkpoints: D1 `40c7da4`, D2 `b09980b`, T4b `9f6a36e` after recovery `78ed461`.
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
| `v_max` (P01 Batch Pass 2, `MovingPandasOutlierCleaner`) | `3 * Q_0.95` over consecutive WGS84 geodesic speeds (zero fitted parameters; `medianWindowSize = 5` kept in legacy `TrajectoryOutlierDetector` comparator only) | m/s | Graser (2019), MovingPandas v0.23.0 `OutlierCleaner` (`doi:10.1553/giscience2019_01_s54`, `cd2ecb87`, BSD-3-Clause) | Offline batch Pass 2 outlier cleaning (WP-02.06) | `lib/features/workout/domain/services/trajectory_preprocessing/movingpandas_outlier_cleaner.dart:52`, `lib/features/workout/domain/services/trajectory_preprocessing/batch_trajectory_preprocessor.dart:216` |
| Stock GPS initial accuracy ceiling | `18.0` (W) / `16.0` (R) / `20.0` (C) | m | `UNSOURCED — interim` (Finding 02.04) | W, R, C live tracking | `lib/features/workout/domain/services/workout_tracking_engine.dart:826` |
| Stock GPS subsequent accuracy ceiling | `50.0` (W) / `42.0` (R) / `32.0` (C) | m | `UNSOURCED — interim` (Finding 02.04) | W, R, C live tracking | `lib/features/workout/domain/services/workout_tracking_engine.dart:813` |
| Stock GPS hard speed & reversal | `80.0` (`×1.2` implied); `>120°` if `<20.0 m` | m/s, deg, m | `UNSOURCED — interim` (Finding 02.04) | W, R, C live tracking | `lib/features/workout/domain/services/workout_tracking_engine.dart:525` |

## WP-03 & WP-04 — GNSS Correction & State Estimation

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| `acceptedGnss` | Admitted coordinate with evidence-driven display marker hold | — | Platform position contract; D1 `40c7da4`, B4 `b0e2bc2` boundary | W/R/C defaults; historical estimators diagnostic, One Euro suitable DIAGNOSTIC_ONLY alternative | `lib/features/workout/domain/services/gps_smoothing_service.dart:107`, `lib/features/workout/domain/services/gps_smoothing_service.dart:284`, `lib/features/workout/presentation/screens/record/record_providers.dart:337` |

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
| Count-to-cadence conversion | `60 * steps / durationSec` | spm | Exact mathematical unit conversion | W, R supported interval & session average | `lib/core/services/cadence_calculator_service.dart:180` |
| Native scalar conversion | `currentCadence * 60` | spm | Apple `CMPedometerData.currentCadence` (steps/s) and unit conversion | W/R live iOS scalar | `ios/Runner/AetronStepSensorPlugin.swift:159` (source), `lib/core/services/cadence_calculator_service.dart:146` (conversion) |
| Trailing fallback window (legacy cap inactive) | `window = 6` s, `minDuration = 1.5` s, `inactivity = 4` s, `270.0` is a legacy comparator constant with no runtime clamping | s, spm | `UNSOURCED — interim` (Finding 10.02) | W, R fallback cadence | `lib/core/services/cadence_calculator_service.dart:49` |
| Generic step burst gate | `deltaCount > 5` and `rate > 4.5` steps/s; stale `15` s; emit `300` ms | steps/s, s, ms | `4.5 steps/s` `UNSOURCED — interim` (Finding 10.03); `15 s`/`300 ms` engineering | Generic plugin path (bypassed by native ordered Android/iOS batches) | `lib/core/services/step_tracking_service.dart:18`, `lib/core/services/step_tracking_service.dart:528` |

## WP-11 — Step Length & Indoor Distance

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Pratama Walking height prior | `0.415 * H` (male), `0.413 * H` (female), finite `H > 0` | m per individual step, H in m | Pratama et al. (2012) `doi:10.1109/ICSEngT.2012.6339316` §II.D Eq. (3); D2 `b09980b` | Walking valid owner-bound height/group, all cadence and step-distance lanes | `lib/features/workout/domain/services/research_walking_step_length.dart:11` (formula at 17/18), `lib/features/workout/presentation/screens/record/record_providers.dart:2152` (owner check), `lib/features/workout/presentation/screens/record/record_providers.dart:2165` (credit) |
| Apple `CMPedometerData.distance` | Available finite nonnegative cumulative meters, monotonic session baseline and batch delta | m | Apple Core Motion specification; D2 `b09980b` | Walking without eligible profile and Running, when native distance is available | `ios/Runner/AetronStepSensorPlugin.swift:46` (availability), `ios/Runner/AetronStepSensorPlugin.swift:164` (read), `ios/Runner/AetronStepSensorPlugin.swift:172` (event), `lib/core/services/sensor/native_step_sensor_adapter.dart:143` (validation/rebase), `lib/core/services/step_tracking_service.dart:595` (delta), `lib/features/workout/presentation/screens/record/record_providers.dart:2199` (credit) |
| Missing step-distance input | Add `0 m`; retain steps, source `unavailable`, sticky missing-distance flag | m / availability | Explicit missingness contract; D2 `b09980b` | W/R without eligible Pratama or native distance. Cycling adds no step meters | `lib/features/workout/presentation/screens/record/record_providers.dart:2203`, `lib/features/workout/presentation/screens/record/record_providers.dart:2220`, `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:437`, `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:660` |

## WP-12 — Stop Detection & Auto-Pause

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| GPS stationary radius & freeze | Radius `2.2/2.6/3.5` m W/R/C; speed `<=0.8` m/s; display marker freeze `1.6/2.0/2.5` m | m, m/s | `UNSOURCED — interim` (12.01), unchanged by B4 | Independent accepted-fix measurement evidence; display consumes it. Missing fix/gap is unavailable | `lib/features/workout/domain/services/gnss_stillness_service.dart:19`, `lib/features/workout/domain/services/gnss_stillness_service.dart:42`, `lib/features/workout/presentation/screens/record/record_providers.dart:2311`, `lib/features/workout/domain/services/gps_smoothing_service.dart:412` |
| Auto-Pause step/indoor timers | `3 s` step fallback; `8 s` indoor watchdog | s | Aetron System Engineering policy | W/R/C Auto-Pause workflow | `lib/features/workout/presentation/screens/record/record_providers.dart:216` |

## WP-13 — Indoor/Outdoor Detection

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Civil twilight solar boundary | `-6°` geometric solar center elevation (NOAA Day ODS `1901–2099`) | deg | NOAA GML Solar Calculations & USNO Civil Twilight | W, R, C advisory daytime context | `lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart:359` |
| Android GPS-only cue | `< 5 m` outdoor, `> 5 m` indoor, `== 5 m` / invalid / iOS → `unknown` | m | DeepIOD §4.5 Eq. (34) / Table 4 (Android-only domain) | Android fallback advisory (`conf=0`) | `lib/features/iod/domain/services/iod_composite_classifier.dart:307` |
| CIOD HMM transitions & thresholds | `pStayOut = 0.985` (normal) / `0.930` (fast); `_kMagIoValThreshold = 0.200`, `_kIosMlpValThreshold = 0.700`; emission weights | prob | `UNSOURCED — interim` (Findings 13.02–13.05) | W, R, C advisory IOD classifier | `lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart:351`, `lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart:490` |

## WP-15 — Workout Metrics & Energy

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Gross energy equation | `kcal = MET * massKg * (activeSeconds / 3600)` (valid owner mass required) | kcal | Adult Compendium 2024 Workbook (`Adult Corrected METs!N4`, `doi:10.1016/j.jshs.2023.10.010`) | W, R, C terminal & live energy | `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:277` |
| Exact Compendium Running ranges | `[4.0, 4.2]→12028 (6.5)`, `[4.3, 4.8]→12029 (7.8)`, `[5.0, 5.2]→12030 (8.5)`, `[5.5, 5.8]→12045 (9.0)`, `[6.0, 6.3]→12050 (9.3)`, `[9.3, 9.6]→12115 (14.8)` mph (`1.609344 km/mi`) | mph, MET | Adult Compendium 2024 Running table (`pacompendium.com/running/`) | Running positive matched speed | `lib/features/profile/domain/entities/user_profile.dart:121` |
| Legacy midpoint speed-MET bands | W `2.0..4.95 mph`; R `3.85..13.5 mph`; C `<10..>20 mph` | mph, MET | `UNSOURCED — interim` continuous bands & missing context (Findings 15.04, 15.06, 15.08) | Legacy/unmatched speeds | `lib/features/profile/domain/entities/user_profile.dart:144` |

## WP-16 — Backend Audit

| Parameter | Value | Unit | Source / Provenance | Applicability | Runtime Location |
|---|---|---|---|---|---|
| Raw GPS audit gap & accuracy caps | `GAP = 5 s`, `HARD_GAP = 90 s`, `HIGH = 20 m`, `POOR = 50 m`, `MAX = 100 m`, `MIN_SEG = 0.75 m` | s, m | `UNSOURCED — interim` (Finding 16.04) | Backend raw audit only | `backend/supabase/functions/deterministic-finalize-worker/index.ts:132` |
| Segment pace & speed audit bands | W `300–1800 s/km`, `9 km/h`; C `180–900 s/km`, `20 m/s` (`72 km/h`) | s/km, km/h | `20 m/s` Cycling cap cited from Bergman §2.1 (`doi:10.1111/tgis.12192`); pace bands `UNSOURCED — interim` (Finding 16.05) | Backend segment audit only | `backend/supabase/functions/deterministic-finalize-worker/index.ts:1990` |

## Independent authority check after D1/D2

Historical `9f6a36e` failed display-only authority because its `isStationary` output entered canonical Record. B4 `b0e2bc2` supersedes that architecture: current Record computes raw admitted-fix evidence at `lib/features/workout/presentation/screens/record/record_providers.dart:2311` through `lib/features/workout/domain/services/gnss_stillness_service.dart:19`. It supplies that evidence to display and canonical suppression without reading the producer's output cue. Two inverted-cue/mutation tests verify this boundary. Existing interim 12.01 values, seed/tiny-edge policies and classifier validity remain open. [B4 receipt](wp12_b4_stillness_ownership_20261205.json)

## Diagnostic GNSS parameters retained after D1

These branches remain available to explicit diagnostic callers. The W/R/C Record default selects `acceptedGnss` at `40c7da4`.

| Parameter | Value | Unit | Source / Provenance | Applicability | Code location |
|---|---|---|---|---|---|
| Heading EKF `processPosStd` / `SpeedStd` / `HeadingStd` | `0.6`, `1.2`, `0.5` | m/√s, m/s^1.5, rad/√s | `UNSOURCED — interim` (Finding 04.02) | Explicit diagnostic override after D1 | `lib/features/workout/domain/services/gps_smoothing_service.dart:88` |
| Heading EKF NIS thresholds | `<= 5.991` nominal; `(5.991, 13.816]` inflate; `> 13.816` reject (`4th` critical re-anchor `2a`) | χ² (2 DoF) | Piché Eq. (7) defines χ² statistic; decision bands/inflation/4th-fix re-anchor `UNSOURCED` (Findings 03.03, 03.08, 03.10) | Explicit diagnostic override after D1 | `lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart:36` |
| Heading EKF maneuver/deadband | `> 15°/s`, scale `min(4, 1 + 0.8*(turn/15)^2)`, `< 1.2 m/s` null heading | deg/s, m/s | `UNSOURCED` (Findings 03.06, 03.07, 03.09) | Explicit diagnostic override after D1 | `lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart:159` |
| Cartesian CV `processAccelStd`, `rMinVar`, `rMaxVar`, `maxGapSec` | `1.0` m/s², `1.0` m², `2500.0` m², `5.0` s | m/s², m², s | `UNSOURCED` (Finding 04.04) | Diagnostic Cartesian CV caller after D1 | `lib/features/workout/domain/services/ekf/innovation_adaptive_filter.dart:78` |

## Historical step-length comparators removed from runtime in D2

The historical Aetron fits, means and legacy stride rules are retained solely in `test/helpers/benchmark/legacy_step_length_comparators.dart` after `b09980b`. The D2 static check scans `lib/` for the removed coefficients/source IDs at `test/wp11_d2_step_length_contract_test.dart:757`.

| Historical parameter | Value | Unit | Source / Provenance | Present role | Comparator location |
|---|---|---|---|---|---|
| Aetron Walking OLS fit (Renaudin Eq. 8) | `a = 0.13276343484996747`, `b = 0.02165970371270505`, `c = 0.27545807799439775` (`160–188 cm`, `94–144 spm`) | m | `UNSOURCED — Aetron SLEDataset2 fit` (Finding 11.02) | Historical benchmark comparator after D2 | `test/helpers/benchmark/legacy_step_length_comparators.dart:8` |
| Aetron Running OLS fit (Renaudin Eq. 8) | `a = 0.3210564550962659`, `b = 0.7252540911327735`, `c = -1.680950042382748` (`162.7–187.2 cm`, `143–223 spm`) | m | `UNSOURCED — Aetron RBDS fit` (Finding 11.03) | Historical benchmark comparator after D2 | `test/helpers/benchmark/legacy_step_length_comparators.dart:36` |
| Dataset-mean fallback constants | W `1.8835808833567846 Hz` / `0.754066389702336 m`; R `2.868713395240551 Hz` / `1.213448418900747 m` | Hz, m | `UNSOURCED — Aetron cohort means` (Finding 11.04) | Historical benchmark comparator after D2 | `test/helpers/benchmark/legacy_step_length_comparators.dart:63` |
| Legacy stride defaults & factors | W `0.68/0.73 m`, `0.40/0.43 * H`; R `0.85/0.93 m`, `0.62/0.67 * H`; clamp `[0.50, 1.50]` | m | `UNSOURCED — legacy` (Finding 11.06) | Historical benchmark comparator after D2 | `test/helpers/benchmark/legacy_step_length_comparators.dart:105` |

## T7c — Cadence fallback and generic burst boundaries

Native source cadence and supported count/time use exact units without the fallback 270 spm ceiling. Existing fixtures preserve source 276/300 spm, count-rate 360 spm and fractional-time 96 spm. Ordered Android/Core Motion counters bypass the generic packet-rate heuristic. These scoped conversions and admission semantics are verified. [Apple source unit/optional contract](https://developer.apple.com/documentation/coremotion/cmpedometerdata/currentcadence.md) · [Android cumulative-count contract](https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER)

The fallback window retains 6 s, a 1.5 s minimum and 4 s timeout as **EVIDENCE_GAP** (10.02). Agent A removed the 270 spm runtime ceiling; its named constant remains a legacy diagnostic reference. Its retained anchor can exceed six seconds. The generic plugin/mock/unknown gate rejects deltas above five when packet-derived rate exceeds 4.5 steps/s; device batching and attribution remain **DEVICE_EVIDENCE** (10.03). D2 step distance depends on owner height or native distance availability. A changed cadence estimate or count gate would require source/input evidence and affected regression/replay. Finite/nonnegative validation, ordering, reset and duplicate handling retain their engineering scope. [Audit and policy boundaries](wp10_fallback_audit_20261205.json)

The focused cadence/lifecycle rerun passed **27 tests**, skipped **2** external Oxford/Xu checks and failed **0**. The runtime policy has no new threshold or physiological ceiling.

## Agent B targeted runtime delta

Candidate `2073864` preserves source coefficients, HMM/model values, radius conventions and all interim scientific thresholds. B3 bounds Haversine's mathematical inverse domain; B4 separates measurement evidence from display output; B5 validates available/ordered inputs; B6 corrects unavailable-energy metadata. The author-default One Euro implementation exists only under test helpers after rejection; it introduces no active scientific parameter. Native cadence `270 spm` is diagnostic only after Agent A; warm-up unknown differs from measured zero. [Campaign receipts](agent_b_targeted_improvement_20261205.json)

## B8 — Final Agent A/B integration verification

Current executable candidate `2073864` includes native stream continuity through Walking handover. Fresh `9f6a36e` control and final `2073864` POST each completed 1,752 Record/Isar/worker sessions sequentially: all four guards pass,334 positive credited-GNSS cases and all gps_live/raw-custody outputs are unchanged, only 24 Oxford warm-up cadence epochs change 0 → null, and Walking worker mismatches are 0/1,044 in both arms. SHL stillness 17.20%/indoor 0%, Cycling max 50.759 m and G08 FAIL remain. Full-source Flutter 1,077 pass/ 6 skip, analyzer 0, Swift parse exit 0, Deno 161 and Python 12 pass. DEVELOPMENT CANDIDATE — NOT FROZEN; Benchmark 1B sealed and Benchmark 2 NOT TESTED. [Handoff](AGENT_B_GNSS_MEASUREMENT_IMPROVEMENT_REPORT_20261205.md) · [Exact pins, hashes, support and guards](agent_b_b8_joint_verification_20261205.json)

SC-B2 WP02 source scope: speed decisions use unrounded official GeographicLib WGS84 inverse with geopy6378.137km / flattening1/298.257223563; no source epsilon or tuned parameter. Existing whole-metre batch Pass1/stay policy remains separate and interim. [Native source manifest](../../packages/aetron_geodesic/third_party/geographiclib/SOURCE.json) · [Runtime fidelity receipt](wp02_source_cleaner_integration_20261205.json).

## Conditional platform-motion scope atfa73536

Apple CMMotionActivity emits original stationary/walking/running/cycling/automotive/unknown flags and confidence0/1/2; its model coefficients, rates and windows are unexposed platform internals. Aetron applies no confidence threshold or expiry. Conditional GNSS-edge eligibility requires a contiguous edge fully after both actual receipt times; unavailable does not become stationary. This application support condition is distinct from the still-interim0.8m/s/radii policy. [Source/processing and limitations](WP12_PLATFORM_MOTION_CONTRACT_20261205.md).

Verified runtime anchors: `ios/Runner/AetronMotionActivityPlugin.swift:7`, `lib/features/workout/domain/services/motion_activity_evidence_service.dart:195`, `lib/features/workout/presentation/screens/record/record_providers.dart:2321`, `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:416`, `lib/features/workout/domain/services/scientific_result_metadata.dart:154`.
