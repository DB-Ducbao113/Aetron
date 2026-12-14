# Consolidated evaluation results

Authority: the unchanged [frozen quality report](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/FINAL_SYSTEM_BENCHMARK_QUALITY_AWARE_20261206.md), [machine results](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/quality_aware_final_20261206.json), [scope correction](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/quality_aware_reporting_scope_20261206.json) and [full endpoint tables](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/QUALITY_AWARE_FROZEN_ENDPOINT_TABLES_20261206.md). Runtime `3cbc33331e02c2c84625c2c75f2353250857e62f`; run `run-20261206T042735Z-3dfdd67f55f2`. All public data retain EXPOSED_DEVELOPMENT status. Physical Field Evaluation is **NOT_TESTED**.

## Six functional groups and compatibility

| Group | Evaluated scope / unresolved boundary |
|---|---|
| B01 GPS Tracking | Wheel/RTK-supported Walking/Cycling distance; Running independent speed/distance references absent |
| B02 Native Pedometer Fallback | Oxford hardware/reference-device counts; native-capture rows are input diagnostics only, not native authority/measurement coverage; fallback metres unsupported |
| B03 Environment Classification | Compatible ADVIO/SHL labels and joint inputs; CIOD/HAR missing temporal/quality evidence retain abstentions and error scores |
| B04 Adaptive Source Switching | Software policy/capture invariants; independent physical transition truth/latency absent |
| B05 Integrated Workout Tracking | Nantes diagnostic source continuity; missing independent mixed-route distance and supported fallback scale block accuracy/ablation claims |
| B06 System Reliability | Execution/input diagnostics, stationary replay and host software contracts; physical lifecycle/synchronization untested |

Q1 means complete endpoint-required inputs; Q2 means present but degraded; Q3 means a required measurement channel is absent; Q4 means absent/incompatible independent accuracy reference and takes precedence for accuracy. Categories are fixed from original inputs/references, never prediction error. See [dataset compatibility and registry](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/DATASET_COMPATIBILITY_AND_QUALITY_REGISTRY.md). A good RTK reference does not improve the quality of the phone observations.

Original custody retains 914 source views,12 groups and 6,398 historical module attempts (1,328 EVALUATED,5,070 NOT_SUPPORTED), with zero engine failures/unavailable outputs. This grid is not the primary accuracy or measurement-coverage denominator. All original records, failures and unsupported cells remain preserved.

## Current distance and count errors

Errors below use **physical-group aggregation**, with Caramaschi retaining legacy per-track groups because shared-wheel session linkage is incomplete. Correlated views are not independent trials. MAE/RMSE/bias are metres except step_count, which uses steps; MAPE is percent. Bias is signed estimate minus reference.

| Endpoint / dataset | Quality | Evaluated / applicable views | Groups | MAE | RMSE | MAPE % | Bias |
|---|---|---:|---:|---:|---:|---:|---:|
| gps_distance / caramaschi | Q1 | 99 / 99 | 99 | 26.5980 | 38.8752 | 7.1672 | 4.4767 |
| gps_distance / caramaschi | Q2 | 99 / 99 | 99 | 147.6054 | 201.6871 | 34.4817 | -144.0146 |
| gps_distance / tu-wien-cycling | Q1 | 14 / 14 | 4 | 20.1095 | 31.6521 | 12.4983 | -5.0129 |
| gps_distance / tu-wien-walking | Q1 | 10 / 10 | 5 | 7.7832 | 10.0785 | 2.2207 | 7.1612 |
| stationary / hervanta | Q1 | 3 / 3 | 3 | 2.4645 | 2.9234 | NOT_SUPPORTED | 2.4645 |
| step_count / oxford-wpd | Q1 | 6 / 6 | 1 | 3.3333 | 4.0000 | 0.9702 | 0.0000 |

Walking equal-dataset MAPE is 11.522549%, versus11.531127% Development Baseline: only 0.0085785 percentage points improvement. Caramaschi-only MAPE 20.8415903→20.8244332% and MAE 87.1967385→87.1016882 m; H1 changes one exposed recording (`2_1`) by two admissions and 18.8199456 m. Other scored distance recordings are unchanged. The prior same-scorer checkpoint74→baseline Walking regression9.5294→11.5311% remains evidence; the small new benefit does not erase it. Cycling, Oxford count and stationary aggregates are unchanged. [Matched reports](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/quality_aware_frozen_comparison_20261206.json).

