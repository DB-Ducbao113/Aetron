# Aetron Core Engine — Initial Algorithm Selection (WP-01 to WP-16)

**Latest continuation (2026-12-05):** Groups A–D bounded targeted passes are complete at retained executable `5ce3e84`. Original selections, sixteen rows, round columns and all historical evidence below remain preserved. [Consolidated current scoped inventory](CONSOLIDATED_SELECTION_INVENTORY_20261205.md) · [Group D six-function history](GROUP_D_TARGETED_IMPROVEMENT_20261205.md). Owner freeze-readiness review remains pending; no scientific acceptance, final freeze or release is declared.

**Baseline checkpoint:** `406d701f449913e56cd2f76d2ded38057671e0d3` (`origin/ekf`, preserving `c3abf8b` and `32fc021`)  
**Governing framework:** [Master Research Plan v2.1](MASTER_RESEARCH_PLAN.md) · Binding Source-Fidelity Rule  
**Target status:** Unfrozen Development Configuration (`DEVELOPMENT CANDIDATE — NOT FROZEN`)

---

## 1. Work Package Responsibility Matrix (WP-01 to WP-16)

| WP | Responsibility | Input | Output | Activity | Execution | Dependencies | Constraints | Failure Modes | Evaluation |
|---|---|---|---|---|---|---|---|---|---|
| **WP-01** | Normalize platform sensor contracts (units, UTC timestamps, availability, ordering, custody) | Raw `CLLocation`, `CMPedometer`, Android `Location`/`TYPE_STEP_COUNTER`, IMU, barometer | Typed sensor samples with capture/receipt timestamps and validity flags | W, R, C | Real-time streaming | Platform OS APIs | iOS primary target; absent lux/raw GNSS observables on iOS; native batch latency | Future-dated timestamps, NaN/negative counts, counter reset, out-of-order batches | Unit parity, ordering, reset recovery, missingness invariants |
| **WP-02** | Screen raw GPS fixes for validity and kinematic plausibility; batch clean before offline geometry | Raw GPS fixes (lat, lng, accuracy, speed, course, timestamps) | Accepted live fixes; cleaned batch trace | W, R, C | Real-time (admission) & Batch (post-workout) | WP-01 | Causal live decisions without future fixes; mode-specific speeds | Valid-fix over-rejection, outlier leak, turn clipping, dateline discontinuity | Valid-fix retention, position MAE/RMSE, turn preservation, coverage, latency |
| **WP-03** | Handle GNSS observation uncertainty, innovation consistency, and reacquisition | Accepted GPS fix, prior state/covariance (when filtered) | Innovation/consistency diagnostic or bypass | W, R, C | Real-time | WP-01, WP-02 | Android/iOS radius lacks isotropic EN axis sigma calibration | Covariance mismatch, unwarranted inflation/rejection, correlated course feedback | Position error, innovation consistency, reacquisition, turn preservation |
| **WP-04** | Estimate live display position and motion state per activity | Admitted GPS fixes and mode | Live display coordinates, speed/bearing state, route polyline points | W, R, C | Real-time | WP-01, WP-02, WP-03 | Coordinate output owns display; B4 independent stillness evidence owns canonical suppression; scientific WP12 thresholds remain interim | Display overshoot, stationary drift, blackout jump, unsupported Q/R divergence | Position MAE/RMSE, P95, max error, stationary drift, recovery, coverage |
| **WP-05** | Compute canonical GNSS distance from accepted edges | Accepted GPS coordinate pairs, timestamps, speed/stationary flags | Incremental and terminal GNSS distance (m / km) | W, R, C | Real-time & Worker audit | WP-01, WP-02, WP-12 | Must not include display interpolation or Cycling steps; non-zero denominator for MAPE | Stationary jitter accumulation, sparse gap bridging, edge double-count | Distance MAE, RMSE, MAPE (>0 ref), bias, false stationary meters, client/worker parity |
| **WP-06** | Reconstruct missing GPS display geometry over eligible gaps | Batch-preprocessed raw/accepted GNSS knots and gap intervals | Display-only interpolated coordinates and method provenance | W, R, C | Offline batch (finalization) | WP-02, WP-05 | Strictly display-only; monotone knots; antimeridian unwrapping | Overshoot on sharp turns, gap distortion, leaking interpolated meters into canonical distance | Masked-epoch position RMSE, gap length, sharp turns, endpoint preservation |
| **WP-07** | Detect Walking steps, especially during GNSS absence | Accelerometer stream (and native pedometer fallback) | Authorized Walking step count and per-epoch increments | W | Real-time (chunked/causal) | WP-01 | Causal execution; must run across hand/pocket carry | Seated/standing nuisance false steps, slow-walking undercount, publication delay | Step MAE, APE (>0 ref), bias, false steps, publication latency, slow walking, recovery |
| **WP-08** | Provide authorized Running step count and observational telemetry | Native OS step counter (`CMPedometer` / Android counter) and 50 Hz accelerometer (observer) | Authorized Running steps (native); non-canonical Xu telemetry | R | Real-time | WP-01 | Native owns Running steps; Walking model not transferable | Native batch delay, reset loss, observer misattribution | True step count, step MAE, pace conditions, false steps, latency, recovery |
| **WP-09** | Distinguish genuine locomotion from stationary phone handling/shaking | Accelerometer, gyro (if available), GNSS stationary evidence | Step admission/suppression decision and nuisance guard | W, R | Real-time | WP-01, WP-07, WP-08 | Must not reject true walking solely because GNSS is unavailable | Stationary shake false steps/distance, slow-walking suppression | False steps/min, false-positive trials, false distance, true-step recall, recovery latency |
| **WP-10** | Estimate cadence (spm) over valid observation support | Native scalar cadence, detector count/interval, timestamps | Instantaneous/interval and average cadence (spm) or unavailable | W, R | Real-time & Terminal | WP-01, WP-07, WP-08 | No UI-tick denominator; Cycling never uses pedestrian cadence | Batch-time conflation, artificial physiological truncation, zero vs unavailable conflation | Cadence MAE/RMSE (spm), bias, dynamic cadence, pause boundary attribution |
| **WP-11** | Estimate step length / step-based distance for indoor and GNSS-outage lanes | Activity, owner profile (height, group), native `CMPedometerData.distance` | Step-lane distance (m) and coverage/source provenance (or `unavailable`) | W, R (C = 0) | Real-time | WP-01, WP-07, WP-08 | No self-fitted constants; no step-length↔speed circularity; no default stride fabrication | Unsupported extrapolation, missing-input fabrication, circular speed coupling | Step-length MAE/RMSE, total distance error, bias, missing-input coverage |
| **WP-12** | Classify motion stillness vs slow movement and orchestrate Auto-Pause | GNSS speed/displacement, step activity, capture timestamps | Scientific stillness evidence; Auto-Pause state and moving time | W, R, C | Real-time | WP-01, WP-02, WP-07/08 | Separate scientific motion classification from UI timer workflow; missing GPS ≠ still | False pause in slow motion, missed short stops, batch delay false pause | Stillness precision/recall/F1, moving-time error, false pause/resume, detection delay |
| **WP-13** | Detect Indoor/Outdoor environment as advisory context | Platform-accessible sensors (mag, acc, pressure, GNSS, solar elevation, Android lux) | Advisory environment label (`indoor`/`outdoor`/`unknown`) | W, R, C | Real-time | WP-01 | iOS lacks lux and raw C/N0; advisory only (no sole distance ownership) | Missing-bit misprediction, Android-only cue leaked to iOS, transition lag | Indoor/outdoor P/R, Macro-F1, confusion matrix, transition latency, missing-feature robustness |
| **WP-14** | Orchestrate GNSS and step-based sources and manage fallback transitions | Accepted GNSS edges, step-lane distance, outage timers, activity mode | Continuous distance/speed ownership and gap/recovery transitions | W, R, C | Real-time | WP-02, WP-05, WP-07–12 | Cycling is GNSS-only; no duplicate meters across GNSS/step transitions | Double-counting at recovery, lost outage distance, Cycling step leakage | Outage behavior, recovery continuity, duplicate distance, source transition coverage |
| **WP-15** | Compute distance, speed, pace, cadence, duration, laps, and gross energy | Validated distance, moving/elapsed time, owner body mass, activity/speed | Canonical workout metrics, gross kcal (or `unavailable`), coverage provenance | W, R, C | Real-time & Terminal | WP-05, WP-10–14 | No 60 kg default mass; distinguish gross vs active and `unavailable` vs measured zero | Mass leakage across accounts, invented MET speed bands, client/worker formula drift | Formula correctness, unit conversion, source table parity, client/worker parity |
| **WP-16** | Persist local workouts, sync raw custody, and audit/reconcile on backend | Terminal workout claim, raw GPS/step custody, coverage envelope | Isar record, Supabase storage, worker canonical/audit verdict | W, R, C | Terminal & Async Backend | WP-01–15 | Client canonical claim preserved under contract; audit labels ≠ scientific accuracy | Float8 serialization mismatch, duplicate GPS custody, arbitrary pace-band false flags | Client/worker parity, idempotency, custody integrity, retry/recovery |

