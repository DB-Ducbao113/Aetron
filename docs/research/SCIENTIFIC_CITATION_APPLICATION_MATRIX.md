# AETRON — Scientific Citation & Application Traceability Matrix

**Research direction:** Context-Aware Recursive Bayesian Estimation for Indoor and Outdoor Activity Tracking  
**Thesis:** A Mobile Fitness Tracking Application for Indoor and Outdoor Activities  
**Established:** 2026-12-01  
**Scope:** P1–P9; WP-01–16; iOS Walking / Running / Cycling.  
**Baseline of initial index:** `c866e3fb5ede72415de273ce99c16b34a0813754`.  
**Authority:** [Master Research Plan v1.1](MASTER_RESEARCH_PLAN.md), [P0 scientific audit](P0_CORE_ENGINE_SCIENTIFIC_AUDIT_20261130.md), [research execution ledger](RESEARCH_EXECUTION_STATUS.md).

## 1. Purpose / Mục đích

Maintain one consolidated index of precisely what research evidence Aetron cites, where in the original source it appears, how it is used in code and in the thesis, and what evidence verifies the application. A bibliography alone does not establish that an algorithm implements a paper.

The existing [PAPERS.md](../plans/PAPERS.md) remains the bibliography; [ALGORITHM_PROVENANCE_TABLE.md](../plans/ALGORITHM_PROVENANCE_TABLE.md) remains the algorithm/provenance overview; [P0_RESEARCH_REGISTRY](P0_RESEARCH_REGISTRY_20261130.md) remains the source/protocol/dataset inventory. This matrix adds claim-level source-to-application links and points to these records instead of duplicating their full contents.

## 2. Required traceability for every applied claim

**Source → exact source locator → scientific meaning → Aetron business purpose → implementation → benchmark → thesis citation.**

Create one stable entry per independently applied equation, parameter, model, procedure, result or empirical claim, rather than one broad entry per paper. One paper may therefore have multiple entries across WPs. For an engineering rule, record its real origin (API contract, product requirement, calibration or unsupported rule under audit); never assign it to a paper merely because the topic is similar.

| Field | Required content |
|---|---|
| Trace ID | `CT-WPxx-nnn`, stable across revisions |
| Source | Full bibliographic reference, DOI/URL, citation key used by thesis; publication version/date; access date |
| Source locator | Printed page and PDF page if different; section/subsection, equation, algorithm, table, figure or exact API symbol; author code commit/path/lines if relevant |
| Source evidence | Short original excerpt only when necessary and permitted, or a faithful paraphrase; equation with definitions, assumptions, units, original parameters |
| Claim supported | Specific scientific statement actually supported by the cited location; explicitly distinguish method, empirical result and background |
| Business application | WP, mode, scenario, input/output, reason for use |
| Implementation | Repository path, class/function, immutable Git SHA and line range; active/default/experimental/advisory/removed status; configuration and actual caller |
| Fidelity | L0 unsupported, L1 author code, L2 faithful port, L3 documented adaptation, L4 proposed method; explain any departure |
| Parameter provenance | Each constant's original value/unit, Aetron value/unit, source or calibration dataset/split and rationale; unknown is UNKNOWN |
| Benchmark | X/Y/Y′/Z1/Z2/Z3 as applicable; original protocol count and relevant result; metric and ground truth; run IDs, report/manifest/test links, tolerance and gate verdict |
| Thesis application | Actual or proposed section, claim text, citation key, supporting trace ID; label planned vs inserted |
| Verification | Source VERIFIED / PENDING / UNAVAILABLE, implementation and benchmark gates separately; reviewer/date and limitations |

Do not invent printed pages, equation numbers, quotes, citation keys or source findings. A source cited in an older report is not proof of direct inspection. If full text is inaccessible, state what was inspected and mark remaining source verification BLOCKED or PENDING. Prefer publisher versions, authoritative specifications and pinned author code. Avoid redistributing copyrighted PDF pages or large extracts; store brief necessary excerpts, own paraphrases, locators and lawful links. Use actual thesis citation keys once checked in the bibliography, not guessed keys.

## 3. Initial consolidated source index (P0-derived, not final source verification)

The following starter rows are derived from the pinned P0 audit, registry, and existing provenance table. They are **PENDING DIRECT SOURCE VERIFICATION** unless a later reviewed entry explicitly documents inspection of the original source. Locators below are pointers reported in the existing research record, not new claims of having read the complete papers. Code links refer to the P0 baseline; update to the actual candidate SHA when a WP is evaluated. Existing exposed benchmarks remain descriptive/regression/original reproduction, not protected final evaluation.

