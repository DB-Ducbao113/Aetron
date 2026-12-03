# Aetron system factorial experiment results

Control `661f85e33d2cb1dfb6f2cb720879072d46142a67`. These results are on exposed development data. This checkpoint contains the completed Cycling block. Walking and Running are in progress. [Frozen matrix](system_factorial_matrix_20261203.json) · [Execution and scoring protocol](SYSTEM_FACTORIAL_EXECUTION_REGISTRY_20261203.md)

## Cycling

All **20 configurations** finished 14 native and 14 imposed-gap windows through Record, Isar and the worker. All **560** records passed the checked distance/time/step custody guards. The adaptive Heading AEKF control reproduced the 14 existing POST outputs for terminal client values, worker outputs and GPS epochs. The strongest reference stratum consists of four phone–route windows from two physical rides. Its common live support was 793 native position epochs. Reconstructed points were separately evaluated on eight withheld phase-only RTK epochs. The lower-confidence phase-plus-code sensitivity uses ten windows and 20 withheld RTK epochs.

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

The phase-only state main effect for Cartesian CV relative to Heading AEKF was **−6.212 m²** on physical-ride-averaged position MSE. The six states produced the same saved reconstruction errors for each method. Reconstruction consumes the batch-preprocessed raw observations rather than the estimator's live display route. State × reconstruction contrasts were **0** for the scored outcomes. HUD speed MAE was 0.130 m/s in the phase-only native stratum and 0.478 m/s in phase-plus-code. Saved client and worker distance MAEs agreed across all cells at 2.47 m and 24.48 m respectively. Raw phone position RMSE on the same native support was 3.70 m and 5.14 m in the existing comparison. [Raw-phone comparator](INTEGRATED_CYCLING_BENCHMARK_20261203.md)

**Pareto and independent validation.** The phase-only masking stratum favors Cartesian IAE or IGG-III+IAE with PCHIP. The phase-plus-code masking stratum favors Cartesian CV or IGG-III with PCHIP. IGG-III executed but gave no measurable benefit over CV. IAE alone was markedly worse on phase-plus-code. Cartesian CV plus PCHIP is the candidate to test against the pinned control on untouched data, with live position and saved-display reconstruction as its specific endpoints. The two-ride phase-only stratum and raw-phone advantage limit any adoption inference. P02 correction cannot be injected into this Cartesian adapter using the existing heading-specific API.

The isolated WP-04 and WP-06 results and the original Kalman, Piché, IGG-III, IAE and Fritsch–Carlson publications provide method context. Their benchmarks have different datasets, estimator inputs or masks, so the direct published comparison is **—**. [Kalman](https://doi.org/10.1115/1.3662552) · [Piché](https://doi.org/10.1002/acs.2571) · [IGG-III](https://doi.org/10.1007/s001900000157) · [IAE](https://doi.org/10.1007/s001900050236) · [Fritsch–Carlson](https://doi.org/10.1137/0717021)

## Verification

Flutter analysis reported zero issues. The unmodified regression suite passed 1,001 Flutter tests with six skips and the external-data tag excluded. Deno passed 148 tests. Python passed 16 benchmark tests including the factorial shape, masking, contrast, persisted-route support and Pareto checks.