---

## 2. Algorithm Selection Criteria

Aetron defines mandatory eligibility gates (fail any mandatory criterion → `REJECTED` or `BLOCKED` for canonical runtime) and comparative criteria used to evaluate eligible candidates without arbitrary numeric weighting:

- **Mandatory Criteria:**
  1. **Scientific Provenance:** Published peer-reviewed source, official platform specification, official math specification, or official reference table with explicit equations and parameters (Binding Source-Fidelity Rule).
  2. **Functional Suitability:** Fulfills the exact WP responsibility without altering canonical ownership boundaries.
  3. **Input Compatibility:** Operates strictly on inputs actually provided by smartphone OS contracts (iOS/Android) in Aetron's runtime.
  4. **Activity Compatibility:** Validated or formally applicable to the target mode (Walking, Running, Cycling); no cross-mode parameter transfer.
  5. **Licensing:** Compatible with Aetron app distribution (unresolved AGPL/GPLv3 model artifacts are ineligible).
  6. **Real-Time Feasibility:** Causal execution and bounded latency for streaming WPs; bounded batch execution for finalizer WPs.
- **Comparative Criteria (trade-off analysis):**
  - Published Performance · Computational Cost · Robustness (missing data/noise/failure modes) · Implementation Complexity · Reproducibility · Integration Compatibility.