| Trace ID / WP | Source / reported locator | What is used or considered | Aetron application and implementation anchor | Evidence status / limits |
|---|---|---|---|---|
| CT-WP01-001 | [Apple CLLocation](https://developer.apple.com/documentation/corelocation/cllocation), API properties; [Core Motion](https://developer.apple.com/documentation/coremotion/cmmotionmanager); [currentCadence](https://developer.apple.com/documentation/coremotion/cmpedometerdata/currentcadence) | Sensor fields, units, validity, sampling and delivery semantics | [LocationTrackingService](../../lib/core/services/location_tracking_service.dart), [AetronStepSensorPlugin](../../ios/Runner/AetronStepSensorPlugin.swift), [raw adapter](../../lib/core/services/sensor/research_walking_step_sensor_adapter.dart). WP-01 must split by API symbol and mapping. | Source trace reported; physical iPhone timing and permissions not verified in P0. |
| CT-WP02-001 | [Zheng survey](https://doi.org/10.1145/2743025), [Li survey](https://doi.org/10.3390/electronics14234694); exact passages pending | Trajectory preprocessing background, not provenance of all sport thresholds | [Streaming preprocessor](../../lib/features/workout/domain/services/trajectory_preprocessing/streaming_trajectory_preprocessor.dart), [kinematic limits](../../lib/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart) | L3 engineering adaptation; unsupported threshold calibration remains open. |
| CT-WP02-002 | [Adhinugraha](https://doi.org/10.1002/cpe.6139); exact algorithm/section pending | Candidate convex-hull/density method | P01 experimental comparator; locate precise class in WP-02 | Existing angle/MAD prototype differs from cited method; not faithful reproduction. |
| CT-WP03-001 | [Piché](https://doi.org/10.1002/acs.2571), reported Eq. 7; Tables 1–3 for consistency-test simulations | NIS quadratic innovation statistic, not all Aetron adaptive Q/R rules | [AdaptiveGnssCorrectionEngine](../../lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart), [NIS benchmark](../../test/gnss_piche_consistency_benchmark_test.dart) | Formula parity ≤1e-10 on 20k inputs reported; simulation reproduction unresolved. Separate gate thresholds/R/Q into individual entries. |
| CT-WP04-001 | [Kalman 1960](https://doi.org/10.1115/1.3662552), recurrence; exact equations pending | Recursive state-estimation foundation | [ExtendedKalmanFilter](../../lib/features/workout/domain/services/ekf/extended_kalman_filter.dart), [GpsSmoothingService](../../lib/features/workout/domain/services/gps_smoothing_service.dart) | Kalman reference does not alone establish heading model, Jacobian or Q/R/P provenance; raw RMSE lower on three P0 cohorts. |
| CT-WP04-002 | [Yang–He–Xu IGG-III](https://doi.org/10.1007/s001900000157), [Mohamed–Schwarz IAE](https://doi.org/10.1007/s001900050236); specific weight and adaptation equations pending | Robust weighting and covariance adaptation candidates | Experimental Cartesian estimator, [UnifiedBayesianEstimator](../../lib/features/workout/domain/services/estimation/unified_bayesian_estimator.dart) | Research paths, not proven active live default; original satellite/INS protocols blocked. Split IGG-III and IAE into separate equation entries at WP-03/04. |
| CT-WP05-001 | [Salvi 2020](https://doi.org/10.2196/13756), [Ogris](https://doi.org/10.1515/cdbme-2022-1057), [Outdoor 6MWT 2024](https://doi.org/10.3390/s24082632); original protocol locators pending | Reference-distance evaluation and candidate distance methods | [Record providers](../../lib/features/workout/presentation/screens/record/record_providers.dart), [distance replay](../../tooling/benchmark/gps_saved_distance_replay_test.dart) | Candidate/comparator and methodology, not evidence that all current accepted-edge rules come from these papers. |
| CT-WP06-001 | [Fritsch–Carlson](https://doi.org/10.1137/0717021), reported §4 / Fig. 4d | Monotone cubic interpolation S2 | [FritschCarlsonSpline](../../lib/features/workout/domain/services/trajectory_reconstruction/fritsch_carlson_spline.dart), [paper benchmark](../../test/fritsch_carlson_paper_benchmark_test.dart) | Numerical example parity reported; display only; gap eligibility is Aetron policy, not automatically from the paper. |
| CT-WP07-001 | [Straczkiewicz / Forest Oak](https://doi.org/10.2196/47646), CWT method, original protocols/sections pending | Walking step recognition | [ForestOakStepDetector](../../lib/core/services/sensor/forest_oak_step_detector.dart), [walking adapter](../../lib/core/services/sensor/research_walking_step_sensor_adapter.dart) | 504/509 exact parity reported; 10 s streaming behavior and original PedEval cohort unresolved. Record source-code reference and original method separately. |
| CT-WP07-002 | [Salvi Oxford](https://doi.org/10.1109/EMBC.2018.8513319), [Java author code](https://github.com/Oxford-step-counter/Java-Step-Counter/tree/dfd079a2678c8d29adbba08de840367f4d4fcd41) | Walking step baseline | Step adapter / comparator; actual class and call sites to pin in WP-07 | Historical comparator; not current walking default. |
| CT-WP08-001 | [Xu 2022](https://doi.org/10.3390/rs14122926), reported §§2–3 / Table 5 | FIR, frequency identification, adaptive peak detection | [XuRunningStepDetector](../../lib/core/services/sensor/xu_running_step_detector.dart), [published benchmark](../../test/xu_published_step_benchmark_test.dart) | L3 streaming adaptation; paper 98.35%, current 86.24% free-hand under reported labels; offline reconstruction also differs. Stationary regression fails. |
| CT-WP09-001 | ShakeUnlock and HAPT sources in [registry](P0_RESEARCH_REGISTRY_20261130.md); DePedo candidate not verified | False-motion evaluation; not a validated suppression algorithm | [Shake replay](../../tooling/benchmark/shake_step_detectors_test.dart), Oak/Xu; [tracker](../../lib/features/workout/domain/services/workout_tracking_engine.dart) | Exposed negative cases; false steps remain. WP-09 must cite dataset protocols and any selected scientific method separately. |
| CT-WP10-001 | [Renaudin](https://doi.org/10.3390/s120708507), reported Eq. 11 spectral method | Cadence reference candidate | [CadenceCalculatorService](../../lib/core/services/cadence_calculator_service.dart), [ULISS benchmark](../../test/renaudin_uliss_benchmark_test.dart) | Historical spectral comparator, not proof current live Oak/OS/window cadence implements Eq. 11. |
| CT-WP11-001 | [Renaudin](https://doi.org/10.3390/s120708507), reported Eq. 8 | Step-length model shape | [Walking length](../../lib/features/workout/domain/services/research_walking_step_length.dart), [running length](../../lib/features/workout/domain/services/research_running_step_length.dart) | L3 refitted coefficients; provenance per coefficient, fit split and total-distance evidence required. |
| CT-WP12-001 | [Spang](https://doi.org/10.5194/isprs-archives-XLVIII-4-W1-2022-435-2022), [Zheng](https://doi.org/10.1145/1526709.1526816), [IMM](https://doi.org/10.1109/9.1299); precise procedures pending | Stop/move reference and comparator candidates | [Record ticker and watchdog](../../lib/features/workout/presentation/screens/record/record_providers.dart), [STAGA benchmark](../../test/staga_published_stop_benchmark_test.dart) | Offline/causal comparator protocols differ; 3 s/8 s live rules are Aetron policy, not justified by those F1 values. |
| CT-WP13-001 | [DeepIOD](https://doi.org/10.3390/s24165125), [MagIO](https://doi.org/10.3390/mi9100534), [CAP-ALSTM](https://doi.org/10.1109/JIOT.2022.3190555), [Zhu](https://doi.org/10.3390/s19040786); specific features/architectures pending | IOD methods and candidates | [iOS classifier](../../lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart), [composite](../../lib/features/iod/domain/services/iod_composite_classifier.dart) | iOS profile is an adaptation, advisory; CAP-ALSTM is experimental; no claim of exact original model. |
| CT-WP14-001 | [Rehman GNSS/PDR](https://doi.org/10.1134/S2075108720020054), Renaudin and Bayesian references; exact source locators pending | PDR/fusion candidate and outage evaluation | [Unified estimator](../../lib/features/workout/domain/services/estimation/unified_bayesian_estimator.dart), [Record environment controller](../../lib/features/workout/presentation/screens/record/workout_environment_controller.dart), [ULISS outage benchmark](../../test/uliss_pdr_outage_benchmark_test.dart) | Component replay only; switching/step accounting is Aetron engineering policy. |
| CT-WP15-001 | [Adult Compendium 2024](https://doi.org/10.1016/j.jshs.2023.10.010), exact activity codes and lookup rows to record | MET reference values | [WorkoutMetricsCalculator](../../lib/features/workout/domain/services/workout_metrics_calculator.dart), [UserProfile](../../lib/features/profile/domain/entities/user_profile.dart) | 35 code / 38 checks reported; kcal estimate, not physiological validation. Distinguish table source from calorie formula source and active/gross time policy. |
| CT-WP16-001 | [Google Encoded Polyline specification](https://developers.google.com/maps/documentation/utilities/polylinealgorithm), encoding steps/example | Route serialization | [PolylineCompressionService](../../lib/features/workout/domain/services/polyline_compression_service.dart) | Precision 6 reference parity reported; precision policy separate from accuracy claims. |
| CT-WP16-002 | Aetron result contract (not a paper) | Recorded-distance ownership, persistence and audit/Verified | [WorkoutSessionFinalizer](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart), [deterministic worker](../../backend/supabase/functions/deterministic-finalize-worker/index.ts) | 24/24 distance preservation reported, not ground-truth accuracy; calibration of Verified remains open. |

Index rows are intentionally coarse starter pointers. Expand grouped sources into individual evidence entries before G02/G03 approval. The table does not claim that the complete paper corpus has been inspected or that all cited methods are active. Verify actual paths and source locators at the reviewed commit.

## 4. Detailed evidence entry template

```markdown
### CT-WPxx-nnn — [specific claim/equation/parameter]
- Source ID / full citation / DOI / official URL / version / access date:
- Citation key in actual thesis bibliography (or PENDING):
- Original locator: printed p. __ / PDF p. __ / § __ / Eq. __ / Table __ / Fig. __ / API symbol __:
- Source excerpt (short, only if required) or faithful paraphrase:
- Mathematical expression / variable meaning / units / original values:
- Source assumptions and limits:
- Claim supported (one specific statement):
- Business application: WP, modes, input/output:
- Aetron implementation: immutable SHA, path, class/function, line range, caller, flags:
- Applied status: active / advisory / experimental / candidate / removed:
- Fidelity and differences: L0–L4, exact source vs adaptation:
- Parameter provenance (original → Aetron / calibration split / rationale):
- Y published protocol and result:
- Y' reference implementation / version / result:
- Z1 component / Z2 actual runtime / Z3 independent evaluation:
- Metrics, tolerance, run manifest, test/report links:
- Thesis section and precise claim/citation (PLANNED or INSERTED):
- Source verification / evidence gates / reviewer / date / limitations:
```

Example of the distinction: use Piché Eq. 7 as a reported locator for NIS, but do not cite that equation as support for Aetron's turn-rate thresholds or covariance inflation constants without direct evidence. Cite Fritsch–Carlson for interpolation and document the app's gap-duration policy separately.

## 5. Thesis use and supervision

| Thesis section | Appropriate citations |
|---|---|
| Literature Review | Prior methods, original findings and limitations; never imply every reviewed paper was adopted |
| Methodology | Selected equations, models, datasets and benchmark procedures; adaptations clearly labeled |
| System Design | Actual implemented components, source-aware design decisions, engineering contracts |
| Evaluation | Original results Y, reference replay Y′, Aetron Z1/Z2/Z3 on explicitly identified protocols, failures and uncertainty |
| Limitations | Missing artifacts, unresolved reproduction, exposed datasets, device and population scope |

At each WP submission, add or revise this matrix and link the specific trace IDs in the paper card and review packet. Review G02/G03 for original source locations and accurate attribution, G04 for metric/protocol citations, G05/G06 for claims against actual evidence, G08 for runtime call sites, G09 for final thesis linkage. Missing direct source or exact provenance is a blocker for the corresponding scientific claim, not permission to invent it. Keep a historical record when methods are replaced or rejected.

For P1 / WP-01, start by completing CT-WP01-001 as separate entries for each used Apple API property, validity rule, timebase and unit conversion, and each paper's input requirement. No additional field campaign is required. This is an added documentation deliverable within existing gates; no change to the Master Plan scope or already accepted P0 verdict.

The supervisor reviews the matrix alongside the ledger at each checkpoint. This file does not enable automated background monitoring.
