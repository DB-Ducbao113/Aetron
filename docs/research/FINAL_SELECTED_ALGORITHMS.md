# Selected Core Engine algorithms on the ekf branch

**2026-12-04 · DEVELOPMENT CANDIDATE — NOT FROZEN.** D1 is integrated at `40c7da4` and D2 at `b09980b544dccf06fe413ee9c3204aeb602e203e`. This page describes the code measured at `9f6a36e` after recovery fix `78ed461`. Benchmark 1A's paired source-fidelity replay is complete under T4b. Final scientific acceptance and freeze depend on the recorded evidence and release gates. [Coordination board](EXECUTION_COORDINATION_BOARD.md) · [Research methodology](MASTER_RESEARCH_PLAN.md#4-incremental-algorithm-selection-and-integration)

| Configuration stage | Recorded meaning |
|---|---|
| Initial | `INITIAL_ALGORITHM_SELECTION.md` records the selected WP-01–16 setup and implementation decisions. |
| Interim / integrated development candidate | D1/D2 use the dispatch below. The system still includes interim admission, stillness, classification and audit rules with open provenance/evidence. |
| Final | Freeze and final acceptance remain pending the benchmark, source-fidelity and physical gates. |

## Integrated activity dispatch

| Activity | Live GNSS display | Offline display reconstruction | Step and distance ownership |
|---|---|---|---|
| Walking | `acceptedGnss` (`accepted_gnss` audit ID), with stationary marker hold | Fritsch–Carlson S2 for eligible gaps | GNSS-first accepted edges. Forest Oak supplies authorized steps with OS fallback. In an indoor/outage step lane, valid owner-bound height/group uses Pratama Eq. 3 at every cadence. Otherwise use available native distance delta; missing eligible input yields `unavailable`. |
| Running | `acceptedGnss` (`accepted_gnss` audit ID), with stationary marker hold | Fritsch–Carlson S2 for eligible gaps | GNSS-first accepted edges. Native counters supply official steps. Step lanes use available native distance delta; missing native distance yields `unavailable`. Xu is observational. |
| Cycling | `acceptedGnss` (`accepted_gnss` audit ID), with stationary marker hold | Fritsch–Carlson S2 for eligible gaps | GNSS edges supply distance. Pedestrian counts and distance are excluded from Cycling metrics. |

The Record session calls `GpsSmoothingService.forActivity` at `lib/features/workout/presentation/screens/record/record_providers.dart:315`. Its W/R/C defaults select `acceptedGnss` at `lib/features/workout/domain/services/gps_smoothing_service.dart:104`; the coordinate branch is at line 273. Explicit non-release filter overrides and standalone diagnostic callers can exercise historical estimators. Finalization's default audit identifier is `accepted_gnss` at `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:53`. [D1 integration](https://github.com/DB-Ducbao113/Aetron/commit/40c7da4)

### WP-11 distance sources and missingness

Pratama §II.D Eq. 3 gives individual Walking step length `0.415 × H` for male and `0.413 × H` for female, with H in metres. The source function is `lib/features/workout/domain/services/research_walking_step_length.dart:11`, with coefficients at lines 17/18. Record constructs a finite positive height/group profile at `lib/features/workout/presentation/screens/record/record_providers.dart:271` and checks its owner against the recording owner at line 2119. The step-lane credit at line 2131 has no cadence or tracking-mode condition. [Pratama source and applicability review](WP11_METHOD_SELECTION.md)

Apple's `CMPedometerData.distance` is read with platform availability at `ios/Runner/AetronStepSensorPlugin.swift:163` and emitted as cumulative `distance` at line 172. `checkStatus` reports `isDistanceAvailable` at line 46. The Dart adapter validates finite, nonnegative, monotonic cumulative values at `lib/core/services/sensor/native_step_sensor_adapter.dart:143`, and resets its distance baseline on stream start/stop at lines 97/183. Batch delta handling is `lib/core/services/step_tracking_service.dart:562`. Record credits an eligible delta at `lib/features/workout/presentation/screens/record/record_providers.dart:2142`. [D2 integration](https://github.com/DB-Ducbao113/Aetron/commit/b09980b544dccf06fe413ee9c3204aeb602e203e)

