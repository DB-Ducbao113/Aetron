# Integrated Cycling Core Engine benchmark

On the four eligible phase-only phone–route windows, POST reduced client terminal-distance MAE from **17.61 m to 2.47 m**. The displayed position RMSE increased from **4.03 m to 5.96 m** on the same 793 epochs. HUD speed MAE fell from **0.389 m/s to 0.130 m/s**. The ten-window phase-plus-code sensitivity also showed lower distance and speed errors with higher position RMSE. [Frozen protocol](INTEGRATED_RUNNING_CYCLING_PROTOCOL_20261203.md) · [Coverage matrix](integrated_cycling_coverage_20261203.json) · [Session CSV](integrated_cycling_sessions_20261203.csv) · [Aggregate JSON](integrated_cycling_summary_20261203.json)

## Source coverage and prior exposure

| Candidate | Coverage and disposition |
| --- | --- |
| TU Wien *Various Scenarios* v1, CC BY 4.0 | The publisher describes Cycling in `dataset_bike/`, routes 04–07. All ten phone log members and four RTK references were audited against the publisher ZIP directory by original CRC32 and uncompressed size, then individually SHA-256 hashed. All ten NMEA files also matched the ZIP directory. The logger trace includes solved FLP/GPS, raw pseudoranges and motion streams. The local subset SHA-256 and publisher full ZIP MD5 are identified separately. All ten route–device pairs appeared in previous B04.4 and historical benchmarks. |
| TU Wien *With RTK Reference Trajectory* v1, CC BY 4.0 | Reviewed all 42 published scenario descriptions and archive README, CRC-verified from the publisher ZIP. None explicitly identifies Cycling. The December 2025/January 2026 recordings and Pixel 7 Pro/9a setup differ from the September 2026 primary routes. No supported Cycling replication was found in this release. |
| SignAlign, Busch et al., PerCom 2026 | The author repository at `57b779ea72cc94bfa5c299b1fbbf5e51a83a54ad` contains a schema and MIT license, with zero releases, ride files or downloadable RTK payloads in the checked channels. The schema describes 1 Hz phone GNSS, 5 Hz RTK fixed and other fix classes, NTP alignment, and cameras/IMU. File-level data rights, checksums and reuse/overlap cannot be established. |

