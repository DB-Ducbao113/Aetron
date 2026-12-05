# Selected Core Engine algorithms on the ekf branch

**Current A–D disposition (2026-12-05):** All bounded targeted passes are closed, retaining selected executable `5ce3e84` and the existing Round1 integrated evidence. Group D adds source/input checks and diagnoses retained energy/audit limitations; no runtime configuration changed. The [consolidated sixteen-WP inventory](CONSOLIDATED_SELECTION_INVENTORY_20261205.md) and [six-function Group D report](GROUP_D_TARGETED_IMPROVEMENT_20261205.md) prepare owner freeze-readiness review. Findings15.04/.06/.08 and16.04/.05 remain unresolved. No final scientific acceptance/freeze;1B SEALED,2 NOT TESTED. Older coordinated/current and next-group statements below are historical snapshots, not new authorizations.

**Latest targeted-pass disposition (2026-12-05):** Groups A/B/C retain executable `5ce3e84`. Group C closes its bounded research scope with scientific stillness/IOD unresolved and no classifier-driven measurement authority. The initial coordinated configuration and historical evidence below retain their original pins; the current integrated evidence is the [Round 1 receipt](benchmark_1a_group_a_round1_20261205.json). [Group C decisions](GROUP_C_TARGETED_IMPROVEMENT_20261205.md). Group D is next; DEVELOPMENT CANDIDATE — NOT FROZEN, Benchmark 1B SEALED, Benchmark 2 NOT TESTED.