## Recording-view distance error tails

These distributions use **recording views**, not the physical-group aggregation above. Correlated devices/views remain visible. APE bands are descriptive, not declared accuracy targets.

| Dataset / quality | Positive-reference evaluated views | Median APE % | p90 APE % | Maximum APE % | Within10% APE |
|---|---:|---:|---:|---:|---:|
| caramaschi / Q1 | 99 | 4.3511 | 17.7790 | 43.0546 | 74 / 99 |
| caramaschi / Q2 | 99 | 19.0697 | 86.1231 | 100.0000 | 32 / 99 |
| tu-wien-cycling / Q1 | 14 | 6.3455 | 15.2412 | 86.6722 | 10 / 14 |
| tu-wien-walking / Q1 | 10 | 1.6757 | 4.3819 | 6.0563 | 10 / 10 |

Caramaschi Q2 includes100% APE and severe undercount; Cycling retains a recording-view maximum86.6722% APE. These failures remain in the result. GPS admission is not distance/time measurement coverage. Full signed-error distributions, group identities and all unsupported outputs remain in the machine JSON.

## Environment results and coverage

Dataset-balanced **group** macro-F1 is 0.336930, accuracy 28.9305%, and Uncertain70.2679%. Pooled epoch Uncertain is 99.8566%; it is dominated by incomplete CIOD joint-input observations. The following table is **pooled labeled epochs within each dataset**, a different aggregation; do not compare its values as group means. Uncertain is retained against the physical label rather than counted as a correct scene decision. Output coverage includes an abstention output; decision coverage counts actual Indoor/Outdoor decisions.

| Dataset / quality | Labeled epochs | Accuracy % | Macro-F1 | Decision coverage % | Conditional decision accuracy % | Uncertain % |
|---|---:|---:|---:|---:|---:|---:|
| advio / Q1 | 1,619 | 54.1692 | 0.722446 | 57.2576 | 94.6063 | 42.7424 |
| ciod / Q3 | 1,473,287 | 0.0000 | 0.000000 | 0.0000 | NOT_SUPPORTED | 100.0000 |
| har-pmd / Q3 | 31,250 | 0.0000 | 0.000000 | 0.0000 | NOT_SUPPORTED | 100.0000 |
| shl-running / Q1 | 2,404 | 47.3378 | 0.480489 | 51.4559 | 91.9968 | 48.5441 |

ADVIO retains 50 Outdoor→Indoor errors across 1,619 labeled epochs. CIOD/HAR have complete output abstention, not successful measurement. Conditional accuracy excludes abstentions and must always be paired with decision coverage; it cannot replace overall accuracy. Development venue exposure prevents independent transfer claims.

## Requirement and software verification

The unchanged [requirement matrix](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md) retains FR-01–FR-32 and 24 VERIFIED software requirements. Group counts are B01 5/6, B02 4/5, B03 3/4, B04 4/5, B05 3/4 and B06 5/8. Overall24/32=75% is requirement verification coverage, **not tracking accuracy**. FR-25–FR-32 remain NOT_TESTED physical application requirements.

The [recorded software report](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/SOFTWARE_VERIFICATION_QUALITY_AWARE_20261206.md) reports1,129 Flutter passes/6 existing skips,201 Deno passes,122 benchmark Python,33 adaptive Python and 35 application-evaluator passes; focused/Record/export suites overlap and are not summed as independent trials. Historical all-tag missing-fixture failures remain disclosed. Document-only authoring checks are separately recorded in [the verification report](../thesis/THESIS_BUILD_VALIDATION_REPORT.md).

## Unsupported and untested endpoints

Independent Running speed/distance; physical native capture/count accuracy; indoor fallback metres; independently timed source transitions; complete mixed-route accuracy; GPS-only/pedometer-only/quality-only/full-adaptive mixed-route ablations; and actual device background/offline/live synchronization are not established by these replay results. Missing empirical references remain NOT_SUPPORTED. Actual Android/iOS Field Evaluation remains NOT_TESTED; see [remaining checklist](PHYSICAL_FIELD_EVALUATION_CHECKLIST.md).

No universal MAPE threshold or weighted system score is declared. Target attainment is NOT_DECLARED with null met/not-met counts wherever no justified compatible target exists. Contextual paper scores use different cohorts, metrics or inputs; no unearned target attainment or global superiority follows. Original PRE proxy/scorer results retain their separate historical identity.
