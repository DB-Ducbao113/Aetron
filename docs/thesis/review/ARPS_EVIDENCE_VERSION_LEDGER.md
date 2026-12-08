# Aetron thesis: revision and claim-evidence register

Inspection date: 2026-12-08. Thesis worktree `report/arps-rewrite` starts from verified historical thesis commit `c6ab91432a7cf87a700b4b8790e3b1df5d1fcb52`. This register belongs to document review and is not part of the academic narrative.

| ID | Thesis claim and scope | Source identity | Status | Limitations |
|---|---|---|---|---|
| E01 | Unified architecture includes distinct activity, environment and selected-distance states | Product worktree `integration/final-system-rc` at `6d0013ec1a354536eff391e007fd0d16659db510`; `lib/features/workout/domain/services/workout_tracking_engine.dart`, `adaptive/adaptive_source_arbiter.dart`, `adaptive/adaptive_distance_ledger.dart` | IMPLEMENTED | Full active Record caller tracing and physical observation remain pending for this review |
| E02 | Historical benchmark represents its specified scoring contract | Frozen runtime `3cbc33331e02c2c84625c2c75f2353250857e62f`; `docs/research/FINAL_ENGINE_FREEZE.json` and archived System Benchmark artifacts | HISTORICAL | Do not transfer scores to `6d0013ec` or the December P02 candidate; evidence verification currently BLOCKED by missing separate-branch artifact |
| E03 | November Walking P01/P02 comparison found 1.336400% adjacent matched path-distance error | `tooling/verification/app_validation/P02_BEARING_LEDGER_REFINEMENT.md` at product integration snapshot; referenced historical report `2469d381` | REPORTED_ONLY | Walking component replay, exposed inputs, not whole-workout MAPE; position RMSE differs; cycling comparison unfavorable |
| E04 | December P02 candidate restores four-state EKF, coordinate-bearing P02 and ledger integration | Candidate identifier `aekf_4state_p02_bearing_ledger_v1`, research revision `8a22c0f75a9e3942f2ff40132816bae312803d37` | IMPLEMENTED | Candidate-specific code verification on revised research worktree needed; branch has later local changes, so a filename is not proof of active selection |
| E05 | December P02 candidate passed Flutter tests, physical evaluation and backend parity | P02 refinement note, verification gate | NOT_TESTED | The inspected note explicitly says these checks had not run. Later evidence was not established in this review |
| E06 | Indoor/outdoor final physical distance, steps and transition accuracy | `docs/thesis/THESIS_PENDING_RESULTS_REGISTER.md`, field protocol | NOT_TESTED | No physical wheel reference, independent manually counted steps, timed event labels or withheld final session receipt accepted |
| E07 | Historical pre-thesis 800 m/820 m observation yielded 2.5% absolute percentage error for one trial | Uploaded 2026 pre-thesis report, chapter 4, pages 42--43 | HISTORICAL | Google Maps reference, one observation, no surveyed independent physical path reference; not evidence for the current runtime |
| E08 | Historical pre-thesis 100-step trials reported five counts 93, 103, 99, 100, 96 | Uploaded pre-thesis report, chapter 4, page 45 | HISTORICAL | Five small manual trials, unknown current code identity; not a measured error for December integration |
| E09 | Historical pre-thesis comparing six apps reports 0.52 km for Aetron | Uploaded pre-thesis report, chapter 4, pages 41--42 | HISTORICAL | Other phone apps are peer comparators, not independently surveyed reference truth |
| E10 | LaTeX document compiles without broken references or overfull boxes | `tectonic -X compile main.tex --outdir build --keep-logs --keep-intermediates`, `tools/validate_document.py` | TEST_SUPPORTED | Does not establish 100% page-by-page visual QA or scientific validity |

## Revision interpretation

`main` at `067b3591` is production reference. `research/final-refinement` remote at `8a22c0f7` is a research candidate; its local worktree contained later commits and extensive uncommitted owner changes during inspection. `integration/final-system-rc` at `6d0013ec` is a separate product implementation. The current manuscript retains experimental results from `3cbc3333` only with their historical identity. None of these revisions can silently substitute for another.

