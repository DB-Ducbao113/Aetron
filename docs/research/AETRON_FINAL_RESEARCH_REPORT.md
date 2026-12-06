> **Current quality-aware refinement completed, 6 December 2026:** runtime `3cbc33331e02c2c84625c2c75f2353250857e62f` is frozen and the same full914-view System Benchmark completed. [Final Quality-Aware report](FINAL_SYSTEM_BENCHMARK_QUALITY_AWARE_20261206.md), [sealed identity/results](quality_aware_final_receipt_20261206.json), [Development Baseline](DEVELOPMENT_BASELINE_QUALITY_AWARE_20261206.md) and [bounded refinement log](ITERATIVE_REFINEMENT_LOG_20261206.md) govern the latest interpretation. Walking MAPE11.531127→11.522549%; other supported aggregate endpoints unchanged. The benefit is small and localized, not broad accuracy acceptance. Owner§21 conditionally permits component reconsideration only after justified intrinsic failure and approval; no method was replaced. The older corrected9c7800d2/checkpoint74 results below remain preserved historical evidence. Physical Android/iOS Field Evaluation is NOT_TESTED; signed iOS provisioning is externally blocked; no production deployment.

> **Corrected paired replay completed (6 December 2026 ICT):** frozen runtime `9c7800d2` and checkpoint `74b190e` each completed all914 source units /6398 module attempts under the same v1.2.0 scorer:1328 EVALUATED,5070 NOT_SUPPORTED,0 failures/unavailable. [Complete corrected results](ADAPTIVE_CORRECTED_SYSTEM_BENCHMARK_20261206.md), [machine summary](adaptive_corrected_system_benchmark_20261206.json) and [sealed archives/receipts](adaptive_corrected_paired_receipt_20261206.json) now supersede the candidate-only pending state. Dataset-balanced environment accuracy is28.9305%, MacroF1 0.336930 and Uncertain70.2679%; pooled epoch Uncertain remains99.8566% because CIOD dominates unsupported joint-input epochs. Walking MAPE regresses9.5294→11.5311%; no uniform improvement or accuracy acceptance is claimed. Sections 14–15 consolidate the corrected results and comparison; historical v1.1.0 checkpoint/PRE evidence remains linked separately. Physical evaluation remains NOT_TESTED.
>
> **Owner-directed adaptive architecture correction:** the active architecture is Primary GPS Tracking + Native Pedometer Fallback + Rule-Based Environment Classification + Adaptive Source Switching + Exclusive Distance Accounting within one Unified Workout Engine. [Correction evidence](ADAPTIVE_TRACKING_CORRECTION_20261205.md), [current architecture](FINAL_TRACKING_ARCHITECTURE.md), [parameters](ALGORITHM_PARAMETER_REGISTRY.md) and [independent runtime approval](ADAPTIVE_RUNTIME_INDEPENDENT_REVIEW_20261205.md) supersede conflicting statements below about separate indoor engines, unconfigured rules or mandatory personal Running calibration.

# Aetron final research report

**Authority:** the project owner's final architecture, benchmark and research methodology directive, 5 December 2026. This is the current research record on `research/adaptive-tracking`. The contribution is the scientifically informed design, implementation, integration and empirical evaluation of a mobile fitness application. Algorithm invention is not claimed. Physical evaluation is pending; this document does not imply scientific acceptance or production readiness.

**LaTeX thesis companion:** [active manuscript](../thesis/main.tex), [compiled PDF](../thesis/main.pdf), [claim traceability](../thesis/THESIS_CLAIM_TRACEABILITY_MATRIX.md) and [document verification](../thesis/THESIS_BUILD_VALIDATION_REPORT.md). The approved thesis title is **A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**. Its correction describes one unified engine, distinct activity/environment/source concepts and the corrected same-scorer Full Thesis comparison. The rebuilt PDF is published with its own verified manuscript checkpoint. It retains unsupported endpoints, adverse results and unperformed physical evaluation. This consolidated report remains the research authority.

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

