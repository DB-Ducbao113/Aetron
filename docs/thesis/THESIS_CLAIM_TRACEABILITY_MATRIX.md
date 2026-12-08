# Thesis claim and requirement traceability

The historical research evidence is recorded in [the consolidated report](https://github.com/DB-Ducbao113/Aetron/blob/c41b8401d58ae259e3bb3544ec83358e9e83e2e9/docs/research/AETRON_FINAL_RESEARCH_REPORT.md). The current design reference is b30d0fa2; the following numbered requirements preserve the historical report scope, with current RO/RQ mapping below. Exact input digests are in [source_snapshot.json](review/source_snapshot.json); the final sealed-run description and matched preceding Full Thesis comparison are in [benchmark_snapshot.json](review/benchmark_snapshot.json).

| Required report content | Active thesis location | Evidence / interpretation |
|---|---|---|
| 1. Objectives/scope | Chapter 1 | Final directive; application artifact and three activities |
| 2. DSRM/FEDS | Chapter 1; Chapter 4 | Peffers 2007, Hevner 2004, Venable 2016; study-specific episode mapping |
| 3. Literature/rationale | Chapter 2 | Selected original publications and native API contracts |
| 4. Selected algorithm table | Chapters 2–3; Appendix A | Historical configurations and current P02 default distinguished |
| 5. Architecture | Chapter 3; figures 3.1–3.6 | Activity/environment/source separation, single arbiter, Record, ledger, persistence and worker |
| 6. Equations/parameters | Chapter 3; Appendix A | Current Chapter 3 equations and historical Appendix A registry; adaptations labeled |
| 7. Sources/licenses | Chapter 2; Appendix D | Registry/author audit, article/code/data rights separated |
| 8. Algorithm/code map | Chapters 3–4 | Four pinned Dart excerpts and independently calculated reference cases; final Dart execution pending |
| 9. Adaptations | Chapter 3 | Current EKF/P02 and historical IIR comparator; temporal rules, supported fallback and optional refinement |
| 10. Iteration/calibration method | Chapter 4; Appendix B | Original configuration, bounded search, common support and guards |
| 11. Software verification | Chapter 4; companion evidence ledger | Corrected runtime/build/check receipts; overlapping suites not summed |
| 12. Dataset/metric matrix | Chapter 4; Appendix B | Final admission and historical registries; unsupported cells explicit |
| 13. Formative results | Appendix B; generated formative table | Walking sensitivity, temporal default FIT/venue validation and historical Running-model development; all exposed |
| 14. Frozen System Benchmark | Appendix B; generated distance/environment/confusion tables | Corrected `9c7800d2` sealed run; all support and failures retained |
| 15. Comparison and PRE boundary | Appendix B; generated comparison table | Corrected versus preceding Full Thesis under `1.2.0`; older PRE pair retained under its own `1.1.0` identity |
| 16. Field method/results | Chapter 4; Appendix C | Android/iOS independent wheel/footfall/crossing protocol; NOT_TESTED |
| 17. Limitations | Chapters 4–5; Appendix B | Exposed/correlated recordings, abstention, unsupported references and absent physical evidence |
| 18. Conclusions | Chapter 5 | Scoped answers to RQ1–RQ5, including unanswered physical efficacy |
| 19. References | IEEE-numbered bibliography | Primary methodology/method citations and commit-pinned internal evidence |

| Quantitative claim | Exact source | Endpoint boundary |
|---|---|---|
| Walking grid, grouping, support, candidate errors | `selected_walking_formative_20261205.json` | Selected-filter component development data; final runtime grouping differs |
| Historical environment search/results | `adaptive_environment_development_20261205.json` | Earlier magnitude/light study; not final classifier score |
| Operational temporal default | `adaptive_temporal_default_development_20261205.json` | FIT-selected, venue-validation reported once; not independent final data |
| Running fallback model | `wp11_results_20261201.json` | Historical 84-trial/28-person model development; treadmill/native-phone distinction and mid-speed regression retained |
| FitRec compatibility | `review/fitrec_input_audit.json` | Original admitted-prefix checksum and aggregate-only key/row audit; no imputed input |
| Credit custody and numerical arithmetic | Independent candidate review and original sealed diagnostics | 230 numeric/684 unknown custody sessions; no universal physical ownership claim |
| Final distance/count/error/support/confusion/failure values | Final sealed `run.json`, recomputed through existing `summarize_run` | Domain replay, exposed development; no physical efficacy |
| Matched Full Thesis changes and complete status partitions | Two original sealed runs; existing `compare_runs` | Common groups and source-balanced aggregation; no unsupported superiority claim |
| Software counts/build outcomes | `adaptive_correction_final_software_20261205.json`, `ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json` and continuation review | Revision-specific executions; failed broad historical-fixture attempt explicitly retained |
| Physical numerical results | None | Not collected, not fabricated |

The final table checker requires a complete nonempty artifact seal, verifies every original file digest, recomputes summaries and checks exact rounded table rows. The document checker verifies bibliography identities, labels, inputs and build diagnostics. These are documentation checks, not independent scientific review or physical validation.


## Quality-aware continuation — 6 December 2026

| Claim | Current evidence | Limit |
|---|---|---|
| Practical integrated application, conditional component selection | Owner§21; chapter1/4/5 continuation; FINAL_CONFIGURATION_REGISTRY_20261206.json | No algorithm invention or replacement claimed |
| Fixed input-based Q1–Q4/B01–B06 reporting | Quality protocol/914-view registry and final sealed3cbc3333 run | Exposed development; difficult recordings retained |
| Walking aggregate11.531127→11.522549% | quality_aware_frozen_comparison_20261206.json | One recording improves; no broad accuracy acceptance |
| Caramaschi complete/degraded7.1672/34.4817% | quality_aware_final_20261206.json; current thesis table | Paper169/14 vs release203/19 prevents direct threshold comparison |
| Environment conditional accuracy with coverage | Final pooled confusion: ADVIO877/927decision927/1619; SHL1138/1237decision1237/2404 | False Indoor and CIOD/HAR abstention retained |
| Native capture199rows are diagnostics | quality_aware_reporting_scope_20261206.json | Native authority/measurement coverage NOT_SUPPORTED |
| Software/native/ownership contracts verified | Software Verification report and named24/32requirement matrix | Eight physical requirements NOT_TESTED; unknown custody retained |
| Prepared Android/unsigned iOS artifacts | QUALITY_AWARE_FIELD_BUILD_RECEIPT_20261206.json | iOS account/provisioning blocked; no installation or physical result |

## Chapter 1 research alignment checkpoint

The six RO and five RQ identities from the preceding manuscript (664a18e6) are retained. The following mapping records the revised wording and evidence boundary; it does not assert separate institutional approval of the previous wording.

| Original objective / retained intent | Question | Chapter 2 foundation | Chapter 3 design | Chapter 4 method and criterion | Available evidence and conclusion boundary |
|---|---|---|---|---|---|
| RO1: rule classification, missingness, confusion and abstention | RQ1 | 2.2, 2.6 | 3.7 | Classification confusion, Macro F1, Uncertain rate and coverage | Historical frozen replay; exposed data and absent compatible cues limit inference; no current-device accuracy claim |
| RO2: GPS-primary unified arbiter and native fallback | RQ2 | 2.3–2.7 | 3.2, 3.4–3.8 | Source admission, recovery, supported intervals, switching misses and latency | Pinned implementation and historical software/replay evidence; independently timed physical handovers remain unmeasured |
| RO3: exclusive ownership, canonical metrics, Cycling scope | RQ3 | 2.7–2.8 | 3.8–3.13 | Interval overlap, source totals, live/local/worker consistency and lifecycle fixtures | Pinned implementation and historical verification receipts; current installed-device and hosted parity unverified |
| RO4: method and parameter provenance, optional personal refinement | RQ1–RQ3 | 2.2–2.8 | 3.4–3.9 | Equation/source correspondence, configuration and supported input audit | Literature ledger and implementation traceability; personal calibration not established by physical results |
| RO5: diagnose failures, verify and freeze evaluated runtime, rerun supported endpoints | RQ4 | 2.3–2.6, 2.9 | 3.4–3.9 | Formative comparisons, MAE, RMSE, bias, MAPE, coverage and unsupported cases; software checks | Original historical runs and seals verified; not a new benchmark of b30d0fa2 |
| RO6: independent Android/iOS field evaluation | RQ5 | 2.1–2.9 | 3.1–3.13 | Wheel distance, independent footfalls, timed crossings, lifecycle and sync checks | Protocol only; NOT_TESTED; question remains unresolved |

The four organizing directions are editorial groupings, not replacement objective IDs. The previous fixed-family wording in the historical rows above describes the older research configuration, not the current default.

## Conclusion checkpoint

| Objective | RQ / Chapter 5 conclusion | Evidence boundary |
|---|---|---|
| RO1 | RQ1, partially supported | Historical classification replay, high abstention; no current-device accuracy |
| RO2 | RQ2, design supported | Pinned source arbitration and historical control fixtures; physical fallback and transitions unresolved |
| RO3 | RQ3, design supported with scoped verification | Ledger and historical contract checks; current installed-device and hosted consistency unverified |
| RO4 | RQ1–RQ3 and limitations | Literature-informed design; Pratama Eq. (3) attribution verified; original population derivation, suitability and covariance calibration remain open |
| RO5 | RQ4, answered within historical scope | Frozen benchmark identities 9c7800d2 and 3cbc3333, November report-only comparison; no equivalent b30d0fa2 evaluation |
| RO6 | RQ5, unanswered | Physical Field Evaluation NOT_TESTED |

Chapter 5 and Abstract preserve the six objectives and five questions, with no new empirical claims. Appendix B now contains the seven historical tables; Chapter 4 specifies mathematical and physical verification.

## Condensed manuscript mapping — 8 December 2026

Appendix A: historical configuration and parameters; Appendix B: dataset registry and supplementary sensitivity results; Appendix C: physical protocol; Appendix D: RO/RQ traceability and reproducibility. The six RO and five RQ lists are byte-identical to e4ab308a. All seven numerical table bodies and full captions remain unchanged; only short list-of-tables captions were added. Removed operational detail remains in the comparison baseline and companion evidence records.

## Equation-to-code checkpoint
RO4/RO5: 17 source excerpts and eleven deterministic component cases verified against b30d0fa2. See review/IMPLEMENTATION_CODE_TRACEABILITY.md and review/field_math_dart_validation.json. Final installed-build integration and physical performance remain unverified.
