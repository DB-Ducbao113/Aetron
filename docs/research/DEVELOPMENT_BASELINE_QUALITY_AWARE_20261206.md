# Development Baseline — Quality-Aware System Benchmark

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**

Runtime `9c7800d2e77475b801787752f089a97a8a2af6f7`; run `run-20261205T170834Z-2e356730a37e`. EXPOSED_DEVELOPMENT.
Fixed registry `58af4b7374d05907d43eaa3343eee7b3f1b6aedfe9fb24b49dd9e461a2e555ad`. Existing full-scope results retained: {'source_units': 914, 'module_attempts': 6398, 'status_counts': {'EVALUATED': 1328, 'NOT_SUPPORTED': 5070}}.

Execution, references, output and accuracy are separate axes. Failures can overlap unsupported endpoints. Targets are NOT_DECLARED where no justified threshold exists. Group errors average absolute/squared errors within groups before equal-group aggregation. Caramaschi groups are legacy track IDs, not established independent physical walks.

| Group / endpoint | Dataset / activity | Quality | Applicable | Sufficient reference | Successful replay | Evaluated / valid | Unsupported / not tested / failure | MAE / RMSE / MAPE / bias |
|---|---|---|---:|---:|---:|---|---|---|
| B01 gps_distance | caramaschi / walking | Q1 | 99 | 99 | 99 | 99 / 99 | 0 / 0 / 0 | 26.5980/38.8752/7.1672/4.4767 |
| B01 gps_distance | caramaschi / walking | Q2 | 99 | 99 | 99 | 99 / 99 | 0 / 0 / 0 | 147.7955/201.7140/34.5160/-144.2047 |
| B01 gps_distance | caramaschi / walking | Q3 | 5 | 5 | 5 | 0 / 0 | 5 / 0 / 0 | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| B01 gps_distance | fitrec-raw-prefix / running | Q4 | 432 | 0 | 432 | 0 / 0 | 432 / 0 / 0 | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| B01 gps_distance | nantes-mixed / walking | Q4 | 1 | 0 | 1 | 0 / 0 | 1 / 0 / 0 | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| B01 gps_distance | shl-running / running | Q4 | 88 | 0 | 88 | 0 / 0 | 88 / 0 / 0 | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| B01 gps_distance | tu-wien-cycling / cycling | Q1 | 14 | 14 | 14 | 14 / 14 | 0 / 0 / 0 | 20.1095/31.6521/12.4983/-5.0129 |
| B01 gps_distance | tu-wien-walking / walking | Q1 | 10 | 10 | 10 | 10 / 10 | 0 / 0 / 0 | 7.7832/10.0785/2.2207/7.1612 |
| B01 gps_distance | uliss-existing / walking | Q4 | 6 | 0 | 6 | 0 / 0 | 6 / 0 / 0 | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| B02 fallback_distance | caramaschi / walking | Q4 | 198 | 0 | 198 | 0 / 0 | 198 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B02 fallback_distance | nantes-mixed / walking | Q4 | 1 | 0 | 1 | 0 / 0 | 1 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B02 fallback_distance | oxford-wpd / walking | Q4 | 12 | 0 | 12 | 0 / 0 | 12 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B02 native_capture | caramaschi / walking | Q1 | 99 | 0 | 99 | 99 / 99 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B02 native_capture | caramaschi / walking | Q2 | 99 | 0 | 99 | 99 / 99 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B02 native_capture | nantes-mixed / walking | Q1 | 1 | 0 | 1 | 1 / 1 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B02 native_capture | oxford-wpd / walking | Q3 | 12 | 0 | 12 | 0 / 0 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B02 step_count | caramaschi / walking | Q4 | 198 | 0 | 198 | 0 / 0 | 198 / 0 / 0 | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| B02 step_count | nantes-mixed / walking | Q4 | 1 | 0 | 1 | 0 / 0 | 1 / 0 / 0 | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| B02 step_count | oxford-wpd / walking | Q1 | 6 | 6 | 6 | 6 / 6 | 0 / 0 / 0 | 3.3333/4.0000/0.9702/0.0000 |
| B02 step_count | oxford-wpd / walking | Q3 | 6 | 6 | 6 | 0 / 0 | 6 / 0 / 0 | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| B03 environment | advio / walking | Q1 | 8 | 8 | 8 | 8 / 8 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B03 environment | ciod / walking | Q3 | 85 | 85 | 85 | 85 / 85 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B03 environment | har-pmd / walking | Q3 | 52 | 52 | 52 | 52 / 52 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B03 environment | shl-running / running | Q1 | 38 | 38 | 38 | 38 / 38 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B03 environment | shl-running / running | Q4 | 50 | 0 | 50 | 0 / 0 | 50 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B04 switching | caramaschi / walking | Q4 | 198 | 0 | 198 | 0 / 0 | 198 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B04 switching | nantes-mixed / walking | Q4 | 1 | 0 | 1 | 0 / 0 | 1 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B05 integrated | nantes-mixed / walking | Q4 | 1 | 0 | 1 | 0 / 0 | 1 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | advio / walking | Q3 | 8 | 0 | 8 | 8 / 8 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | caramaschi / walking | Q2 | 198 | 0 | 198 | 198 / 198 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | caramaschi / walking | Q3 | 5 | 0 | 5 | 5 / 5 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | ciod / walking | Q3 | 85 | 0 | 85 | 85 / 85 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | fitrec-raw-prefix / running | Q2 | 432 | 0 | 432 | 432 / 432 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | har-pmd / walking | Q3 | 52 | 0 | 52 | 52 / 52 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | hervanta / stationary | Q2 | 3 | 0 | 3 | 3 / 3 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | nantes-mixed / walking | Q2 | 1 | 0 | 1 | 1 / 1 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | oxford-wpd / walking | Q2 | 6 | 0 | 6 | 6 / 6 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | oxford-wpd / walking | Q3 | 6 | 0 | 6 | 6 / 6 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | shl-running / running | Q2 | 88 | 0 | 88 | 88 / 88 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | tu-wien-cycling / cycling | Q2 | 14 | 0 | 14 | 14 / 14 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | tu-wien-walking / walking | Q2 | 10 | 0 | 10 | 10 / 10 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 execution | uliss-existing / walking | Q2 | 6 | 0 | 6 | 6 / 6 | 0 / 0 / 0 | descriptive / NOT_SUPPORTED |
| B06 stationary | hervanta / stationary | Q1 | 3 | 3 | 3 | 3 / 3 | 0 / 0 / 0 | 2.4645/2.9234/NOT_SUPPORTED/2.4645 |