**2026-12-05 · DEVELOPMENT CANDIDATE — NOT FROZEN.** Current coordinated integrated source is `02d353c983696beb4e8750a4ba61508e99232b4a` (runtime `fa735368f82cff585f20645918f6b305e7409467` with `SC-A4` closure), characterized by one sequential 1,752-session Benchmark 1A run in [the coordinated receipt](benchmark_1a_coordinated_final_20261205.json). Historical `T4b` (`406d701` vs `9f6a36e`), `A8` (`e53a32b`), and `B8` (`2073864`) receipts remain immutable. [Coordination board](EXECUTION_COORDINATION_BOARD.md) · [Research methodology](MASTER_RESEARCH_PLAN.md#4-incremental-algorithm-selection-and-integration)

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

The Record session creates a fresh display producer through `workoutGpsSmoothingFactoryProvider` at `lib/features/workout/presentation/screens/record/record_providers.dart:337`. W/R/C default `acceptedGnss` dispatch is `lib/features/workout/domain/services/gps_smoothing_service.dart:107` and its coordinate branch is `lib/features/workout/domain/services/gps_smoothing_service.dart:284`. Diagnostic overrides retain their declared scopes. One Euro author defaults remain a suitable DIAGNOSTIC_ONLY alternative; the historical benchmark-based rejection is superseded, and direct platform observation supplies the locked display function. [B2 source and results](wp0304_b2_position_selection_20261205.json)

### WP-11 distance sources and missingness

Pratama §II.D Eq. 3 remains `0.415 × H` (male) / `0.413 × H` (female), H in metres: `lib/features/workout/domain/services/research_walking_step_length.dart:11`. Record verifies profile ownership at `lib/features/workout/presentation/screens/record/record_providers.dart:2139` before step-lane credit. Apple cumulative `CMPedometerData.distance` remains platform-provided at `ios/Runner/AetronStepSensorPlugin.swift:164`, validated by `native_step_sensor_adapter.dart` and differenced by `lib/core/services/step_tracking_service.dart:595`. Agent A fixes forwarding through fallback, zero-step updates and Walking auxiliary native distance without adding Pratama/native meters together. [WP11 source](WP11_METHOD_SELECTION.md) · [Agent A integration](AGENT_A_MOTION_IMPROVEMENT_REPORT_20261205.md)

| Step-lane condition | Recorded source | Distance behavior |
|---|---|---|
| Walking, eligible owner-bound profile | `pratama_2012_eq3` | Step delta × published height prior |
| Walking without eligible profile, valid native delta | `apple_cmpedometer_distance` | Native distance delta |
| Running, valid native delta | `apple_cmpedometer_distance` | Native distance delta |
| W/R missing both eligible inputs | `unavailable` | Add zero meters, retain steps and missing-distance coverage |
| Cycling | Pedestrian lane inapplicable | Zero pedestrian meters |

Android supplies no cumulative distance in the present adapter. Record retains unsupported step-distance portions through `hasUnavailableStepDistance` and emits explicit coverage. Native-source handover now preserves the successful live stream at `2073864`, avoiding a hidden cumulative-distance reset; Pratama/native sources remain exclusive. Finalization persists source identity and unavailable flags; no geographic indoor route is invented. [D2 contracts](WP11_METHOD_SELECTION.md) · [Native transition evidence](wp14_b8_native_transition_20261205.json)

### Coordinate authority and accepted-fix stillness

Canonical distance uses admitted GNSS edges and eligible step lanes. Record independently computes accepted-fix evidence at `lib/features/workout/presentation/screens/record/record_providers.dart:2311` using `lib/features/workout/domain/services/gnss_stillness_service.dart:19`. It supplies that evidence to display marker hold and to its own suppression/motion accounting. `GpsSmoothingUpdate.isStationary` remains a compatibility display cue; Record does not read it. Two adversarial Record tests invert this output while proving distance/moving time follow independent evidence. Historical T6b-pre/9f shared-dependency FAIL is superseded at B4 `b0e2bc2`. Scientific radii/speed remain **unsourced interim 12.01**, including other seed/tiny-edge assumptions; no F1/fidelity closure is implied. [B4 boundary and source screens](wp12_b4_stillness_ownership_20261205.json)

Record combines accepted GNSS and eligible step-lane meters under source/timing ownership, then finalization persists distance, steps, time, coverage and raw custody. Post-workout batch Pass 2 outlier cleaning (`WP-02.06`) now uses MovingPandas v0.23.0 `OutlierCleaner` (`v_max = 3 * Q_0.95` consecutive WGS84 geodesic speeds, Graser 2019, `doi:10.1553/giscience2019_01_s54`, BSD-3-Clause) at [movingpandas_outlier_cleaner.dart](../../lib/features/workout/domain/services/trajectory_preprocessing/movingpandas_outlier_cleaner.dart) before Fritsch–Carlson S2 display-only gap reconstruction. The worker evaluates the versioned claim and raw observations under its existing reconciliation rules. Advisory IOD and NOAA/USNO solar context retain their scoped roles. Gross Compendium energy requires valid owner mass and supported time, with activity mapping limits recorded in the registry. [Parameter and source inventory](ALGORITHM_PARAMETER_REGISTRY.md) · [Complete suitability reconciliation](CORE_ENGINE_SELECTION_RECONCILIATION_20261205.md)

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
    Admission --> Still["Independent accepted-fix stillness (interim)"]
    Still --> Display
    Still --> Suppress["Record stationary evidence and edge suppression"]
    Edges --> Suppress --> NativeEligibility["Additional native GNSS-edge eligibility"]
    PlatformMotion["iOS foreground CMMotionActivity flags"] --> CompleteSupport["Both edge anchors after native and app receipt; no gap/reset"]
    CompleteSupport --> NativeEligibility --> Metrics["Distance and motion coverage"]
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
    NativeEvidence["Valid native flags and explicit unavailable envelopes"] --> Local
    Local --> Claim["Versioned claim; raw native timeline excluded"]
    Raw --> Worker["Deterministic worker"]
    Claim --> Worker --> Canonical["Reconciled metrics and audit reason"]
```

The diagrams describe the integrated development candidate. G08 nuisance failure, interim scientific parameters, Running reference gaps, protected evaluation and physical-device validation remain open. [Execution status and release gates](RESEARCH_EXECUTION_STATUS.md) · [Paired replay protocol](BENCHMARK_1A_REPORT.md)

The historical T4b paired replay completed 1,752 sessions per arm with all four regression guards passing. Walking worker mismatches changed 117 → 6, while 350 Walking records lost step-distance availability. Cycling phase-plus-code maximum position error rose 33.601 → 50.759 m. T7 screening found no additional candidate eligible for source-faithful live adoption under the current inputs. [Paired results](BENCHMARK_1A_REPORT.md) · [Targeted decisions and termination](TARGETED_IMPROVEMENT_REGISTER.md)

## B8 — Final Agent A/B integration verification

Historical B8 executable candidate `2073864` includes native stream continuity through Walking handover. Fresh `9f6a36e` control and final `2073864` POST each completed 1,752 Record/Isar/worker sessions sequentially: all four guards pass,334 positive credited-GNSS cases and all gps_live/raw-custody outputs are unchanged, only 24 Oxford warm-up cadence epochs change 0 → null, and Walking worker mismatches are 0/1,044 in both arms. SHL stillness 17.20%/indoor 0%, Cycling max 50.759 m and G08 FAIL remain. Full-source Flutter 1,077 pass/ 6 skip, analyzer 0, Swift parse exit 0, Deno 161 and Python 12 pass. DEVELOPMENT CANDIDATE — NOT FROZEN; Benchmark 1B sealed and Benchmark 2 NOT TESTED. [Handoff](AGENT_B_GNSS_MEASUREMENT_IMPROVEMENT_REPORT_20261205.md) · [Exact pins, hashes, support and guards](agent_b_b8_joint_verification_20261205.json)

## Initial selection correction — performance is not an admission gate

One Euro's previous benchmark-only default rejection is superseded. Its fixed source defaults pass numerical/causal compatibility and remain a suitable DIAGNOSTIC_ONLY alternative; the locked direct admitted-platform position function does not require another smoother. Existing development results are preserved without a superiority requirement. Reopened offline MovingPandas selection is suitability-based; the actual mathematical/runtime fidelity dependencies were corrected and integrated by5b030eb at the native batch scope. Use the five scoped selection statuses and preserve the component locks. [Component locks](COMPONENT_SELECTION_LOCKS_20261205.md) · [Decision correction](component_selection_correction_20261205.json)

SC-B3 current selection scope: native stationary can additionally suppress only a wholly supported contiguous GNSS edge, with unchanged legacy step locks. Its GPS moving support is then absent. Valid native source observations remain local-only through checkpoint/Isar and cache refresh; cloud/field-client projection excludes them. Full scientific stillness/AutoPause and GroupB no-GNSS integration remain open. [Contract](WP12_PLATFORM_MOTION_CONTRACT_20261205.md) · [Current dependency disposition](LINKED_COMPONENT_SELECTION_20261205.md).
