# Functional Requirement and Performance Coverage Matrix

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**.

Named requirements below distinguish software contracts from unperformed physical application assessment. A passing test is not distance accuracy. Evidence commands/counts are in `quality_aware_refinement_verification_20261206.json`; public endpoint counts are in the frozen Quality-Aware report. No NOT_SUPPORTED/NOT_TESTED item is a success.

| Group | Verified applicable / total applicable requirements |
|---|---|
| B01 | 5 / 6 |
| B02 | 4 / 5 |
| B03 | 3 / 4 |
| B04 | 4 / 5 |
| B05 | 3 / 4 |
| B06 | 5 / 8 |

Overall named requirement verification: 24/32. This is a traceability denominator, not system measurement accuracy.

| ID | Group | Requirement | Evidence kind | Status / evidence |
|---|---|---|---|---|
| FR-01 | B01 | Route Walking/Running/Cycling to selected processors | SOFTWARE_VERIFICATION | VERIFIED: final_selected_outdoor_filters_test.dart |
| FR-02 | B01 | Kalman/IIR/Haversine numerical and causal timing contracts | SOFTWARE_VERIFICATION | VERIFIED: caramaschi_walking_kalman_test.dart; running_speed_iir_test.dart; adaptive_haversine_parity_test.dart |
| FR-03 | B01 | Reject unsafe startup/recovery and recover without preprocessor poisoning | SOFTWARE_VERIFICATION | VERIFIED: quality_aware_gps_admission_test.dart; wp12_record_causal_replay_test.dart |
| FR-04 | B01 | Do not credit missing GPS gaps; recover with fresh anchors | SOFTWARE_VERIFICATION | VERIFIED: gps_raw_signal_continuity_test.dart; adaptive_gps_recovery_quality_test.dart |
| FR-05 | B01 | Retain precise Walking turn while preserving noisy/Cycling rejection | SOFTWARE_VERIFICATION | VERIFIED: quality_aware_gps_admission_test.dart; wp12_record_causal_replay_test.dart |
| FR-06 | B02 | Walking and Running share native fallback, prefer actual iOS metres | SOFTWARE_VERIFICATION | VERIFIED: adaptive_distance_accounting_test.dart; adaptive_native_selection_test.dart |
| FR-07 | B02 | Native resets, delayed batches and capture bounds do not fabricate distance | SOFTWARE_VERIFICATION | VERIFIED: adaptive_native_distance_test.dart; adaptive_distance_accounting_test.dart |
| FR-08 | B02 | Missing native metres/profile/cadence stays unavailable when scale unsupported | SOFTWARE_VERIFICATION | VERIFIED: wp12_record_causal_replay_test.dart; pratama_walking_step_length_test.dart |
| FR-09 | B02 | Default step models retain measured-input/provenance bounds | SOFTWARE_VERIFICATION | VERIFIED: pratama_walking_step_length_test.dart; adaptive_android_step_calibration_test.dart |
| FR-10 | B03 | Operational default classifies both scenes using observed corroboration | SOFTWARE_VERIFICATION | VERIFIED: adaptive_default_environment_test.dart |
| FR-11 | B03 | Missing/conflicting signals abstain; GPS loss alone is not Indoor | SOFTWARE_VERIFICATION | VERIFIED: adaptive_default_environment_test.dart; adaptive_temporal_environment_test.dart |
| FR-12 | B03 | Use temporal variance, timestamps/freshness and real configuration | SOFTWARE_VERIFICATION | VERIFIED: adaptive_temporal_environment_test.dart; wp12_record_causal_replay_test.dart |
| FR-13 | B04 | Fresh suitable GPS remains primary in Uncertain and strong indoor reception | SOFTWARE_VERIFICATION | VERIFIED: adaptive_source_arbiter_test.dart |
| FR-14 | B04 | Weak outdoor GPS can use fallback without changing physical scene | SOFTWARE_VERIFICATION | VERIFIED: adaptive_source_arbiter_test.dart; wp12_record_causal_replay_test.dart |
| FR-15 | B04 | Hysteresis requires new recovery captures and prevents timestamp recycling | SOFTWARE_VERIFICATION | VERIFIED: adaptive_source_arbiter_test.dart |
| FR-16 | B04 | Repeated transitions preserve interval ownership and distance continuity | SOFTWARE_VERIFICATION | VERIFIED: adaptive_distance_ledger_test.dart; wp12_record_causal_replay_test.dart |
| FR-17 | B05 | Only one native/GPS source owns each captured interval | SOFTWARE_VERIFICATION | VERIFIED: adaptive_distance_ledger_test.dart; adaptive_canonical_integration_test.dart |
| FR-18 | B05 | Unified live/final/canonical metrics preserve source totals | SOFTWARE_VERIFICATION | VERIFIED: wp12_record_causal_replay_test.dart; adaptive_canonical_test.ts (14 fresh exports) |
| FR-19 | B05 | Cycling never starts pedestrian distance or classifier authority | SOFTWARE_VERIFICATION | VERIFIED: adaptive_native_selection_test.dart; workout_recording_architecture_test.dart |
| FR-20 | B06 | No negative/nonfinite/duplicate credit or unauthorized ownership | SOFTWARE_VERIFICATION | VERIFIED: adaptive_distance_ledger_test.dart; adaptive_canonical_test.ts |
| FR-21 | B06 | Pause/resume and delayed delivery cannot bridge inactive spans | SOFTWARE_VERIFICATION | VERIFIED: adaptive_distance_accounting_test.dart; step_tracking_lifecycle_validation_test.dart |
| FR-22 | B06 | Record-to-Isar-to-worker support and totals remain canonical | SOFTWARE_VERIFICATION | VERIFIED: adaptive_canonical_integration_test.dart; wp16_g04_persistence_sync_test.dart; adaptive_canonical_test.ts |
| FR-23 | B06 | Local durability and upload lifecycle contracts are checked | SOFTWARE_VERIFICATION | VERIFIED: recording_durability_test.dart; raw_tracking_upload_lifecycle_test.dart |
| FR-24 | B06 | Observed-field/reference importer rejects custody, scope and interval contradictions | SOFTWARE_VERIFICATION | VERIFIED: test_observed_field.py; test_field_evaluation.py; test_app_validation_eval.py |
| FR-25 | B01 | Wheel-referenced actual Outdoor Walking/Running/Cycling accuracy | PHYSICAL_APPLICATION | NOT_TESTED: ADAPTIVE_FIELD_EVALUATION.md; no measurements supplied |
| FR-26 | B02 | Actual Android/iOS native counts, distance availability and fallback accuracy | PHYSICAL_APPLICATION | NOT_TESTED: ADAPTIVE_FIELD_EVALUATION.md; no measurements supplied |
| FR-27 | B03 | Independent physical environment labels, coverage and classifier accuracy | PHYSICAL_APPLICATION | NOT_TESTED: ADAPTIVE_FIELD_EVALUATION.md; no measurements supplied |
| FR-28 | B04 | Timed real indoor/outdoor transitions, misses/repeats/recovery | PHYSICAL_APPLICATION | NOT_TESTED: ADAPTIVE_FIELD_EVALUATION.md; no measurements supplied |
| FR-29 | B05 | Complete mixed-route wheel distance and actual source continuity | PHYSICAL_APPLICATION | NOT_TESTED: ADAPTIVE_FIELD_EVALUATION.md; no measurements supplied |
| FR-30 | B06 | Stationary actual device false distance/steps | PHYSICAL_APPLICATION | NOT_TESTED: ADAPTIVE_FIELD_EVALUATION.md; no measurements supplied |
| FR-31 | B06 | Background/permissions/screen lock/lifecycle continuity on both devices | PHYSICAL_APPLICATION | NOT_TESTED: ADAPTIVE_FIELD_EVALUATION.md; no measurements supplied |
| FR-32 | B06 | Actual offline reconnect, persistence and remote synchronization | PHYSICAL_APPLICATION | NOT_TESTED: ADAPTIVE_FIELD_EVALUATION.md; no measurements supplied |

Public performance coverage uses endpoint-specific applicability/reference/output denominators in the Quality-Aware report. GPS-only, pedometer-only, quality-only switching and full adaptive accuracy comparisons are NOT_SUPPORTED on the present mixed-route data: Nantes lacks independent route truth and a supported fallback scale. Synthetic source/configuration tests verify behavior only. Historical PRE-proxy comparisons retain their original scorer and are not relabeled as a new direct comparison.

Target attainment is NOT_DECLARED for empirical accuracy without a compatible scientific target; met/not-met counts remain null. The 5/10/15/20% APE bands are descriptive distributions. Hard ownership/canonical software invariants are requirements, separately verified. No weighted system score or accuracy acceptance is inferred.
