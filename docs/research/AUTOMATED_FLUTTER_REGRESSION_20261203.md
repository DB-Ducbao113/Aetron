# Flutter regression and selected build preflight

The host regression uses the existing application control at `b2f2a972561ffb97a9bed2b18cd6db1f09c5a34a` through the clean `36edba832b9ff361e56dd7d85d91c9edb5751b60` checkout. The two pins share the same Dart production code, iOS code and dependency locks. The active selection campaign retained its existing process and locks. [Prior release snapshot](PRODUCTION_RELEASE_VALIDATION.md) · [Application control replay](FINAL_INTEGRATED_SYSTEM_BENCHMARK.md)

## Recovered fixture custody

The nine prior GNSS failures stopped at file existence checks for one of two historical exports. Both recovered CSVs match the corresponding Git blobs from `5af6f6a` and the historical P7 manifest. The 595-fix export preserves seven recorded sessions. The 10,779-fix export preserves seven recorded sessions. These are previously exposed regression inputs with historical expected results. [Historical fixture manifest](p7_final_deterministic_regression_evidence_20261201.json)

| Fixture | SHA-256 |
| --- | --- |
| `exports/research_7_sessions/aetron_7_new_sessions_raw.csv` | `f167931a9d9e6a33c6e9a6c59c66b59adc1f04ca8e773be3b34a0a72aa9ce111` |
| `exports/aetron_raw_gps_combined.csv` | `4352aaf43356ab1e7b5e0f4acd3ca8f20259417bde2b3f5bfbabf9c956d2a9c5` |

A detached checkout also requires the historical CAP-ALSTM and DeepIOD assets, PedEval data and archived Isar input. Before the restored run, the four CAP-ALSTM model hashes and the four directory manifests were checked against the P7 receipt. The directory check compares the file count and hashes the sorted UTF-8 lines `<file SHA-256><two spaces><relative path>\n`. Only local, Git-ignored symlinks supplied these inputs to the test checkout. No source data or fixture payload is included in this checkpoint. [All pinned fixture hashes](p7_final_deterministic_regression_evidence_20261201.json)

## Historical assertions

| Prior failure path under `test/` | Prior assertions | Recovered input or remaining dependency |
| --- | ---: | --- |
| `p01_input_quality_benchmark_test.dart` | 2 | 595 and 10,779 fixes |
| `gnss_correction_dataset_benchmark_test.dart` | 2 | 595 and 10,779 fixes |
| `p02_aekf_four_pipeline_benchmark_test.dart` | 1 | 595 fixes |
| `trajectory_preprocessing_dataset_benchmark_test.dart` | 2 | 595 and 10,779 fixes |
| `trajectory_reconstruction_benchmark_test.dart` | 2 | 595 and 10,779 fixes |
| `isar_device_verification_test.dart` | 1 | BLOCKED. Owner-only post-launch iPhone Isar snapshot is absent at the expected fixture path. |
| `inspect_live_iphone_test.dart` | 1 | BLOCKED. Owner-only live iPhone Isar snapshot is absent at the expected fixture path. |

The two owner-only tests check a newly initialized phone schema and live database contents. The fixtures are expected at `/tmp/iphone_post_launch/Documents/default.isar` and `/tmp/iphone_live_check/Documents/default.isar`. Historical backup inspection and host Isar readback exercise separate paths. The restored backup inspection found 34 files and reported zero workout and GPS rows. Its test pass establishes execution against the available archive. Verified backup recovery and the two fresh snapshot checks still require owner evidence.

## Host run record

Both full runs use the existing tests and one Flutter worker. Pub resolved offline with the tracked lockfile and neither dependency lock changed. The commands were:

```sh
flutter pub get --offline --enforce-lockfile
/usr/bin/time -l flutter test --no-pub --concurrency=1 --reporter expanded
```

