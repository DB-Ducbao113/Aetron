# Thesis claim traceability matrix

The report source snapshot is `99f66da380998b7fcf08346125702a367534a8b2`. The concurrent documentation decision `8a4725c` was inspected. The described runtime is `5ce3e8404de5d2a4ab85b13097134c138ec90552`. References below are repository paths relative to its root. All measurements come from existing dated receipts.

| Claim / section | Foundation and citation | Source evidence | Qualification |
|---|---|---|---|
| Ch. 1 contribution and methodology | Engineering research, Peffers, `aetron2026masterplan` | `docs/research/MASTER_RESEARCH_PLAN.md` v2.1 | Integration of existing methods, no newly invented positioning method |
| Ch. 1/5 objectives | Thesis synthesis RO1–RO6, RQ1–RQ5 | Master Plan objectives and actual selection/integration/evaluation records | Outcome assessed individually |
| Ch. 2 foundation taxonomy | Published S, platform P, mathematical M, engineering E | `literature_review/LITERATURE_REVIEW_INITIAL_CORE_ENGINE.md`, `SOURCE_TRACEABILITY_MATRIX.md` | Categories are distinct |
| Ch. 2/3 direct coordinate authority | Platform specifications | `FINAL_SELECTED_ALGORITHMS.md`, `gps_smoothing_service.dart` factory/acceptedGnss | W/R/C direct default. Diagnostic filters excluded from canonical source |
| Offline MovingPandas | Graser 2019 and v0.23.0 source | `movingpandas_outlier_cleaner.dart`, `ALGORITHM_PARAMETER_REGISTRY.md` | Full batch 3 × Q0.95 speed condition. Causal admission remains separate |
| Karney inverse | Karney 2013 | Native WGS84 cleaner implementation and source cards | Used for offline cleaner speeds, Haversine canonical meters retained |
| Haversine radii | Standard spherical math, WGS84 convention and worker convention | `workout_tracking_engine.dart`, worker Haversine kernel | Client 6,378,137 m, worker 6,371,000 m. Difference disclosed |
| Fritsch–Carlson | Fritsch and Carlson 1980 | `fritsch_carlson_spline.dart`, reproduction matrix | Region S2 primitive. Eligible 2–15 s display-only policy has separate attribution |
| Forest Oak | Straczkiewicz source and 45fb410 author code | `WP07_METHOD_SELECTION.md`, exact-grid receipts, reproduction matrix | 509/509 split core, 432/509 adapter. Segmentation/full-bout limit retained |
| Native counts/cadence/distance | Apple/Android platform contracts | `AetronStepSensorPlugin.swift`, native adapter and `step_tracking_service.dart` | Platform algorithm internals opaque, actual device efficacy pending |
| Xu | Xu 2022 | Reproduction matrix and `xu_running_step_detector.dart` | Observer only. Original 98.35% and later 85.13% have different recorded source support |
| Robust SmartStep | Sayyaf et al., DOI 10.1109/PLANS61210.2025.11028276 | `wp09_robust_smartstep_screen_20261204.json` | Distinct from Al Abiad SmartStep. 171 author CSV vs 179 table retained |
| Cadence | Unit conversion and Apple currentCadence | `cadence_calculator_service.dart`, `WP10_METHOD_SELECTION.md` | Published/native path separated from interim window/generic burst rules |
| Walking step length | Pratama Eq. 3 | `research_walking_step_length.dart`, `WP11_METHOD_SELECTION.md` | 0.415H male / 0.413H female, height in m, per individual step |
| Missing pedestrian distance | Application input/ownership contract | `record_providers.dart`, `CORE_ENGINE_INTEGRATION_MATRIX.md` | Walking eligible profile first, alternative native distance, else unavailable. No imputation |
| CMMotionActivity role | Apple API and engineering edge support | `WP12_PLATFORM_MOTION_CONTRACT_20261205.md`, `SC_A4_SHARED_MOTION_DEPENDENCY_20261205.md` | Foreground wholly supported GNSS edges only. No accepted false-step or Auto-Pause gating |
| Context vs legacy environment | Source-code branch analysis | `record_providers.dart` `_onEnvironmentChanged`, IOD controller | Scientific IOD advisory, separate legacy environment workflow may request fallback |
| NOAA/USNO | Standard physical computation/specification | Solar source and reproduction matrix | Geometric center −6 degrees, 1901–2099 numerical domain, missing context explicit |
| Exclusive distance lanes | Aetron engineering | `FINAL_SELECTED_ALGORITHMS.md`, `CORE_ENGINE_INTEGRATION_MATRIX.md` | Cycling excludes pedestrian contribution, recovery chord not credited |
| Duration/speed/pace/cadence/laps | Standard units and engineering conservation | Metric coverage contract, P6 fixtures, Group D review | Exact support must match numerator and denominator |
| Gross energy | Herrmann et al. 2024 and source workbook | `user_profile.dart`, finalizer and Group D review | MET × kg × hours. Body mass required. Gross differs from active energy |
| Six exact Running bands | Official Compendium running table | `ALGORITHM_PARAMETER_REGISTRY.md` | Exact endpoints/code/MET only. Gaps and contextual mappings remain interim |
| Offline custody and ERD | Aetron engineering and official storage interfaces | Isar entities, versioned migrations, reconciliation worker | Conceptual ERD, privacy projection excludes local native timeline |
| Original/reproduction comparisons | Original papers and author artifacts | `ALGORITHM_REPRODUCTION_MATRIX.md`, `ALGORITHM_RESEARCH_CARDS_20261205.md` | Different datasets not ranked as matched experiments |
| 1,752-session initial characterisation | Exposed integrated system evaluation | `BENCHMARK_1A_REPORT.md`, `benchmark_1a_coordinated_final_20261205.json` | 1,044 W / 680 R / 28 C, runtime 02d353c/fa73536 |
| C1 current integrated characterisation | Engineering correction and measured outcomes | `GROUP_A_TARGETED_IMPROVEMENT_20261205.md`, `benchmark_1a_group_a_round1_20261205.json` | Runtime 5ce3e84. Fresh targeted baseline254, full candidate1752, reused earlier invariant archive disclosed |
| Round 1 trade-offs | Existing paired receipts | Same report, fresh common-support target metrics | Caramaschi integrated worsens, partial improves; SHL stillness worsens |
| Recovery provenance | Engineering state/custody | Round 1 full integrity receipt | 22 enriched recovery-source labels across 5 sessions changed. Captured values/order retained, no whole-payload hash identity claim |
| Round 2 alternatives | Source-specific diagnostic components | `GROUP_A_TARGETED_IMPROVEMENT_ROUND2_20261205.md` and comparison JSON | No integrated candidate2. Source masks and metrics kept distinct |
| G08 failure | Existing zero-reference nuisance corpus | Benchmark1A and Round1 receipts | 77/290 seated986, 78/290 standing976. Zero meters has unavailable semantics |
| Running reference gap | Registered corpus ground truth | `BENCHMARK_1A_REPORT.md` dataset coverage | No matched Running distance/position truth |
| 1B | Evaluation protocol/custody | `CLOSURE_INDEPENDENT_VALIDATION_20261203.md` | SEALED / NOT EXECUTED. No payload access during writing |
| Benchmark2 | Approved field protocol plus clearly labelled planned wheel pilot | Master Plan §11, `app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md` | NOT TESTED. Actual repetitions remain absent |
| Physical methodology | Gilgen-Ammann 2020, INTERLIVE, Bland–Altman | Original publisher/author references | Device study supports methodology, no universal <5% threshold transferred |
| Verification counts | Commit-pinned software receipts | App.H source citations and dated research reports | Tests inspected, not rerun as scientific measurements |
| Title and historical2.5% | Original student report | 54-page Pre-Thesis PDF, pages42–43/46; prior Overleaf main.tex | Historical prototype only. Original PDF and source untouched |

Numeric parameter details are preserved row by row in Appendix C, with diagnostic and historical methods labelled separately. The bibliography retains original articles and distinct dataset deposits. Duplicate Haversine identity is consolidated, and new methodological/reference records are automatically cited.
