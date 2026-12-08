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