---

## 3. Compact Research Cards (New & Reused)

Existing Research Cards and full source reports are reused directly:
- **WP-02:** MovingPandas `OutlierCleaner` / `IqrCleaner` & TRDM ([SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md §WP-02](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md#wp-02--gps-preprocessing--020102040607))
- **WP-03/04:** Piché NIS & Kalman/Joseph estimators ([SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md), [gnss_direct_display_replay_20261204.json](gnss_direct_display_replay_20261204.json))
- **WP-05:** Haversine, Vincenty, Salvi, Caramaschi, Ogris ([WP05_SCIENTIFIC_REPRODUCTION_REPORT.md](WP05_SCIENTIFIC_REPRODUCTION_REPORT.md))
- **WP-06:** Fritsch–Carlson S2, Fritsch–Butland DPCHIM/DCHFEV, Linear ([WP06_METHOD_SELECTION.md](WP06_METHOD_SELECTION.md))
- **WP-07/09:** Forest Oak, Oxford Step Counter, Robust SmartStep ([WP07_METHOD_SELECTION.md](WP07_METHOD_SELECTION.md), [wp09_robust_smartstep_screen_20261204.json](wp09_robust_smartstep_screen_20261204.json))
- **WP-08:** Xu Running Step Detector & native pedometer ([WP08_RESULTS_20261201.md](WP08_RESULTS_20261201.md), [WP08_INPUT_GRID_TARGETED_20261201.md](WP08_INPUT_GRID_TARGETED_20261201.md))
- **WP-10:** Native cadence & count/time conversion ([WP10_METHOD_SELECTION.md](WP10_METHOD_SELECTION.md))
- **WP-11:** Pratama Eq. (3), Tian, Renaudin, Zrenner, Malisoux ([WP11_METHOD_SELECTION.md](WP11_METHOD_SELECTION.md))
- **WP-12:** StopFinder, Spang STAGA, POSMIT, IMM ([SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md §WP-12](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md#wp-12--stillness-detection-and-auto-pause--1201-và-liên-hệ-0207))
- **WP-13:** NOAA/USNO Solar Context, DeepIOD, Yoo Transition, MagIO, CIOD ([DEEPIOD_METHOD_REPRODUCTION_REPORT.md](DEEPIOD_METHOD_REPRODUCTION_REPORT.md), [SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md §WP-13](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md#wp-13--indooroutdoor-và-đặc-trưng-giờ-mặt-trời--13021305-1307))
- **WP-15:** Adult Compendium 2024 & OpenMetabolics ([SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md §WP-15](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md#wp-15--workout-energy--1504-1506-1508))

### New Research Card — `acceptedGnss` (Direct Admitted Platform GNSS Display, WP-04)
- **Algorithm name:** Direct Admitted Platform GNSS Display (`GpsFilterAlgorithm.acceptedGnss`)
- **Citation / Official specification:** Apple Core Location `CLLocation` (`coordinate`, `speed`, `course`, `horizontalAccuracy`, `timestamp`) and Android `android.location.Location` platform contracts.
- **Official implementation URL:** <https://developer.apple.com/documentation/corelocation/cllocation> · <https://developer.android.com/reference/android/location/Location>
- **Source version / commit:** Platform OS contract (no third-party model weights or commit).
- **Equations:** Identity projection of admitted platform fix: $\hat{\mathbf{p}}_k = (\phi_k, \lambda_k)$ at capture timestamp $t_k$, combined with Aetron stationary marker hold for display coordinates. The same service also emits the interim stationary flag consumed by Record (WP-12).
- **Published parameter table:** None (no filter gain, $Q$, $R$, or NIS gate parameters).
- **Input/output contract:** Admitted GNSS coordinate `(lat, lng)` → live display coordinate `(lat, lng)`.
- **Sampling / Sensor / Activity / Carry / Causal:** Event-driven (~1 Hz nominal GNSS); GNSS receiver; Walking, Running, Cycling; carry-agnostic; strictly causal.
- **Original datasets / Ground truth / Benchmark protocol / Published results:** Not recorded (platform API specification; no single paper benchmark).
- **License:** Platform SDK terms.
- **Existing Aetron implementation:** `lib/features/workout/domain/services/gps_smoothing_service.dart` (`GpsFilterAlgorithm.acceptedGnss`).
- **Known differences:** Target D1 promotes `acceptedGnss` from Walking-only to default across W, R, and C; Heading AEKF and Cartesian CV remain only as non-release diagnostic comparators.
- **Selection criteria results:** Passes all 6 mandatory criteria (zero unsourced $Q/R/P$ parameters). Comparative trade-off: removes arbitrary Kalman tuning; on TU Wien Cycling `gnss_direct_display_replay_20261204.json`, direct display slightly improved native RMSE (`4.9415 → 4.9401 m` phase native; `6.2917 → 6.2173 m` phase+code native) while worsening phase+code max error (`33.6008 → 50.7590 m`) and masked phase+code RMSE (`5.7757 → 5.8694 m`). Running matched position truth remains absent.
- **Selection decision:** `RETAIN_STANDARD` (Target D1 for W, R, C).
- **Limitations:** Does not smooth noisy raw GNSS jumps in display; depends on WP-02 admission quality.

### New Research Card — Apple `CMPedometerData.distance` (WP-11)
- **Algorithm name:** Native iOS Platform Pedometer Distance Delta (`CMPedometerData.distance`)
- **Citation / Official specification:** Apple Core Motion Framework — `CMPedometerData.distance` and `CMPedometer.isDistanceAvailable()`.
- **Official implementation URL:** <https://developer.apple.com/documentation/coremotion/cmpedometerdata/distance> · <https://developer.apple.com/documentation/coremotion/cmpedometer/isdistanceavailable()>
- **Source version / commit:** Apple iOS Core Motion SDK (`>= iOS 8.0`).
- **Equations:** Cumulative distance since `startUpdates(from:)`: $\Delta d_k = \max(0, D(t_k) - D(t_{k-1}))$ when $D(t_k)$ is finite, non-negative, monotonic, and `isDistanceAvailable() == true`.
- **Published parameter table:** Proprietary OS fusion (internal parameters unpublished; exposed solely as an official platform contract output in meters).
- **Input/output contract:** `CMPedometerData` event → cumulative distance (m) → per-batch delta (m) or `unavailable`.
- **Sampling / Sensor / Activity / Carry / Causal:** OS pedometer batch updates; iOS device motion coprocessor; Walking and Running (pedestrian); device-managed carry; causal.
- **Original datasets / Ground truth / Benchmark protocol / Published results:** Not recorded (Apple proprietary OS estimator; no published benchmark table).
- **License:** Apple iOS SDK.
- **Existing Aetron implementation:** Target D2 adds exposure in `ios/Runner/AetronStepSensorPlugin.swift` and validation in `lib/core/services/sensor/native_step_sensor_adapter.dart`.
- **Known differences:** Unavailable on Android adapter and offline sensor-replay datasets lacking `CMPedometerData.distance` (correctly reported as `unavailable` rather than fabricated).
- **Selection criteria results:** Passes all mandatory criteria when `isDistanceAvailable()` is true; eliminates Aetron's unsourced OLS fits (`SLEDataset2`/`RBDS`) and dataset-mean fallbacks.
- **Selection decision:** `CONDITIONAL` (Target D2 for Walking without valid owner profile and all Running; gated on `isDistanceAvailable` and finite monotonic values).
- **Limitations:** Not available in historical offline replay traces or Android devices; internal calibration unverified on physical iPhone until Benchmark 2.

---

## 4. Official Initial Core Engine Selection Table (§10 Target Configuration)

> Note: This table records the **target initial configuration (Decisions D1–D4)** to be integrated in Steps 2–3. Prior baseline `406d701` still executes interim Heading AEKF (R), Cartesian CV (C), and Aetron step-length fits until Steps 2–3 land.

| WP | Walking | Running | Cycling | Source | Selection rationale | Status |
|---|---|---|---|---|---|---|
| **WP-01** | Platform Location/Pedometer/IMU Contract | Platform Location/Pedometer/IMU Contract | Platform Location/IMU Contract | Apple Core Location / Core Motion & Android Sensor Specs | Verified timestamp, unit, ordering, reset, and malformed-count rejection contract (`32fc021`, `406d701`) | `RETAIN_ENGINEERING` |
| **WP-02** | Platform validity + P01 Live / Batch Median (interim) | Platform validity + P01 Live / Batch Median (interim) | Platform validity + P01 Live / Batch Median (interim) | Platform validity: Apple/Android specs; Kinematic thresholds: UNSOURCED (interim) | MovingPandas IQR/OutlierCleaner rejected for live (requires full trace, clips valid RTK); P01 thresholds kept interim pending labeled outlier/turn cohort | `CONDITIONAL` (platform validity `RETAIN_ENGINEERING`; kinematic thresholds `BLOCKED` for freeze) |
| **WP-03** | Bypassed (no EKF/NIS correction) | Bypassed (Piché NIS retained as offline/diagnostic reference) | Bypassed (no EKF/NIS correction) | Piché Eq. (7) (`doi:10.1002/acs.2571`) for NIS formula | OS horizontal accuracy radius does not yield calibrated EN axis covariance; unsourced Q/R/inflation/deadband/re-anchor removed from default runtime (D1) | `NOT_APPLICABLE` (runtime bypass; Piché NIS `RETAIN_STANDARD` in diagnostic comparator) |
| **WP-04** | Direct Admitted GNSS (`acceptedGnss`) | Direct Admitted GNSS (`acceptedGnss`) | Direct Admitted GNSS (`acceptedGnss`) | Apple `CLLocation` / Android `Location` platform contract (D1) | Eliminates unsourced Heading AEKF (R) and Cartesian CV (C) noise/gate parameters from the default coordinate path; shared stationary output remains WP-12; trade-off: higher Cycling phase+code max error (`50.76 m` vs `33.60 m`) | `RETAIN_STANDARD` |
| **WP-05** | Spherical Haversine ($R = 6,378,137$ m client / $6,371,000$ m worker) + accepted-edge policy (interim) | Spherical Haversine + accepted-edge policy (interim) | Spherical Haversine + accepted-edge policy (interim) | WGS84 semimajor axis / spherical law of haversines; sparse `.3 m/s` edge rule UNSOURCED (interim) | Haversine verified across 8 analytical cases & 183 Dryad tracks; Salvi/Caramaschi 6MWT rejected as cross-mode replacement; sparse edge/legacy batch remain interim | `RETAIN_STANDARD` (Haversine) / `CONDITIONAL` (edge rules) |
| **WP-06** | Fritsch–Carlson S2 (display-only) | Fritsch–Carlson S2 (display-only) | Fritsch–Carlson S2 (display-only) | Fritsch & Carlson (1980) `doi:10.1137/0717021` §4, Fig. 4d | Source-backed monotone cubic slopes and S2 limiter; zero canonical distance contamination; Fritsch–Butland & Linear kept as comparators | `SELECTED` |
| **WP-07** | Forest Oak causal 10 s streaming adapter (+ OS counter fallback) | `NOT_APPLICABLE` (see WP-08) | `NOT_APPLICABLE` (no pedestrian steps) | Onnela Lab Forest Oak (`doi:10.2196/47646`, `45fb410`) | 509/509 exact vs split oracle; retained provisionally while full-bout partition gap and G08 ShakeUnlock nuisance remain unresolved | `CONDITIONAL` (interim; full-bout/nuisance `BLOCKED`) |
| **WP-08** | `NOT_APPLICABLE` (see WP-07) | Native OS Pedometer (`CMPedometer` / Android counter); Xu 50 Hz observer-only | `NOT_APPLICABLE` | Apple `CMPedometer` / Android `TYPE_STEP_COUNTER`; Xu (`doi:10.3390/rs14122926`) | Native owns Running steps; Xu free-hand reproduction failed (`85.13%` vs `98.35%`) and remains non-canonical observer | `RETAIN_ENGINEERING` (Native) / `REJECTED` (Xu for canonical authority) |
| **WP-09** | Stationary-GNSS Oak suppression (interim); no-GNSS nuisance unresolved | Stationary-GNSS suppression (interim) | `NOT_APPLICABLE` | None eligible for causal no-GNSS nuisance | **Cause:** Robust SmartStep lacks synchronized/calibrated gyro+acc live inputs, unresolved AGPL-3.0/GPLv3 license, no iOS ONNX/C++ build, and no matched slow-walk/recovery reference. **Interim:** stationary-GNSS suppression only (`G08 FAIL`). **To complete:** eligible causal detector + matched nuisance/slow-walk truth | `BLOCKED` |
| **WP-10** | Native scalar cadence (`×60`) + supported `60 × count / duration` | Native scalar cadence (`×60`) + supported `60 × count / duration` | `NOT_APPLICABLE` (no pedal sensor) | Exact count/time arithmetic & Apple `currentCadence` | Verified count/time math and native batch ordering; 6 s fallback window & 4.5 steps/s generic burst gate remain interim | `RETAIN_STANDARD` (rate/native) / `CONDITIONAL` (fallback/generic) |
| **WP-11** | Pratama Eq. (3) (`0.415 H` male, `0.413 H` female) when valid owner profile; else `CMPedometerData.distance` delta; else `unavailable` | `CMPedometerData.distance` delta when `isDistanceAvailable`; else `unavailable` | `NOT_APPLICABLE` (0 m) | Pratama et al. (2012) `doi:10.1109/ICSEngT.2012.6339316` Eq. (3); Apple `CMPedometerData.distance` (D2) | Eliminates unsourced Aetron OLS fits (`SLEDataset2`, `RBDS`), dataset means, and legacy stride constants; honest `unavailable` abstention when inputs absent | `SELECTED` (Pratama W w/ profile) / `CONDITIONAL` (`CMPedometerData.distance` W no-profile & R) |
| **WP-12** | Auto-Pause timer workflow (engineering); GNSS stillness `0.8 m/s` & `2.2/2.6/3.5 m` (interim) | Auto-Pause timer workflow (engineering); GNSS stillness (interim) | Auto-Pause timer workflow (engineering); GNSS stillness (interim) | Timer = Aetron Engineering; Stillness = none eligible (StopFinder/STAGA/POSMIT ineligible for causal sport) | **Cause:** SHL Running stillness `F1 = 17.20%`; StopFinder/STAGA need future context or >63 s stays; POSMIT flags slow walk 61/61 STOP. **Interim:** existing causal thresholds. **To complete:** labeled short-stop/slow-motion dataset + causal classifier | `RETAIN_ENGINEERING` (timer) / `BLOCKED` (scientific stillness) |
| **WP-13** | NOAA/USNO Solar Context + Advisory IOD (CIOD/HMM interim; Android GPS-only cue scoped) | NOAA/USNO Solar Context + Advisory IOD (CIOD/HMM interim) | NOAA/USNO Solar Context + Advisory IOD (CIOD/HMM interim) | NOAA Day ODS & USNO −6°; DeepIOD Eq. (34) Android-only cue; HMM/MLP weights UNSOURCED (interim) | **Cause:** SHL Running indoor `F1 = 0.00%`; iOS lacks lux/C/N0; HMM/MLP/pressure weights unsourced and no iOS doorway truth. **Interim:** advisory-only output (never owns distance). **To complete:** compatible sensor profile + labeled iOS transition cohort | `RETAIN_STANDARD` (NOAA/USNO) / `BLOCKED` (classifier replacement) |
| **WP-14** | GNSS-first accepted edges + step-lane outage/indoor fallback orchestration | GNSS-first accepted edges + step-lane outage/indoor fallback orchestration | GNSS-only accepted edges (pedestrian steps excluded) | Aetron System Engineering (source ownership & gap/recovery lifecycle) | Clear single-owner distance accounting; prevents double-counting; Bayesian joint fusion (`UnifiedBayesianEstimator`) stays experimental/disabled | `RETAIN_ENGINEERING` |
| **WP-15** | Gross kcal formula (`MET × mass × h`) with owner-verified mass; legacy speed-MET lookup (interim) | Gross kcal formula with owner-verified mass; 6 exact Compendium ranges + legacy lookup (interim) | Gross kcal formula with owner-verified mass; legacy speed-MET lookup (interim) | Adult Compendium 2024 (`doi:10.1016/j.jshs.2023.10.010`) | Mass provenance (`unavailable` without owner mass) & 6 exact Running ranges verified; W/C lack surface/equipment context (interim); no physiological calorimetry claim | `RETAIN_STANDARD` (formula & 6 Running ranges) / `CONDITIONAL` (W/C mapping) |
| **WP-16** | Isar persistence, Supabase sync, deterministic worker canonical preservation + raw audit (interim pace bands) | Isar persistence, Supabase sync, deterministic worker | Isar persistence, Supabase sync, deterministic worker | Persistence/custody = Aetron Engineering; Worker audit caps/pace bands = UNSOURCED (interim) | Canonical client distance preserved (`float8` round-trip tolerance verified); 111 Walking uncorroborated estimates and raw audit pace bands remain open | `RETAIN_ENGINEERING` (custody/sync) / `CONDITIONAL` (audit rules) |

---

## 5. System Compatibility Review Checklist (§11)

- **Input/output contracts across stages:** Verified. WP-01 emits typed UTC-millisecond samples; WP-02 emits admitted fixes; WP-04 (`acceptedGnss`) consumes admitted fixes for display; B4 separate evidence supplies WP-12 stationary state; WP-05 consumes accepted edges for distance; WP-06 consumes batch-cleaned knots for display-only reconstruction.
- **Unit consistency:** Verified. Coordinates in WGS84 decimal degrees; distances in meters (client) / kilometers (terminal persistence/worker); speeds in m/s (admission/worker) and km/h (display/Compendium); cadence in steps/min; mass in kg; energy in kcal.
- **Coordinate systems:** Verified. Under D1, live display (`acceptedGnss`) operates directly in WGS84 geodetic coordinates without local ENU filter covariance; WP-05 Haversine operates on WGS84 radians; WP-06 S2 interpolates scalar lat/lng with antimeridian unwrapping.
- **Timestamp semantics:** Verified. Capture time (`DateTime` UTC ms) governs sensor ordering, admission `dt`, and step-epoch alignment; delivery/receipt time is isolated from interval denominators.
- **Sampling requirements:** Verified. Forest Oak resamples accelerometer to 10 Hz (`100,000 µs`); Xu observer resamples to 50 Hz (`20,000 µs`); native pedometer delivers cumulative event batches; GNSS is event-driven (~1 Hz).
- **Missingness propagation:** Enforced by D2 and WP-15.09: missing owner mass → `unavailable` energy; missing owner profile (W) or absent `CMPedometerData.distance` (W/R) → `unavailable` step-lane distance (`0 m` added, coverage flagged missing); missing coordinates → absent daytime context in WP-13.
- **Live vs batch separation:** Enforced. Live paths (WP-02 admission, WP-04, WP-05, WP-07–14) are strictly causal; WP-02 batch cleaning and WP-06 S2 execute only during post-workout finalization.
- **Measurement ownership & no double-counting:** Enforced. GNSS edge distance and step-lane distance operate on mutually exclusive intervals/lanes (`WP-14`); Cycling explicitly excludes all pedestrian step counts and step distance; WP-06 display reconstruction adds `0 m` to canonical distance.
- **No step-length ↔ speed circular loop:** Verified under D2. Pratama Eq. (3) depends only on owner height and profile group; `CMPedometerData.distance` is an independent OS sensor output; neither consumes speed derived from the step-length model itself.
- **No out-of-scope functional alteration:** Verified. All 3 activities retain recording, indoor/outage tracking (when profile or native distance is available), pause/resume, Isar persistence, Live Activities, and Supabase synchronization.

---

## 6. Findings Governance Mapping (125 / 55 / 37 / 35 Preserved)

Historical audit totals remain immutable: **125 classified findings**, **55 provenance groups**, **37 reopened groups** (2 scoped resolutions `06.02` and `13.07`, **35 open groups**: 25 in progress, 10 blocked). Under Master Research Plan v2.1, the 35 open groups map to governance dispositions rather than 35 blind algorithm replacements:

| Disposition Label | Open Groups / Findings Mapped | Meaning in Campaign |
|---|---|---|
| `SETUP_DECISION` | `04.02–04.04` (mode dispatch), `12.01` (Auto-Pause timer design), `14.05` (orchestration) | System architecture and mode routing owned by Aetron |
| `STANDARD_VERIFIED` | `05.02` (Haversine primitive), `13.07` (NOAA/USNO), `15.09` (gross MET equation) | Mathematical/physical formula verified against official specification |
| `RESOLVED_SCOPED` | `06.02` (Fritsch–Carlson S2), `13.07` (NOAA/USNO + missing-fix handling), plus **target D1 (`03.03–03.10`, `04.02–04.04`, `04.10` runtime removal)** & **target D2 (`11.02–11.06` unsourced fit removal)** | Scoped runtime paths replaced with source-backed or standard contracts |
| `PARTIAL` | `07.03` (509/509 split exact, full-bout open), `10.02–10.03` (native batch/count-rate verified, legacy fallback/generic gate open), `11.02` (Pratama scoped), `15.06` (6 exact Running ranges) | Verified subpath coexists with disclosed open residual subpath |
| `ADAPTATION` | `02.01/02/04/06`, `13.02–13.05` (interim), `08.03–08.05` (Xu observer) | Documented structural difference from cited literature |
| `EVIDENCE_GAP` | `02.07`, `05.02/05`, `11.03–11.05` (missing native distance in offline traces), `15.04/15.08`, `16.05` | Missing ground-truth cohort, input channel, or context label |
| `TARGETED_1A` | `07.03` / WP-09 (G08 ShakeUnlock), `12.01` (SHL stillness 17.20%), `13.02–13.05` (SHL indoor 0%), `16.04` (111 uncorroborated Walking cases) | Measured Benchmark 1A weakness driving targeted investigation |
| `DEVICE_EVIDENCE` | `10.03` (native pause-spanning batch timing), WP-11 (`CMPedometerData.distance` on hardware), P8 `F01–F14` | Requires physical iPhone execution (Benchmark 2) |
| `ENGINEERING_DEFECT` | Fixed in baseline: `32fc021` (malformed native steps), `406d701` (valid capture time), `16.04` float8 round-trip (`2B/2C`) | Pure implementation/custody bug without changing scientific models |

## T7b — Additional causal and native Walking screen

Four 23-field research cards cover ADI AN-2554, Khedr–El-Sheimy IMU/magnetic verification, Apple CMPedometer and Android TYPE_STEP_COUNTER. ADI's fixed wrist/ADC setup and unresolved executable rights/input equivalence block smartphone adoption. Khedr's co-timed magnetic/gyro inputs and executable parity are absent from the eligible nuisance path. Native APIs have official cumulative-count contracts, while device-specific nuisance efficacy needs **DEVICE_EVIDENCE**. A native-only choice would lose count coverage on acceleration-only replay cohorts. [Research cards](ALGORITHM_RESEARCH_CARDS_20261205.md) · [Screen receipt](wp0709_candidate_screen_20261205.json)

No newly screened candidate clears all mandatory live/input/artifact gates. G08 remains **FAIL**, with adoption **BLOCKED** on matched nuisance, slow-Walking and recovery evidence. The existing Forest Oak, Oxford and Robust SmartStep evidence retains its previous disposition. Host native adapter/Pratama contract tests are reported separately from physical efficacy.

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

## Final campaign checkpoint after T3/T7

The measured development runtime is `9f6a36e`, incorporating `40c7da4`, `b09980b` and recovery fix `78ed461`. All-mode accepted GNSS display and Pratama/native/unavailable step-distance selection are integrated. T4b measured 1,752 pairs with all four guards passing, while preserving adverse position tails, missing distance support and G08 nuisance failure. T7a–T7e screened the remaining source/input/device gaps. Their per-weakness termination closes this bounded development campaign with status **DEVELOPMENT CANDIDATE — NOT FROZEN**. [Manifest](CORE_ENGINE_FREEZE_MANIFEST.md) · [Results](BENCHMARK_1A_REPORT.md) · [Termination](TARGETED_IMPROVEMENT_REGISTER.md#improvement-termination-criteria-22) · [Final gate](core_engine_final_gate_20261205.json)

## B1 — Targeted GNSS admission decision

Platform validity, scientific outliers, application route segmentation and canonical edges have separate responsibilities. Existing MovingPandas matched-RTK negative evidence and TRDM/Zheng/Li applicability limits are reused. Additional centered Hampel screening requires an unspecified temporal window/geospatial embedding and future samples, so no live or batch replacement is eligible. Existing source parameters and all difficult observations are retained. Findings 02.01/.02/.04/.06/.07 and 05.02/.05 remain explicit evidence gaps; 23 focused host contract tests passed. [Decision and exact prerequisites](wp02_b1_admission_decision_20261205.json) · [New 23-field card](ALGORITHM_RESEARCH_CARDS_20261205.md#b1-hampel-pracma)

## Component selection lock continuation

The [component lock register](COMPONENT_SELECTION_LOCKS_20261205.md) supersedes stale blanket completion/benchmark-veto interpretations at the exact verified scope. Direct platform display remains locked. One Euro author defaults are a suitable causal alternative retained as DIAGNOSTIC_ONLY because additional smoothing is not required by that locked function; inferior development error alone is no rejection. Offline MovingPandas is selected on suitability, with native numerical/input/derived-edge integration defects being corrected before its implementation lock. Unsupported interim rules remain OPEN_SELECTION/PARTIALLY_LOCKED. [Reconsideration receipt](component_selection_correction_20261205.json)

## Owner selection closure and round history — 2026-12-05

Group A is closed by owner decision at executable `5ce3e84`, with Round 1 integrated evidence at `d95f3ab` and Round 2 screening at `99f66da`. Round 2 supplied no eligible improvement for immediate integration. The selected configuration retains its documented interim scientific assumptions, adverse outcomes and missing inputs. This closure authorizes continuation to Group B WP-07, WP-09 and the unsupported WP-10 observation-window policies. The verified WP-08, WP-10 arithmetic/native cadence, WP-11 and WP-14 scopes retain their existing evidence.

The table carries the same sixteen WP/function rows as the function definition table above. Round entries record Group A history. Group B component comparisons and decisions are in the [targeted improvement register](GROUP_B_TARGETED_IMPROVEMENT_20261205.md).

| WP | Function | Initial Selection | Round 1 | Round 2 | Current Status |
|---|---|---|---|---|---|
| **WP-01** | Normalize platform sensor contracts (units, UTC timestamps, availability, ordering, custody) | Platform sensor contracts | Retained at existing scope | Retained at existing scope | Retain scoped selection and documented limitations |
| **WP-02** | Screen raw GPS fixes for validity and kinematic plausibility; batch clean before offline geometry | Live admission plus MovingPandas offline cleaner | Select coherent live/segment anchors, 5ce3e84 | Retain after source gate screening | Group A CLOSED, live thresholds remain interim |
| **WP-03** | Handle GNSS observation uncertainty, innovation consistency, and reacquisition | Diagnostic NIS / canonical bypass | Retained at existing scope | Retained at existing scope | Retain scoped selection and documented limitations |
| **WP-04** | Estimate live display position and motion state per activity | Admitted GNSS display | Retained at existing scope | Retained at existing scope | Retain scoped selection and documented limitations |
| **WP-05** | Compute canonical GNSS distance from accepted edges | Haversine accepted edges | Select supported live edges / recovery, 5ce3e84 | Retain, resampling adds no path support | Group A CLOSED, edge/gap assumptions remain interim |
| **WP-06** | Reconstruct missing GPS display geometry over eligible gaps | Display-only Fritsch–Carlson S2 | Retained at existing scope | Retained at existing scope | Retain scoped selection and documented limitations |
| **WP-07** | Detect Walking steps, especially during GNSS absence | Forest Oak 10 s plus native fallback | Retained at existing scope | Retained at existing scope | Group B pass complete, retain PARTIALLY_LOCKED, partition fidelity open |
| **WP-08** | Provide authorized Running step count and observational telemetry | Native Running counter, Xu observer | Retained at existing scope | Retained at existing scope | Retain scoped selection and documented limitations |
| **WP-09** | Distinguish genuine locomotion from stationary phone handling/shaking | Stationary-GNSS suppression, no-GNSS gap | Retained at existing scope | Retained at existing scope | Group B pass complete, retain interim, G08 FAIL |
| **WP-10** | Estimate cadence (spm) over valid observation support | Native cadence and count/time, interim windows | Retained at existing scope | Retained at existing scope | Group B pass complete, native/math verified, 10.02/.03 interim |
| **WP-11** | Estimate step length / step-based distance for indoor and GNSS-outage lanes | Pratama Eq. 3 / native distance / unavailable | Retained at existing scope | Retained at existing scope | Retain scoped selection and documented limitations |
| **WP-12** | Classify motion stillness vs slow movement and orchestrate Auto-Pause | GNSS stillness and conditional Apple cue | Retain, changed admission support has adverse SHL trade-off | Retain, long-dwell stop rules unsuitable for short stops | Groups A/C bounded passes closed; retain scoped locks, scientific stillness open (16.71% F1) |
| **WP-13** | Detect Indoor/Outdoor environment as advisory context | Solar context and advisory IOD | Retained at existing scope | Retained at existing scope | Group C pass closed; solar locked, classifier selected-interim/unresolved (0% indoor F1) |
| **WP-14** | Orchestrate GNSS and step-based sources and manage fallback transitions | Exclusive GNSS / step measurement ownership | Retained at existing scope | Retained at existing scope | Group C pass closed; ownership/recovery locked, classifier-driven authority unresolved |
| **WP-15** | Compute distance, speed, pace, cadence, duration, laps, and gross energy | Owner-bound metrics and Compendium scope | Retained at existing scope | Retained at existing scope | Retain scoped selection and documented limitations |
| **WP-16** | Persist local workouts, sync raw custody, and audit/reconcile on backend | Isar custody and worker reconciliation | Retained at existing scope | Retained at existing scope | Retain scoped selection and documented limitations |

[Group A Round 1](GROUP_A_TARGETED_IMPROVEMENT_20261205.md) · [Group A Round 2](GROUP_A_TARGETED_IMPROVEMENT_ROUND2_20261205.md) · [Group B scoped locks](GROUP_B_COMPONENT_LOCK_20261205.md). Benchmark 1B remains SEALED. Benchmark 2 remains NOT TESTED. Final system freeze and release authorization remain outstanding.

[Group C bounded pass](GROUP_C_TARGETED_IMPROVEMENT_20261205.md) preserves all sixteen rows and both Group A round columns. Its separate five-column table records all six Group C functional scopes, with current methods retained at `5ce3e84`; Group D is next.
