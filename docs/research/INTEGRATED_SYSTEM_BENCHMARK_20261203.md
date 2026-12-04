# Integrated Aetron Walking benchmark

2026-12-03 · Protocol `CAR24-PAIR-v1` · Scope: paired host replay at PRE `52b774a877fb0898836e82a51ec6a774a5af9246` and POST `e595ff1e5e73261fb936e01d85b53a6487e49dea`.

On 146 tracks with GNSS, raw accelerometer and phone steps, client terminal-distance MAE fell from **57.40 m to 44.72 m** and MAPE from **15.49% to 12.69%**. The historical worker's MAE was 168.67 m and the current worker's was 45.48 m. In the matched 131-track Timed Walk subset, the archived app output had 36.94 m MAE and 10.80% MAPE, versus 47.20 m and 13.88% for POST client. These are whole-version differences under the frozen host protocol.

## Dataset and reproducibility

The full Dryad v6 archive matched both publisher SHA-256 values, and the inner ZIP passed its CRC integrity test. The coverage manifest audits 203 registered phone-tracks from 19 participants and 96,690 m of trundle-wheel reference distance. The archive also contains `8_10`, with readable events, 281 position rows, 10,506 motion rows, 10,094 orientation rows and 423 step rows. It has no registered wheel total and is outside the frozen sampling frame. Raw data are available locally under the ignored `tooling/data/caramaschi_dryad_2024/` directory. [Dataset](https://doi.org/10.5061/dryad.n2z34tn5q) · [Caramaschi et al. paper](https://doi.org/10.1109/MetroXRAINE62247.2024.10796472) · [Frozen protocol](INTEGRATED_SYSTEM_BENCHMARK_PROTOCOL_20261203.md) · [Coverage matrix](integrated_system_coverage_20261203.json)

The identical label-free input hash was `30f2ce493b6f613d5a6e21112cbda5b69fec102a9c9f5f974c48ffe69e558e4b`. Both pins ran Record from start through terminal save with their own GPS processing, trajectory, step, IOD, Auto-Pause, source selection and finalizer policies wherever implemented and supported by the inputs. A virtual clock drove production timers with relaxed debug location and mock playback disabled. The two deterministic workers consumed their own client payload and raw rows. POST terminal metrics were checked after actual repository writes and Isar readback on 203/203 tracks. PRE's pinned native Isar schema failed with `IllegalArg: Collection id is invalid`, so PRE values are terminal write payloads captured at the repository boundary, with native readback coverage 0/203. Its worker received the raw payloads produced by the historical coordinator. Remote transport and DB job execution were offline. [Runner and steps](../../tooling/verification/integrated_benchmark/README.md) · [DeviceMotion units and axes](https://www.w3.org/TR/2026/CRD-orientation-event-20261118/#device-motion)

## Terminal distance versus the wheel

| Cohort and endpoint | PRE MAE (m) | POST MAE (m) | PRE RMSE (m) | POST RMSE (m) | PRE MAPE | POST MAPE |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Integrated client, 146 | 57.40 | 44.72 | 97.97 | 70.07 | 15.49% | 12.69% |
| Integrated worker, 146 | 168.67 | 45.48 | 227.61 | 70.82 | 41.07% | 12.84% |
| Partial-input client, 57 | 140.92 | 93.76 | 207.88 | 135.57 | 29.05% | 18.62% |
| Partial-input worker, 57 | 188.22 | 96.48 | 246.49 | 136.79 | 38.06% | 19.18% |
| All client, 203 | 80.85 | 58.49 | 137.98 | 93.23 | 19.30% | 14.36% |
| All worker, 203 | 174.16 | 59.80 | 233.06 | 94.13 | 40.23% | 14.62% |

| Cohort and endpoint | PRE signed bias (m) | POST signed bias (m) | PRE 95% limits (m) | POST 95% limits (m) |
| --- | ---: | ---: | ---: | ---: |
| Integrated client | −24.41 | −16.29 | [−211.02, 162.19] | [−150.32, 117.75] |
| Integrated worker | −158.95 | −17.05 | [−479.35, 161.46] | [−152.24, 118.14] |
| Partial-input client | −139.94 | −92.03 | [−443.92, 164.03] | [−288.87, 104.81] |
| Partial-input worker | −188.22 | −94.99 | [−502.95, 126.52] | [−289.62, 99.65] |
| All client | −56.85 | −37.55 | [−303.87, 190.16] | [−205.21, 130.11] |
| All worker | −167.17 | −38.93 | [−486.26, 151.93] | [−207.33, 129.46] |

Every registered eligible track returned a finite client and worker distance in both arms, including five finite zero PRE distances on IMU-only sessions. Native readback coverage is reported separately above. Limits of agreement are descriptive `bias ± 1.96 × sample SD` on the paired errors. Tracks from repeat participants and devices sharing one trundle wheel can be dependent. Equal-participant MAE in the integrated cohort was 52.78 m PRE and 40.64 m POST across 14 participants.

### Input and quality strata

| Stratum | Tracks | PRE client MAPE | POST client MAPE |
| --- | ---: | ---: | ---: |
| Integrated, straight | 50 | 13.14% | 11.92% |
| Integrated, gently curved | 33 | 11.50% | 6.45% |
| Integrated, curved | 63 | 19.44% | 16.58% |
| Integrated, GNSS median reported accuracy ≤15 m | 144 | 15.58% | 12.75% |
| Integrated, GNSS median reported accuracy >15–25 m | 2 | 8.50% | 8.33% |
| Integrated, GNSS internal gap >6 s | 35 | 38.30% | 30.15% |
| Integrated, no GNSS internal gap >6 s | 111 | 8.29% | 7.19% |
| Partial, GNSS and steps available | 52 | 22.23% | 19.64% |
| Partial, IMU only | 5 | 100.00% | 7.96% |

Forest Oak contributed raw step intervals on 144 integrated POST tracks (136 alone and eight alongside the generic pedometer). Two integrated tracks used pedometer intervals only. All 52 GNSS-plus-step tracks without IMU reached and used the pedometer fallback, and all five IMU-only tracks produced Forest Oak intervals. The aggregate file includes device model, participant, curvature, GNSS quality, signal-gap, app, and channel-availability strata, with coverage counts and metrics for each. [Aggregate statistics](integrated_system_summary_20261203.json) · [203 per-track results](integrated_system_sessions_20261203.csv)

### Client and worker reconciliation

POST matched the client to within 1 mm on **197/203** tracks, versus **35/203** at PRE. The mean absolute worker–client difference fell from 111.76 m to 1.38 m. The POST worker preserved the client recording distance on 192 rows. Five additional `client_reported_segmented_distance_unverified` rows had equal output distance, and the worker rejected six `inconsistent_recording_distance` claims. The largest gap was 111.73 m on `17_4` (503.73 m client, 392.00 m worker). Every POST reconciliation reported `exact_replay: false`. The 203 POST durations, moving times, steps and energy values agreed at the recorded precision. Agreement measures version-specific reconciliation behavior and imposes no independent accuracy claim on those metrics.

### Archived Timed Walk comparison

| Method, matched integrated Timed Walk subset | Tracks | MAE (m) | RMSE (m) | MAPE | Signed bias (m) | 95% limits (m) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Timed Walk archived output | 131 | 36.94 | 62.28 | 10.80% | −15.40 | [−134.14, 103.35] |
| PRE client | 131 | 59.54 | 101.96 | 16.82% | −30.56 | [−221.94, 160.83] |
| POST client | 131 | 47.20 | 73.01 | 13.88% | −20.55 | [−158.38, 117.28] |
| PRE worker | 131 | 182.25 | 239.46 | 45.21% | −171.61 | [−500.18, 156.96] |
| POST worker | 131 | 48.05 | 73.81 | 14.05% | −21.40 | [−160.39, 117.58] |

The 131 pairs use the same released track IDs and trundle-wheel totals. Across all 183 Timed Walk records, matched client MAPE was 18.36% PRE and 15.52% POST, versus 10.98% for the archived app output. The app's acquisition-side signal check and online start/stop interval are not independently recoverable for byte-level equivalence. The tied comparisons quantify the archived outcome on the same reference. IEEE Table I reports a separate offline QSS analysis of 198 GNSS tracks (10.37% MAPE). The Sensors article reports a separate 169-trace protocol with conventional/unconventional groups and method-specific filtering. Direct differences against either published aggregate are —. [IEEE paper, Table I](https://www.diva-portal.org/smash/get/diva2:1949563/FULLTEXT03.pdf#page=114) · [Sensors paper](https://doi.org/10.3390/s24082632) · [Timed Walk code](https://github.com/dariosalvi78/TimedWalkApp/tree/ae0485cf0b85729f262372cb9adac70db548f35b)

## Limits

| Question | Evidence |
| --- | --- |
| Independent terminal Walking distance | Wheel totals evaluated on all frozen eligible tracks. The paper and archive disagree about some time origins. The replay uses the released relative event clock, preserves gaps and reports the timing discrepancies in the coverage matrix. |
| Independent pointwise GNSS error or continuous distance error | —. The wheel gives distance, and shared continuous traces lack verified per-phone epoch alignment. Supplementary TU Wien RTK results address pointwise position on a separate GNSS-only protocol. |
| Independent step, cadence, moving time, energy or IOD accuracy | —. OS step reports are runtime inputs, wheel distance gives no step or behavioral label, and 203 POST motion-coverage records were partial. Aetron's current metric availability is in the CSV. Separate controlled step and motion evidence is linked below. |
| iPhone native sensor timing, field operation, historical native save and managed Supabase persistence | —. The actual host Record endpoints, POST Isar readback and worker canonical calculation provide the measured scope. Device/platform APIs, prior position cache and device environmental inputs lack matching observations. |
| Running and Cycling | — for this Walking cohort. No cross-activity pooling. |

No filters or algorithm parameters were changed. The matched study characterizes the whole engine at two commits and cannot isolate an EKF contribution. It leaves the Master Plan's protected G06/Z3, native P8 and production acceptance gates open. [Supplementary RTK and step evidence](POST_IMPLEMENTATION_VALIDATION_20261203.md) · [Master Research Plan](MASTER_RESEARCH_PLAN.md)

## Checks

- Flutter analyzer found zero issues. The standard suite completed with 1,001 passed, six skipped and zero failures using `--exclude-tags external-data --concurrency=2`. The separately configured `external-data` sweep was outside this run.
- PRE and POST benchmark suites each completed 203/203 Record and worker cases on identical input. All 203 POST Isar round trips were checked. PRE reproduction of the native schema error is recorded above. The Deno backend suite passed 148/148 and dataset/scorer unit tests passed 4/4.
- Development runs exposed harness failures at the terminal zero-delay flush, temporary Isar close and asynchronous pedometer fallback. The scored rerun explicitly drained the timer, scoped the database to the Flutter process and yielded the host event loop at frozen virtual times. Intermediate runs with the debug GPS defaults or delayed fallback are excluded from the results.
