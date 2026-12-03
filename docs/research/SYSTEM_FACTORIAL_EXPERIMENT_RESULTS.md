# Aetron system factorial experiment results

Control `661f85e33d2cb1dfb6f2cb720879072d46142a67`. All 34 registered configurations completed 3,002 replay saves, including 60 Walking mechanism diagnostics. All results use exposed development data. [Frozen matrix](system_factorial_matrix_20261203.json) · [Execution and scoring protocol](SYSTEM_FACTORIAL_EXECUTION_REGISTRY_20261203.md) · [Aggregate results and effects](system_factorial_aggregate_20261203.json) · [Session results](system_factorial_sessions_20261203.csv)

## Cycling

All **20 configurations** finished 14 native and 14 imposed-gap windows through Record, Isar and the worker. All **560** records passed the checked distance/time/step custody guards. The adaptive Heading AEKF control reproduced the 14 existing POST outputs for the archived terminal client fields, worker outputs and GPS epochs. The 504 crossed executions preserved terminal distance, time, steps and source ownership identically across reconstruction settings within each estimator. The strongest reference stratum consists of four phone–route windows from two physical rides. Its common live support was 793 native position epochs. Reconstructed points were separately evaluated on eight withheld phase-only RTK epochs. The lower-confidence phase-plus-code sensitivity uses ten windows and 20 withheld RTK epochs.

### Adaptive GNSS correction × heading-state covariance

| Correction | Heading-state covariance | Phase native position RMSE | Phase+code native position RMSE | Phase terminal distance MAE |
| --- | --- | ---: | ---: | ---: |
| Adaptive P02 | Joseph (control) | 5.959 m | 7.854 m | 2.465 m |
| Adaptive P02 | Simplified | 5.959 m | 7.854 m | 2.465 m |
| P02 adaptations disabled | Joseph | 5.108 m | 10.091 m | 2.465 m |
| P02 adaptations disabled | Simplified | 5.108 m | 10.091 m | 2.465 m |

Disabling the five adaptations lowered route-group-averaged phase-only position MSE by 5.369 m² and worsened the lower-confidence tier. Covariance arithmetic and correction × covariance interactions were zero at reported precision, with unchanged distance and HUD speed. Disabling P02 adaptations is Pareto-optimal within the phase stratum. Adaptive P02 is Pareto-optimal within the phase-plus-code stratum.

### State estimation × route reconstruction

Every estimator below was run with **Fritsch–Carlson S2**, **Linear Chord**, and **Monotone PCHIP**. Live-position RMSE in each row agreed across those three terminal reconstruction settings.

| State estimator | Phase live RMSE | Phase+code live RMSE | Phase live RMSE with imposed gaps | Phase+code live RMSE with imposed gaps |
| --- | ---: | ---: | ---: | ---: |
| Heading AEKF, Joseph update | 5.959 m | 7.854 m | 5.975 m | 6.547 m |
| Heading AEKF, simplified update | 5.959 m | 7.854 m | 5.975 m | 6.547 m |
| Cartesian CV | 4.942 m | 6.292 m | 4.950 m | 5.776 m |
| Cartesian CV + IGG-III | 4.942 m | 6.292 m | 4.950 m | 5.776 m |
| Cartesian CV + IAE | 4.941 m | **18.380 m** | 4.949 m | **13.063 m** |
| Cartesian CV + IGG-III + IAE | 4.941 m | 6.561 m | 4.949 m | 6.089 m |

| Saved reconstruction method | Phase RMSE across eight withheld epochs | Phase+code RMSE across 20 withheld epochs |
| --- | ---: | ---: |
| Fritsch–Carlson S2 | 3.56196 m | 5.65526 m |
| Linear Chord | 3.56164 m | 5.77005 m |
| Monotone PCHIP | 3.56112 m | 5.57248 m |

The phase-only state main effect for Cartesian CV relative to Heading AEKF was **−6.212 m²** on physical-ride-averaged position MSE. The six states produced the same saved reconstruction errors for each method. Reconstruction consumes the batch-preprocessed raw observations rather than the estimator's live display route. State × reconstruction contrasts were **0** for the scored outcomes. HUD speed MAE was 0.130 m/s in the phase-only native stratum and 0.478 m/s in phase-plus-code. For both the client and the worker, distance MAE across all cells was 2.47 m on native phase-only and 24.48 m on native phase-plus-code. Raw phone position RMSE on the same native support was 3.70 m and 5.14 m in the existing comparison. [Raw-phone comparator](INTEGRATED_CYCLING_BENCHMARK_20261203.md)

**Pareto and independent validation.** The phase-only masking stratum favors Cartesian IAE or IGG-III+IAE with PCHIP. The phase-plus-code masking stratum favors Cartesian CV or IGG-III with PCHIP. IGG-III executed but gave no measurable benefit over CV. IAE alone was markedly worse on phase-plus-code. Cartesian CV plus PCHIP is the candidate to test against the pinned control on untouched data, with live position and saved-display reconstruction as its specific endpoints. The two-ride phase-only stratum and raw-phone advantage limit any adoption inference. P02 correction cannot be injected into this Cartesian adapter using the existing heading-specific API.