## Outstanding mandatory evidence

Run revision-pinned source and configuration comparisons against each executable candidate. Verify `FINAL_ENGINE_FREEZE.json`, scorer version and original sealed artifacts without changing them. Collect independent physical distances, native footfall counts, environmental labels, explicit device/build IDs and synchronized capture timestamps. Record missing observation intervals and unfavorable performance. A final claim of physical accuracy or readiness remains unsupported.

## Chapter 3 implementation checkpoint

All implementation entries below refer to immutable commit `b30d0fa25dca7acccea006f5f3394b327b102c78` (26 commits ahead of remote candidate `8a22c0f7`). Uncommitted product changes are excluded. RUNTIME_ACTIVE denotes a traced default source path, not execution on a device.

| Claim | Section | Source and caller | Status / boundary |
|---|---|---|---|
| C3-01 | 3.1–3.3 | `lib/main.dart:main`, `lib/app/app.dart:MyApp`, `record_providers.dart:workoutSessionProvider,startWorkout` | RUNTIME_ACTIVE; requirements are design objectives, not test receipts |
| C3-02 | 3.4 | `record_providers.dart:startWorkout,_onPosition`, `lib/core/constants/debug_config.dart`, `data/local/schema/local_gps_point.dart:LocalGPSPoint` | RUNTIME_ACTIVE; nullable metadata, streaming default, additional quality gate debug opt-in |
| C3-03 | 3.5 | `gps_smoothing_service.dart:forActivity,_smoothPointEkf`, `ekf/extended_kalman_filter.dart:_predict,_updateMeasurement,_updateCovariance`, `gnss_correction/adaptive_gnss_correction_engine.dart:correctMeasurement`, Record smoothing caller | RUNTIME_ACTIVE by default; historical comparator flag separate; rejected update resets filter, so consecutive-outlier component recovery is not assumed active end-to-end |
| C3-04 | 3.6 | `android/app/src/main/kotlin/com/aetron/app/StepSensorHandler.kt`, `ios/Runner/AetronStepSensorPlugin.swift`, `workout_motion_accounting.dart:NativeStepDistanceAuthority.accept`, `research_running_step_length.dart:estimateMeters`, `step_motion_gate.dart:validateInterval`, `record_providers.dart:experimentalMotionPolicyProvider` | RUNTIME_ACTIVE ordinary path; experimental pending policy opt-in; uncertain credit may be unsupported; physical anti-shake effectiveness UNVERIFIED |
| C3-05 | 3.7 | `lib/core/services/environment_detector.dart:RuleBasedEnvironmentClassifier`, `lib/features/iod/domain/services/temporal_environment_classifier.dart:update`, Record rule-based session and environment callback | RUNTIME_ACTIVE; thresholds exposed-development, physical classification not verified |
| C3-06 | 3.8–3.9 | `adaptive/adaptive_source_arbiter.dart:resolve,observeGps`, `adaptive/adaptive_distance_ledger.dart:credit,rejectThrough,supportsGpsMovement`, `record_providers.dart:_reconcileDistanceSource` and GPS/native credit callers | RUNTIME_ACTIVE; credited and supported duration distinct; no independent distance truth |
| C3-07 | 3.10 | `record_providers.dart:startWorkout,pauseWorkout,resumeWorkout,stopWorkout,_recoverGpsStream,_persistCheckpoint`, `workout_session_finalizer.dart:finalize` | RUNTIME_ACTIVE; local terminal persistence before Finished; installed-device recovery UNVERIFIED |
| C3-08 | 3.11 | `data/local/local_db.dart:saveSession`, `data/repositories/workout_repository_impl.dart:_uploadPendingWorkouts` | RUNTIME_ACTIVE; account and snapshot guards; no hosted synchronization test run here |
| C3-09 | 3.12 | `backend/supabase/functions/deterministic-finalize-worker/index.ts` calls `adaptive_canonical_contract.ts:validateAdaptiveCanonical` | IMPLEMENTED and caller traced; deployment and physical authenticity UNVERIFIED |
| C3-10 | 3.13 | `main_shell.dart` screen roster; `tracking_map_widget.dart` calls `sanitizeRouteForDisplay`; `workout_route_recap_components.dart` calls `refineRouteForSavedDisplay` | IMPLEMENTED; visual geometry separate from distance; no usability assessment |