| Step-lane condition | Recorded source | Distance behavior |
|---|---|---|
| Walking, eligible owner-bound profile | `pratama_2012_eq3` | Step delta × published height prior |
| Walking without eligible profile, valid native delta | `apple_cmpedometer_distance` | Native distance delta |
| Running, valid native delta | `apple_cmpedometer_distance` | Native distance delta |
| W/R missing both eligible inputs | `unavailable` | Add zero meters, retain steps and missing-distance coverage |
| Cycling | Pedestrian lane inapplicable | Zero pedestrian meters |

Android's adapter supplies no cumulative distance field. Record marks unavailable step distance at `lib/features/workout/presentation/screens/record/record_providers.dart:2155` and retains a sticky missing-distance flag at line 2174. A session with both supported and unsupported portions keeps its available-source identity and records the missing portion through that flag. Finalization emits `step_length_source` and `step_distance_unavailable` at `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart:426` and resolves coverage at line 668. The legacy `strideLengthMeters` state field initializes to zero and its canonical step-contribution caller receives the published Walking height prior. [Parameter registry](ALGORITHM_PARAMETER_REGISTRY.md) · [Integration and ownership matrix](CORE_ENGINE_INTEGRATION_MATRIX.md)

### Coordinate authority and shared stillness finding

Smoothed coordinates feed display route geometry at `lib/features/workout/presentation/screens/record/record_providers.dart:2299`. Canonical edge meters come from the tracking decision. The requested independent check that the entire `GpsSmoothingService` is display-only is **FAIL** on the measured `9f6a36e` code. Its accepted-fix stationary calculation at `lib/features/workout/domain/services/gps_smoothing_service.dart:160` emits `isStationary`, which Record passes to stationary evidence at `lib/features/workout/presentation/screens/record/record_providers.dart:2283` and unresolved-edge suppression at line 2290. Stationary evidence enters motion accounting at line 2213. Record reads moving seconds from that accounting at line 2592. The code therefore has a shared measurement dependency through accepted-fix stillness in addition to display output. This is an explicit interim WP-12 limitation in the candidate review. [Authority finding](CORE_ENGINE_INTEGRATION_MATRIX.md#independent-t6b-pre-authority-finding)

Record combines accepted GNSS and eligible step-lane meters under source/timing ownership, then finalization persists distance, steps, time, coverage and raw custody. S2 contributes display geometry. The worker evaluates the versioned claim and raw observations under its existing reconciliation rules. Advisory IOD and NOAA/USNO solar context retain their scoped roles. Gross Compendium energy requires valid owner mass and supported time, with activity mapping limits recorded in the registry. [Parameter and source inventory](ALGORITHM_PARAMETER_REGISTRY.md)

## Historical algorithms and diagnostic comparators

The frozen factorial study retains the combinations and results evaluated on its pinned code, including Cycling's Hermite arm. Subsequent S2 and D1/D2 selections have separate commits and evidence. The interactive architecture pages retain their snapshot diagrams. [Factorial study](ARCHITECTURE_FACTORIAL_FINAL_SUMMARY_20261203.md) · [Historical interactive diagrams](../archify_review/aetron_archify.html) · [Historical floorplan](../archify_review/aetron_floorplan.html)

| Historical arm | Attribution and present role |
|---|---|
| Heading EKF / Cartesian CV | Former Running/Cycling display defaults. Kalman/Joseph mathematics has scoped verification; Aetron noise, NIS decision bands, turn response, inflation and recovery retain their provenance limitations. Explicit diagnostics can exercise these branches after D1. |
| Aetron Renaudin Eq. 8 fits and imputation | The SLEDataset2 Walking OLS fit, RBDS Running fit, cohort means and legacy fixed/height stride rules were removed from `lib/` by D2. They are benchmark comparators in `test/helpers/benchmark/legacy_step_length_comparators.dart:5`, `test/helpers/benchmark/legacy_step_length_comparators.dart:33`, `test/helpers/benchmark/legacy_step_length_comparators.dart:60` and `test/helpers/benchmark/legacy_step_length_comparators.dart:105`. |
| GpsDbscanService / MobileGvioQualityGate | Aetron sequential-centroid dwell and shifted-Cauchy quality comparators, with source-method differences retained in the historical evidence. |
| P02 sets, IAE, IGG-III, fixed alpha and iteration v4 | Diagnostic or historical configurations with their own input and parameter scopes. |
| Xu and StepMotionGate | Xu's Running peak/window reference supports the observational adaptation. StepMotionGate is a test/benchmark comparator. |
| Stop alternatives | Zheng-family batch stays and Aetron IMM experiments have scoped offline evidence; their original timing/support differs from causal exercise stops. |
| Laboratory IOD models | CAP-ALSTM, DeepIOD and reduced-input artifacts retain scoped reproduction/adaptation and channel eligibility limits. |
| Joint GNSS/PDR | Experimental H3 estimator. The integrated W/R fallback credits scalar distance under the selected source contract. |

Renaudin §5.1/Fig. 8 describes the source Walking fit protocol. The universal coefficients used by the historical Aetron comparators came from Aetron datasets, including a Running protocol. Their historical development scores retain that attribution. Piché Eq. 7 supplies the NIS statistic under its observation model; Aetron's diagnostic adaptation retains separate open findings. [Renaudin source](https://doi.org/10.3390/s120708507) · [Piché source](https://doi.org/10.1002/acs.2571) · [Historical remediation evidence](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md)

## Runtime and authority diagrams

```mermaid
flowchart LR
    GNSS["Platform GNSS fixes"] --> Admission["Capture and kinematic admission"]
    Admission --> W["Walking acceptedGnss"]
    Admission --> R["Running acceptedGnss"]
    Admission --> C["Cycling acceptedGnss"]
    W --> Display["Marker and display route"]
    R --> Display
    C --> Display
    Admission --> Edges["Canonical accepted-edge meters"]
    Admission --> Still["Shared service isStationary"]
    Still --> Suppress["Record stationary evidence and edge suppression"]
    Edges --> Suppress --> Metrics["Distance and motion coverage"]
    Still --> Motion["Stationary accounting and moving-time support"]
    Motion --> Metrics
    IMU["IMU and native step counter"] --> Steps["W Forest Oak or OS fallback; R native"]
    Steps --> Policy{"Step-distance lane"}
    Policy --> Height["W eligible owner profile: Pratama Eq. 3"]
    Policy --> Native["W no profile or R: available CMPedometer distance delta"]
    Policy --> Missing["W/R missing input: unavailable, zero added meters"]
    Height --> Metrics
    Native --> Metrics
    Missing --> Metrics
    Steps --> Counts["Authorized step count"]
    Counts --> Metrics
```

```mermaid
flowchart LR
    Display["W/R/C acceptedGnss display geometry"] --> Local["Isar terminal workout"]
    StepSource["Pratama or native distance or unavailable"] --> Record["Record distance, steps, time and coverage"]
    Record --> Final["Workout finalization"] --> Local
    Geometry["Batch-cleaned raw GNSS knots"] --> S2["Fritsch-Carlson S2 eligible display gaps"]
    S2 --> DisplayArchive["Display reconstruction and provenance"] --> Local
    Observations["Raw observations and source intervals"] --> Raw["Isar raw GPS and steps"]
    Local --> Claim["Versioned claim with step source and unavailable flag"]
    Raw --> Worker["Deterministic worker"]
    Claim --> Worker --> Canonical["Reconciled metrics and audit reason"]
```

The diagrams describe the integrated development candidate. G08 nuisance failure, interim scientific parameters, Running reference gaps, protected evaluation and physical-device validation remain open. [Execution status and release gates](RESEARCH_EXECUTION_STATUS.md) · [Paired replay protocol](BENCHMARK_1A_REPORT.md)

The paired replay completed 1,752 sessions per arm with all four regression guards passing. Walking worker mismatches changed 117 → 6, while 350 Walking records lost step-distance availability. Cycling phase-plus-code maximum position error rose 33.601 → 50.759 m. T7 screening found no additional candidate eligible for source-faithful live adoption under the current inputs. [Paired results](BENCHMARK_1A_REPORT.md) · [Targeted decisions and termination](TARGETED_IMPROVEMENT_REGISTER.md)
