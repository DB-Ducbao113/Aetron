> **Superseded scope/planning — 2026-12-05:** [AETRON_FINAL_RESEARCH_REPORT.md](AETRON_FINAL_RESEARCH_REPORT.md) is the current authoritative record under the owner’s final DSRM/FEDS directive. The approved activity-specific methods are locked; justified development parameter refinement is authorized. Android and iOS Field Evaluation is primary and remains unperformed. Compatible supporting System Benchmark endpoints proceed independently; missing inputs/references are `NOT_SUPPORTED`. Publish research checkpoints to `research/adaptive-tracking`; preserve `ekf`/`main`. Earlier conflicting directions, selection searches, blanket tuning restrictions and holdout/readiness prerequisites below are historical. Original evidence is retained, not deleted.

# Aetron Core Engine — Historical Algorithm Audit

## Baselines

| Milestone | Pinned commit | What ran |
| --- | --- | --- |
| Earliest source lineage | [`dc3c555`](https://github.com/DB-Ducbao113/Aetron/commit/dc3c55565a460960c5e4b994a5657a4d5f662479), 2026-03-02 | GPS and OS pedometer acquisition, GPS/step mode routing, and local/cloud workout storage are already present in this initial main lineage. Git reports a second history root, `cb50f32`. |
| PRE | [`52b774a`](https://github.com/DB-Ducbao113/Aetron/commit/52b774a877fb0898836e82a51ec6a774a5af9246), 2026-10-13 | Confidence-based Fixed Alpha + Turn-Boost is active. The EKF class exists and the calls in the smoothing service are commented out. |
| TRANSITION | [`1184c55`](https://github.com/DB-Ducbao113/Aetron/commit/1184c55f22a9a496a2f9026638dc77baea73efe3), 2026-10-26 | Direct child of PRE. Activates the four-state heading EKF in the recorder. The active covariance update at this pin is the simplified `(I−KH)P` update. |
| POST | [`0d58fc9`](https://github.com/DB-Ducbao113/Aetron/commit/0d58fc96e79688ec0bf278958c30136e7929760e), 2026-12-03 | Research-enhanced implementation. Verified against `ekf` at [`5dcadf3`](https://github.com/DB-Ducbao113/Aetron/commit/5dcadf3e324ce2c2cd88eb469932ff805cc374b4). The difference at audit start was documentation only. |

The audit followed the whole reachable history on `ekf` and inspected the files that select and call each algorithm. Main runtime changes include [blackout tracking](https://github.com/DB-Ducbao113/Aetron/commit/6dc3ea9), [kinematic preprocessing](https://github.com/DB-Ducbao113/Aetron/commit/250ab75), [innovation-based correction](https://github.com/DB-Ducbao113/Aetron/commit/d9a13fd), [route reconstruction](https://github.com/DB-Ducbao113/Aetron/commit/8b2792b), [step and cadence integration](https://github.com/DB-Ducbao113/Aetron/commit/1ca6625), [iOS environment and sensor research](https://github.com/DB-Ducbao113/Aetron/commit/ef9d1b9), [unified GPS results](https://github.com/DB-Ducbao113/Aetron/commit/ebd215d), [metric ownership](https://github.com/DB-Ducbao113/Aetron/commit/4b523f0), [Joseph covariance and Running source authority](https://github.com/DB-Ducbao113/Aetron/commit/c9c2815), and [stationary GNSS suppression](https://github.com/DB-Ducbao113/Aetron/commit/83ff40b). The dated research documentation characterizes those changes. The pinned runtime source establishes which paths are active.

The local author report *Aetron: Dual-Mode Mobile Fitness Tracking* (Pre-Thesis, 54-page PDF, SHA-256 `1279396a2a3eb40d5b9d3fe8d09c0d50083cfb1b614724c8baf9616671c89a36`) describes Haversine distance, confidence blending, OS pedometry, height-based step length, energy, and offline-first storage. PDF pages 15–22 cover the methods and pages 35–39 the implementation. Its evaluation chapter describes its own trials. Table B uses a new controlled replay. The PDF remains in the author's workspace.

## Table 1 — Algorithm Evolution

**SM** Standard Method · **RIH** Research-Inspired Heuristic · **PBI** Paper-Based Implementation · **RBA** Research-Based Adaptation · **CE** Custom Engineering. A row can use several categories where the mathematical method and its integration have different origins.

| Component | PRE-EKF Method | POST-EKF Method | Research Reference |
| --- | --- | --- | --- |
| Sensor input and timing | **CE.** Geolocator solved fixes. OS step plugin. Recording timestamps and sensor lifecycle. | **CE.** OS fixes and platform step/IMU adapters with separate capture, receipt and active-clock handling. | [PRE location](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/core/services/location_tracking_service.dart) · [POST contracts](WP01_SENSOR_INPUT_CONTRACT_20261201.md) |
| GNSS preprocessing | **CE.** Per-activity accuracy thresholds, minimum displacement, plausible movement, bearing and gap checks in the recorder and GPS analysis. | **RBA + CE.** Adds live kinematic screening and independent raw-fix continuity. Batch path uses sliding median and stay-point handling with project thresholds. | [PRE GPS policy](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/features/workout/domain/services/workout_tracking_engine.dart) · [Zheng stay-point method](https://doi.org/10.1145/1526709.1526816) · [Runtime and source evidence](WP02_RESULTS_20261201.md) |
| GNSS correction | **CE.** Observation rejection and display confidence. Adaptive innovation correction is absent from the active path. | **SM + RBA.** Normalized Innovation Squared (NIS) gating with adaptive observation covariance, turn-dependent process noise, low-speed heading handling and re-anchoring. | [Piché](https://doi.org/10.1002/acs.2571) · [Correction implementation](../../lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart) · [Reproduction scope](WP03_RESULTS_20261201.md) |
| State estimation | **RIH.** Confidence-weighted Fixed Alpha (0.72, 0.52, 0.34), boosted to at least 0.82 on qualifying turns. Pre-Thesis uses Kalman concepts to explain the blend. | **SM + RBA.** Four-state heading EKF with adaptive correction and Joseph-form covariance. TRANSITION enables the heading EKF before the later research corrections and Joseph update. Cartesian CV/IGG-III/IAE remain comparators. | [PRE smoothing](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/features/workout/domain/services/gps_smoothing_service.dart) · [Kalman (1960), linear filter foundation](https://doi.org/10.1115/1.3662552) · [POST EKF](../../lib/features/workout/domain/services/ekf/extended_kalman_filter.dart) · [Comparators](WP04_RESULTS_20261201.md) |
| Distance accumulation | **SM + CE.** Geographic lengths between accepted raw fixes for live metrics. At save, the finalizer can replace the live total with validated GPS replay distance. | **SM + CE.** Geographic lengths from admitted GPS edges with stationary suppression and gap handling. GPS-led Walking, Running and Cycling retain recorded meters at finalization. Step-owned fallback contributes separately when eligible. | [PRE finalizer](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/features/workout/presentation/screens/record/workout_session_finalizer.dart) · [Ranacher GPS-error evidence](https://doi.org/10.1080/13658816.2015.1086924) · [POST metrics](P6_SHARED_MEASUREMENT_CONTRACT.md) |
| Route reconstruction | **CE.** Smoothed and segmented client route with an existing server route-correction worker. Offline client spline reconstruction is absent. | **PBI + RBA.** Fritsch–Carlson monotone cubic interpolation in the finalizer for eligible outdoor display routes. Estimated points and unresolved gaps are tagged. Recorded meters retain their own path. | [PRE worker](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/backend/supabase/functions/route-correction-worker/index.ts) · [Fritsch & Carlson](https://doi.org/10.1137/0717021) · [Bench and client boundaries](WP06_RESULTS_20261201.md) |
| Walking step detection | **CE.** Pedometer package supplies cumulative OS count. Aetron rebases it and applies rate and spike guards. The OS detection algorithm is opaque. | **PBI + RBA + CE.** Forest Oak wavelet core via a streaming smartphone adapter, with conditional native/OS fallback. The V2 recognition gates and later agreement veto were evaluated separately from the selected count path. | [PRE step service](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/core/services/step_tracking_service.dart) · [Straczkiewicz et al.](https://doi.org/10.2196/47646) · [Core parity](WP07_RESULTS_20261201.md) · [POST decision](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Running step detection | **CE.** Same cumulative OS pedometer source and rebasing with Running thresholds. Finalization can estimate count from distance and step length in its fallback case. | **CE + RBA.** Native platform counter is the metric authority, with plugin fallback. Xu-inspired noise-contrast peak detection is a separate observation path. | [PRE finalizer](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/features/workout/presentation/screens/record/workout_session_finalizer.dart) · [Apple CMPedometer](https://developer.apple.com/documentation/coremotion/cmpedometer) · [Xu et al.](https://doi.org/10.3390/rs14122926) · [POST source authority](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Cadence | **CE.** Uses step-event timing and rate limits for count validation. A dedicated cadence output is absent from PRE Record state. | **SM + CE.** Prefers available Forest Oak or native cadence. Six-second count-window fallback and stale-source handling. Spectral cadence remains an experimental comparator. | [PRE Record state](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/features/workout/presentation/screens/record/workout_session_state.dart) · [POST cadence service](../../lib/core/services/cadence_calculator_service.dart) · [Cadence evidence](WP10_RESULTS_20261201.md) |
| Step length | **RIH + CE.** Height times a project activity/sex coefficient, bounded with fixed fallbacks. Walking 0.43/0.40 and Running 0.67/0.62. | **RBA + CE.** Renaudin height–frequency form refitted on SLEDataset2 for Walking and RBDS for Running. Domain checks and fallbacks for missing or out-of-domain inputs. | [Pre-Thesis PDF pp. 20, 37](#baselines) · [Renaudin et al.](https://doi.org/10.3390/s120708507) · [Refits](WP11_RESULTS_20261201.md) |
| Indoor/Outdoor detection | **CE.** Weighted GPS accuracy, displacement, speed, jitter and step evidence with threshold and hold rules. | **RBA + CE.** Legacy evidence with a causal two-state HMM. Android DeepIOD C-Mobile and iOS MagIO-derived multisensor HMM provide advisory evidence under Record policy. | [PRE detector](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/core/services/environment_detector.dart) · [DeepIOD](https://doi.org/10.3390/s24165125) · [MagIO](https://doi.org/10.3390/mi9100534) · [Platform evaluation](WP13_RESULTS_20261201.md) |
| Auto-Pause and motion time | **CE.** Speed, step inactivity and GPS watchdog timers, with pause and resume state. | **CE.** Timers plus source-supported moving, stationary and unknown intervals in integer milliseconds. STOP research comparators were evaluated separately. | [PRE Record](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/features/workout/presentation/screens/record/record_providers.dart) · [Motion-state replay](WP12_RESULTS_20261201.md) · [Time contract](P6_SHARED_MEASUREMENT_CONTRACT.md) |
| Sensor fusion and fallback | **CE.** Selects GPS outdoors and scalar pedometer distance in indoor/fallback states, with mode-flip rules. | **RBA + CE.** GNSS-first ownership with supported scalar step fallback for Walking/Running and separate path treatment at reacquisition. Cycling uses GNSS and zero pedestrian meters. A shared posterior and PDR remain research comparators. | [PRE Record](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/features/workout/presentation/screens/record/record_providers.dart) · [Causal HMM reference](https://doi.org/10.3390/s19040786) · [Fusion scope](WP14_TARGETED_CLOSURE_20261201.md) |
| Energy estimation | **RIH + SM.** Prefers project per-kilometer weight/speed factors for distance activities, with 0.95 modifier for female profiles. Uses generic MET × kg × hours as the time fallback. | **SM + CE.** Compendium-based gross MET estimates with qualified support, consistent session weight and Dart/worker parity. Calorimetry remains unavailable. | [PRE energy source](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/lib/features/profile/domain/entities/user_profile.dart) · [2024 Adult Compendium](https://doi.org/10.1016/j.jshs.2023.10.010) · [Measurement contract](P6_SHARED_MEASUREMENT_CONTRACT.md) |
| Storage and reconciliation | **CE.** Isar local-first workout/raw records, Supabase sync, server deterministic recomputation with raw-data preference and client fallback. | **SM + CE.** Local checkpoints, exact-ID ack and retry, encoded polyline display cache, client metric ownership and server raw/provenance reconciliation. | [PRE worker](https://github.com/DB-Ducbao113/Aetron/blob/52b774a/backend/supabase/functions/deterministic-finalize-worker/index.ts) · [Google Encoded Polyline](https://developers.google.com/maps/documentation/utilities/polylinealgorithm) · [POST evidence](POST_IMPLEMENTATION_VALIDATION_20261203.md) |

## Architecture

### PRE — Original Aetron Core Engine

```mermaid
%%{init: {"theme":"base","themeVariables":{"darkMode":false,"background":"#ffffff","primaryColor":"#ffffff","primaryTextColor":"#000000","primaryBorderColor":"#000000","secondaryColor":"#ffffff","tertiaryColor":"#ffffff","lineColor":"#000000","textColor":"#000000","edgeLabelBackground":"#ffffff"},"themeCSS":"svg { background-color: #ffffff; }"}}%%
flowchart TD
    GPS["OS Location"] --> Gate["Fix Validation and Gap Rules"]
    Gate --> Blend["Fixed Alpha and Turn Boost"]
    Blend --> Map["Segmented Display Route"]
    Gate --> Meters["Live GPS Distance"]
    Steps["OS Pedometer"] --> Counts["Rebased Step Count"]
    Counts --> Fallback["Height-Based Step Distance"]
    GPS --> Mode["Window-Based Environment Detection"]
    Counts --> Mode
    Mode --> Fallback
    Meters --> Metrics["Workout Metrics and Energy"]
    Fallback --> Metrics
    Map --> Save["Client Finalizer and Local Store"]
    Metrics --> Save
    Save --> Cloud["Supabase Sync and Server Recalculation"]
```

### POST — Research-Enhanced Core Engine

```mermaid
%%{init: {"theme":"base","themeVariables":{"darkMode":false,"background":"#ffffff","primaryColor":"#ffffff","primaryTextColor":"#000000","primaryBorderColor":"#000000","secondaryColor":"#ffffff","tertiaryColor":"#ffffff","lineColor":"#000000","textColor":"#000000","edgeLabelBackground":"#ffffff"},"themeCSS":"svg { background-color: #ffffff; }"}}%%
flowchart TD
    GPS["OS Location"] --> Gate["Kinematic Screening and GPS Continuity"]
    Gate --> Filter["Adaptive Heading EKF and Joseph Update"]
    Filter --> Map["Live Display Route"]
    GPS --> Batch["Batch Screening"]
    Batch --> Spline["Monotone Cubic Display Route"]
    Gate --> Meters["Admitted GPS Distance"]
    Sensors["Accelerometer and Native Step Counter"] --> Steps["Forest Oak Walking and Native Running"]
    Sensors --> IOD["Platform Environment Advisory"]
    GPS --> IOD
    IOD --> Mode["Causal Mode and Source Selection"]
    Steps --> Cadence["Cadence and Adaptive Step Length"]
    Cadence --> Mode
    Mode --> Fallback["Scalar Step Distance"]
    Meters --> Metrics["Motion Coverage and MET Metrics"]
    Fallback --> Metrics
    Metrics --> Save["Finalization and Local Checkpoints"]
    Map --> Save
    Spline --> Save
    Save --> Cloud["Exact-ID Sync and Provenance Reconciliation"]
```

## Table A — Scientific Benchmark

Each cell identifies its own protocol. Published paper results, method reproduction and integrated app measurements describe distinct evidence. `—` indicates an unavailable result for that column.

| Selected Algorithm | Published Benchmark | Reproduced Benchmark | Aetron Benchmark |
| --- | --- | --- | --- |
| Kinematic GNSS preprocessing | — | — | 10.181 m position RMSE with adaptive correction disabled, unchanged for the P01 on/off Walking arm, 2,694 shared TU Wien epochs. [Evidence](WP02_RESULTS_20261201.md) |
| NIS adaptive correction | — | Piché Eq. 7 numerical agreement ≤10⁻¹⁰ on 20,000 fixed vectors. Published simulation tables remain unresolved. [Evidence](WP03_RESULTS_20261201.md) | — |
| Heading AEKF with Joseph update | — | — | 2.543 m Walking and 7.467 m Cycling position RMSE in the earlier paired engineering suite. Its before pin was already post-EKF. [Engineering suite](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Fritsch–Carlson interpolation | — | Independent S2 2.116 m RMSE Walking and 4.481 m Cycling. | App S2 2.116 m and 4.481 m on 2,150 Walking and 1,105 Cycling shared masked TU Wien epochs. Linear 2.108 m and 4.448 m. [Evidence](WP06_RESULTS_20261201.md) |
| Forest Oak | Mean count bias −0.4 steps, limits of agreement −75.2 to +74.3, 167 WalkRec/PedEval comparisons. [Article](https://cancer.jmir.org/2023/1/e47646) | 504/509 exact packaged reference Python/Dart counts across mixed traces. [Evidence](WP07_RESULTS_20261201.md) | 2.596 steps/10 s bout MAE, CiTIUS Walking. ShakeUnlock **FAIL**, 11.957 standing and 9.758 seated false steps/min. [Evidence](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Native Running pedometry | — | — | — |
| Xu noise-contrast observation | About 98.4% mean count accuracy in 25 unconstrained trials, Table 5. [Article](https://www.mdpi.com/2072-4292/14/12/2926) | 84.85% macro count accuracy, offline reconstruction with the same trial labels. [Evidence](WP08_RESULTS_20261201.md) | 89.116% macro accuracy in the selected noise-contrast research experiment. Native Running metrics use the platform counter. [Evidence](WP08_WP09_NOISE_CONTRAST_RESULTS_20261201.md) |
| Source cadence with count fallback | — | — | 19.830 spm MAE on 2,347 Oxford Walking endpoints in the current-source replay. [Evidence](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Renaudin height–frequency step length | 5.7% universal and 4.2% fitted total-distance error, NavCube Table 2. [Article](https://www.mdpi.com/1424-8220/12/7/8507) | — | Leave-one-person-out refits yield 8.61 cm/step MAE on SLEDataset2 Walking and 17.80 cm/step on RBDS Running. ULISS adaptive 10.95 cm/step vs height ratio 9.54 cm/step. [Evidence](WP11_RESULTS_20261201.md) |
| Indoor/Outdoor advisory | — | — | iOS profile 85.79% Macro-F1 on ADVIO, 19.95% with GPS and pressure masked. Android capture coverage 98.88% on 10,400 CIOD samples. [Evidence](WP13_RESULTS_20261201.md) · [Host receipt](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Auto-Pause and GPS/step fallback | — | — | — |
| Compendium energy | — | — | — for calorimetry. Dart/worker validation establishes computational behavior. [Evidence](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Encoded polyline cache | — | — | 0.066 m maximum round-trip coordinate error on 724 Walking RTK points. [Evidence](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| GNSS host timing | — | — | 506.273 µs/fix under concurrent workloads **FAIL** against 500 µs/fix. 172.5 µs/fix in the separate final host run. [Evidence](POST_IMPLEMENTATION_VALIDATION_20261203.md) |

## Table B — PRE-EKF vs. POST-EKF Benchmark

**Protocol.** Ran PRE, TRANSITION and POST in detached checkouts using their pinned package lockfiles, Flutter 3.47.1 and Dart 3.13.1. The adapter starts at the active outdoor Record state, supplies the same solved fixes, runs the original admission and display handler, then calls each checkout's finalizer. Virtual capture/receipt time and stopwatch keep timeline-dependent checks comparable. The adapter does not score startup permissions, native sensor scheduling, final map reconstruction, database durability or hosted sync. It discards transport calls in memory. Finalized meters refer to the client finalizer. GPS labels remain outside the app. [Replay runner](../../tooling/benchmark/historical_core_replay.py) · [Run receipt and per-route results](historical_core_benchmark_20261203.json)

- **Walking:** Ten phone–route pairs across five TU Wien routes, longest contiguous phase-RTK span with a phone fix at each endpoint. Coordinates, speeds and course come from NMEA RMC, with altitude from GGA and horizontal accuracy from Android GPS fixes in the same second. **1,535/1,535** RTK epochs have paired display outputs. [Walking dataset](https://doi.org/10.48436/y6gxm-6mg51)
- **Cycling:** Ten TU Wien phone–route pairs. Same endpoint rule with the phase+code reference and Android FLP phone fixes. **2,113/2,177** RTK epochs have paired display outputs. [Cycling dataset](https://doi.org/10.48436/0g1we-dm372)
- **Hervanta:** Three full S1 tripod captures and three nested 60-second windows have **0 m** ground truth. Three S2 walking captures have no route-distance reference in this packet. Their measured outputs remain in the receipt outside the accuracy table. [Hervanta dataset](https://doi.org/10.5281/zenodo.8340005)

Position errors compare the visible estimate after each fix, including a held estimate on rejected fixes, against RTK at the same epoch. Position RMSE and MAE are pooled across the PRE/POST common epochs. Distance MAE and MAPE weight routes equally. Differences are calculated before rounding. RTK route distance is the sum of one-second reference edges using a spherical Haversine distance with radius 6,371,008.8 m. Static cases have zero reference distance and use false meters and nonzero-case counts. Benchmarks reuse exposed development data and nested windows, so the counts do not imply independent routes or devices.


| Metric | PRE-EKF | POST-EKF | Improvement |
| --- | ---: | ---: | --- |
| Walking · Display position RMSE | 8.938 m | 3.157 m | 5.782 m lower |
| Walking · Display position MAE | 5.857 m | 2.390 m | 3.467 m lower |
| Walking · Live distance MAE | 3.222 m | 3.331 m | **0.108 m worse** |
| Walking · Saved distance MAE | 4.716 m | 3.331 m | 1.386 m lower |
| Walking · Saved distance MAPE | 5.461% | 3.577% | 1.884 percentage points lower |
| Cycling · Display position RMSE | 6.477 m | 6.366 m | 0.111 m lower |
| Cycling · Display position MAE | 5.021 m | 4.868 m | 0.153 m lower |
| Cycling · Live distance MAE | 32.862 m | 26.760 m | 6.102 m lower |
| Cycling · Saved distance MAE | 38.452 m | 26.760 m | 11.692 m lower |
| Cycling · Saved distance MAPE | 16.216% | 16.749% | **0.533 percentage points worse** |
| Hervanta static · cases with nonzero saved meters (6 windows, 0 m truth) | **5/6 FAIL** | 0/6 | 5 false-distance cases removed |
| Hervanta static · saved distance, GooglePixel7 | 32.926 m | 0.000 m | 32.926 m less drift |
| Hervanta static · saved distance, OnePlusNord2 | 3.047 m | 0.000 m | 3.047 m less drift |
| Hervanta static · saved distance, SamsungA52 | 24.307 m | 0.000 m | 24.307 m less drift |
| Walking/Running sensor step accuracy and cadence | — | — | No paired native counts or timestamps with identical labelled trials at these pins |
| Step length, indoor/outdoor and Auto-Pause accuracy | — | — | The packet contains GPS fixes and route or stationary references only |
| Sensor-fusion fallback, metabolic accuracy and hosted reconciliation | — | — | Independent references or paired runtime inputs remain unavailable in this replay |


The earlier engineering comparison at `08b8ae8` concerned a later implementation increment. The exact-history benchmark above uses `52b774a` for PRE. In this replay, **TRANSITION worsened position RMSE** to **9.434 m Walking** and **6.811 m Cycling**, with identical saved distance to PRE. POST reduces Walking position error substantially and removes all phantom saved distance in the stationary packet. Raw phone fixes still have lower position RMSE on the same support (**2.056 m Walking**, **5.142 m Cycling**). Walking live-distance MAE and Cycling saved-distance MAPE regress. POST improves saved absolute route error on **8/10 Walking** and **4/10 Cycling** route pairs. These changes measure the combined historical runtime, whose admission, timing and finalization policies also evolved.

**Execution.** Flutter test passed on PRE, TRANSITION and POST, one suite each across 29 inputs. An initial attempt failed because some optional GPS fields were null. The adapter now maps missing fields to the same explicit sentinel in both versions. A preliminary wall-clock run was superseded by virtual-time replay. The final rerun from the original Walking archive reproduced all inputs and per-route results. Chart and physical-device claims remain scoped to their own reports.

**Reproduce.** Prepare the three pinned checkouts with `flutter pub get --offline --enforce-lockfile`. Supply the original TU Wien Walking `collected_data.zip`. Normalize Cycling with [the TU Wien Cycling reader](../../tooling/benchmark/prepare_tu_wien_bike_reference.py) using its default FLP provider. Export Hervanta using [the repository reader](../../backend/tests/hervanta_gps_cases.py) and `--export-fixes`. The runner records per-input hashes and never puts raw trajectories in the committed receipt.

```text
python tooling/benchmark/historical_core_replay.py
  --pre <checkout-52b774a> --transition <checkout-1184c55> --post <checkout-0d58fc9>
  --walking <collected_data.zip> --cycling <normalized-cycling-dir> --hervanta <hervanta-fixes.json>
  --flutter <flutter-executable> --out <local-output-dir>
```

## Table C — Integrated system benchmarks by activity

Both version arms use the Walking host protocol's exact runtime pins, PRE `52b774a877fb0898836e82a51ec6a774a5af9246` and POST `e595ff1e5e73261fb936e01d85b53a6487e49dea`. These studies run Record start/stop and each commit's worker. POST metrics were checked after native host Isar readback. PRE's historical Isar collection IDs were rejected on this host, so PRE terminal estimates are the original repository save DTOs. Comparisons cover whole-version changes. Table B remains the narrower historical GPS test and retains its regressions. [Walking study](INTEGRATED_SYSTEM_BENCHMARK_20261203.md) · [Running study](INTEGRATED_RUNNING_BENCHMARK_20261203.md) · [Cycling study](INTEGRATED_CYCLING_BENCHMARK_20261203.md)

| Mode | Metric | Published Benchmark | Aetron PRE | Aetron POST | Improvement |
| --- | --- | --- | ---: | ---: | --- |
| Walking | Client distance MAE, 146 matched tracks | — | 57.40 m | 44.72 m | 12.68 m lower |
| Walking | Client distance MAPE, 131 Timed Walk tracks | 10.80% archived app output on same tracks, acquisition-window caveat | 16.82% | 13.88% | 2.93 pp lower |
| Walking | Worker distance MAE, 146 matched tracks | — | 168.67 m | 45.48 m | 123.19 m lower |
| Running | Position RMSE | External mean HPE, KF/FGO 9.77/9.34 m Running and 7.43/6.01 m Jogging | — | — | — |
| Running | Distance, speed, step/cadence and Auto-Pause accuracy | — | — | — | — |
| Running | SHL GPS stationary F1, 80,220 common seconds | — | 0.59% | 16.22% | 15.63 pp higher |
| Running | SHL GPS stationary decision coverage | — | 99.57% | 99.10% | **0.47 pp lower** |
| Running | SHL terminal moving F1 and coverage | — | — | 99.38% / 98.71% | — |
| Running | SHL IOD indoors F1, 169 labelled indoor seconds | — | — | 0.00% | — |
| Running | SHL client–worker distance within 1 mm | — | 1/88 | 88/88 | 87 additional agreements |
| Running | OxIOD IMU-only terminal records, host functional | — | 7/7 | 7/7 | — |
| Cycling | Phase-only client distance MAE, 4 windows | — | 17.61 m | 2.47 m | 15.14 m lower |
| Cycling | Phase-only client distance MAPE | — | 39.53% | 5.53% | 34.00 pp lower |
| Cycling | Phase-only worker distance MAE | — | 23.63 m | 2.47 m | 21.16 m lower |
| Cycling | Phase-only displayed position RMSE, 793 common epochs | — | 4.03 m | 5.96 m | **1.93 m worse** |
| Cycling | Phase-only HUD speed MAE, 789 common epochs | — | 0.389 m/s | 0.130 m/s | 0.259 m/s lower |
| Cycling | Phase+code client distance MAPE, 10 windows | — | 16.89% | 14.46% | 2.43 pp lower |
| Cycling | Phase+code displayed position RMSE, 2,113 epochs | — | 6.02 m | 7.85 m | **1.83 m worse** |
| Cycling | SignAlign reported position accuracy | External summary 0.64 m, statistic unverified | — | — | — |
| Cycling | Client–worker distance within 1 mm, phase+code | — | 1/10 | 10/10 | 9 additional agreements |

Cycling raw FLP position RMSE was 3.70 m on the phase-only support and 5.14 m on phase+code, lower than both displayed estimates. Protected evaluation remains open because all TU Wien Cycling rides were previously exposed. The Cycling study found no eligible natural GNSS-loss windows or stop/resume labels. OxIOD supported a Running IMU-only lifecycle and confirmed Xu remained observational. Magsi–Díez reported the outdoor Running/Jogging results on their own unreleased GNSS/IMU and reference trajectories. [Magsi–Díez Tables 3–4](https://doi.org/10.3390/s26020431) · [Source inventory](integrated_running_cycling_sources_20261203.json)

SHL adds 88 Running Record episodes with independent broad activity labels. POST reduced false stationary seconds from 46,927 to 1,533 on common decision support. POST missed all 169 indoor-labelled seconds and returned no confirmed stationary terminal intervals at the scored midpoints. Both arms emitted zero Auto-Pause entries and the dataset lacks precise exercise stop/resume truth. SHL remains a separate cohort from OxIOD. [Integrated SHL results](INTEGRATED_RUNNING_BENCHMARK_20261203.md#shl-integrated-results)

The [system factorial protocol](SYSTEM_FACTORIAL_EXPERIMENT_PROTOCOL_20261203.md) defines the separate interaction experiments using the pinned current control.

The [executed factorial study](SYSTEM_FACTORIAL_EXPERIMENT_RESULTS.md) reports 34 configurations and retains measured regressions. Cartesian CV with Monotone PCHIP is the Cycling candidate for independent validation. Walking and Running retain their current controls.

## Global development configuration search

The expanded Record search retained current Running and froze two display-oriented development candidates. Walking uses accepted fixes for live position with the existing measurement authorities. Cycling combines Cartesian CV and monotone PCHIP. The candidates are supported on exposed cohorts, with unchanged saved-distance error on the registered primary comparisons and no new custody failures. Running's legacy preprocessing alternative improved coverage but increased false stationary detections on the expanded SHL roster. Independent validation is blocked pending an approved untouched cohort and protocol. [Global systems report](GLOBAL_SYSTEM_CONFIGURATION_SEARCH.md) · [Candidate freeze](global_system_development_selection.json)

## Activity-specific defaults adopted on `ekf`

Walking now displays accepted GNSS coordinates and retains Fritsch–Carlson S2 for saved display reconstruction. Running retains the heading Adaptive Extended Kalman Filter with Joseph covariance and Fritsch–Carlson S2. Cycling uses the Cartesian constant-velocity Kalman filter and Monotone PCHIP. The adopted paths preserve accepted-edge distance and the existing step, time, coverage and worker provenance rules. [Configuration and architecture](FINAL_SELECTED_ALGORITHMS.md)

The unified application replay completed all 1,752 exposed-development workouts through Record, finalization, native Isar and the deterministic worker. All 1,728 matched development workouts reproduced their prior outcomes. Walking phase-RTK position RMSE was 2.997 m, with 44.72 m complete-input Caramaschi distance MAE. Running SHL still F1 was 17.20% and indoor F1 was 0%. Cycling position RMSE was 4.942 m on phase-only and 6.292 m on phase-plus-code. All 117 Walking client–worker distance disagreements and the ShakeUnlock false steps remain visible in the final evidence. Independent validation and physical-device release gates remain open. [Final benchmark](FINAL_INTEGRATED_SYSTEM_BENCHMARK.md) · [Results JSON](final_integrated_system_results.json) · [Per-workout CSV](final_integrated_system_sessions.csv)

## Exhaustive selection in progress

The adopted Walking, Running and Cycling defaults are the controls for the subsequent exhaustive study. The registry and completed replay evidence are public, with ranks deferred for modes whose eligible work is unfinished. The corrected Cycling speed protocol uses the independent RTK clock, so it has different support from the earlier application report. No new adoption or production release is implied by an execution checkpoint. [Exhaustive results](EXHAUSTIVE_CONFIGURATION_RESULTS.md) · [Release validation](PRODUCTION_RELEASE_VALIDATION.md)