[Apple CMPedometer](https://developer.apple.com/documentation/coremotion/cmpedometer) and [Android TYPE_STEP_COUNTER](https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER) provide the native pedestrian source contracts. Public accelerometer files do not establish native API accuracy. [Pratama et al. (2012)](https://doi.org/10.1109/ICSEngT.2012.6339316) supplies the selected height-based Walking fallback; Running uses actual Apple native distance or the existing bounded Aetron height/native-cadence development fit of the Renaudin equation form; Android personal calibration is an optional refinement. The original Renaudin study concerns Walking, not these Running coefficients.

[IODetector (Zhou et al., 2012)](https://doi.org/10.1145/2426656.2426668) and [SUNS (2022)](https://doi.org/10.3390/rs14205263) motivate corroborating environmental observations. The selected rule-based classifier is an Aetron adaptation with Indoor, Outdoor and Uncertain outputs. Missing, contradictory or uncalibrated cues abstain. Environment advice does not itself authorize distance ownership.

## 4. Final selected algorithm table

| Component | Selected method | Scope |
|---|---|---|
| Outdoor Walking | Caramaschi Kalman 1D | Independent metre-axis position/velocity filters |
| Outdoor Running | Adaptive IIR | Observed-speed cascade; one speed-distance authority |
| Outdoor Cycling | Lißner and Huber bicycle-specific GPS processing | Causal quality subset and Haversine; outdoor-only |
| Step Counting | Android and Apple Native Pedometer | Actual recorded/native counter; no invented stream |
| Native Pedometer Fallback — Walking | Pratama population step length or available Apple native distance | Shared capture/ownership interface; measured height/category when step-derived |
| Native Pedometer Fallback — Running | Available Apple native distance or bounded Aetron RBDS height/native-cadence estimate | Optional matching Android personal profile; unsupported inputs unavailable |
| Rule-Based Environment Classification | IODetector/SUNS-inspired temporal magnetic and GPS corroboration | Reusable development default; optional device refinement; missing/conflicting evidence Uncertain |
| Adaptive Source Switching | Shared `AdaptiveSourceArbiter` | Environment, actual quality, native capability and recovery; separate from exclusive interval accounting |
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
  N[Native pedestrian count and optional metres] --> F[Native metres or Walking Pratama or bounded Running height-cadence estimate]
  S[Available environmental observations] --> E[Indoor Outdoor Uncertain corroborated rules]
  E --> A[Shared source arbiter using observed quality and native capability]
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

Let each Walking axis have state x=[p,v]ᵀ, F=[[1,Δt],[0,1]], H=[1,0]. Predict x⁻=Fx and P⁻=FPFᵀ+Q; update K=P⁻Hᵀ/(HP⁻Hᵀ+R), x=x⁻+K(z−Hx⁻), P=(I−KH)P⁻. The selected Q=[[36,12],[12,4]] and R=a² use the published process-noise terms and reported horizontal uncertainty a. Aetron initializes v=0 and P0=diag(a²,4); these initialization choices are adaptations. Local north/east metre projection, longitude wrapping, reanchoring at origin latitude magnitude >=89.999 degrees and a causal latest observation after at least one observed second are also adaptations. Record initializes the filter from the actual preceding accepted fix using the current valid accuracy; no fictitious earlier observation is created. Actual elapsed Δt is used without inventing resampled fixes; Q stays fixed per retained update rather than being rescaled by Δt, another explicit causal adaptation.

For each Running biquad, k=tan(π min(0.1,0.4/Δt)Δt), n=1/(1+√2k+k²), b0=k²n, b1=2b0, b2=b0, a1=2(k²−1)n, a2=(1−√2k+k²)n. The stage computes y=b0x+b1x₋₁+b2x₋₂−a1y₋₁−a2y₋₂. Two stages are cascaded. Both are seeded on a change of at least 3/3.6 m/s in consecutive observed speeds. The cascade/reset rationale comes from the Running publication; the exact coefficients, 0.1 Hz cutoff, Nyquist cap and available-speed reset adaptation are explicitly Aetron choices. A nonnegative output clamp prevents negative distance from filter ringing. Each eligible captured interval contributes filtered vΔt once. Missing speed, seed, source boundary and gap spans contribute no invented distance.

For geometry, d=2r asin(√[sin²(Δφ/2)+cosφ1 cosφ2 sin²(Δλ/2)]), with r=6,378,137 m. This is the existing spherical arithmetic convention, not an ellipsoidal geodesic or an inferred reference trajectory. Cycling rejects reported speed >25 m/s or accuracy >50 m under the selected causal subset; inherited acquisition/continuity checks remain separate.

Walking fallback step length is ℓ=0.415H or0.413H, H in metres and the applicable Pratama coefficient category. No missing height/category is guessed. Running normally uses the existing Aetron development fit ℓ=H(0.3210564550962659f+0.7252540911327735)−1.680950042382748, f=actual native cadence/60. Its development support is height162.7–187.2cm and cadence143–223spm. The fit reuses84Fukuchi RBDS trials/28participants; it is not a published universal Running coefficient or an original Renaudin reproduction. Optional personal Android ℓ=Dreference/Nnative takes precedence only on its matching source/profile. iOS captured native metres have priority; otherwise one supported step estimate may be used. Missing scale stays unavailable. Never add native and step-derived metres for the same interval.

The default environment rule uses the sample variance of ten contiguous1Hz observed magnetic magnitude means, V=5.586760182306787µT² and observed GPS accuracy G=10m/fix freshness5s. Quiet magnetic variation with good GPS corroborates Outdoor; disturbed variation with poor observed GPS or a known stale fix corroborates Indoor. Missing/conflicting evidence abstains. Weak GPS alone cannot determine Indoor. Daylight>2000lux needs independent support and actual context; unsupported iOS channels are absent. The [bounded ADVIO development receipt](adaptive_temporal_default_development_20261205.json) records FIT selection, venue-disjoint validation and retained errors. This is a development default, not universal device calibration. Optional legacy device profiles keep their distinct one-second feature semantics.

Source arbitration uses the existing5s continuity rule and two new admitted recovery captures after support loss. Indoor tightens quality to the existing first-fix gates18mWalking/16mRunning but permits strong GPS. The same arbiter chooses native fallback for any environment when GPS is unusable and a supported scale exists. GPS acquisition failure does not assign Indoor. Reconcile old support before new captures so recovery cannot race the periodic timer. These are explicit engineering policies, not paper constants.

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
| Optional personal Running calibration | [android_step_distance_calibration.dart](../../lib/features/workout/domain/services/adaptive/android_step_distance_calibration.dart), existing typed profile provider and native captured spans |
| Rule default / optional device refinement | [environment_detector.dart](../../lib/core/services/environment_detector.dart): `RuleBasedEnvironmentClassifier`, `EnvironmentRuleCalibration`, `EnvironmentRuleDevelopmentCalibrator`; existing IOD feature acquisition |
| Running development step length | [research_running_step_length.dart](../../lib/features/workout/domain/services/research_running_step_length.dart): `ResearchRunningStepLength.estimateMeters`; measured height and actual native cadence only |
| Unified native distance | [workout_motion_accounting.dart](../../lib/features/workout/presentation/screens/record/workout_motion_accounting.dart): `NativeStepDistanceAuthority.accept`; shared Walking/Running captured intervals |
| Adaptive source arbitration | [adaptive_source_arbiter.dart](../../lib/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart): `resolve`, `observeGps`; Record `_reconcileDistanceSource` |
| Exclusive source ownership | [adaptive_distance_ledger.dart](../../lib/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart), [workout_motion_accounting.dart](../../lib/features/workout/presentation/screens/record/workout_motion_accounting.dart) |
| Record / final canonical result | [record_providers.dart](../../lib/features/workout/presentation/screens/record/record_providers.dart), [workout_session_finalizer.dart](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart) |
| Backend canonical contract | [adaptive_canonical_contract.ts](../../backend/supabase/functions/deterministic-finalize-worker/adaptive_canonical_contract.ts), existing finalizer/storage/sync |
| Public replay / eligibility / scoring | [system_benchmark](../../tooling/verification/integrated_benchmark/system_benchmark): separate observed-input projection, actual Dart domain harness, source adapters, evaluator, reporting and checksum seals |
| Selected-family formative search | [calibrate_selected_walking.dart](../../tooling/verification/adaptive_tracking/calibrate_selected_walking.dart), reusing actual selected filter and existing grouping/reference scorer |

## 9. Aetron-specific adaptations

The selected methods operate inside an existing application, so adaptation is part of the artifact contribution. Walking changes coordinate units, causal timing, initialization, polar/longitude handling and gap behavior. Running uses explicit bilinear Butterworth coefficients and observed-speed reset/integration because original coefficient and auxiliary-channel equivalence is unavailable. Cycling implements the compatible causal quality subset rather than offline future-aware processing.

Native counter epochs and optional Apple metre spans preserve actual support. Walking uses measured profile height/category where step-derived; Running uses the bounded measured-height/native-cadence development estimate or an optional matching Android personal profile. Missing all supported native/step-length inputs yields unavailable distance. A height-based population estimate is not relabeled measured personal accuracy. Environment classification is advisory, requires corroboration and can abstain; it cannot mint a second distance source.

Canonical motion provenance records `step_distance_sources_m`: Apple native distance, platform-appropriate Walking Pratama estimate, platform-appropriate Running RBDS development estimate, or optional Android personally calibrated Running estimate. Version2 checks activity/source applicability and requires a reference only for the optional personal estimate; the worker checks declared sums and rejects unknown/downgraded versions. A population estimate is never labeled an Apple metre measurement. These are engineering provenance checks, not authentication of physical observations.

Source switching is an engineering interval-accounting contract. It preserves capture-versus-receipt time, pause/resume, reset/recovery anchors and one owner per span. Map geometry is independent of canonical speed distance. Existing persistence and deterministic-worker behavior must preserve the same supported totals and metadata. Deterministic synthetic tests establish these invariants; they do not establish sensor or physical transition accuracy.

## 10. Iterative development and parameter calibration methodology

Every refinement records the original configuration/performance, observed limitation, candidate parameters/bounds, objective, eligible common inputs, grouped membership, candidate outcomes, coverage, failures, regressions and selection rationale. Published defaults, engineering bounds and empirical development fits are labeled separately. The original request authorizes development calibration within the locked families; earlier blanket restrictions are superseded.

Where metadata permits, group by participant, device, source and physical session before separating fit and development-validation data. Correlated phone views, masked copies and overlapping windows never become independent trials. Missing metadata limits the claim; it does not justify inventing groups. Historically exposed data remain development or scoped evidence even after a configuration is frozen.

Optimize on declared development objectives. Retain unsupported endpoints and output losses. An apparently attractive mean cannot override a failed coverage or regression guard. Reject score improvements achieved by changing exclusions, dropping difficult sessions or substituting self-derived truth. A rejected candidate is a valid formative outcome. Freeze code, parameters, manifests and scorer before the final supporting replay. New field-driven changes require a new freeze and new final sessions.

## 11. Software verification

The corrected runtime is `9c7800d2e77475b801787752f089a97a8a2af6f7`. Standard Flutter passed **1122tests /6existing declared skips /0failures**; full analyzer found0issues. Actual Record replay passed29tests and regenerated11canonical payloads. Deno canonical/shared checks passed187; adaptive Python33; benchmark Python106. Exact commands and log SHA-256 are in [the final verification receipt](adaptive_correction_final_software_20261205.json). A separate all-tag historical attempt had27missing-fixture failures and is not represented as passing. The established external-data policy was unchanged; inactive neural models, personal exports and device backups were not fabricated or downloaded.

Independent review separately approved the [default classifier](ADAPTIVE_DEFAULT_CLASSIFIER_INDEPENDENT_REVIEW_20261205.md), [unified runtime/worker](ADAPTIVE_RUNTIME_INDEPENDENT_REVIEW_20261205.md), [startup/recovery follow-up](ADAPTIVE_STARTUP_FOLLOWUP_INDEPENDENT_REVIEW_20261205.md) and [benchmark tooling](ADAPTIVE_BENCHMARK_INDEPENDENT_REVIEW_20261205.md). The last reviewer independently ran64targeted Flutter and106Python tests. Review scopes and overlapping suite counts are explicit, not summed into an invented test total.

The selected-filter hand calculation verifies P⁻=[[44,16],[16,8]], R=4, K=[11/12,1/3] and measurement12 giving position11/velocity4. Actual Record uses real default classifier/acquisition epochs for repeated Walking/Running transitions without classifier/provider overrides. Other cases cover weak/outage/missing-speed GPS, Uncertain with/without GPS, unavailable native/scale, delayed/reset counters, pause/resume, Cycling isolation, exclusive ownership and canonical round trips. The independent500/1500/6600/7600/8600ms recovery case first failed at9m, then passed at6m with first recovery unavailable and correct worker acceptance. Generated host ordered/late cases both give9m. These are synthetic Software Verification fixtures, never physical accuracy measurements.

Android profile and unsigned iOS profile compiled successfully from the identical363-source fingerprint; [build receipt](ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json). Installation/export was not attempted in this build. iOS still needs owner Xcode account/provisioning; prior export errors retain their historical scope. No deployment occurred. Earlier tests/builds remain archived in [the software report](FINAL_SOFTWARE_VERIFICATION.md).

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

The corrected temporal default reuses compatible original ADVIO channels and five predeclared FIT quantiles, selecting among15distinct joint V/G candidates on FIT MacroF1. FIT912epochs: MacroF1 0.820509, accuracy0.676535, Uncertain0.323465. Venue-disjoint validation707epochs: MacroF1 0.572957, accuracy0.367751, Uncertain0.561528. Validation confusion rowsIndoor/Outdoor, columnsIndoor/Outdoor/Uncertain: [[88,0,27],[50,172,370]]. The50urban-outdoor falseIndoor decisions are retained. These exposed development data overlap the all-compatible system replay; they are not an independent holdout. Original raw ZIP MD5, SHA-256, membership and all candidates are in [the receipt](adaptive_temporal_default_development_20261205.json). No manual user environment calibration is required for default operation.

The existing Running estimate reuses84RBDS trials/28people; prior LOSO MAE17.7979cm, RMSE20.9354cm, MAPE15.2855%. This is development model evidence, limited by steady treadmill conditions,27male/1female and shared cadence in predictor/reference. It does not establish native-phone fallback accuracy. [Method/evidence mapping](FINAL_METHOD_EVIDENCE_MAP_20261205.md) distinguishes published forms, Aetron coefficients, optional personal refinement and unsupported physical metrics.

Historical selected-family sensitivity results below are preserved; no new family search or benchmark-based algorithm replacement was performed.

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

The corrected operational temporal default uses the existing [development receipt](adaptive_temporal_default_development_20261205.json): 15 distinct joint candidates from FIT quantiles, selected by FIT Macro F1 with venue validation reported once. FIT has 912 epochs (Macro F1 0.820509, accuracy 0.676535, Uncertain 0.323465); venue validation has 707 (Macro F1 0.572957, accuracy 0.367751, Uncertain 0.561528). Fifty outdoor-to-Indoor validation errors remain retained. The default is exposed ADVIO development evidence from one iPhone rig, not a universal sensor calibration or independent final result. This supersedes the earlier validation-selection proposal explicitly.

The retained Running fallback fit has [historical development evidence](wp11_results_20261201.json) over 84 treadmill trials from 28 people: leave-one-person-out MAE 17.7979 cm, RMSE 20.9354 cm, MAPE 15.2855%. At 3.5 m/s its 9.9234% MAPE regresses against the retained historical comparator's 5.1879%. The belt-speed/force-cadence reference shares cadence with the predictor, and 27 male/one female participants plus steady treadmill conditions limit transfer. The existing bounded coefficients are reused without new fitting. Missing-cadence cohort-mean alternatives remain historical and are not installed. No native-phone distance validation or physical personal profile is inferred.

## 14. Final corrected frozen System Benchmark results

This section consolidates the completed corrected evaluation. [Original supporting report](ADAPTIVE_CORRECTED_SYSTEM_BENCHMARK_20261206.md), [machine summary](adaptive_corrected_system_benchmark_20261206.json), [paired receipt](adaptive_corrected_paired_receipt_20261206.json) and [independent numerical review](adaptive_closure_review_20261206/06-code-review-numerical-closure.md) retain their exact identities. No earlier runtime inherits these scores.

### Identity and completeness

- Candidate: `run-20261205T170834Z-2e356730a37e`, runtime `9c7800d2e77475b801787752f089a97a8a2af6f7`.
- Checkpoint 74: `run-20261205T172300Z-aebdc2220382`, runtime `74b190edf61bbd0d5612387dfbf68cede61d1efa`.
- Both executions were already running in `/private/tmp/aetron-thesis-lock-20261205` when continuation began. Their source bytes, freezes and invocations were independently checked before reusing their completed sealed outputs. They are separate executions from the interrupted correction logs; no partial run was relabeled.
- Both use benchmark **1.2.0**, identical source adapters, eligibility, labels, grouping and scorer. Each includes all 12 dataset groups, **914 source recording/views and 6,398 module attempts**; no recording limit or exclusion was added.
- Candidate statuses: `{'EVALUATED': 1328, 'NOT_SUPPORTED': 5070}`. Baseline statuses: `{'EVALUATED': 1328, 'NOT_SUPPORTED': 5070}`. Each includes 914 operational coverage attempts; EVALUATED does not mean 1,328 independent accuracy trials. The pair has6,398 matched keys and414 scored common-support endpoint pairs (222outdoor,183environment,6steps,3stationary).
- Scorer SHA-256: `263aea9fb5081589f0ffb986c773c0f4f63588080a8bb6b40377f64358aac046`.
- Methodology SHA-256: `82ca242119defba87da15f2aac807379771c64fd5b0045274dd70dc7c453818b`.
- Dataset manifest SHA-256: `d5493c8122b70cd45cd8667885cee51a1548c2c158a8550ece9caaba8ee3d3b8`.
- Candidate configuration: `9a3e56be844ace19469139aa276823d1b6be395dbf952ea8ce0521c9526fce65`; baseline configuration: `d9499a984b124f7639635c1c384d695d7412196cfa6a1ae5dc32767e8335486c`.
- [Complete machine summary](adaptive_corrected_system_benchmark_20261206.json), [descriptive custody/class audit](adaptive_corrected_system_audit_20261206.json), [frozen parameters](FINAL_ENGINE_FREEZE.json), [independent review](adaptive_closure_review_20261206/06-code-review-numerical-closure.md).

### Distance and step errors

| Dataset / endpoint | Supported source units | Physical groups | Baseline MAE | Corrected MAE | Baseline MAPE % | Corrected MAPE % | Corrected bias | Corrected RMSE |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| caramaschi (m) | 198 | 198 | 68.9008 | 87.1967 | 16.5615 | 20.8416 | -69.8640 | 145.2581 |
| tu-wien-walking (m) | 10 | 5 | 8.5341 | 7.7832 | 2.4973 | 2.2207 | 7.1612 | 10.0785 |
| tu-wien-cycling (m) | 14 | 4 | 20.1095 | 20.1095 | 12.4983 | 12.4983 | -5.0129 | 31.6521 |
| oxford-wpd (steps) | 6 | 1 | 3.3333 | 3.3333 | 0.9702 | 0.9702 | 0.0000 | 4.0000 |
| hervanta (m) | 3 | 3 | 2.6758 | 2.4645 | NOT_SUPPORTED | NOT_SUPPORTED | 2.4645 | 2.9234 |

Overall walking outdoor MAE: 38.7174 → 47.4900 m; MAPE: 9.5294 → 11.5311%.

Overall running outdoor MAE: NOT_SUPPORTED → NOT_SUPPORTED m; MAPE: NOT_SUPPORTED → NOT_SUPPORTED%.

Overall cycling outdoor MAE: 20.1095 → 20.1095 m; MAPE: 12.4983 → 12.4983%.

TU Wien phase/phase-code reference tiers remain separate in the machine summary; correlated device/reference views are grouped. Oxford evaluates six co-logged hardware/reference step-count views from one physical group (MAE in steps), not Android TYPE_STEP_COUNTER or Apple CMPedometer accuracy on a live phone. Native event capture times are absent. Native fallback-distance error and independent Running step-count error remain **NOT_SUPPORTED**.

### Environment classification

Classification accuracy counts Uncertain as a miss. Macro F1 averages defined class F1 values within each source recording, then the existing physical-group/dataset aggregation. Per-class precision is undefined when there are no predictions; this is shown as NOT_SUPPORTED rather than zero precision. Pooled epoch counts are descriptive and are not independent trials.

| Dataset | Reference epochs | Corrected group accuracy % | Corrected group Macro F1 | Corrected group Uncertain % | Baseline Uncertain % |
|---|---:|---:|---:|---:|---:|
| advio | 1619 | 60.8748 | 0.7019 | 37.5060 | 100.0000 |
| shl-running | 2404 | 54.8473 | 0.6458 | 43.5655 | 100.0000 |
| ciod | 1473287 | 0.0000 | 0.0000 | 100.0000 | 100.0000 |
| har-pmd | 31250 | 0.0000 | 0.0000 | 100.0000 | 100.0000 |

Dataset-balanced group accuracy: 0.0000% → 28.9305%; Uncertain: 100.0000% → 70.2679%. These denominators cover 160 physical groups across four datasets.

| Pooled candidate dataset | Indoor truth → [Indoor, Outdoor, Uncertain] | Outdoor truth → [Indoor, Outdoor, Uncertain] | Accuracy % | Uncertain % |
|---|---|---|---:|---:|
| advio | [308, 0, 98] | [50, 569, 594] | 54.1692 | 42.7424 |
| shl-running | [48, 13, 119] | [86, 1090, 1048] | 47.3378 | 48.5441 |
| ciod | [0, 0, 913917] | [0, 0, 559370] | 0.0000 | 100.0000 |
| har-pmd | [0, 0, 15624] | [0, 0, 15626] | 0.0000 | 100.0000 |
| All pooled epochs (1508560) | [356, 13, 929758] | [136, 1659, 576638] | 0.1336 | 99.8566 |

| Candidate pooled dataset / class | Precision | Recall | F1 | Reference support |
|---|---:|---:|---:|---:|
| advio / indoor | 0.8603 | 0.7586 | 0.8063 | 406 |
| advio / outdoor | 1.0000 | 0.4691 | 0.6386 | 1213 |
| shl-running / indoor | 0.3582 | 0.2667 | 0.3057 | 180 |
| shl-running / outdoor | 0.9882 | 0.4901 | 0.6552 | 2224 |
| ciod / indoor | NOT_SUPPORTED | 0.0000 | 0.0000 | 913917 |
| ciod / outdoor | NOT_SUPPORTED | 0.0000 | 0.0000 | 559370 |
| har-pmd / indoor | NOT_SUPPORTED | 0.0000 | 0.0000 | 15624 |
| har-pmd / outdoor | NOT_SUPPORTED | 0.0000 | 0.0000 | 15626 |
| All pooled epochs / indoor | 0.7236 | 0.0004 | 0.0008 | 930127 |
| All pooled epochs / outdoor | 0.9922 | 0.0029 | 0.0057 | 578433 |

All baseline reference epochs were Uncertain: both predicted-class columns are zero, reference supports are unchanged, accuracy/recall/F1 are zero and precision is undefined. The baseline full confusion matrices remain in its sealed archive.

ADVIO overlaps the documented bounded development calibration; it is not an independent holdout. The 50 outdoor→Indoor errors are retained. SHL also retains 86 outdoor→Indoor and 13 indoor→Outdoor errors. CIOD lacks physical timestamps for the temporal feature; HAR-PMD lacks observed GPS quality. No missing feature was invented to force a decision. The pooled corpus remains overwhelmingly Uncertain because CIOD dominates epoch counts. Operational decisions on compatible observations do not establish universal cross-device classifier accuracy.

### Source switching, exclusive ownership and coverage

| Dataset | Sources | Module attempts | EVALUATED | NOT_SUPPORTED | UNAVAILABLE | ENGINE_FAILURE |
|---|---:|---:|---:|---:|---:|---:|
| advio | 8 | 56 | 16 | 40 | 0 | 0 |
| caramaschi | 203 | 1421 | 401 | 1020 | 0 | 0 |
| ciod | 85 | 595 | 170 | 425 | 0 | 0 |
| fitrec-raw-prefix | 432 | 3024 | 432 | 2592 | 0 | 0 |
| har-pmd | 52 | 364 | 104 | 260 | 0 | 0 |
| hervanta | 3 | 21 | 6 | 15 | 0 | 0 |
| nantes-mixed | 1 | 7 | 1 | 6 | 0 | 0 |
| oxford-wpd | 12 | 84 | 18 | 66 | 0 | 0 |
| shl-running | 88 | 616 | 126 | 490 | 0 | 0 |
| tu-wien-cycling | 14 | 98 | 28 | 70 | 0 | 0 |
| tu-wien-walking | 10 | 70 | 20 | 50 | 0 | 0 |
| uliss-existing | 6 | 42 | 6 | 36 | 0 | 0 |

| Dataset | GPS accepted | GPS rejected | Source-label changes |
|---|---:|---:|---:|
| advio | 0 | 0 | 0 |
| caramaschi | 53931 | 5689 | 2113 |
| ciod | 0 | 0 | 0 |
| fitrec-raw-prefix | 0 | 203461 | 0 |
| har-pmd | 0 | 0 | 0 |
| hervanta | 17 | 172 | 2 |
| nantes-mixed | 305 | 124 | 24 |
| oxford-wpd | 0 | 0 | 0 |
| shl-running | 0 | 88485 | 0 |
| tu-wien-cycling | 1171 | 2359 | 52 |
| tu-wien-walking | 2718 | 606 | 66 |
| uliss-existing | 1562 | 383 | 52 |

The corrected outputs contain 2,309 source-label changes (including GPS↔unavailable), 58,390 checked credit spans, and 0 unexplained positive gains. Duplicate-custody diagnostics are supported for 230/914 source units and show 0.0 m confirmed duplicate credit there; 684 source units retain unknown custody. This is software interval evidence, not independently observed physical ownership. No backward output timestamps or decreasing cumulative distance were observed.

Nantes: two co-timed gains total 2.1329555475202 m in this corrected execution; 292 credit spans, 24 source-label changes, confirmed duplicate credit 0.0 m. These are valid GPS interval closures following co-timed step snapshots. The original audited 2.1321646358673547 m belongs to checkpoint74 and is preserved separately; neither coincidence is itself evidence of double counting.

Public native-count streams lack eligible captured fallback intervals/profile/reference distance. These data therefore do not establish physical GPS↔pedometer switching accuracy, pedometer distance coverage or crossing latency. Real Record software tests supply those integration scenarios with synthetic captures and the actual default classifier/arbiter, without substituting mocked environment outputs. [Continuation verification](adaptive_correction_closure_verification_20261206.json) records 29 Record tests, 11 fresh canonical worker exports, standard Flutter1122/6existing skips/0fail, Deno187, Python33/106/34 and analyzer0issues. Physical synchronization/background/lifecycle results remain NOT_TESTED.

The inherited `invalid_distance_n` diagnostic also counts explicit null distance on non-distance sensor snapshots. It is not a count of negative, fabricated or corrupt canonical metre totals. The scorer was not changed during frozen evaluation.

### Failure cases and completion boundary

| Recording | Baseline absolute error m | Corrected absolute error m |
|---|---:|---:|
| 8_4 | 574.0054 | 596.3376 |
| 3_8 | 498.2383 | 505.9034 |

The [distance-loss audit](ADAPTIVE_DISTANCE_LOSS_AUDIT_20261205.md) traces acquisition outages, admission, reanchoring, stationary suppression and Kalman reduction for these retained recordings. The corrected arbitration additionally enforces fresh support and two-capture recovery. The paired results measure the combined integration change; they do not isolate a causal contribution from each guard. No gap chord or invented fallback distance was added to close the large wheel-reference gaps.

The historical [PRE proxy comparison](AETRON_FINAL_RESEARCH_REPORT.md#15-historical-pre-thesis-proxy-versus-checkpoint74-comparison) and all earlier sealed runs remain unchanged. PRE is not an authenticated original thesis submission. Do not directly compare scores across the 1.1.0 and 1.2.0 methodologies as an algorithm effect.

The selected Caramaschi, Biernacki, Lißner/Huber, native pedometer and rule-based families are preserved. This completes the supported frozen host evaluation; it does not confer scientific superiority or production readiness. Identifiable [Android and unsigned iOS builds](ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json) retain runtime9c7800d2. Remaining work requires physical phones, measuring-wheel/manual-step/crossing references, and owner iOS signing/provisioning. Optional personal calibration must remain separate from final evaluation. No merge to main/ekf, backend deployment or physical result is claimed.

Archive and original run SHA-256: [paired publication receipt](adaptive_corrected_paired_receipt_20261206.json). The [sealed comparison archive](final_system_benchmark_evidence/compare-20261205T172318Z-e39fb5dcb466.tar.gz) contains the existing CLI Markdown/CSV/JSON and five SVG charts. To reproduce descriptive tables, extract the sealed runs and use `aetron-benchmark compare` or `summarize_final_research.py` with a fresh output path; existing evidence must not be overwritten.

## 15. Corrected versus preceding Full Thesis and the historical Pre-Thesis boundary

Values use mean within physical recording groups, then equal dataset means on common support. Percentage-error values are percent; F1 is on [0,1]; stationary error is metres. Unsupported cells remain NOT_SUPPORTED. The checkpoint74 bridge lacks the historical Record ledger, so this compares pinned domain integrations rather than two complete mobile application versions.

| Endpoint | Checkpoint 74 | Corrected | Difference | Common groups | Status |
|---|---:|---:|---:|---:|---|
| Outdoor Walking MAPE | 9.5294 | 11.5311 | 2.0017 | 203 | AVAILABLE |
| Outdoor Running MAPE | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Outdoor Cycling MAPE | 12.4983 | 12.4983 | 0.0000 | 4 | AVAILABLE |
| Walking fallback distance MAPE | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Running fallback distance MAPE | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Walking step-count error | 0.9702 | 0.9702 | 0.0000 | 1 | AVAILABLE |
| Running step-count error | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Environment macro F1 | 0.0000 | 0.3369 | 0.3369 | 160 | AVAILABLE |
| Indoor-to-Outdoor latency | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Outdoor-to-Indoor latency | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Mixed-route distance error | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Stationary false GPS distance | 2.6758 | 2.4645 | -0.2113 | 3 | AVAILABLE |

The Walking regression is retained. No selected GPS method, threshold, eligibility rule or difficult recording was changed after seeing these scores. Cycling remains GPS-only; Running accuracy is unsupported on admitted inputs even though its speed authority is verified in software.


### Historical PRE comparison retained at its original scope

The recoverable PRE pin is `52b774a877fb0898836e82a51ec6a774a5af9246`, a historical proxy rather than an authenticated original thesis-submission release. Its version 1.1.0 pair with runtime `f89db54f` remains in the [original machine summary](final_system_benchmark_native_20261205.json) and [sealed comparison](final_system_benchmark_evidence/compare-20261205T155442Z-9bb214123a54.tar.gz). The [historical freeze](FINAL_ENGINE_FREEZE_74b190e.json) and original run archives remain unchanged. They are not directly compared with the corrected 1.2.0 scores or relabeled as new evaluation.

The corrected paired experiment uses the exact archived preceding Full Thesis integration as the supported original-configuration baseline. This preserves a defensible common-input comparison while stating the historical bridge and exact-submission limitations. No universal superiority, independent validation or production acceptance follows from these results. The preceding consolidated narrative and numerical tables remain preserved in Git at `3e3e9d46` and earlier checkpoints.

## 16. Field Evaluation methodology and results, where available

**Current result: NOT_TESTED.** No new physical Android/iOS distances, manual steps, environment crossings, background outcomes or synchronization results were collected for this final configuration. Historical simulator/build/host receipts retain their own narrower scopes. The primary assessment remains outstanding; physical results are not fabricated.

Freeze the runtime, build, configuration, installed device/environment/personal profiles and trial manifest before final outings. Record Android and iOS device/OS, sensor availability, placement, mode, runtime/configuration SHA and actual build evidence. Use separate calibration and evaluation sessions; never fit a Running profile to its final evaluation route.

Use a measuring wheel over each exact path, with model, resolution, known-length pre/post checks, repeated measurements and uncertainty. Independently count Walking/Running footfalls manually or through reviewed video over the same interval. Mark indoor/outdoor boundaries physically; an observer or synchronized video records crossing direction/time, scene and clock offset/uncertainty independently of GNSS and app predictions. Do not infer crossings from receiver recovery or classifier state.

| Required trial group, on both platforms | Assessment |
|---|---|
| Outdoor Walking, Running and Cycling | Wheel-referenced distance, live/final metrics and failure cases |
| Indoor Walking and Running | Wheel distance, independently counted steps, actual native distance or supported default/optional calibrated fallback availability |
| Mixed indoor/outdoor Walking and Running routes in both directions | Independently timed crossings, classification confusion/Uncertain, missed/late transitions, ownership and route error |
| Weak GNSS outdoors, interruption/recovery, stationary and slow motion | Correct abstention, false metres/steps, gaps/reanchor and coverage |
| Pause/resume, background, screen lock and permitted process/lifecycle conditions | Continuity, captured/received timings and missing intervals |
| Offline save/reconnect and synchronization | Live → completed local → reopened Isar → synchronized worker → History consistency |

Report individual trials and denominators by activity, device, placement and condition; calculate MAE/MAPE/bias only on eligible independent references. Retain failed/missed transitions and unavailable outputs. Inspect actual owned intervals to establish duplicate accounting, rather than infer zero duplication from equal totals. Wheel and footfall references do not validate physiological energy expenditure. Cycling has no indoor/pedestrian-distance trial.

The [field collection artifact](ADAPTIVE_FIELD_EVALUATION.md), existing wheel/reference worksheets and field-v1 importer provide the collection workflow. Importer validation and `aetron-benchmark run --field` are host diagnostics, not physical performance evidence. Compare actual saved application metrics with `app_validation_eval.py`; physical classification and latency require actual timestamped emissions or synchronized application screen video plus the independent observer reference. Empty templates contain no physical measurements. Optional device/personal calibration, participant recruitment/consent where applicable and actual outing execution remain owner-dependent; calibration is not a prerequisite for normal tracking. If tuning follows an outing, identify it as formative, refreeze and collect new summative trials.

## 17. Limitations and unsupported evaluation endpoints

The current evidence is development-exposed and has correlated devices/tier views, incomplete inputs and limited participant/device metadata. Group-aware descriptive aggregation reduces pseudoreplication but does not create independent validation or population confidence bounds. Paper protocol differences prevent claims of exact reproduction or inherited published performance.

Independent Running speed/distance, indoor fallback metres, manual native footfall accuracy, physical doorway timing and complete source-switch ownership accuracy are unsupported on the admitted public inputs. FitRec lacks GNSS accuracy and verified speed semantics. Nantes lacks independent route/step/scene truth and measured profile fields. ULISS receiver observations lack a native phone pedometer. Oxford's reference device is not independent manual footfalls, and its co-logged row clock is not native event capture time. Hervanta's static condition supports absolute false distance, not moving-workout MAPE.

The former all-Uncertain default was a functional configuration gap and is corrected with a reusable temporal rule configuration. Missing joint evidence still yields legitimate Uncertain. Development transfer is limited by the one-iPhone ADVIO rig, magnetic surroundings, sensor availability and Running motion; retained urban-outdoor false Indoor decisions need physical assessment. A host domain replay does not exercise mobile sensor quality, battery, permissions, background execution, lifecycle durability or actual cloud delivery. Synthetic outage/ownership checks establish software contracts only. Current physical summative evaluation remains unperformed, and any absence of compatible field measurements limits conclusions about the completed application.

Historical failed gates, negative nuisance results, source-fidelity gaps and restricted datasets remain archived. They do not reopen algorithm selection or impose a new all-dataset prerequisite for scoped computation, and they are not silently marked resolved by this report. Production authorization is separate and has not been granted.

## 18. Final conclusions

Aetron's research contribution is a traceable mobile application artifact combining approved activity-specific estimators, actual native pedestrian sources, explicit environment uncertainty, exclusive distance ownership and canonical persisted metrics. Published mechanisms, engineering adaptations, tested parameters and unperformed calibration are distinguished.

Formative Walking refinement retained the original uncertainty because competing changes introduced regressions at equal component coverage. The operational temporal default is development-fitted and remains distinct from device validation. Both corrected paired runs completed all 914 source views and 6,398 module attempts under the same frozen 1.2.0 contract. Dataset-balanced environment Macro F1 is 0.3369, but pooled Uncertain remains 99.8566%; CIOD and HAR-PMD retain complete abstention. Walking MAPE regresses by 2.0017 percentage points to 11.5311%. The mean and severe case losses remain unresolved accuracy limits. Software/canonical consistency and known credit custody are verified at their scoped boundaries, with unknown custody retained. These results establish a traceable implementation and exposed supporting evidence, not uniformly improved estimation or independent whole-application effectiveness.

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

13. Renaudin, V., Susi, M., & Lachapelle, G. (2012). *Step Length Estimation Using Handheld Inertial Sensors*. Sensors, 12(7), 8507–8525. [DOI](https://doi.org/10.3390/s120708507). Its Walking model form is distinguished from Aetron's retained Running fit.
14. Fukuchi, R. K., Fukuchi, C. A., & Duarte, M. (2017). *A public dataset of running biomechanics and the effects of running speed on lower extremity kinematics and kinetics*. PeerJ, 5, e3298. [DOI](https://doi.org/10.7717/peerj.3298). Retained model-development evidence is not native-phone fallback validation.


## 20. Quality-aware refinement and current computational completion

The exact thesis title remains **A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**. The artifact is a practical integrated fitness application, not an attempt to invent or universally outperform GPS algorithms. DSRM/FEDS continues through bounded formative development, software verification and one frozen supporting System Benchmark before primary naturalistic field assessment.

The fixed input-defined registry separates complete, degraded, incomplete and incompatible endpoints without dropping unfavorable data. Caramaschi Q1 remains7.1672% MAPE; Q2 changes34.5160→34.4817%, with severe undercounts retained. The published8.94% combined Kalman1D result is only partially comparable because paper/release cohorts and causal preprocessing differ. Running/fallback/mixed-route accuracy and physical source-transition latency remain unsupported publicly. Environment decision quality and coverage are both reported; abstentions and false Indoor predictions remain material limits.

Reviewed D1 fixes startup hard-speed admission, UI locks and preprocessor contamination. H1 permits precision-supported short Walking turns; one exposed recording gains18.8199m with two additional admissions. H2 broad heading removal is rejected for validation/stationary regressions. Kalman/IIR/Cycling, native models, default rule thresholds and unified ownership remain unchanged. Prior calibration results and negative transfer are reused, not restarted. The evidence does not establish an intrinsic method failure warranting owner-approved reselection under§21.

The frozen replay retains914source units/6,398historical attempts under identical scorer/methodology/dataset manifests, with0engine failures and no changed eligibility. Primary evaluation uses B01–B06 applicability and Q1–Q4 quality. Execution success is not accuracy; native-capture rows are input diagnostics, not capture-authority coverage. Source-supported terminal outputs, conditional classification coverage and scoped ledger evidence are distinguished in [the final report](FINAL_SYSTEM_BENCHMARK_QUALITY_AWARE_20261206.md) and its machine annotations.

[Software verification](SOFTWARE_VERIFICATION_QUALITY_AWARE_20261206.md), [parameter provenance](FINAL_CONFIGURATION_REGISTRY_20261206.json), [named requirement coverage](FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md) and [build preparation](QUALITY_AWARE_FIELD_BUILD_RECEIPT_20261206.json) complete the technically executable scope. Standard Flutter1,129tests pass with6existing skips; Deno201tests pass, Record32tests export14canonical cases, benchmark Python122pass and analysis has0issues. Historical missing-fixture failures remain separate. Android profile and unsigned iOS profile compile with real-location/mockfalse. Signed iOS attempts fail for missing account authentication/profiles; no installation or field measurements are claimed.

The physical protocol retains measuring-wheel routes, independent manual/video steps and observed boundary times, covering all activities, fallback, bidirectional/repeated transitions, complete mixed-route totals, stationary behavior, background/lifecycle and persistence/synchronization. Optional calibration/pilots stay separate from final sessions; any field-driven tuning requires refreezing and new summative sessions. No production gate is closed by this computational checkpoint.
