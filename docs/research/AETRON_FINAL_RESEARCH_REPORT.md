# Aetron final research report

**Authority:** the project owner's final architecture, benchmark and research methodology directive, 5 December 2026. This is the current research record on `research/adaptive-tracking`. The contribution is the scientifically informed design, implementation, integration and empirical evaluation of a mobile fitness application. Algorithm invention is not claimed. Physical evaluation is pending; this document does not imply scientific acceptance or production readiness.

This report supersedes conflicting algorithm selection, parameter-calibration restrictions and benchmark planning in `MASTER_RESEARCH_PLAN.md`, `RESEARCH_EXECUTION_STATUS.md`, `ADAPTIVE_TRACKING_PLAN.md`, `ADAPTIVE_TRACKING_STATUS.md`, `ADAPTIVE_FINAL_TARGETED_PLAN.md`, `FINAL_ALGORITHM_SUMMARY.md`, `FINAL_INTEGRATED_SYSTEM_BENCHMARK.md`, and the historical factorial/selection protocols. Their observations, failed candidates, licenses and original evidence remain preserved. No historical work package is restarted and no new Benchmark 1A/1B is created. Incremental research publication is authorized only to `research/adaptive-tracking`; preserve `main`, `ekf`, production data and unrelated local work.

## 1. Research objectives and scope

Aetron supports outdoor Walking, Running and Cycling, plus indoor/outdoor source switching for Walking and Running. Cycling is outdoor-only. The research asks whether a literature-informed, activity-specific engine can be integrated into the existing application while maintaining consistent workout metrics and making missing or unreliable observations visible.

The objectives are to implement the approved methods; document equations, inputs, parameters and adaptations; improve parameters through justified formative experiments; verify software and canonical workout consistency; evaluate compatible public recordings; and assess the completed application through independent Android/iOS field measurements. Existing UI, persistence, synchronization, backend and workout behavior are retained within the required tracking changes.

Success has separate meanings: software checks establish contract correctness; dataset scores describe supported empirical endpoints; independently referenced field trials assess application performance. No result in one category substitutes for another. Universal accuracy, physiological energy validation and population generalization are outside the available evidence. Unsupported inputs or references block only their affected endpoints.

## 2. Research methodology: DSRM and FEDS