The first run admitted with macOS pressure level 1, 19.20 GiB effective free RAM and 20.02 GiB reserved by the selection campaign. It completed with 1,014 passed, 25 skipped and 16 failed. All nine GPS export assertions passed. The 16 failures were five CAP-ALSTM parity and safety tests, seven DeepIOD parity tests, one PedEval integrity test, one historical Isar backup inspection, and the two owner-only Isar checks. The auxiliary tests failed at their missing input checks before those pinned fixtures were linked. The first reporter SHA-256 is `be727e549a279cdbb53c31076611a416f34214715cd6396eea110e614e03dba5`. The offline Pub reporter SHA-256 is `126968ed573f47e3acd8729eb0d71732cfecd92f4b196bd153d94da1b9f2cac2`. The logs remain local.

The verified-fixture rerun admitted with pressure level 1, 16.32 GiB effective free RAM and 14.02 GiB reserved by the selection campaign. The raw reporter has **1,028 passed, 25 skipped and two failed**, with exit code 1. All nine GNSS cases and all 14 auxiliary fixture cases passed. Both remaining failures are the absent owner-only files listed above. The standard release suite and analysis results in the prior release snapshot remain historical. This new checkpoint records the restored-input full run.

The full rerun completed in 143.10 seconds. BSD `time -l` reported 827,113,472 bytes maximum resident size. Eight process-tree samples measured up to 1.191 GiB of Flutter RSS. Up to 20.02 GiB was reserved by the benchmark at those samples. The restored raw reporter SHA-256 is `80b1435342f550a947d7bfaa82ff1214249ab007971bc1bb85b649ad0c3e1eb1`.

## Selected build preflight

The host reports Flutter 3.47.1, Dart 3.13.1, Xcode 27.2 build `27B52`, iPhone and simulator SDK 27.2, and CocoaPods 1.15.2. CocoaPods reported unbuilt extensions for two installed gems during its version check and returned 1.15.2 successfully. The existing iOS build evidence covers the retained control. A selected runtime build and the subsequent installation and sign-in require their own receipts. [iOS build readiness and CocoaPods caveats](P8_BUILD_READINESS_20261201.md) · [Physical protocol](P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md)

1. Confirm all three activity profiles are selected under the registered protocol and that the Core Engine integration is committed. Prepare a clean detached worktree at the selected SHA, compare the intended Flutter/Xcode versions and exact `pubspec.lock` and `ios/Podfile.lock`, and resolve Pub with `flutter pub get --offline --enforce-lockfile`. Use the verified historical files for the full regression arm. Only selected runtime assets belong in the iOS build checkout.
2. Run `flutter analyze --no-pub`, then the standard `flutter test --no-pub --concurrency=1 --exclude-tags external-data` and full `flutter test --no-pub --concurrency=1 --reporter expanded` suites sequentially when resources allow. Select smoke coverage from GNSS estimator routing and reconstruction, start/pause/resume/stop and mode ownership, native step and IOD lifecycle, stationary or signal loss, and atomic raw observation acknowledgement. Preserve every failure and skip with its cause. [Runtime routing](../../test/gnss_research_runtime_selection_test.dart) · [Step lifecycle](../../test/step_tracking_lifecycle_validation_test.dart) · [IOD lifecycle](../../test/iod_native_sensor_lifecycle_test.dart) · [Persistence and sync](../../test/wp16_g04_persistence_sync_test.dart)
3. Build a local simulator artifact with `flutter build ios --simulator --debug --no-pub`. Supply the full selected SHA in both `GIT_COMMIT_SHA` and `FLOWFIT_SOURCE_FINGERPRINT`. Explicitly disable `FLOWFIT_DEBUG_LOCATION`, `FLOWFIT_DEBUG_MOCK_PLAYBACK` and `FLOWFIT_DEBUG_BYPASS_AUTH`. Use the approved local-only simulator client configuration and no per-workout selection overrides. Record effective defines without credentials, Runner and artifact hashes, build target architecture, and whether final lock bytes match the selected source. Validate actual Profile signing and provisioning separately for the owner-authorized iPhone build.
4. Run the final selected application on the frozen mixed cohort and compare with both the selected replay receipts and archived application control. Retain native Isar and offline Deno custody evidence, pairing and measured output availability. Keep PostgreSQL delivery, independent scientific validation, and physical F01–F14 separately scoped. [Selected application benchmark procedure](CLOSURE_FINAL_BENCHMARK_20261203.md)
