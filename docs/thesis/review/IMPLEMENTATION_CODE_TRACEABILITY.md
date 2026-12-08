# Equation-to-code source traceability

Implementation revision: `b30d0fa25dca7acccea006f5f3394b327b102c78`. All listings are contiguous excerpts, dedented only; no production source file is copied into the thesis tree. The live research worktree contains uncommitted changes and is not the basis of these excerpts.

| Listing label | Source file | Original lines | Role |
|---|---|---:|---|
| lst:preprocessing | `lib/features/workout/domain/services/trajectory_preprocessing/streaming_trajectory_preprocessor.dart` | 104–114 | Accepted trajectory anchors and outage handling. |
| lst:prediction | `lib/features/workout/domain/services/ekf/extended_kalman_filter.dart` | 285–314 | Nonlinear prediction, Jacobian and covariance propagation. |
| lst:gain | `lib/features/workout/domain/services/ekf/extended_kalman_filter.dart` | 354–373 | Full-state gain, wrapped innovation and state correction. |
| lst:joseph | `lib/features/workout/domain/services/ekf/extended_kalman_filter.dart` | 445–448 | Posterior covariance in Joseph form. |
| lst:innovation | `lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart` | 141–154 | Innovation covariance and normalized innovation squared. |
| lst:gating | `lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart` | 208–211 | Innovation threshold decisions. |
| lst:inflation | `lib/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart` | 235–237 | Adaptive accuracy-scale inflation. |
| lst:walking | `lib/features/workout/domain/services/adaptive/pratama_walking_step_length.dart` | 22–34 | Static Walking step-length calculation and input guards. |
| lst:walking-interval | `lib/features/workout/domain/services/adaptive/pratama_walking_step_length.dart` | 43–49 | Walking distance from a native step increment. |
| lst:running | `lib/features/workout/domain/services/research_running_step_length.dart` | 23–34 | Running model: domain guards and cadence conversion. |
| lst:motion-rhythm | `lib/features/workout/domain/services/step_motion_gate.dart` | 718–740 | Normalized motion-window autocorrelation. |
| lst:motion-decision | `lib/features/workout/domain/services/step_motion_gate.dart` | 591–601 | Acceleration and rotation corroboration decisions. |
| lst:magnetic-variance | `lib/features/iod/domain/services/temporal_environment_classifier.dart` | 108–118 | Ten-epoch magnetic sample variance. |
| lst:environment-decision | `lib/features/iod/domain/services/temporal_environment_classifier.dart` | 186–204 | Temporal environment decisions with explicit abstention. |
| lst:source-arbiter | `lib/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart` | 63–89 | GPS freshness, recovery and exclusive source selection. |
| lst:ledger-guard | `lib/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart` | 160–175 | Capture ownership and overlap validation. |
| lst:ledger-sum | `lib/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart` | 93–94 | Canonical sum of accepted interval metres. |

## Reproduce the component comparison

From the thesis repository, extract the pinned application into an isolated temporary directory (do not modify the development worktree):

```bash
sandbox=$(mktemp -d)
git archive b30d0fa25dca7acccea006f5f3394b327b102c78 lib test pubspec.yaml pubspec.lock assets fonts analysis_options.yaml dart_test.yaml | tar -x -C "$sandbox"
cp docs/thesis/tools/field_math_dart_test.dart "$sandbox/test/thesis_math_reference_test.dart"
(cd "$sandbox" && flutter pub get --offline && flutter test --no-pub --reporter expanded test/thesis_math_reference_test.dart)
python3 docs/thesis/tools/field_math_reference.py
```

The offline dependency cache is required. The actual outputs and harness digest are retained in [field_math_dart_validation.json](field_math_dart_validation.json). Scope: component tests only.