The study adopts the six activities of [Peffers et al. (2007)](https://doi.org/10.2753/MIS0742-1222240302): problem identification and motivation, solution objectives, design/development, demonstration, evaluation and communication. Aetron's artifact is the integrated application. [Hevner et al. (2004)](https://doi.org/10.2307/25148625) grounds the emphasis on a useful artifact, rigorous evaluation and a communicated research contribution. Neither reference requires a novel tracking algorithm.

| DSRM activity | Aetron realization and evidence |
|---|---|
| Problem and motivation | Smartphone observation quality, indoor GNSS loss, source continuity and consistent saved workouts; historical failure ledger retained |
| Objectives | Activity-specific distance, native steps, uncertainty-aware environment advice, exclusive ownership and canonical metrics |
| Design/development | Approved component families, source/parameter mapping, integration and formative refinements in sections 3–10 |
| Demonstration | Actual Dart/Record, native Isar, JSON/worker contracts; real-source domain replay |
| Evaluation | Formative experiments, deterministic verification, frozen supporting System Benchmark, primary physical Field Evaluation |
| Communication | This consolidated record, immutable machine receipts, reproducible scripts and explicit limitations |

[FEDS (Venable et al., 2016)](https://doi.org/10.1057/ejis.2014.36) distinguishes evaluation purpose (formative/summative) from setting (artificial/naturalistic). Aetron applies those dimensions as follows; these classifications are the study's application of FEDS.

| Episode | Purpose / setting | Interpretation |
|---|---|---|
| Parameter sensitivity, negative transfer and targeted debugging | Formative / artificial | Inform development; retain baseline, scope, regressions and all coverage |
| Numerical, ownership, lifecycle and serialization checks | Formative, with frozen regression checks / artificial | Verify software behavior, not real-world accuracy |
| Frozen System Benchmark | Summative purpose for a fixed software configuration / artificial | Supporting empirical characterization on exposed data; never independent validation |
| Separately measured calibration/pilot outings | Formative / naturalistic | Establish person/device profiles and operational feasibility |
| New Android/iOS trials after configuration/build freeze | Summative / naturalistic | Primary assessment of the completed application; currently unperformed |

Evaluation goals, properties, strategy and episodes are explicit before final physical collection. The strategy emphasizes technical risk early, then application effectiveness in actual use. Exposure is reported independently of the formative/summative purpose. If field outcomes prompt tuning, those sessions become formative and new sessions are required for final summative assessment. No retrospectively tuned result is called an untouched test.

## 3. Literature review and algorithm selection rationale

The selection is locked by the owner. The literature supplies appropriate design mechanisms and limitations, rather than a score-based competition to reopen.

[Caramaschi et al. (2024), §3.3](https://doi.org/10.3390/s24082632) studies smartphone walking-distance estimation and specifies independent coordinate/velocity Kalman models. It supports a transparent Walking estimator with observation uncertainty. Aetron implements a causal metre-coordinate adaptation, retaining the published process covariance. Its sampling, initialization and admission differ from the paper's complete offline protocol. Paper performance figures are not attributed to Aetron.

[Biernacki (2023), §§5–6](https://doi.org/10.3390/s23052678) motivates adaptive low-pass filtering of observed Running GNSS speed and a cascade of second-order IIR stages. Numeric coefficient sets are not established in the audited material. Aetron therefore names its Butterworth coefficients, cutoff and causal integration as engineering adaptations. Missing independent Running speed/distance truth prevents a new accuracy claim.

[Lißner and Huber (2021), §3.3](https://doi.org/10.1186/s12544-020-00462-2) motivates bicycle-specific GPS cleaning. Aetron uses the compatible causal speed/accuracy subset. Offline smoothing, trip segmentation and transport recognition from the broader publication are not claimed as reproduced.

[Apple CMPedometer](https://developer.apple.com/documentation/coremotion/cmpedometer) and [Android TYPE_STEP_COUNTER](https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER) provide the native pedestrian source contracts. Public accelerometer files do not establish native API accuracy. [Pratama et al. (2012)](https://doi.org/10.1109/ICSEngT.2012.6339316) supplies the selected height-based Walking fallback; Running uses separate measured personal calibration or actual Apple native distance.

[IODetector (Zhou et al., 2012)](https://doi.org/10.1145/2426656.2426668) and [SUNS (2022)](https://doi.org/10.3390/rs14205263) motivate corroborating environmental observations. The selected rule-based classifier is an Aetron adaptation with Indoor, Outdoor and Uncertain outputs. Missing, contradictory or uncalibrated cues abstain. Environment advice does not itself authorize distance ownership.

## 4. Final selected algorithm table

| Component | Selected method | Scope |
|---|---|---|
| Outdoor Walking | Caramaschi Kalman 1D | Independent metre-axis position/velocity filters |
| Outdoor Running | Adaptive IIR | Observed-speed cascade; one speed-distance authority |
| Outdoor Cycling | Lißner and Huber bicycle-specific GPS processing | Causal quality subset and Haversine; outdoor-only |
| Step Counting | Android and Apple Native Pedometer | Actual recorded/native counter; no invented stream |
| Indoor Walking fallback | Pratama step length or Apple Native Distance | Android measured height/category; iOS captured native metres |
| Indoor Running fallback | Personal Calibration or Apple Native Distance | Separate measured profile; missing profile unavailable |
| Environment Classification | IODetector/SUNS-inspired sensor corroboration | Walking/Running; missing calibration can yield Uncertain |
| Source Switching | Existing exclusive distance accounting | One owner per captured span |
| Distance Geometry | Haversine | Existing spherical radius and client/worker convention |
| Workout Metrics | Existing Aetron implementation | Retained time, pace, speed, cadence, energy and canonical support rules |

The detailed [selected-method record](FINAL_SELECTED_ALGORITHMS.md) and [parameter registry](ALGORITHM_PARAMETER_REGISTRY.md) are supporting artifacts under this report's authority. Historical EKF, One Euro, Tracelet and first-order IIR alternatives remain inactive comparators.

## 5. Final Aetron tracking architecture

```mermaid
flowchart TD
  G[Actual native GNSS and captured timestamps] --> V[Causal validity and activity admission]
  V --> W[Walking Caramaschi Kalman]
  V --> R[Running Adaptive IIR observed speed]
  V --> C[Cycling bicycle quality subset]
  W --> H[Haversine edges]
  C --> H
  R --> D[One speed integral]
  N[Native pedestrian count and optional metres] --> F[Apple native metres or Android Walking Pratama or measured Running profile]
  S[Available environmental observations] --> E[Indoor Outdoor Uncertain corroborated rules]
  E --> A[Separate source availability policy]
  H --> L[Exclusive captured interval ledger]
  D --> L
  F --> L
  A --> L
  L --> M[Canonical live and final metrics]
  M --> P[Existing Isar persistence and synchronization]
  P --> B[Canonical deterministic worker]
  B --> U[Existing history summary details statistics]
```

Cycling starts without the pedestrian/environment source path. Walking and Running can hand over bidirectionally as compatible source evidence becomes available. Captured native spans, delayed receipts, resets, pause/resume and GNSS recovery preserve exclusive accounting. Rejected observations/gaps require a fresh anchor; no chord across an outage is credited. Running's geographic route remains independent of its speed-integrated distance and is never added a second time.

The [canonical contract](ADAPTIVE_CANONICAL_CONTRACT.md), [distance integration record](ADAPTIVE_DISTANCE_INTEGRATION.md) and [architecture artifact](FINAL_TRACKING_ARCHITECTURE.md) map this into the existing Riverpod/Record, Isar and worker structure. Public domain replay exercises a narrower boundary than those integration checks. Mobile background acquisition, permissions and real synchronization still require physical evaluation.

## 6. Scientific equations and parameter provenance

Let each Walking axis have state x=[p,v]ᵀ, F=[[1,Δt],[0,1]], H=[1,0]. Predict x⁻=Fx and P⁻=FPFᵀ+Q; update K=P⁻Hᵀ/(HP⁻Hᵀ+R), x=x⁻+K(z−Hx⁻), P=(I−KH)P⁻. The selected Q=[[36,12],[12,4]] and R=a² use the published process-noise terms and reported horizontal uncertainty a. Aetron initializes v=0 and P0=diag(a²,4); these initialization choices are adaptations. Local north/east metre projection, longitude wrapping, reanchoring at origin latitude magnitude >=89.999 degrees and a causal latest observation after at least one observed second are also adaptations. Record initializes the filter from the actual preceding accepted fix using the current valid accuracy; no fictitious earlier observation is created. Actual elapsed Δt is used without inventing resampled fixes.

For each Running biquad, k=tan(π min(0.1,0.4/Δt)Δt), n=1/(1+√2k+k²), b0=k²n, b1=2b0, b2=b0, a1=2(k²−1)n, a2=(1−√2k+k²)n. The stage computes y=b0x+b1x₋₁+b2x₋₂−a1y₋₁−a2y₋₂. Two stages are cascaded. Both are seeded on a change of at least 3/3.6 m/s in consecutive observed speeds. The cascade/reset rationale comes from the Running publication; the exact coefficients, 0.1 Hz cutoff, Nyquist cap and available-speed reset adaptation are explicitly Aetron choices. A nonnegative output clamp prevents negative distance from filter ringing. Each eligible captured interval contributes filtered vΔt once. Missing speed, seed, source boundary and gap spans contribute no invented distance.

For geometry, d=2r asin(√[sin²(Δφ/2)+cosφ1 cosφ2 sin²(Δλ/2)]), with r=6,378,137 m. This is the existing spherical arithmetic convention, not an ellipsoidal geodesic or an inferred reference trajectory. Cycling rejects reported speed >25 m/s or accuracy >50 m under the selected causal subset; inherited acquisition/continuity checks remain separate.

Android Walking step length is ℓ=0.415H or 0.413H, with measured height H in metres and the applicable source coefficient category. No default height/category is invented. Android Running fits ℓ=sum(Dreference)/sum(Nmanual) on separately measured development trials, then validates native counts against independent manual/video steps and native-count-times-ℓ distance on disjoint development-validation sessions. Person/device/placement/gait provenance and predeclared acceptance checks are mandatory. The freeze’s descriptive `measured_reference_distance/native_count` method label is historical shorthand, not the implemented fitting denominator; no profile is installed in this freeze. Apple uses actual captured native metre differences. Native count increments respect capture/reset/pause ownership rather than treating packet receipt time as footfall time.

Environment uses the source-motivated daylight threshold above 2,000 lux plus independent corroboration. Other supported device thresholds require an actual development calibration record. The frozen configuration contains no invented device profile. Strong/weak GPS alone is not independent indoor truth. The selected acquisition uses one-second magnetic-variance snapshots and ten-second pressure changes; the original IODetector magnetic window differs, so its magnetic numeric thresholds are not transplanted. Two-second snapshot/pressure-receipt freshness is an engineering transport constraint. Optional calibrated magnetic variance plus GPS/CN0 can corroborate Outdoor without light; Indoor requires calibrated magnetic variance plus dim daylight, or calibrated magnetic variance, pressure change and GNSS outage age together. Conflicts abstain. Existing admission and ownership rules are engineering constraints, not newly published parameters.

For session estimates ei and independent references ri, MAE=mean|ei−ri|, signed bias=mean(ei−ri), RMSE=√mean(ei−ri)², MAPE=100 mean(|ei−ri|/ri) for ri>0 only. Known zero references remain in absolute-error metrics. Accuracy includes Uncertain as incorrect; per-class F1=2PR/(P+R), with explicit unavailable precision where there are no predictions. Macro F1 averages the supported reference classes. Confusion matrices retain abstentions, and Uncertain rate uses all eligible labeled observations. Transition latency is emission time minus independently observed crossing time, with misses and clock uncertainty reported. No row index is converted into a physical timestamp.

The [descriptive summary tool](../../tooling/verification/adaptive_tracking/summarize_final_research.py) reads checksum-sealed results without changing inference or scoring. It averages within recorded physical groups, then datasets; aggregate RMSE takes the square root after averaging squared errors. Pooled confusion counts are labeled descriptive epoch counts, distinct from grouped mean F1. Source diagnostics count each recording once across modules, and cannot establish physical ownership accuracy.

The parameter registry distinguishes **published** Q/coefficients/thresholds, **engineering adaptations** (initialization, projection, IIR coefficients, cadence/source rules), **empirically tested but rejected** uncertainty/magnetic alternatives, and **unperformed** device/personal calibration. The selected Walking uncertainty multiplier remains 1 after section 13. The freeze receipt records both parameter values and absence of profiles.

## 7. Original implementation sources and licenses

| Source or implementation | Provenance and licensing boundary |
|---|---|
| Selected Caramaschi, IIR, bicycle subset and Pratama code | Aetron equation/rule implementations with cited publications. No runnable author Kalman implementation or numeric author IIR coefficient set was established in the bounded audit. No claim of copied author software or exact reproduction. Article access/license does not imply a software license. |
| Apple/Android native pedometer | Platform APIs via existing adapters/plugins; source contracts linked in section 3. API behavior remains subject to device/OS availability. |
| Geolocator 13.0.4 / pedometer 4.2.0 | Resolved package LICENSE files inspected: MIT. `pubspec.lock` is the dependency pin. |
| latlong2 0.9.1 / Isar 3.1.0+1 | Resolved package LICENSE files inspected: Apache-2.0. Existing geometry and persistence dependencies retained. |
| sensors_plus 6.1.2 | Resolved package LICENSE inspected: BSD-style three-clause terms; retain the package notice. |
| Historical Tracelet comparator | [Pinned source 0f392370](https://github.com/Ikolvi/Tracelet/blob/0f39237096d7528a09a75f20a54e1983d6dd8a07/sdk/rust-core/core/src/algorithms/kalman.rs), Apache-2.0; inactive selection. [Audit](ADAPTIVE_GPS_KALMAN_SELECTION.md). |
| Historical One Euro comparator | [Official source 3e2b68b6](https://github.com/casiez/OneEuroFilter/tree/3e2b68b692be3465444057698819ac258ddcdc71), BSD-3-Clause; retained notice/vectors. [Audit](ADAPTIVE_GPS_CALIBRATION.md). |
| Datasets | Rights and file/member digests in `SYSTEM_DATASET_PREPARATION.json`, `FINAL_DATASET_SELECTION.json` and original acquisition receipts. FitRec is academic-use-only with redistribution/commercial restrictions; selected Nantes member is CC BY 4.0. Raw archives/private traces remain excluded from Git. Unresolved rights are not inferred from public download availability. |

## 8. Algorithm-to-code mapping

Paths are relative to the repository root; links identify executable code rather than paper pseudocode.

| Component | Actual implementation and integration |
|---|---|
| Walking Kalman / Running IIR | [selected_outdoor_filters.dart](../../lib/features/workout/domain/services/adaptive/selected_outdoor_filters.dart): `CaramaschiAxis`, `CaramaschiWalkingFilter`, `AdaptiveIirRunningSpeed` |
| Activity selection / GPS smoothing | [gps_smoothing_service.dart](../../lib/features/workout/domain/services/gps_smoothing_service.dart): `GpsSmoothingService.forActivity`, `smoothAcceptedPoint` |
| GNSS admission / bicycle subset | [workout_tracking_engine.dart](../../lib/features/workout/domain/services/workout_tracking_engine.dart): `evaluateGpsUpdate` |
| Native count source | [native_step_sensor_adapter.dart](../../lib/core/services/sensor/native_step_sensor_adapter.dart), [step_tracking_service.dart](../../lib/core/services/step_tracking_service.dart), existing Android/iOS platform bridges |
| Walking fallback | [research_walking_step_length.dart](../../lib/features/workout/domain/services/research_walking_step_length.dart): `pratamaMeters`; Record native authority integration |
| Personal Running calibration | [android_step_distance_calibration.dart](../../lib/features/workout/domain/services/adaptive/android_step_distance_calibration.dart), existing typed profile provider and native captured spans |
| Environment / device calibration | [environment_detector.dart](../../lib/core/services/environment_detector.dart): `RuleBasedEnvironmentClassifier`, `EnvironmentRuleCalibration`, `EnvironmentRuleDevelopmentCalibrator`; existing IOD feature acquisition |
| Exclusive source ownership | [adaptive_distance_ledger.dart](../../lib/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart), [workout_motion_accounting.dart](../../lib/features/workout/presentation/screens/record/workout_motion_accounting.dart) |
| Record / final canonical result | [record_providers.dart](../../lib/features/workout/presentation/screens/record/record_providers.dart), [workout_session_finalizer.dart](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart) |
| Backend canonical contract | [adaptive_canonical_contract.ts](../../backend/supabase/functions/deterministic-finalize-worker/adaptive_canonical_contract.ts), existing finalizer/storage/sync |
| Public replay / eligibility / scoring | [system_benchmark](../../tooling/verification/integrated_benchmark/system_benchmark): separate observed-input projection, actual Dart domain harness, source adapters, evaluator, reporting and checksum seals |
| Selected-family formative search | [calibrate_selected_walking.dart](../../tooling/verification/adaptive_tracking/calibrate_selected_walking.dart), reusing actual selected filter and existing grouping/reference scorer |

## 9. Aetron-specific adaptations

The selected methods operate inside an existing application, so adaptation is part of the artifact contribution. Walking changes coordinate units, causal timing, initialization, polar/longitude handling and gap behavior. Running uses explicit bilinear Butterworth coefficients and observed-speed reset/integration because original coefficient and auxiliary-channel equivalence is unavailable. Cycling implements the compatible causal quality subset rather than offline future-aware processing.

Native counter epochs and optional Apple metre spans preserve actual support. Android Walking uses a measured profile attribute; Running requires a separate measured stride profile. Missing native metres or calibration yield unavailable distance. A height-based population estimate is not relabeled measured personal accuracy. Environment classification is advisory, requires corroboration and can abstain; it cannot mint a second distance source.

Canonical motion provenance records `step_distance_sources_m`: Apple native distance, Android Pratama population estimate, or Android personally calibrated Running estimate. Version 2 admits Android-specific sources with the correct activity and a Running calibration reference; the worker checks declared sums and rejects unknown/downgraded versions. A population estimate is never labeled an Apple metre measurement. These are engineering provenance checks, not authentication of physical observations.

Source switching is an engineering interval-accounting contract. It preserves capture-versus-receipt time, pause/resume, reset/recovery anchors and one owner per span. Map geometry is independent of canonical speed distance. Existing persistence and deterministic-worker behavior must preserve the same supported totals and metadata. Deterministic synthetic tests establish these invariants; they do not establish sensor or physical transition accuracy.

## 10. Iterative development and parameter calibration methodology

Every refinement records the original configuration/performance, observed limitation, candidate parameters/bounds, objective, eligible common inputs, grouped membership, candidate outcomes, coverage, failures, regressions and selection rationale. Published defaults, engineering bounds and empirical development fits are labeled separately. The original request authorizes development calibration within the locked families; earlier blanket restrictions are superseded.

Where metadata permits, group by participant, device, source and physical session before separating fit and development-validation data. Correlated phone views, masked copies and overlapping windows never become independent trials. Missing metadata limits the claim; it does not justify inventing groups. Historically exposed data remain development or scoped evidence even after a configuration is frozen.

Optimize on declared development objectives. Retain unsupported endpoints and output losses. An apparently attractive mean cannot override a failed coverage or regression guard. Reject score improvements achieved by changing exclusions, dropping difficult sessions or substituting self-derived truth. A rejected candidate is a valid formative outcome. Freeze code, parameters, manifests and scorer before the final supporting replay. New field-driven changes require a new freeze and new final sessions.

## 11. Software verification

The [software verification artifact](FINAL_SOFTWARE_VERIFICATION.md) records the selected engine's integrated checks: merged source `9b539551` passed 1,103 Flutter tests with six declared skips and zero failures; analyzer reported zero issues; Python benchmark checks passed 100. Its earlier unchanged worker source passed 181 Deno tests. Successful Android debug and unsigned iOS profile builds establish buildability, not installation/background or hosted acceptance. The corrected canonical source at `4e83c0b3` subsequently passed 32 focused Dart integration/accounting checks, the full 1,103-pass/six-skip Flutter suite and analyzer with zero issues; its 182-test Deno suite was repeated successfully for this consolidation. The original commands and retained local logs are identified in that artifact. These counts have their stated revision scopes and are not silently carried to a later modified runtime.

The selected-filter hand calculation verifies P⁻=[[44,16],[16,8]], R=4, K=[11/12,1/3] and measurement 12 giving position 11 and velocity 4. Actual Record tests distinguish Running route geometry from one speed integral, repeated coordinates, observed zero speed, missing data, native source/reset/pause ownership and Android Walking boundaries. Canonical synthetic exports traverse finalization, isolated Isar and worker JSON. These are implementation fixtures, never physical accuracy results.

For the formative checkpoint, five tests passed and scoped analyzer found no issues. Consolidation verification on the corrected source subsequently passed 39 focused Flutter integration/accounting/formative checks, 101 existing Python benchmark checks, 182 Deno checks and full-project analyzer with zero issues. The final summary tool passed four additional synthetic invariants: weighted RMSE, correlated-view grouping, missing endpoints, and failure/diagnostic accounting. Its deliberately failing regression first exposed an execution failure being mislabeled unsupported; the correction preserves `UNAVAILABLE` and the full status partition. Counts are reported per suite without adding overlapping runs. Regression-policy tests reject lost endpoint support and position regressions hidden by better distance, and verify equal physical-group weighting. Full source, manifest and scoring checks for the final supporting replay are reported with section 14. Declared test skips and unavailable owner snapshots remain visible; no failed check is suppressed or converted to acceptance.

## 12. Final dataset registry and metric coverage matrix

The [historical registry](SYSTEM_DATASET_PREPARATION.json), [final additions/admission record](FINAL_DATASET_SELECTION.json) and per-run source audits are the file-level authority. Reuse existing archives and adapters. Only FitRec raw and Nantes/ULISS were inspected as additions; no separate Indoor Walking/Running dataset search is required.

| Dataset / admitted scope | Distance / speed | Steps | Environment | Switching / fallback | Important restriction |
|---|---|---|---|---|---|
| Caramaschi, 203 Walking recordings | Wheel total distance; complete/partial input support retained | No independent footfall truth | NOT_SUPPORTED | Native observations may test behavior; indoor/fallback error NOT_SUPPORTED | 19 participant groups; public source exposure retained |
| TU Wien Walking, ten phone/RTK views | Phase-RTK distance; compatible position diagnostics | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | Correlated devices share physical acquisition groups |
| SHL, 88 Running windows | Running accuracy NOT_SUPPORTED | Native accuracy NOT_SUPPORTED | Scene labels where actual epoch overlap exists | No independently timed crossings | Source availability/behavior does not create metric truth |
| FitRec raw, 432 complete Running records from a bounded prefix | Input/route/time availability diagnostics; independent error NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | Accuracy absent; speed units/origin unverified; incomplete gzip acquisition, no whole-file CRC |
| TU Wien Cycling, 14 reference-tier views | RTK-derived distance; supported reference tiers separate | Pedestrian metrics not applicable | Not applicable | Outdoor-only; no pedestrian fallback | Device/tier views derive from four physical rides |
| CIOD, 85 recordings | NOT_SUPPORTED | NOT_SUPPORTED | Ordinal row-label accuracy/F1/confusion/Uncertain | Physical latency NOT_SUPPORTED | No physical row timestamps; magnetic magnitude is not variance |
| HAR-PMD, 52 normalized recordings | NOT_SUPPORTED | NOT_SUPPORTED | Supported normalized feature/scene endpoints | Physical crossings NOT_SUPPORTED | Normalized features are not a complete raw workout stream |
| ADVIO, eight routes | No admitted whole-route workout-distance endpoint | NOT_SUPPORTED | Supported normalized scene endpoints | Physical doorway latency NOT_SUPPORTED | Sparse/scene labels are not independent crossing times |
| Nantes, one selected original mixed Walking recording | No independently measured route length | Observed native counter, no independent counted truth | No per-epoch scene reference | Native/GNSS availability and controlled interruptions only | One CRC-verified ZIP member; no full archive MD5, measured profile height or native metres |
| Existing ULISS, six NAV-PVT recordings | Observed GNSS availability only in this admission | Native phone counter absent | No admitted scene truth | Controlled interruption/coverage diagnostics only | Receiver observations do not establish phone source switching accuracy |
| Oxford WPD, 12 Walking placement traces | Indoor/route distance NOT_SUPPORTED | Hardware counter versus separate reference-device count, scoped component only | No admitted indoor scene | Capture-time/source ownership NOT_SUPPORTED | Two participants; six changing hardware streams; IMU row times are not native event capture times |
| Hervanta S1, three 60-second phone views | Stationary false-distance probe, absolute metres | NOT_SUPPORTED | Publisher static/open-sky context only | Physical transition endpoints NOT_SUPPORTED | Stationary reference is a publisher condition; corrupt unselected members excluded |

`NOT_SUPPORTED` means required input/reference/implementation scope is absent. `UNAVAILABLE` means an eligible reference exists but a runtime result is missing. `ENGINE_FAILURE` means execution failed. `NOT_TESTED` describes a physical experiment not performed. Known zero movement uses absolute false metres, never MAPE. Status partitions and offered/evaluated counts remain in receipts. A dataset may support one column while the others remain unsupported; none blocks unrelated rows.

Mixed-recording observations and controlled GNSS interruptions verify continuity and honest missingness without fabricating metres, footfalls, profiles or transitions. Independent indoor fallback error and native step accuracy require the field references in section 16.

## 13. Formative evaluation and calibration results

The [selected Walking study](SELECTED_ENGINE_FORMATIVE_EVALUATION.md) and [complete machine receipt](selected_walking_formative_20261205.json) evaluate standard-uncertainty multipliers 0.5/1/2 around the original reported accuracy, retaining published Q and all common-input eligibility. These are engineering sensitivity bounds, not author defaults or an inferred confidence conversion. The code declares fit objective and endpoint/coverage guards before execution.

All three arms attempt 216 recordings (203 Caramaschi, ten TU Wien Walking, three Hervanta); 211 have at least two valid fixes, with the same 61,299 accepted component inputs in every arm. Five unavailable recordings remain visible. Caramaschi splits by 19 participants into 12 fit/seven development-validation groups; TU Wien's five physical acquisitions split three/two; Hervanta's single collection group is diagnostic only. These are exposed component results, distinct from the final application replay.

| Standard-uncertainty multiplier | Caramaschi development-validation MAE (m) | TU Wien development-validation MAE (m) | TU Wien development-validation position RMSE (m) | Static false distance (m) | Decision |
|---|---:|---:|---:|---:|---|
| 0.5 | 63.1754 | 7.8482 | 1.7217 | 0.3510 | Reject: TU distance and stationary regressions |
| **1, original** | **64.5670** | **7.1783** | **1.7257** | **0.3492** | **Retain** |
| 2 | 67.7070 | 6.2219 | 1.7403 | 0.3480 | Reject: Caramaschi and TU position/corner regressions |

The scale-2 fit utility improves to 0.939738 relative to 1 for baseline, yet fails the retained regression guards. This explicitly prevents an attractive aggregate from hiding a source-specific loss. No parameter or family is changed, and no optimum beyond the tested grid is claimed. Signed bias, MAPE, support, all individual outcomes and reference-derived corner/lag diagnostics are in the receipt. Lag is not device delivery latency.

The earlier [environment magnitude/light experiment](ADAPTIVE_ENVIRONMENT_CALIBRATION.md) tested 480 development configurations, with best equal-source validation Macro F1 0.417308. The reported per-source values were CIOD 0.4925, HAR-PMD 0.6196 and ADVIO 0.1399. Poor transfer was retained and no magnitude threshold was installed as magnetic variance. These values are supported by `adaptive_environment_development_20261205.json`; they do not score the final classifier.

The [historical One Euro study](ADAPTIVE_GPS_CALIBRATION.md) retains its original/default and calibrated comparator evidence. Its coefficients are not the selected final engine. Running accuracy refinement is `NOT_SUPPORTED` without compatible independent speed/distance truth. Android personal Running calibration and device environmental calibration have no measured profile installed. Their physical experiments are `NOT_TESTED`, not fitted using invented labels or generic strides.

## 14. Final frozen System Benchmark results

The source/configuration freeze and source-file digest roster are in [FINAL_ENGINE_FREEZE.json](FINAL_ENGINE_FREEZE.json). The current runtime pin is `4e83c0b389540a6c6670e4fa66797d068cb5caeb`; absence of personal/device profiles is part of the configuration. The formative study retains the same selected values, so no runtime parameter change follows it. The freeze is rechecked against actual source before replay; inference receives allowlisted observed inputs only. Runtime/source compatibility, native zero/repeated-coordinate speed behavior and Record/worker canonical contracts have separate verification evidence.

The initial `9b539551` candidate run was deliberately interrupted before publication after a concurrent canonical Android provenance correction. The corrected `4e83c0b3` runtime and freeze supersede it; no partial result is promoted. The final matched full-source runs are executing under the same benchmark source, manifests and scoring methodology. Their exact immutable run IDs, hashes, per-source errors/confusion matrices/coverage and failure cases will be recorded here after completion. No in-progress or earlier-runtime run is represented as the final result. Existing immutable source receipts remain historical supporting evidence.

The replay executes actual Dart domain services, not a separate Python tracker. It bypasses physical native acquisition, mobile background operation and hosted synchronization. Integration fixtures cover the actual Record/Isar/worker boundaries separately; domain replay does not claim complete application field validity. Public recordings remain `EXPOSED_DEVELOPMENT` even when the run has a summative fixed-configuration purpose.

## 15. Pre-Thesis versus Full Thesis comparison, where supported

The recoverable PRE pin is `52b774a877fb0898836e82a51ec6a774a5af9246`, registered as `HISTORICAL_PRE_PROXY`. Its source audit supports the historical tracking behavior but does not prove an exact original thesis-submission release. The comparison must use identical input/reference manifests, exact scoring-source/methodology hashes and common eligible support. Report candidate-minus-baseline changes by endpoint, source, activity and physical group, plus each engine's full coverage. There is no universal combined accuracy score.

The matched replay pair is executing. Numeric differences will be published only from completed sealed artifacts. PRE environment metrics are unavailable where the harness does not exercise its legacy classifier; a missing classifier is not a perfect prediction. Neither unavailable native source ownership nor missing independent Running distance can be converted to a comparative accuracy claim. Earlier benchmark versions and earlier final-engine drafts remain immutable and cannot be silently mixed into this pair.

## 16. Field Evaluation methodology and results, where available

**Current result: NOT_TESTED.** No new physical Android/iOS distances, manual steps, environment crossings, background outcomes or synchronization results were collected for this final configuration. Historical simulator/build/host receipts retain their own narrower scopes. The primary assessment remains outstanding; physical results are not fabricated.

Freeze the runtime, build, configuration, installed device/environment/personal profiles and trial manifest before final outings. Record Android and iOS device/OS, sensor availability, placement, mode, runtime/configuration SHA and actual build evidence. Use separate calibration and evaluation sessions; never fit a Running profile to its final evaluation route.

Use a measuring wheel over each exact path, with model, resolution, known-length pre/post checks, repeated measurements and uncertainty. Independently count Walking/Running footfalls manually or through reviewed video over the same interval. Mark indoor/outdoor boundaries physically; an observer or synchronized video records crossing direction/time, scene and clock offset/uncertainty independently of GNSS and app predictions. Do not infer crossings from receiver recovery or classifier state.

| Required trial group, on both platforms | Assessment |
|---|---|
| Outdoor Walking, Running and Cycling | Wheel-referenced distance, live/final metrics and failure cases |
| Indoor Walking and Running | Wheel distance, independently counted steps, actual native distance or calibrated fallback availability |
| Mixed indoor/outdoor pedestrian routes in both directions | Independently timed crossings, classification confusion/Uncertain, missed/late transitions, ownership and route error |
| Weak GNSS outdoors, interruption/recovery, stationary and slow motion | Correct abstention, false metres/steps, gaps/reanchor and coverage |
| Pause/resume, background, screen lock and permitted process/lifecycle conditions | Continuity, captured/received timings and missing intervals |
| Offline save/reconnect and synchronization | Live → completed local → reopened Isar → synchronized worker → History consistency |

Report individual trials and denominators by activity, device, placement and condition; calculate MAE/MAPE/bias only on eligible independent references. Retain failed/missed transitions and unavailable outputs. Inspect actual owned intervals to establish duplicate accounting, rather than infer zero duplication from equal totals. Wheel and footfall references do not validate physiological energy expenditure. Cycling has no indoor/pedestrian-distance trial.

The [field collection artifact](ADAPTIVE_FIELD_EVALUATION.md), existing wheel/reference worksheets and field-v1 importer provide the collection workflow. Empty templates contain no physical measurements. Device calibration, participant recruitment/consent where applicable and actual outing execution remain owner-dependent. If tuning follows an outing, identify it as formative, refreeze and collect new summative trials.

## 17. Limitations and unsupported evaluation endpoints

The current evidence is development-exposed and has correlated devices/tier views, incomplete inputs and limited participant/device metadata. Group-aware descriptive aggregation reduces pseudoreplication but does not create independent validation or population confidence bounds. Paper protocol differences prevent claims of exact reproduction or inherited published performance.

Independent Running speed/distance, indoor fallback metres, manual native footfall accuracy, physical doorway timing and complete source-switch ownership accuracy are unsupported on the admitted public inputs. FitRec lacks GNSS accuracy and verified speed semantics. Nantes lacks independent route/step/scene truth and measured profile fields. ULISS receiver observations lack a native phone pedometer. Oxford's reference device is not independent manual footfalls, and its co-logged row clock is not native event capture time. Hervanta's static condition supports absolute false distance, not moving-workout MAPE.

Missing compatible device calibration can leave all environment predictions Uncertain; this is a material efficacy limitation, even when abstention behavior is correct. A host domain replay does not exercise mobile sensor quality, battery, permissions, background execution, lifecycle durability or actual cloud delivery. Synthetic outage/ownership checks establish software contracts only. Current physical summative evaluation remains unperformed, and any absence of compatible field measurements limits conclusions about the completed application.

Historical failed gates, negative nuisance results, source-fidelity gaps and restricted datasets remain archived. They do not reopen algorithm selection or impose a new all-dataset prerequisite for scoped computation, and they are not silently marked resolved by this report. Production authorization is separate and has not been granted.

## 18. Final conclusions

Aetron's research contribution is a traceable mobile application artifact combining approved activity-specific estimators, actual native pedestrian sources, explicit environment uncertainty, exclusive distance ownership and canonical persisted metrics. Published mechanisms, engineering adaptations, tested parameters and unperformed calibration are distinguished.

Formative Walking refinement retained the original uncertainty because competing improvements introduced measured regressions at equal coverage. Historical environment negative transfer is preserved. Software verification supports the stated implementation boundaries. The frozen supporting System Benchmark is being completed with compatible endpoints and honest unsupported states; its final numerical conclusions depend on the sealed evidence in sections 14–15.

The primary Android/iOS Field Evaluation remains `NOT_TESTED`. Application accuracy, physical switching, native pedometer effectiveness, background behavior and real synchronization cannot yet be concluded. No production merge or deployment is authorized.

## 19. References

1. Peffers, K., Tuunanen, T., Rothenberger, M. A., & Chatterjee, S. (2007). *A Design Science Research Methodology for Information Systems Research*. Journal of Management Information Systems, 24(3), 45–77. [DOI](https://doi.org/10.2753/MIS0742-1222240302).
2. Hevner, A. R., March, S. T., Park, J., & Ram, S. (2004). *Design Science in Information Systems Research*. MIS Quarterly, 28(1), 75–105. [DOI](https://doi.org/10.2307/25148625).
3. Venable, J., Pries-Heje, J., & Baskerville, R. (2016). *FEDS: a Framework for Evaluation in Design Science Research*. European Journal of Information Systems, 25, 77–89. [DOI](https://doi.org/10.1057/ejis.2014.36). Online publication 2014; issue year 2016.
4. Caramaschi, S., Olsson, C. M., Orchard, E., Molloy, J., & Salvi, D. (2024). *Assessing the Effect of Data Quality on Distance Estimation in Smartphone-Based Outdoor 6MWT*. Sensors, 24(8), 2632. [DOI](https://doi.org/10.3390/s24082632). [Data](https://datadryad.org/dataset/doi:10.5061/dryad.n2z34tn5q).
5. Biernacki, P. (2023). *Software Correction of Speed Measurement Determined by Phone GNSS Modules in Applications for Runners*. Sensors, 23(5), 2678. [DOI](https://doi.org/10.3390/s23052678).
6. Lißner, S., & Huber, S. (2021). *Facing the needs for clean bicycle data – a bicycle-specific approach of GPS data processing*. European Transport Research Review, 13, 8. [DOI](https://doi.org/10.1186/s12544-020-00462-2).
7. Pratama, A. R., Widyawan, & Hidayat, R. (2012). *Smartphone-based pedestrian dead reckoning as an indoor positioning system*. [DOI](https://doi.org/10.1109/ICSEngT.2012.6339316).
8. Zhou, P., Zheng, Y., Li, Z., Li, M., & Shen, G. (2012). *IODetector: A Generic Service for Indoor Outdoor Detection*. [DOI](https://doi.org/10.1145/2426656.2426668).
9. *SUNS: A User-Friendly Scheme for Seamless and Ubiquitous Navigation Based on an Enhanced Indoor-Outdoor Environmental Awareness Approach* (2022). Remote Sensing, 14(20), 5263. [DOI](https://doi.org/10.3390/rs14205263).
10. Apple. [CMPedometer](https://developer.apple.com/documentation/coremotion/cmpedometer); Android. [TYPE_STEP_COUNTER](https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER).
11. Source datasets and rights: [historical file/metric registry](SYSTEM_DATASET_PREPARATION.json), [final additions/compatibility registry](FINAL_DATASET_SELECTION.json), [local audit summary](SYSTEM_DATASET_PREPARATION.md). These retain publisher URLs, versions, member/digest evidence and exposure restrictions rather than equating a dataset title with metric eligibility.
12. Aetron evidence: [freeze](FINAL_ENGINE_FREEZE.json), [parameter registry](ALGORITHM_PARAMETER_REGISTRY.md), [software verification](FINAL_SOFTWARE_VERIFICATION.md), [selected-family formative record](SELECTED_ENGINE_FORMATIVE_EVALUATION.md), [complete formative receipt](selected_walking_formative_20261205.json), [historical environment receipt](adaptive_environment_development_20261205.json), [historical GPS receipt](adaptive_gps_development_20261205.json).