Historical evidence recovery supersedes the missing-artifact blocker in E02: the revision-aware checker exited 0, with actual receipt in `review/evidence_validation.json` (68 source entries, 363 historical frozen runtime files, six historical tables plus quality-aware table, 44 internal links, 914 quality-aware source units). No benchmark was rerun. Current P02 physical accuracy remains NOT_TESTED.

## Chapter 2 literature checkpoint

The theory chapter is aligned with the Chapter 3 implementation reference b30d0fa25dca7acccea006f5f3394b327b102c78. The factory default and comparator flag were rechecked at that revision. No new runtime or accuracy test was executed.

| Claim | Section | Source and inspection scope | Boundary |
|---|---|---|---|
| L2-01 | 2.1 | Germini et al. (2022), JMIR, https://doi.org/10.2196/30791; journal page and review objective | LITERATURE_SUPPORTED; wrist wearables, not Aetron smartphone validation |
| L2-02 | 2.2 | Android Location API, https://developer.android.com/reference/android/location/Location; horizontal accuracy definition | LITERATURE_SUPPORTED; radial Gaussian conversion is a conditional mathematical derivation |
| L2-03 | 2.3 | Ranacher et al., https://doi.org/10.1080/13658816.2015.1086924; publisher text and abstract | LITERATURE_SUPPORTED; distance bias depends on error correlation and interpolation assumptions |
| L2-04 | 2.4 | Kalman (1960), https://doi.org/10.1115/1.3662552 (publisher abstract); Bar-Shalom et al., https://doi.org/10.1002/0471221279 (publisher metadata); Piché (2016), https://doi.org/10.1002/acs.2571 (abstract) | LITERATURE_SUPPORTED general estimation principles; equations are standard derivations, not a claim of full-text verification of these three works |
| L2-05 | 2.4.4 | Caramaschi https://doi.org/10.3390/s24082632 (methods/discussion); Biernacki https://doi.org/10.3390/s23052678 (methods/reference); Lißner and Huber https://doi.org/10.1186/s12544-020-00462-2 (methods/author section) | LITERATURE_SUPPORTED; recording-type dependence, post-processing and Gaussian window respectively; no transferable ranking |
| L2-06 | 2.5 | Android Sensor API https://developer.android.com/reference/android/hardware/Sensor; Apple https://developer.apple.com/documentation/coremotion/cmpedometerdata and /distance | LITERATURE_SUPPORTED platform semantics only |
| L2-07 | 2.5 | Pratama https://doi.org/10.1109/ICSEngT.2012.6339316 (indexed author manuscript excerpt; full source not confirmed); Renaudin https://doi.org/10.3390/s120708507 (methods/results); Fukuchi https://doi.org/10.7717/peerj.3298 (abstract and institutional dataset description) | LITERATURE_SUPPORTED within inspected scope; Pratama numerical coefficients remain pending direct original-source verification; running fit is project adaptation |
| L2-08 | 2.5 | Khedr and El-Sheimy https://doi.org/10.3390/s17112573 (publisher and PMC text) | LITERATURE_SUPPORTED step-detection context; not evidence of native-count gate accuracy |
| L2-09 | 2.6–2.7 | Zhou et al. https://doi.org/10.1145/2426656.2426668 (institutional abstract/metadata); Mansour and Chen https://doi.org/10.3390/rs14205263 (publisher evaluation section) | LITERATURE_SUPPORTED; SUNS already addresses context-driven positioning selection; semi-indoor is not equivalent to Uncertain |
| L2-10 | 2.8–2.9 | Chapter 3 implementation ledger and bounded narrative synthesis | Engineering rationale; no exhaustive systematic search or novelty claim |