The isolated WP-04 and WP-06 results and the original Kalman, Piché, IGG-III, IAE and Fritsch–Carlson publications provide method context. Their benchmarks have different datasets, estimator inputs or masks, so the direct published comparison is **—**. [Kalman](https://doi.org/10.1115/1.3662552) · [Piché](https://doi.org/10.1002/acs.2571) · [IGG-III](https://doi.org/10.1007/s001900000157) · [IAE](https://doi.org/10.1007/s001900050236) · [Fritsch–Carlson](https://doi.org/10.1137/0717021)

## Walking

The ten unique configurations completed **203 Caramaschi tracks and six mechanism diagnostics each**. Two configurations serve in both factorial blocks. The current control reproduced all 203 archived POST outputs on the shared client fields and worker outputs. The primary 146 tracks have GNSS, phone step counts and IMU. The 57 partial tracks are reported separately.

| Detector | Cadence | Length | Arbitration | Primary client / worker MAE | Primary available distance | Partial client / worker MAE | Partial distance mismatches |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: |
| Forest Oak | Source + count fallback | Renaudin when valid | GNSS-first | 44.72 / 45.48 m | 110/146 | 93.76 / 96.48 m | 5 |
| Forest Oak | Source + count fallback | Profile/cohort fallback | GNSS-first | 44.72 / 45.48 m | 110/146 | 93.76 / 96.48 m | 5 |
| Oxford Dart author reference | Source + count fallback | Renaudin when valid | GNSS-first | 45.74 / 46.51 m | 72/146 | 96.67 / 130.89 m | **10** |
| Oxford Dart author reference | Source + count fallback | Profile/cohort fallback | GNSS-first | 45.74 / 46.51 m | 72/146 | 96.67 / 130.89 m | **10** |
| Forest Oak | Source + count fallback | Renaudin when valid | Environment preference | 44.91 / 45.73 m | 104/146 | 94.02 / 96.50 m | 5 |
| Forest Oak | Source + count fallback | Profile/cohort fallback | Environment preference | 44.91 / 45.73 m | 104/146 | 94.02 / 96.50 m | 5 |
| Forest Oak | Six-second count window | Renaudin when valid | GNSS-first | 44.72 / 45.48 m | 110/146 | 93.76 / 96.48 m | 5 |
| Forest Oak | Six-second count window | Profile/cohort fallback | GNSS-first | 44.72 / 45.48 m | 110/146 | 93.76 / 96.48 m | 5 |
| Forest Oak | Six-second count window | Renaudin when valid | Environment preference | 44.91 / 45.73 m | 104/146 | 94.02 / 96.50 m | 5 |
| Forest Oak | Six-second count window | Profile/cohort fallback | Environment preference | 44.91 / 45.73 m | 104/146 | 94.02 / 96.50 m | 5 |

### Detector × step length

Across the primary tracks, Oxford worsened participant-averaged client MAE by **0.67 m** with a 95% participant bootstrap interval of **[−0.71, 2.09] m**. Fully available distance dropped from **110/146 to 72/146**. The alternate detector introduced five client–worker mismatches in the partial cohort, each with no archived GNSS. The worker kept the client archive and rejected the uncorroborated step-only claim. The worker distance was lower by 426.80–493.16 m in those cases. Both Oxford cells fail the new-mismatch guard. The Forest Oak primary and partial configurations occupy the Pareto front.

Caramaschi supplies no participant height for these trials. The app therefore used its existing fallback in every original track, and the empirical length and detector × length effects were **0 m**. In the six diagnostic records with a fixed 170 cm and an imposed GPS gap, the Renaudin branch was used on 113 Oak and 194 Oxford updates, and the detector × length contrast on the recorded step contribution was **+0.080 m**. This is a mechanism check. Per-step accuracy and population claims remain **—**.

### Cadence × step length × arbitration

An environment-led hint selected step ownership on eight primary and two partial tracks per environment variant. Environment preference worsened participant-averaged primary absolute error by **0.08 m** (client, 95% interval [−0.29, 0.52] m) and **0.19 m** (worker, [−0.09, 0.57] m). Six more primary tracks and two more partial tracks reported a partial distance estimate. Changing cadence source or the length selector made no difference to empirical saved distance. Both paired and three-way empirical interactions were **0 m**. The 170 cm diagnostics exercised 113 Renaudin updates with source cadence and 100 with the six-second window. The cadence × length contrast on their saved step contributions was **−0.310 m**; the three-way diagnostic contrast was **0 m**. The GNSS-first configurations tie on the exposed outcome front. Keep the current Oak, source cadence, Renaudin-with-fallback and GNSS-first control for independent validation.

The 131 common archived Timed Walk outcomes were **36.94 m MAE / 10.80% MAPE**, compared with **47.20 m / 13.88%** for the control. Environment preference yielded 47.15 m MAE and Oxford yielded 48.10 m. These matched track and wheel-total comparisons retain the original acquisition-window caveat. The paper's 198-track offline QSS aggregate of 10.37% MAPE is external. Independent footfalls, cadence and exercise-pause labels are unavailable. The 73, 75 and 50 primary Auto-Pause entries observed for control, environment preference and Oxford respectively are diagnostics, with accuracy **—**. [Protocol-equivalent support and archived comparator](INTEGRATED_SYSTEM_BENCHMARK_20261203.md#archived-timed-walk-comparison) · [Forest Oak](https://doi.org/10.2196/47646) · [Oxford](https://doi.org/10.1109/EMBC.2018.8513319) · [Renaudin](https://doi.org/10.3390/s120708507)

## Running motion detection × indoor/outdoor detection

All four configurations completed all **88 SHL windows** through Record, Isar and the worker. The control exactly reproduced Phase 1 SHL on the archived fields and 1 Hz predictions. Stationary scores cover 80,994 broad-activity seconds, including 181 Still seconds. IOD scores cover 2,195 independently labelled seconds, including 169 indoors. Indoor/outdoor advice retains its current advisory role.

| GPS motion decision | IOD classifier | Still F1 | False stationary seconds | Terminal moving F1 | Indoor F1 | Indoor true / false positive seconds |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Current GPS stationary | Live iOS multisensor HMM | 17.20% | 1,562 | 99.381% | 0.00% | 0 / 0 |
| Current GPS stationary | MagIO GNB–HMM research branch | 17.20% | 1,562 | 99.381% | 0.43% | 3 / 1,209 |
| Historical two-mode IMM | Live iOS multisensor HMM | 4.27% | 6,142 | 99.381% | 0.00% | 0 / 0 |
| Historical two-mode IMM | MagIO GNB–HMM research branch | 4.27% | 6,142 | 99.381% | 0.43% | 3 / 1,209 |

The pinned IMM exercised all 88,485 eligible ordered phone fixes per cell. Its main effect was **+4.22 percentage points** of stationary classification loss, counting abstentions as errors, averaged within participant over paired sessions. GPS stationary coverage stayed 99.10%. MagIO ran on all 89,841 emitted IOD epochs per cell, including warm-up, and increased participant-averaged IOD classification loss by **63.54 percentage points**. IOD decision coverage on independently labelled seconds remained 100%. The motion × IOD interaction was **0** for these outcomes. IMM produced one fewer terminal false-moving second, two more unknown moving seconds and one more unknown Still second. Both motion methods confirmed zero stationary terminal seconds on the scored inputs. Each cell had zero Auto-Pause entries, zero native metric steps and 88/88 client–worker agreements within 1 mm.

All four cells are nondominated across F1, false alarms and coverage because the small benefits trade off against larger errors. Retain the current Running configuration as the independent-validation control. The IMM and MagIO substitutions preserve custody and fail to improve their main detection targets. Exercise Auto-Pause and physical transition latency remain **—**. No SHL boundary met the frozen transition proxy conditions. Running cadence, step-length and step-owned arbitration accuracy are **BLOCKED**, with native step observations and independent reference missing. SHL phone locations are runtime observations. Distance and position accuracy remain **—**. [SHL paper](https://doi.org/10.1109/ACCESS.2018.2858933) · [Motion methods and STAGA protocol](WP12_RESULTS_20261201.md) · [IOD methods and CIOD protocol](WP13_RESULTS_20261201.md)

## Independent validation and verification

Carry **Cartesian CV plus Monotone PCHIP** into the next Cycling holdout alongside the current Heading AEKF plus S2 control. Retain the current Walking and Running controls. The archive comparisons are development evidence; G06/Z3 and iPhone field gates remain open. Candidate and baseline outputs depend on the registered inputs and branches above. [Protected validation protocol](P0_HOLDOUT_PROTOCOL_20261201.md)

All 34 study cells completed the terminal lifecycle. The 3,002 results include 560 Cycling records, 2,030 empirical Walking records, 60 Walking diagnostics and 352 Running records. The execution receipts verify each cell's identical within-mode input checksum, instrumented sources and worker output checksum. Every registered alternative reached its applicable mechanism. The initial Cycling mask selection encountered duplicate callbacks at one reference epoch; the frozen selector removes all callbacks in both withheld epochs. No failed runtime cell was dropped. The matched historical controls reproduced the previously stored POST results on all overlapping fields. The Python tests also cover known masks and the contrast sign. [Reproduction commands](../../tooling/verification/integrated_benchmark/README.md#system-factorial-replay)

Flutter analysis reported zero issues. The unmodified regression suite passed 1,001 Flutter tests with six skips and the external-data tag excluded. Deno passed 148 tests. Python passed 16 benchmark tests including the factorial shape, masking, contrast, persisted-route support and Pareto checks.