Both TU Wien full-archive transfers began but were too slow to verify end-to-end in this run. The primary scoring uses exact Cycling members already present in the project data store, checked against the current publisher ZIP directory. The secondary audit directly downloaded all 42 descriptions and the README, and leaves unclassified kinematic routes outside the Cycling cohort. No held-out ride was verified. [Primary source](https://researchdata.tuwien.ac.at/records/0g1we-dm372) · [Secondary source](https://researchdata.tuwien.ac.at/records/y6gxm-6mg51) · [Archive member receipt](integrated_cycling_archive_members_20261203.json) · [Source audit](integrated_running_cycling_sources_20261203.json) · [SignAlign](https://doi.org/10.1109/PerCom67906.2026.11524343) · [SignAlign artifact](https://github.com/PositionRequirements/SignAlign-Dataset)

## Paired results

PRE is `52b774a877fb0898836e82a51ec6a774a5af9246` and POST is `e595ff1e5e73261fb936e01d85b53a6487e49dea`. The source cohort and quality masks were frozen before replay. Available solved FLP fixes, original accuracy fields, calibrated/bias-corrected motion and pressure observations were delivered through the production Record callbacks under a virtual clock. No native steps were offered for Cycling. Linear acceleration, native satellite input, and device light/Wi-Fi remained unavailable. The scorer used same-epoch RTK distance and position only outside the runtime. Display RMSE and HUD speed MAE use common PRE/POST epochs, with reference speed derived from consecutive one-second horizontal RTK positions. Stop/resume labels and qualifying contiguous-reference GNSS-loss windows were unavailable. [Protocol](INTEGRATED_RUNNING_CYCLING_PROTOCOL_20261203.md)

| Tier and metric | PRE | POST | POST change |
| --- | ---: | ---: | ---: |
| Phase-only client distance MAE, 4 windows | 17.61 m | 2.47 m | 15.14 m lower |
| Phase-only client distance RMSE | 21.62 m | 3.31 m | 18.31 m lower |
| Phase-only client distance MAPE | 39.53% | 5.53% | 34.00 pp lower |
| Phase-only client signed bias | −13.73 m | +1.91 m | 11.82 m lower absolute bias |
| Phase-only client 95% limits of agreement | [−51.53, +24.07] m | [−4.19, +8.02] m | 63.39 m narrower |
| Phase-only worker distance MAE | 23.63 m | 2.47 m | 21.16 m lower |
| Phase-only display position RMSE, 793/834 epochs | 4.03 m | 5.96 m | **1.93 m worse** |
| Phase-only HUD speed MAE, 789 epochs | 0.389 m/s | 0.130 m/s | 0.259 m/s lower |
| Phase+code client distance MAE, 10 windows | 41.07 m | 24.48 m | 16.59 m lower |
| Phase+code client distance RMSE | 50.10 m | 37.96 m | 12.13 m lower |
| Phase+code client distance MAPE | 16.89% | 14.46% | 2.43 pp lower |
| Phase+code client signed bias | −29.37 m | −4.15 m | 25.23 m lower absolute bias |
| Phase+code client 95% limits of agreement | [−113.22, +54.47] m | [−82.11, +73.82] m | 11.76 m narrower |
| Phase+code worker distance MAE | 149.77 m | 24.48 m | 125.29 m lower |
| Phase+code display position RMSE, 2,113/2,177 epochs | 6.02 m | 7.85 m | **1.83 m worse** |
| Phase+code HUD speed MAE, 2,103 epochs | 0.859 m/s | 0.478 m/s | 0.380 m/s lower |
| GPS-loss distance accuracy and Auto-Pause accuracy | — | — | — |

Raw phone position RMSE was **3.70 m** in the phase-only tier and **5.14 m** in phase+code, lower than both displayed estimates on common support. Raw phone speed MAE was 0.095 m/s on 781 phase-only epochs (PRE 0.385, POST 0.131) and 0.343 m/s on 2,071 phase+code epochs (PRE 0.849, POST 0.479). The short phase-only windows span just two distinct physical rides, with three phones on route 06. Route 07 contributed only code RTK in the lower-confidence tier. The phase+code signed percentage bias changed from −4.89% to +5.87%, and percentage agreement bounds widened despite narrower metre bounds. These are descriptive trade-offs on exposed devices and routes. [Aggregate JSON](integrated_cycling_summary_20261203.json)

The client and worker returned terminal values in all 14 windows per arm. Relative to the corresponding client, the worker was within 1 mm on 1/4 phase-only PRE and 4/4 POST windows, and on 1/10 phase+code PRE and 10/10 POST windows. POST worker audit selected `client_recording_distance_preserved` and `exact_replay: false` across all 14 windows. That agreement measures preservation of the client result. All 14 POST sessions and their captured raw observations were read back from host Isar. PRE reproduced the historical `Collection id is invalid` schema error and was evaluated at the terminal save DTO. Worker evidence covers each version's canonical function using the corresponding client and raw rows.

## Published comparison

The TU Wien records give observation setup and RTK quality protocol, with no published method score for these exact Record windows. Raw FLP is a matched internal baseline. SignAlign's reported **0.64 m** is an external university summary of a visual/landmark-assisted system. Its statistic definition and matched ride support were unavailable, so the published benchmark column for TU Wien position RMSE is —. A prior Aetron run on the same exposed phase+code route IDs used a distinguishable protocol with a prelocked outdoor state, separate finalizer, rounded fixes, and a different measurement boundary. It showed worse POST distance MAPE and marginally better position RMSE. Retain that result under its original protocol. [University of Kassel summary](https://www.uni-kassel.de/uni/en/news-from-the-university/news/2026/04/8/mit-ki-unfallrisiken-von-radfahrenden-mindern-bewegungsdaten-praeziser-erfasst.html?cHash=f84c1918c94866870ce12b11c62a183f) · [Historical protocol](FINAL_ALGORITHM_SUMMARY.md#table-b--pre-ekf-vs-post-ekf-benchmark)