Bibliographic corrections: Nasser El-Sheimy spelling and Wiley book DOI. Chapter 2 review is a targeted narrative literature review; full-text and metadata verification of the entire bibliography, including the original Pratama coefficient derivation, remain open. Historical result identities are unchanged.

## Chapter 1 methodology checkpoint

- Peffers, Tuunanen, Rothenberger and Chatterjee, JMIS 24(3), 45–77 (2007), DOI 10.2753/MIS0742-1222240302: original journal abstract and issue metadata at https://www.jmis-web.org/articles/765 and publisher abstract. Six process activities verified; no claim of complete full-text review.
- Hevner, March, Park and Ram (2004), MIS Quarterly 28(1), DOI 10.2307/25148625: publisher and AIS record consulted; design-science artifact framing. Publisher pagination 75–106 differs from some indexed records (75–105); existing entry retained without adding disputed pagination.
- Venable, Pries-Heje and Baskerville, EJIS 25(1), 77–89 (2016), DOI 10.1057/ejis.2014.36: publisher framework section and abstract at https://link.springer.com/article/10.1057/ejis.2014.36 and https://www.tandfonline.com/doi/full/10.1057/ejis.2014.36. Both evaluation dimensions verified. Aetron's episode allocation is a study-specific application, not a claim of independent final validation.
- Original six objectives and five questions from the preceding manuscript preserved by semantic mapping in THESIS_CLAIM_TRACEABILITY_MATRIX.md. Institutional approval beyond the existing manuscript was not independently established.
- Current implementation reference remains b30d0fa25dca7acccea006f5f3394b327b102c78. No new empirical result, benchmark rerun or product change. RQ5 remains unresolved.

## Chapter 4 experimental checkpoint

| Evidence | Identity and source | Status and limitation |
|---|---|---|
| November Walking component replay | 2469d381c3d90a6abf2d39943bb18b456661cdcf:docs/research/P01_P02_ACTIVE_RUNTIME_20261118.md | REPORTED_ONLY; all five table rows transcribed from report; 2694 RTK matches, 2574 accepted fixes, 5 routes x 2 devices. Named manifest absent at that revision; metric is adjacent matched path error, not MAPE |
| November Cycling comparator | b30d0fa2:tooling/verification/app_validation/P02_BEARING_LEDGER_REFINEMENT.md | REPORTED_ONLY; 13.412 vs 15.180 percent on limited common mask |
| Corrected December and quality-aware results | c41b8401 / 9c7800d2 and 6995939e / 3cbc3333; original evidence manifests and six historical tables plus quality-aware table | HISTORICAL, checksum and numerical verification via release build; no new experiments |
| Current P02 limitations | Chapter 3 ledger at b30d0fa2 | RUNTIME_ACTIVE source observations; recovery, covariance calibration, uncertain motion credit and physical/hosted effectiveness not newly measured |
| Field evaluation | b30d0fa2:docs/defense/PHYSICAL_FIELD_EVALUATION_CHECKLIST.md and reserved docs/thesis/tables/physical_field_results.tex | NOT_TESTED; no completed field result found in these sources; RQ5 unresolved |

The Chapter 4 narrative retains RQ1–RQ5 and six objectives; no benchmark rerun or application edit. The evidence guard's existing fallback-row label was restored in Chapter 2, rather than weakening the guard. Original numerical tables unchanged except the quality-aware caption clarifies historical identity.

## Chapter 5 and Abstract checkpoint

Conclusion claims were reconciled against Chapters 1–4: RQ1–RQ3 partially supported, RQ4 answered within historical scope, RQ5 unresolved. The abstract reports the corrected December benchmark only for its historical configuration. Current P02 at b30d0fa2 remains separate from those results. No new test execution, field measurements or literature claims were introduced. No institutional abstract word limit was located in the inspected thesis guidance; the owner-provided 200–300 word target was applied. The full manuscript is retained before global editorial condensation.

