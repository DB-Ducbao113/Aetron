> **Superseded scope/planning — 2026-12-05:** [AETRON_FINAL_RESEARCH_REPORT.md](AETRON_FINAL_RESEARCH_REPORT.md) is the current authoritative record under the owner’s final DSRM/FEDS directive. The approved activity-specific methods are locked; justified development parameter refinement is authorized. Android and iOS Field Evaluation is primary and remains unperformed. Compatible supporting System Benchmark endpoints proceed independently; missing inputs/references are `NOT_SUPPORTED`. Publish research checkpoints to `research/adaptive-tracking`; preserve `ekf`/`main`. Earlier conflicting directions, selection searches, blanket tuning restrictions and holdout/readiness prerequisites below are historical. Original evidence is retained, not deleted.

# Final integrated Aetron system benchmark

These adopted defaults are the controls for the subsequent exhaustive search. Its [execution checkpoint](EXHAUSTIVE_CONFIGURATION_RESULTS.md) preserves this build and report while new selection is unresolved.

The application build and Record replay use runtime [`b2f2a97`](https://github.com/DB-Ducbao113/Aetron/commit/b2f2a972561ffb97a9bed2b18cd6db1f09c5a34a). Walking uses accepted GNSS positions for display. Running keeps the heading adaptive extended Kalman filter and native pedometer ownership. Cycling uses Cartesian constant-velocity Kalman filtering and Monotone PCHIP. These are the activity defaults in the application and appear in the persisted measurement audit. [Selected algorithms and architecture](FINAL_SELECTED_ALGORITHMS.md)

The iOS Simulator build completed on Xcode 27.2 and Flutter 3.47.1. Its universal Runner supports arm64 and x86_64. The local simulator archive is `tooling/data/final_integrated_app/Aetron-b2f2a97-ios-simulator.zip`, SHA-256 `34883a10933bdf4e09654ef0c45074efe2732e3fc695c9c2b6fceae2f68ccde5`. The Flutter kernel blob SHA-256 is `21e9d71d191f43161f50560b09c2a0824b17cc06c57ea0118da5076110ff39e9`. The build stamped the Git revision and fingerprint and disabled relaxed-location and mock-playback modes. The benchmark compiles the same application source with host sensor and clock boundaries. The simulator build and host replay are separate artifacts. Neither exercises physical sensor delivery or hosted job dispatch.

## Inputs and lifecycle

One mixed-activity replay supplies the frozen sensor observations at their recorded offsets to the actual Record runtime. It runs finalization, reads the terminal workout and raw observations back from native Isar, then passes their canonical worker input to the Deno deterministic finalizer. Observation probes collect active state, cadence where labelled, and timestamped display reconstruction. They specify no per-workout algorithm overrides. The Isar round-trip checks the saved metrics, reconstruction, audit and raw observation counts. The worker computes real reconciliation with an offline transport harness. Reference files are held separately, and raw location and sensor data remain local. [Input hashes and roster](final_integrated_system_input_manifest.json) · [Replay commands](../../tooling/verification/integrated_benchmark/README.md#final-application-defaults)

| Activity | Integrated development input |
| --- | --- |
| Walking | 203 Caramaschi wheel-reference tracks, 10 TU Wien phase-RTK windows, 4 PedROAM reference windows, 3 Hervanta tripod windows and 6 ULISS handheld windows. Step and nuisance support uses 12 Oxford WPD, 117 Cambridge, 90 PedEval and 580 ShakeUnlock trials. The 19 HAPT author-test recordings add labelled IMU-only motion intervals. |
| Running | 88 SHL windows for motion and IOD, 7 OxIOD runs for IMU-only support, 580 ShakeUnlock trials for nuisance and source ownership, and 5 Xu constrained flat-running traces for observational diagnostics. |
| Cycling | 14 original TU Wien windows and 14 copies with two registered fixes withheld per window. Phase-only and phase-plus-code reference tiers stay separate. The masks test display recovery against the true withheld positions. |

The Cambridge and PedEval recordings reuse the prepared count mappings and their scope limits. HAPT preserves the earlier 50 Hz acceleration and posture-label protocol with the activity intervals applied only in the scorer. The Xu flat-running subset uses the original monotonic accelerometer samples. Its Table 5 counts are evaluator-only. Neither supplies a native pedometer. ULISS provides a local foot-path reference length, so the report omits absolute phone-position accuracy. PedROAM is a position stress cohort with one connected group. The paired masked and unmasked TU Wien windows share underlying rides. They do not increase the number of independent rides. [Development dataset ledger](global_system_dataset_coverage.tsv) · [HAPT source and prior roster](WP09_RESULTS_20261201.md) · [Xu publication](https://www.mdpi.com/2072-4292/14/12/2926)

The prior CIOD, HAR-PMD and ADVIO outputs cover platform-profile IOD inputs. STAGA supplies a long-duration transport diary. SLEDataset2 and RBDS are component step-length references. The Seattle graph, OpenShoe foot IMU, Verisense wrist and MotionSense placement experiments retain their respective component scopes. SnapperGPS lacks the admitted phone-style quality metadata and its source checksum discrepancy remains quarantined. SignAlign has no verified eligible input/reference join. CiTIUS is unavailable for a new replay on its exposed subset. The replay leaves held-out records unopened. [Incompatible and unavailable inputs](global_system_dataset_coverage.tsv) · [Published component protocols](PUBLISHED_METHOD_BENCHMARK_20261128.md)

The scorer uses wheel or RTK distance where available, independent position and consecutive nominal one-second RTK chord speed, author step counts and trailing-six-second Oxford cadence, SHL and HAPT activity labels, and SHL binary IOD truth. Supported output and reference offer counts are reported separately. MAPE excludes known zero-distance references. A dash means an unavailable measurement or comparison. Bland–Altman agreement limits are descriptive across session errors. Host replay/save timing includes instrumented per-session processing and Isar. It provides no physical callback latency or energy estimate.

## Published results

| Source and published result | Comparison scope |
| --- | --- |
| Caramaschi offline Quality Score Selection, 10.37% MAPE on 198 GNSS tracks | External acquisition and selection protocol. The archive additionally provides Timed Walk outcomes on 131 matching complete-input tracks against the same wheel totals. |
| Magsi–Díez Running, KF 9.77 m and batch factor graph optimization 9.34 m mean horizontal error | External. The original phone/RTK traces remain by author request, and mean horizontal error is a different statistic from RMSE. |
| Sussex–Huawei published locomotion/transportation classifier | External activity classes and split. There is no matched published baseline for binary IOD, GPS stationary detection or exercise Auto-Pause here. |
| Xu constrained flat Running, 98.94% mean of the five published step-count rates | Author method and labelled count. Aetron's official Running steps come from the native pedometer, which is absent from these traces. |

[Caramaschi publication archive](https://datadryad.org/dataset/doi:10.5061/dryad.n2z34tn5q) · [Timed Walk comparison protocol](INTEGRATED_SYSTEM_BENCHMARK_20261203.md#archived-timed-walk-comparison) · [Magsi–Díez](https://www.mdpi.com/1424-8220/26/2/431) · [SHL benchmark](https://doi.org/10.1109/ACCESS.2019.2890793) · [Xu Table 5](https://www.mdpi.com/2072-4292/14/12/2926)

## Independent algorithm benchmarks

These are standalone algorithm and reference assays separate from the combined application replay. Piché-style NIS tests reproduced 20,000 numerical vectors to the registered tolerance. Fritsch–Carlson reproduced the published Fig. 4d numerical example. These checks verify component arithmetic under their own protocols. The TU Wien raw-phone comparison is a matched-sample diagnostic, with position RMSE 3.70 m on phase-only and 5.14 m on phase-plus-code, and has no Record finalization or worker outcome. The current IOD classifier's pooled Macro-F1 was 76.36% on the light-free CIOD projection and 48.46% on the corresponding HAR-PMD projection. Those are component projections rather than SHL Record scores or device measurements. [NIS](WP03_RESULTS_20261201.md) · [Fritsch–Carlson source](https://doi.org/10.1137/0717021) · [Interpolation reproduction](WP06_RESULTS_20261201.md) · [Raw-phone comparison](INTEGRATED_CYCLING_BENCHMARK_20261203.md) · [IOD profiles](global_system_iod_component_results.json)

## Integrated application results

All **1,752** workouts finished with native Isar readback and a deterministic worker result. All **1,728** matched development workouts reproduced the frozen terminal metrics, output coverage, sampled geometry and worker decisions within numeric replay tolerance. All **12** Oxford cadence series also reproduced their frozen outputs. HAPT and the Xu flat-running scope add 24 workouts without a prior integrated comparator. Persisted audits identified the expected live algorithm in every workout. Fritsch–Carlson S2 contributed geometry in 47 Walking and 24 Running workouts. Monotone PCHIP contributed geometry in 16 Cycling workouts, including all 14 masked workouts. Dense routes can finish without an interpolated segment. [Aggregate results and receipt](final_integrated_system_results.json) · [Per-workout outcomes](final_integrated_system_sessions.csv)

| Activity and endpoint | Frozen development configuration | Final application | Reference support |
| --- | ---: | ---: | --- |
| Walking · Caramaschi complete-input distance MAE / RMSE / MAPE | 44.72 m / 70.07 m / 12.69% | 44.72 m / 70.07 m / 12.69% | 146 wheel-measured tracks |
| Walking · Caramaschi partial-input distance MAE / MAPE | 93.76 m / 18.62% | 93.76 m / 18.62% | 57 further wheel-measured tracks |
| Walking · TU Wien live position RMSE / speed MAE | 2.997 m / 0.174 m/s | 2.997 m / 0.174 m/s | 1,535 position epochs, 1,525 nominal chord-speed epochs |
| Walking · PedROAM live position RMSE | 16.720 m | 16.720 m | 2,753 epochs, one connected route group |
| Walking · Oxford WPD saved step MAE / cadence MAE | 24.00 steps / 19.58 steps/min | 24.00 steps / 19.58 steps/min | 12 traces, full coverage on 2,335 offered cadence epochs |
| Walking · Cambridge / PedEval saved step MAE | 18.45 / 77.40 steps | 18.45 / 77.40 steps | 117 and 90 traces with the prior count mappings |
| Running · SHL still F1 / terminal moving F1 / indoor F1 | 17.20% / 99.38% / 0.00% | 17.20% / 99.38% / 0.00% | 80,994 / 80,941 / 2,195 eligible one-second observations |
| Running · moving distance, position, speed, native step count and cadence accuracy | — | — | Genuine native events or independent metric reference unavailable |
| Cycling · native phase-only distance MAE / MAPE | 2.47 m / 5.53% | 2.47 m / 5.53% | Four phone–route windows over two physical rides |
| Cycling · native phase-plus-code distance MAE / MAPE | 24.48 m / 14.46% | 24.48 m / 14.46% | Ten lower-confidence windows |
| Cycling · native phase-only / phase-plus-code live RMSE | 4.942 / 6.292 m | 4.942 / 6.292 m | 793 / 2,113 RTK epochs |
| Cycling · native phase-only / phase-plus-code HUD speed MAE | 0.122 / 0.501 m/s | 0.122 / 0.501 m/s | 675 / 1,823 nominal chord-speed epochs |
| Cycling · reconstructed display RMSE at withheld phase-only / phase-plus-code fixes | 3.561 / 5.572 m | 3.561 / 5.572 m | All 8 / 20 offered masked epochs |

The Caramaschi complete-input cohort had a signed bias of −16.29 m, with descriptive 95% agreement limits of [−150.32, 117.75] m. The 131 common archived Timed Walk tracks gave 36.94 m MAE for Timed Walk and 47.20 m for the final app against the same wheel totals. The app had 12.69% MAPE over all 146 complete-input tracks, with 110 distances marked available and 36 partial. On TU Wien, the final display retained the improvement over the prior heading estimator. The reproduced Cycling raw-phone diagnostic still has lower position RMSE in both tiers. [Caramaschi matched archive](INTEGRATED_SYSTEM_BENCHMARK_20261203.md#archived-timed-walk-comparison) · [Frozen comparison](GLOBAL_SYSTEM_CONFIGURATION_SEARCH.md#expanded-development-results-and-candidate-freeze)

### Motion, advisory IOD and unsupported metrics

- **Walking.** In HAPT the terminal moving F1 was 95.38% with 43.79% decision coverage across 4,293 labelled seconds. All 2,231 labelled static seconds remained unknown. This supports the motion positive class only. In ShakeUnlock, Walking recorded 975 false steps over 78/290 standing trials and 986 over 77/290 seated trials. The three Hervanta tripod windows returned zero client and worker distance. Measure-specific coverage is retained in the CSV.
- **Running.** SHL still precision was 9.50%, recall 90.61% and coverage 99.10%, including 1,562 false stationary seconds. IOD covered the offered 2,195 eligible seconds but missed all 169 indoor seconds, so indoor precision is **—**. Both boundary proxies had zero eligible long transitions. Auto-Pause emitted zero entries in SHL, and precise exercise stop/resume truth was unavailable. OxIOD and the five Xu recordings reported distance unavailable. The Xu observer returned 1,279 events against 1,280 manual steps and 3.0 steps MAE across five flat-running trials. Those are observer-only observations. The official native step channel had no archived events. The 10,985 Xu observations on stationary ShakeUnlock input also stayed outside official metrics.
- **Cycling.** Cycling saved zero pedestrian steps. Cycling pedalling cadence, independent exercise Auto-Pause and long-outage distance accuracy are **—**. The imposed two-fix mask scores reconstructed position and whole-window saved distance. It provides no independent outcome for a long signal loss. The phase-plus-code masked workout MAE was 26.96 m versus 24.48 m on the corresponding native support. The negative result remains in the aggregate.

### Client–worker consistency and cost

Within 1 mm, terminal distance matched for **927/1,044 Walking**, **680/680 Running** and **28/28 Cycling** workouts. Official step counts agreed in all 1,752. The 117 distance disagreements reproduced prior behavior. The worker declined or selected a different distance in 108 ShakeUnlock trials, six Caramaschi tracks and three Cambridge recordings. It preserved the recorded-distance contract on the clean Cycling and complete supported comparisons under the existing validation rules. Unsupported outputs retained their original availability flags.

Host costs were measured with the mixed replay and Isar save. The median was **163 ms** for complete-input Caramaschi, **576 ms** for SHL, and **182 / 106 ms** for native phase-only / phase-plus-code Cycling. These values depend on session recording length, input density and host load. Per-session milliseconds and microseconds per offered event are in the CSV. Physical latency, energy and long-run device budgets remain **—**.

## Verification and release disposition

| Check | Outcome |
| --- | --- |
| Flutter static analysis | No issues |
| Flutter standard regression suite | 1,002 passed, 6 skipped. The optional external-data tag was outside the standard suite. |
| Mode-specific GNSS and reconstruction tests | 6 passed, including record display selection, reset, covariance output parity and finalization invariants |
| Strict Record ownership and lifecycle replay | 25 passed, including native Running fallback authority, Cycling step exclusion and terminal walking behavior |
| Deno worker suite | 148 passed |
| PostgreSQL/worker provenance replay with fresh Dart export | 2 passed in embedded PostgreSQL and worker tests |
| Python integrated benchmark verification | 22 passed |
| iOS Simulator application build and mixed host Record replay | Build succeeded. All 1,752 replay cases produced Isar and worker results. |

Global **G08 remains FAIL**. The Walking negative ShakeUnlock gate still fails and observational Xu still produces false steps under stationary input. The software contract checks and preserved worker behavior leave these scientific failures open. Earlier failing fixture outcomes and unavailable external fixtures remain in the research ledger. **G06/Z3 are BLOCKED** by the absence of an approved untouched evaluation cohort and protocol. **Physical-device F01–F14 remain NOT TESTED**, including permissions, capture-to-receipt latency, workload/energy and hosted storage reconciliation. The replay reuses exposed development cohorts. The adopted configuration is scoped to `ekf`, with the production release gate still blocked. [Research execution status](RESEARCH_EXECUTION_STATUS.md) · [Physical device protocol](P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md)
