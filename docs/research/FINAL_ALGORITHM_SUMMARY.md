## 1. Selected Algorithms

Verified runtime snapshot [`0d58fc9`](https://github.com/DB-Ducbao113/Aetron/commit/0d58fc96e79688ec0bf278958c30136e7929760e).

| Component | Selected Algorithm | Research Reference |
| --- | --- | --- |
| Sensor Input & Timing | OS Location and IMU Acquisition with Capture, Receipt, and Active-Clock Tracking | [Sensor input contract](WP01_SENSOR_INPUT_CONTRACT_20261201.md) · [Apple CLLocation](https://developer.apple.com/documentation/corelocation/cllocation) |
| GNSS Preprocessing | Live Kinematic Filtering and Gap Segmentation. Batch Sliding Median and Stay-Point Detection | [Zheng et al.](https://doi.org/10.1145/1526709.1526816) · [Li et al.](https://doi.org/10.3390/electronics14234694) · [Preprocessing evidence](WP02_RESULTS_20261201.md) |
| GNSS Correction | NIS-Based Innovation Gating, Adaptive Measurement and Process Noise, Re-Anchoring | [Piché](https://doi.org/10.1002/acs.2571) · [Correction evidence](WP03_RESULTS_20261201.md) |
| State Estimation | Four-State Heading-Based Extended Kalman Filter with Joseph-Form Covariance Update | [Kalman](https://doi.org/10.1115/1.3662552) · [Heading EKF implementation](../../lib/features/workout/domain/services/ekf/extended_kalman_filter.dart) |
| GNSS Distance | **Metric** · Haversine Distance Accumulation with Stationary Drift Suppression | [Ranacher et al.](https://doi.org/10.1080/13658816.2015.1086924) · [Runtime validation](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Route Reconstruction | **Display** · Fritsch–Carlson Monotone Cubic Interpolation after Batch Filtering on Eligible Outdoor Routes | [Fritsch & Carlson](https://doi.org/10.1137/0717021) · [Display geometry benchmark](WP06_RESULTS_20261201.md) |
| Walking | **Metric** · Forest Oak Continuous Wavelet Transform, with OS Pedometer Fallback | [Straczkiewicz et al.](https://doi.org/10.2196/47646) · [Adapter implementation](../../lib/core/services/sensor/research_walking_step_sensor_adapter.dart) |
| Running | **Metric** · Core Motion Pedometer (iOS) or Native Step Counter (Android), with Plugin Fallback and Counter Rebasing | [Apple CMPedometer](https://developer.apple.com/documentation/coremotion/cmpedometer) · [Source handover](RESEARCH_EXECUTION_STATUS.md#530-implementation-review-p0--running-source-authority-2026-12-02) |
| Running Observation | **Observation** · Xu-Inspired Noise-Contrast Peak Detection with Separate Raw Provenance | [Xu et al.](https://doi.org/10.3390/rs14122926) · [Noise-Contrast evaluation](WP08_WP09_NOISE_CONTRAST_RESULTS_20261201.md) |
| Cycling | **Metric** · GNSS Distance and Speed | [Runtime validation](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Cadence | **Metric** · Forest Oak or Native Cadence with a Six-Second Step-Count Fallback | [Apple cadence](https://developer.apple.com/documentation/coremotion/cmpedometerdata/currentcadence) · [Cadence implementation](../../lib/core/services/cadence_calculator_service.dart) |
| Step Length | **Metric** · Renaudin Height–Frequency Model Refitted on SLEDataset2 (Walking) and RBDS (Running), with Height-Based or Default Fallback | [Renaudin et al.](https://doi.org/10.3390/s120708507) · [Fukuchi et al.](https://doi.org/10.7717/peerj.3298) |
| Auto-Pause & Motion Time | Timer-Based Motion Rules and Millisecond-Level Moving, Stationary, and Unknown Time Accounting | [Measurement contract](P6_SHARED_MEASUREMENT_CONTRACT.md) |
| Indoor/Outdoor Advisory | **Advisory** · DeepIOD C-Mobile (Android) or MagIO-Based Multisensor HMM (iOS) | [DeepIOD](https://doi.org/10.3390/s24165125) · [MagIO](https://doi.org/10.3390/mi9100534) · [Advisory policy](../../lib/features/workout/presentation/screens/record/workout_environment_controller.dart) |
| Distance Source Selection | **Metric** · GNSS-First Edge Ownership and Scalar Step-Distance Fallback for Walking and Running. GPS/Step Evidence and a Causal Two-State HMM Inform Switching | [Zhu et al.](https://doi.org/10.3390/s19040786) · [Runtime validation](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| Workout Metrics & Energy | **Metric** · Distance, Steps, Cadence, Speed, Pace, Splits, and MET-Based Gross Energy Estimation | [Herrmann et al.](https://doi.org/10.1016/j.jshs.2023.10.010) · [Measurement contract](P6_SHARED_MEASUREMENT_CONTRACT.md) |
| Storage & Reconciliation | Isar Checkpoints, Encoded Polyline Display Cache, Supabase Exact-ID Acknowledgement, and Deterministic Finalization | [Google Polyline specification](https://developers.google.com/maps/documentation/utilities/polylinealgorithm) · [Reconciliation contract](P6_SHARED_MEASUREMENT_CONTRACT.md) |

## 2. Core Engine Architecture

```mermaid
%%{init: {"theme":"base","themeVariables":{"darkMode":false,"background":"#ffffff","primaryColor":"#ffffff","primaryTextColor":"#000000","primaryBorderColor":"#000000","secondaryColor":"#ffffff","tertiaryColor":"#ffffff","lineColor":"#000000","textColor":"#000000","edgeLabelBackground":"#ffffff","clusterBkg":"#ffffff","clusterBorder":"#000000"},"themeCSS":"svg { background-color: #ffffff; }"}}%%
flowchart TB
    subgraph OBSERVATION["Running Observation"]
        direction TB
        RIMU["Running Accelerometer"] --> XU["Xu Noise-Contrast"]
        XU --> OBS["Raw Observation"]
        OBS --> RAW["Isar / Supabase Raw Storage"]
    end

    subgraph ADVICE["Environmental Advisory"]
        direction TB
        ENV["Environmental Sensors"] --> IOD["IOD Advisory<br/>C-Mobile / MagIO-HMM"]
        IOD -.-> HINT["Environment Hint"]
    end

    subgraph DISPLAY["Display Geometry"]
        direction TB
        OUTDOOR["Eligible Outdoor GNSS Fixes"] --> BATCH["Batch Trajectory Filtering<br/>Sliding Median · Stay Points"]
        BATCH --> INTERP["Fritsch–Carlson Monotone Cubic Interpolation"]
        INTERP --> MAP["Display Route Cache<br/>Encoded Polyline · Isar"]
    end

    subgraph MEAS["Workout Measurement"]
        direction TB
        GNSS["GNSS Fixes"] --> FILTER["Live Kinematic Filtering<br/>Gap Segmentation"]
        FILTER --> EKF["Heading EKF<br/>NIS Gating · Joseph Update"]
        EKF --> DIST["Haversine Distance<br/>Stationary Drift Suppression"]
        DIST --> CYCLE["Cycling<br/>GNSS Distance &amp; Speed"]
        DIST --> SELECT["GNSS-First Source Selection<br/>Walking / Running"]

        IMU["Accelerometer"] --> WALK["Walking<br/>Forest Oak CWT"]
        PED["OS Step Counters"] --> RUN["Running<br/>Core Motion / Android Step Counter<br/>Plugin Fallback"]
        PED -. Fallback .-> WALK
        WALK --> CAD["Step Count &amp; Cadence<br/>Native / CWT · Six-Second Fallback"]
        RUN --> CAD
        CAD --> STRIDE["Height–Frequency Step Length"]
        STRIDE -->|Step Distance| SELECT
        HMM["GPS &amp; Step Evidence<br/>Causal HMM"] -. Fallback Signal .-> SELECT

        SELECT --> TIME["Edge Ownership · Auto-Pause<br/>Motion Time Accounting"]
        CYCLE --> TIME
        TIME --> METRICS["Workout Metrics<br/>Distance · Pace · Splits · MET"]
        CAD -->|Steps &amp; Cadence| METRICS
        METRICS --> SAVE["Isar / Supabase Workout Storage"]
        SAVE --> SYNC["Exact-ID Sync · Deterministic Finalization"]
    end

    classDef default fill:#ffffff,stroke:#000000,color:#000000
    linkStyle default stroke:#000000,color:#000000
```

## 3. Research & Implementation Benchmark

### Table A — Algorithm Benchmark

| Algorithm | Published Benchmark | Reproduced Benchmark | Aetron Benchmark |
| --- | --- | --- | --- |
| [GNSS Kinematic Filtering](WP02_WP03_FIXED_FACTORS_TARGETED_20261201.md) | — | — | 10.181 m position RMSE, TU Wien Walking, 2,694 shared epochs with adaptive correction disabled |
| NIS-Based Innovation Gating and Adaptive Covariance | — | — | — |
| [Heading-Based EKF with Joseph Update](post_implementation_benchmark_20261203.json) | — | — | 2.543 m position RMSE, TU Wien Walking<br/>7.467 m position RMSE, TU Wien Cycling |
| [Fritsch–Carlson Monotone Cubic Interpolation](WP06_RESULTS_20261201.md) | — | 2.116 m position RMSE, Walking (2,150 epochs)<br/>4.481 m, Cycling (1,105 epochs)<br/>TU Wien masked RTK, independent implementation | 2.116 m position RMSE, Walking (2,150 epochs)<br/>4.481 m, Cycling (1,105 epochs)<br/>Same TU Wien masked RTK epochs |
| [Forest Oak CWT](POST_IMPLEMENTATION_VALIDATION_20261203.md) | −0.4 steps mean bias (limits of agreement −75.2 to +74.3 steps), WalkRec + PedEval, 167 comparisons. [Paper](https://doi.org/10.2196/47646) | — | 504/509 exact count agreement on mixed traces. [Python/Dart replay](WP07_RESULTS_20261201.md)<br/>2.596 steps/10 s bout MAE, CiTIUS Walking<br/>11.957 standing / 9.758 seated false steps/min, ShakeUnlock **FAIL** |
| [Native Pedometer and Plugin](POST_IMPLEMENTATION_VALIDATION_20261203.md) | — | — | — |
| [Xu Noise-Contrast (Observation)](WP08_WP09_NOISE_CONTRAST_RESULTS_20261201.md) | 98.35% step-count macro accuracy, 25 Xu free-hand trials, Table 5 | 84.85% step-count macro accuracy, same trials and labels. [Offline reproduction](WP08_RESULTS_20261201.md) | 89.116% step-count macro accuracy and 22.72 steps/trial MAE, same trials and labels |
| [Source Cadence with Step-Count Fallback](post_implementation_benchmark_20261203.json) | — | — | 19.830 spm MAE, Oxford Walking, 2,347 endpoints |
| [Renaudin Height–Frequency Step Length](WP11_RESULTS_20261201.md) | 5.7% universal / 4.2% personalized total distance error, NavCube | 8.61 cm/step MAE, SLEDataset2 Walking<br/>17.80 cm/step MAE, RBDS Running<br/>Leave-one-person-out refit | 10.95 cm/step MAE (adaptive) / 9.54 cm/step (height ratio), ULISS Walking |
| Auto-Pause and Distance Source Selection | — | — | — |
| [Indoor/Outdoor Advisory](WP13_RESULTS_20261201.md) | — | — | 98.88% coverage, 10,400 CIOD Android samples. [Validation](POST_IMPLEMENTATION_VALIDATION_20261203.md)<br/>85.79% Macro-F1, ADVIO iOS input<br/>19.95% Macro-F1, ADVIO with GPS and pressure masked |
| MET-Based Energy Estimation | — | — | — |
| [Encoded Polyline Display Cache](../../test/polyline_local_cache_public_benchmark_test.dart) | — | — | 0.066 m maximum round-trip position error, 724 Walking RTK replay points. [Run evidence](POST_IMPLEMENTATION_VALIDATION_20261203.md) |
| [GNSS Filtering and EKF Host Timing](POST_IMPLEMENTATION_VALIDATION_20261203.md) | — | — | 506.273 µs/fix with concurrent workloads, HCMC synthetic route **FAIL** (limit <500 µs/fix)<br/>172.5 µs/fix, final host run |

Dashes indicate unavailable benchmarks. Published, reproduced, and Aetron cells retain their own datasets and protocols. NIS and Joseph fixture checks establish numerical behavior. Physical iPhone validation, native Running accuracy, Cycling pedal cadence, and metabolic accuracy remain unmeasured. [Validation scope](POST_IMPLEMENTATION_VALIDATION_20261203.md)

### Table B — Aetron Before vs. After

Paired replay pins `08b8ae8` (before) and `df3d64c` (after). Each row uses matched inputs, reference data, and scoring. [Paired benchmark receipt](post_implementation_benchmark_20261203.json)

| Metric | Before | After | Improvement |
| --- | ---: | ---: | --- |
| Position RMSE · TU Wien Walking (1,535/1,535 epochs) | 2.543 m | 2.543 m | No change |
| Position RMSE · TU Wien Cycling (2,113/2,177 epochs) | 7.467 m | 7.467 m | No change |
| Distance MAPE · TU Wien Walking (10 routes, client and worker) | 1.0361% | 1.0693% | **0.0332 percentage points worse** |
| Distance MAPE · TU Wien Cycling (10 routes, client and worker) | 14.4251% | 14.4251% | No change |
| Stationary Drift · Hervanta Pixel 7 / OnePlus Nord 2 full recordings | 10.353 / 3.047 m | 0 / 0 m | All 6 stationary windows reach 0 m. Three moving traces unchanged |
| Step-Count MAE · CiTIUS Walking (52 ten-second bouts) | 2.596 steps/bout | 2.596 steps/bout | No change. 720/833 steps |
| False Steps per Minute · ShakeUnlock (290 standing / 290 seated trials) | 11.957 / 9.758 | 11.957 / 9.758 | **FAIL** in both runs |
| Cadence MAE · Oxford Walking (2,347/2,347 endpoints) | 19.830 spm | 19.830 spm | No change |
| Xu Observation MAE · 25 free-hand trials (workbook labels) | 29.08 steps/trial | 22.36 steps/trial | 6.72 fewer steps/trial in absolute error |
| Xu Observation MAE · 5 constrained Running trials | 3.00 steps/trial | 3.00 steps/trial | No change |
| Support-to-Report Latency · CiTIUS replay (835 windows, p50 / p95) | 3.905 / 8.903 s | 3.905 / 8.903 s | No change |
| GNSS Processing Time · HCMC synthetic route (isolated host runs) | 227.0 µs/fix | 170.7 µs/fix | 56.3 µs/fix lower, descriptive |
| Native Running Step and Cadence MAE, False Steps per Minute, and Distance MAPE | — | — | — |
| Cycling Pedal Cadence | — | — | — |