## Global editorial condensation — 8 December 2026

Baseline e4ab308a (84 pages); active manuscript 56 pages, four appendices. No new empirical results. The original seven numerical table bodies, full captions, digests, runtime identities, evidence checker and institutional template remain unchanged. Full former appendices A–J remain recoverable from e4ab308a. Current Appendix A consolidates parameter provenance, B the dataset registry and sensitivity table, C the field protocol, D research traceability and reproducibility.

Pratama, Widyawan and Hidayat (2012), DOI 10.1109/ICSEngT.2012.6339316: accessible author manuscript, Eq. (3), explicitly specifies step_size = height × k, k = 0.415 for males and 0.413 for females. Study uses 15 participants (8 male, 7 female), normal indoor hallway walking over 10, 20 and 30 m; dynamic methods yielded smaller errors. Direct publication attribution is verified; original population derivation and transfer to Aetron are not. This supersedes the earlier unresolved direct attribution, not the empirical suitability limitation.

Publisher dataset records rechecked: Caramaschi Dryad 10.5061/dryad.n2z34tn5q; CIOD Cambridge 10.17863/CAM.82668; ADVIO Zenodo 10.5281/zenodo.1476931; Hervanta 10.5281/zenodo.8340005; TU Wien Cycling 10.48436/0g1we-dm372. These identify source datasets, not independent verification of Aetron's admitted subsets or all measurement endpoints. Appendix B cites the existing entries. Full primary-source verification of all 53 cited works is not claimed.

Current b30d0fa2 remains distinct from 9c7800d2 and 3cbc3333. November component outcomes remain reported-only. Final physical evaluation and RQ5 remain NOT_TESTED/unanswered. All 56 final PDF pages were visually accepted at readable scale by individual inspection or exact pixel identity to an individually reviewed page; independent examiner review remains open.

## Academic terminology revision

The manuscript replaces project-internal labels with descriptive scientific names: P01 = streaming kinematic trajectory preprocessing; P02 = innovation-based adaptive GNSS correction within the four-state extended Kalman filter. The full implementation identifier remains `aekf_4state_p02_bearing_ledger_v1` at b30d0fa2. Historical D1/H1/H2 denote the pre-initialization speed guard, bounded short-turn reversal rule and rejected removal of the Walking heading gate. Q1/Q2/Q3/Q4 are complete/degraded/missing required measurement channel/incompatible reference or scope. The evidence checker retains original category IDs and exact numerical assertions; only the four visible quality row labels are expanded.

The internal November report's exact archival title is `P01/P02 Active Runtime Alignment` (2469d381, 18 November 2026). Its bibliography entry uses an explicitly marked descriptive title to avoid presenting project codes as scientific algorithm names; the archival URL, author, date and evidence scope are unchanged. The December calibration log uses its actual heading, `Iterative Refinement and Parameter Calibration Log` (3cbc3333). These names are descriptive engineering terminology, not new published algorithms.

## Field-oriented evaluation revision
Historical tables have moved into Appendix B without any change to the seven table files, evidence resolver, snapshot manifests or original checks. Chapter 3 excerpts and schema diagrams are based on b30d0fa2. Independent analytical reference cases are reproduced by tools/field_math_reference.py; their execution is not a Dart comparison. Final actual Record-build verification and field measurement remain outstanding.

## Equation-to-code checkpoint
New deterministic host component evidence: b30d0fa2, Flutter 3.47.1, Dart 3.13.1, 11 passing cases, numeric tolerance 1e-8. Recorded outputs and test-harness hash in field_math_dart_validation.json. This does not change historical benchmark evidence or establish performance on the final recording build.

## Source taxonomy and deployed database correction
Internal records moved without altering the original revision/path roster. The bibliography and project evidence register are now distinct. The deployed catalog is a read-only metadata snapshot; no user rows, credentials or DDL. Existing mathematical test receipts and historical benchmark assertions remain unchanged.
