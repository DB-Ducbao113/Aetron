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
flowchart LR
    GPS["OS Location"] --> Gate["Fix Validation and Gap Rules"]
    Gate --> Blend["Confidence-Based Fixed Alpha and Turn Boost"]
    Blend --> Map["Segmented Display Route"]
    Gate --> Meters["Live GPS Distance"]
    Steps["OS Pedometer"] --> Counts["Rebased Step Count"]
    Counts --> Fallback["Height-Based Step Distance"]
    GPS --> Mode["Window-Based Environment Detection"]
    Counts --> Mode
    Mode --> Fallback
    Meters --> Metrics["Workout Metrics and Energy"]
    Fallback --> Metrics
    Map --> Save["Client Finalization and Local Storage"]
    Metrics --> Save
    Save --> Cloud["Supabase Sync and Server Recalculation"]
```

### POST — Research-Enhanced Core Engine

```mermaid
%%{init: {"theme":"base","themeVariables":{"darkMode":false,"background":"#ffffff","primaryColor":"#ffffff","primaryTextColor":"#000000","primaryBorderColor":"#000000","secondaryColor":"#ffffff","tertiaryColor":"#ffffff","lineColor":"#000000","textColor":"#000000","edgeLabelBackground":"#ffffff"},"themeCSS":"svg { background-color: #ffffff; }"}}%%
flowchart LR
    GPS["OS Location"] --> Gate["Kinematic Screening and Signal Continuity"]
    Gate --> Filter["Heading EKF with Adaptive Correction and Joseph Covariance"]
    Filter --> Map["Live Display Route"]
    GPS --> Batch["Batch Screening"]
    Batch --> Spline["Monotone Cubic Display Reconstruction"]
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

The exact-history replay is in progress at this checkpoint. The existing `08b8ae8` comparison measures an engineering increment after EKF adoption. Its numbers belong to the [previous paired engineering report](POST_IMPLEMENTATION_VALIDATION_20261203.md).
