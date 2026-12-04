# Cycling Release · trajectory reconstruction dispatch

**Scope.** Configuration defect 06.04 from the pinned [provenance audit](https://github.com/DB-Ducbao113/Aetron/blob/c3315123304c52a9be7ca7b876d47fda25de177e/docs/research/SCIENTIFIC_PARAMETER_PROVENANCE_AUDIT.md). The remediation branch starts at `c331512`. Algorithm choice, interpolation parameters, canonical distance ownership and the backend protocol retain the audit baseline. This checkpoint addresses the Release branch-selection defect independently of the 55 scientific provenance groups.

| Finalizer input | Before | After |
| --- | --- | --- |
| Cycling, Release, reconstruction define absent | Kinematic `monotonePchip` | Kinematic `monotonePchip` |
| Cycling, Release, reconstruction define present (tested with `linearChord`) | `fritschCarlsonS2`; Release clamps the string to S2 but still used define presence | Kinematic `monotonePchip` |
| Walking and Running, Release | `fritschCarlsonS2` | `fritschCarlsonS2` |
| Non-release, reconstruction define present | Honor the diagnostic string | Honor the diagnostic string |
| Explicit finalizer method supplied by a diagnostic caller | Highest precedence | Highest precedence |

The finalizer now applies `!kReleaseMode` to the define-presence test, the same guard pattern as the display-estimator factory. Its existing regression checks method metadata and preservation of official distance, speed, steps and energy. [Finalizer](../../lib/features/workout/presentation/screens/record/workout_session_finalizer.dart) · [Runtime selection test](../../test/gnss_research_runtime_selection_test.dart)

| Check | Result |
| --- | --- |
| Release semantics, Cycling, define present, audit code | **5 PASS, 1 FAIL**, expected `monotonePchip`, got `fritschCarlsonS2`. `flutter test --no-pub --reporter expanded --dart-define=dart.vm.product=true --dart-define=FLOWFIT_TRAJECTORY_RECONSTRUCTION_METHOD=linearChord test/gnss_research_runtime_selection_test.dart`. |
| Release semantics, patched, define absent and present | **7 PASS per run**. Ran both existing `test/gnss_research_runtime_selection_test.dart` and `test/production_build_config_test.dart` with `--dart-define=dart.vm.product=true`. The second run also set `--dart-define=AETRON_TEST_RELEASE_CONFIG=true --dart-define=FLOWFIT_TRAJECTORY_RECONSTRUCTION_METHOD=linearChord`. |
| Full standard client suite and analyzer | **1,010 PASS, 6 SKIP, 0 FAIL** with `flutter test --no-pub --exclude-tags external-data --reporter expanded`. `flutter analyze --no-pub` reported **0 issues**. |
| Existing exposed WP-06 benchmark | **3 PASS** through `test/fritsch_carlson_paper_benchmark_test.dart` with the frozen TU Wien Walking and Cycling dataset roots. One numerical fixture, 2,150 Walking and 1,105 Cycling masked epochs. Kinematic Hermite RMSE 2.1246 m/4.4880 m, S2 2.1163 m/4.4809 m, linear 2.1077 m/4.4481 m respectively. These are component comparisons on exposed data and no coefficients or methods were selected from the results. [Frozen input command](P0_BASELINE_REPLAY_20261130.md#reproduction-commands) |
| Backend | **153 PASS** Deno tests. An isolated local stack at port 56321 passed the HTTP integration suite, including archive and canonical authority, GPS ingestion, ownership and job processing. This is the `ekf`-based branch, whose start and GPS Edge endpoints predate PR #17 hotfix for hosted production. [Fixture runner](../../backend/tests/backend_http_e2e.py) · [Production deployment receipt](PRODUCTION_BACKEND_HOTFIX_DEPLOYMENT_20261204.md) |
| Packaging and release gates | Host Release semantics checked. Distribution signing, physical sensor trials, independent G06/Z3 and promotion remain gated. The original attempt to invoke `./gradlew` directly in the clean worktree exited 127 because Flutter had yet to generate the wrapper. |

The earlier audit's failing Release result remains recorded. This repair changes configuration precedence only. Scientific WP-06.02, the provenance of the kinematic slopes, remains open.


## Final packaging checks on the remediation branch

| Check | Observed result |
| --- | --- |
| Release dispatch tests on the remediated runtime | 7/7 with no interpolation define, 7/7 with `linearChord` define present. |
| Android Release build | `flutter build apk --release --no-pub --dart-define=FLOWFIT_TRAJECTORY_RECONSTRUCTION_METHOD=linearChord` built a 52.4 MB APK with the documented `AETRON_ALLOW_DEBUG_SIGNING=true` local override. Android SDK `apksigner` verified the Android Debug certificate. Standard Release dry-run without a production keystore did not expose `:app:bundleRelease`, as expected from the build's signing gate. The first wrapper and system JDK discovery attempts failed before the copied local wrapper and Android Studio JBR were used. |
| iOS Release build | `flutter build ios --release --no-pub --no-codesign --dart-define=FLOWFIT_TRAJECTORY_RECONSTRUCTION_METHOD=linearChord` built a 23.1 MB device Runner.app. Xcode completed and Flutter reported the existing Isar plugin's Swift Package Manager warning. |
| Distribution or installed-device runs | Physical hardware, distribution signing and a production deployment are pending under the existing release gates. [Research status](RESEARCH_EXECUTION_STATUS.md) |
