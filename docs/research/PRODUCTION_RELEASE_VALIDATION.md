# Production release validation

**Release remains blocked.** The three adopted defaults in runtime `b2f2a97` serve as the frozen controls for the exhaustive search. No new unified winner build, device run, hosted deployment or merge into `main` is authorized by this checkpoint. [Control configuration and build](FINAL_SELECTED_ALGORITHMS.md) · [Control application benchmark](FINAL_INTEGRATED_SYSTEM_BENCHMARK.md)

Later baseline validation recovered the historical GNSS fixtures and reran the full Flutter suite. All nine GNSS cases passed. The resulting suite has 1,028 passes, 25 skips and two missing owner-device Isar fixture failures. The table below records the original release snapshot. [Restored-input regression](AUTOMATED_FLUTTER_REGRESSION_20261203.md) · [Current execution ledger](RESEARCH_EXECUTION_STATUS.md)

| Gate | Check at this checkpoint |
| --- | --- |
| Exhaustive selection | Running. The complete register has terminal evidence for only the cells identified in the [progress snapshot](EXHAUSTIVE_CONFIGURATION_PROGRESS.json). |
| Flutter static analysis | PASS. No issues. |
| Standard Flutter regression | PASS. 1,002 passed, 6 skipped, 0 failed with `--exclude-tags external-data`. |
| Full Flutter regression | FAIL. 1,020 passed, 24 skipped and 11 failed. Nine assertions require unavailable historical GNSS fixtures and two require physical-phone Isar evidence. Full-suite errors are retained. |
| Deno worker suite | PASS. 148 tests. |
| Strict Record ownership and lifecycle | PASS. 25 tests. |
| Embedded PostgreSQL and worker with a fresh Dart export | PASS. Two tests. Hosted behavior remains unmeasured. |
| Python syntax and benchmark tests | PASS. 28 tests, including the frozen roster, RTK timing, coverage and guard behavior. |
| iOS Simulator control build | PASS. Rebuilt the unchanged `b2f2a97` application with Xcode 27.2. Build success confirms the retained control, with winner rebuild pending complete selection. |
| G08 nuisance and integrity | FAIL. The prior ShakeUnlock false-step gate remains open. Running Xu nuisance observations remain research telemetry. The scoped PostgreSQL assertions do not waive the existing observations and research constraints. |
| P8 physical F01–F14 | NOT TESTED. Xcode listed no connected physical iPhone; the registered phone appeared offline. Simulator availability does not close the field gate. |
| G06/Z3 independent validation | BLOCKED. No approved untouched roster and assessment protocol were supplied. The three exhaustive datasets are exposed development cohorts. |
| Running empirical distance and step accuracy | —. The primary cohort has no independent trajectory, native counter or cadence truth. |

The external failures are in `p01_input_quality_benchmark_test.dart` (two), `gnss_correction_dataset_benchmark_test.dart` (two), `p02_aekf_four_pipeline_benchmark_test.dart` (one), `trajectory_preprocessing_dataset_benchmark_test.dart` (two), `trajectory_reconstruction_benchmark_test.dart` (two), `isar_device_verification_test.dart` (one), and `inspect_live_iphone_test.dart` (one). There is no released core change in this checkpoint. The last reported 1,752-session unified replay applies to the retained control. [Gate history](RESEARCH_EXECUTION_STATUS.md) · [Physical-device procedure](P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md)