## Recording-view APE distributions

| Dataset / quality | Eligible positive reference outputs | ≤5% | ≤10% | ≤15% | ≤20% | Min / median / p90 / max APE % |
|---|---:|---|---|---|---|---|
| caramaschi / Q1 | 99 | 52 (52.5253%) | 74 (74.7475%) | 83 (83.8384%) | 91 (91.9192%) | 0.0454/4.3511/17.7790/43.0546 |
| caramaschi / Q2 | 99 | 20 (20.2020%) | 32 (32.3232%) | 43 (43.4343%) | 50 (50.5051%) | 0.0839/19.0697/86.1231/100.0000 |
| caramaschi / Q3 | 0 | 0 (N/A%) | 0 (N/A%) | 0 (N/A%) | 0 (N/A%) | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| fitrec-raw-prefix / Q4 | 0 | 0 (N/A%) | 0 (N/A%) | 0 (N/A%) | 0 (N/A%) | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| nantes-mixed / Q4 | 0 | 0 (N/A%) | 0 (N/A%) | 0 (N/A%) | 0 (N/A%) | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| shl-running / Q4 | 0 | 0 (N/A%) | 0 (N/A%) | 0 (N/A%) | 0 (N/A%) | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |
| tu-wien-cycling / Q1 | 14 | 5 (35.7143%) | 10 (71.4286%) | 12 (85.7143%) | 13 (92.8571%) | 0.0535/6.3455/15.2412/86.6722 |
| tu-wien-walking / Q1 | 10 | 9 (90.0000%) | 10 (100.0000%) | 10 (100.0000%) | 10 (100.0000%) | 0.0219/1.6757/4.3819/6.0563 |
| uliss-existing / Q4 | 0 | 0 (N/A%) | 0 (N/A%) | 0 (N/A%) | 0 (N/A%) | NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED/NOT_SUPPORTED |

## Environment: pooled labeled epochs (not independent trials)

| Dataset / quality | Accuracy | Macro F1 | Decision coverage | Conditional accuracy | Uncertain | Matched outputs / reference opportunities |
|---|---|---|---|---|---|---|
| advio / Q1 | 0.5417 | 0.7224 | 0.5726 | 0.9461 | 0.4274 | 1619 / 1619 |
| ciod / Q3 | 0.0000 | 0.0000 | 0.0000 | NOT_SUPPORTED | 1.0000 | 1473287 / 1473287 |
| har-pmd / Q3 | 0.0000 | 0.0000 | 0.0000 | NOT_SUPPORTED | 1.0000 | 31250 / 31250 |
| shl-running / Q1 | 0.4734 | 0.4805 | 0.5146 | 0.9200 | 0.4854 | 2404 / 2404 |
| shl-running / Q4 | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 / 0 |

Confusion matrices, class precision/recall, recording endpoints, grouping, GPS admission and all unavailable values remain in the companion JSON. Admission is not time/distance coverage. No independent Running/fallback/mixed-route accuracy or physical latency is manufactured. Physical Field Evaluation is NOT_TESTED.

Preserved historical equal-dataset baseline: Walking MAPE11.5311%, Cycling12.4983%, environment group Macro F1 0.3369297 / Uncertain70.2679%, stationary false distance2.4645m, zero recorded engine failures. These source/group aggregates differ from pooled-epoch and quality-stratified values. No runtime change produced this reorganization. Zero confirmed duplicate metres covers inspected credited intervals only; absent ownership evidence is not a zero.
