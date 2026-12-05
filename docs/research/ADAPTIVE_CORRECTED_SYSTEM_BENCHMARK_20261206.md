# Corrected adaptive System Benchmark — 2026-12-06

The unchanged frozen Unified Workout Engine completed the existing full benchmark. This is exposed/development domain-service replay. Physical Android/iOS Field Evaluation remains **NOT_TESTED**.

## Identity and completeness

- Candidate: `run-20261205T170834Z-2e356730a37e`, runtime `9c7800d2e77475b801787752f089a97a8a2af6f7`.
- Checkpoint 74: `run-20261205T172300Z-aebdc2220382`, runtime `74b190edf61bbd0d5612387dfbf68cede61d1efa`.
- Both executions were already running in `/private/tmp/aetron-thesis-lock-20261205` when continuation began. Their source bytes, freezes and invocations were independently checked before reusing their completed sealed outputs. They are separate executions from the interrupted correction logs; no partial run was relabeled.
- Both use benchmark **1.2.0**, identical source adapters, eligibility, labels, grouping and scorer. Each includes all 12 dataset groups, **914 source recording/views and 6,398 module attempts**; no recording limit or exclusion was added.
- Candidate statuses: `{'EVALUATED': 1328, 'NOT_SUPPORTED': 5070}`. Baseline statuses: `{'EVALUATED': 1328, 'NOT_SUPPORTED': 5070}`. Each includes 914 operational coverage attempts; EVALUATED does not mean 1,328 independent accuracy trials. The pair has6,398 matched keys and414 scored common-support endpoint pairs (222outdoor,183environment,6steps,3stationary).
- Scorer SHA-256: `263aea9fb5081589f0ffb986c773c0f4f63588080a8bb6b40377f64358aac046`.
- Methodology SHA-256: `82ca242119defba87da15f2aac807379771c64fd5b0045274dd70dc7c453818b`.
- Dataset manifest SHA-256: `d5493c8122b70cd45cd8667885cee51a1548c2c158a8550ece9caaba8ee3d3b8`.
- Candidate configuration: `9a3e56be844ace19469139aa276823d1b6be395dbf952ea8ce0521c9526fce65`; baseline configuration: `d9499a984b124f7639635c1c384d695d7412196cfa6a1ae5dc32767e8335486c`.
- [Complete machine summary](adaptive_corrected_system_benchmark_20261206.json), [descriptive custody/class audit](adaptive_corrected_system_audit_20261206.json), [frozen parameters](FINAL_ENGINE_FREEZE.json), [independent review](adaptive_closure_review_20261206/06-code-review-numerical-closure.md).

## Matched comparison

Values use mean within physical recording groups, then equal dataset means on common support. Percentage-error values are percent; F1 is on [0,1]; stationary error is metres. Unsupported cells remain NOT_SUPPORTED. The checkpoint74 bridge lacks the historical Record ledger, so this compares pinned domain integrations rather than two complete mobile application versions.

| Endpoint | Checkpoint 74 | Corrected | Difference | Common groups | Status |
|---|---:|---:|---:|---:|---|
| Outdoor Walking MAPE | 9.5294 | 11.5311 | 2.0017 | 203 | AVAILABLE |
| Outdoor Running MAPE | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Outdoor Cycling MAPE | 12.4983 | 12.4983 | 0.0000 | 4 | AVAILABLE |
| Walking fallback distance MAPE | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Running fallback distance MAPE | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Walking step-count error | 0.9702 | 0.9702 | 0.0000 | 1 | AVAILABLE |
| Running step-count error | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Environment macro F1 | 0.0000 | 0.3369 | 0.3369 | 160 | AVAILABLE |
| Indoor-to-Outdoor latency | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Outdoor-to-Indoor latency | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Mixed-route distance error | NOT_SUPPORTED | NOT_SUPPORTED | NOT_SUPPORTED | 0 | NOT_SUPPORTED |
| Stationary false GPS distance | 2.6758 | 2.4645 | -0.2113 | 3 | AVAILABLE |

The Walking regression is retained. No selected GPS method, threshold, eligibility rule or difficult recording was changed after seeing these scores. Cycling remains GPS-only; Running accuracy is unsupported on admitted inputs even though its speed authority is verified in software.

## Distance and step errors

| Dataset / endpoint | Supported source units | Physical groups | Baseline MAE | Corrected MAE | Baseline MAPE % | Corrected MAPE % | Corrected bias | Corrected RMSE |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| caramaschi (m) | 198 | 198 | 68.9008 | 87.1967 | 16.5615 | 20.8416 | -69.8640 | 145.2581 |
| tu-wien-walking (m) | 10 | 5 | 8.5341 | 7.7832 | 2.4973 | 2.2207 | 7.1612 | 10.0785 |
| tu-wien-cycling (m) | 14 | 4 | 20.1095 | 20.1095 | 12.4983 | 12.4983 | -5.0129 | 31.6521 |
| oxford-wpd (steps) | 6 | 1 | 3.3333 | 3.3333 | 0.9702 | 0.9702 | 0.0000 | 4.0000 |
| hervanta (m) | 3 | 3 | 2.6758 | 2.4645 | NOT_SUPPORTED | NOT_SUPPORTED | 2.4645 | 2.9234 |

Overall walking outdoor MAE: 38.7174 → 47.4900 m; MAPE: 9.5294 → 11.5311%.

Overall running outdoor MAE: NOT_SUPPORTED → NOT_SUPPORTED m; MAPE: NOT_SUPPORTED → NOT_SUPPORTED%.

Overall cycling outdoor MAE: 20.1095 → 20.1095 m; MAPE: 12.4983 → 12.4983%.

TU Wien phase/phase-code reference tiers remain separate in the machine summary; correlated device/reference views are grouped. Oxford evaluates six co-logged hardware/reference step-count views from one physical group (MAE in steps), not Android TYPE_STEP_COUNTER or Apple CMPedometer accuracy on a live phone. Native event capture times are absent. Native fallback-distance error and independent Running step-count error remain **NOT_SUPPORTED**.

## Environment classification

Classification accuracy counts Uncertain as a miss. Macro F1 averages defined class F1 values within each source recording, then the existing physical-group/dataset aggregation. Per-class precision is undefined when there are no predictions; this is shown as NOT_SUPPORTED rather than zero precision. Pooled epoch counts are descriptive and are not independent trials.

| Dataset | Reference epochs | Corrected group accuracy % | Corrected group Macro F1 | Corrected group Uncertain % | Baseline Uncertain % |
|---|---:|---:|---:|---:|---:|
| advio | 1619 | 60.8748 | 0.7019 | 37.5060 | 100.0000 |
| shl-running | 2404 | 54.8473 | 0.6458 | 43.5655 | 100.0000 |
| ciod | 1473287 | 0.0000 | 0.0000 | 100.0000 | 100.0000 |
| har-pmd | 31250 | 0.0000 | 0.0000 | 100.0000 | 100.0000 |

Dataset-balanced group accuracy: 0.0000% → 28.9305%; Uncertain: 100.0000% → 70.2679%. These denominators cover 160 physical groups across four datasets.

| Pooled candidate dataset | Indoor truth → [Indoor, Outdoor, Uncertain] | Outdoor truth → [Indoor, Outdoor, Uncertain] | Accuracy % | Uncertain % |
|---|---|---|---:|---:|
| advio | [308, 0, 98] | [50, 569, 594] | 54.1692 | 42.7424 |
| shl-running | [48, 13, 119] | [86, 1090, 1048] | 47.3378 | 48.5441 |
| ciod | [0, 0, 913917] | [0, 0, 559370] | 0.0000 | 100.0000 |
| har-pmd | [0, 0, 15624] | [0, 0, 15626] | 0.0000 | 100.0000 |
| All pooled epochs (1508560) | [356, 13, 929758] | [136, 1659, 576638] | 0.1336 | 99.8566 |

| Candidate pooled dataset / class | Precision | Recall | F1 | Reference support |
|---|---:|---:|---:|---:|
| advio / indoor | 0.8603 | 0.7586 | 0.8063 | 406 |
| advio / outdoor | 1.0000 | 0.4691 | 0.6386 | 1213 |
| shl-running / indoor | 0.3582 | 0.2667 | 0.3057 | 180 |
| shl-running / outdoor | 0.9882 | 0.4901 | 0.6552 | 2224 |
| ciod / indoor | NOT_SUPPORTED | 0.0000 | 0.0000 | 913917 |
| ciod / outdoor | NOT_SUPPORTED | 0.0000 | 0.0000 | 559370 |
| har-pmd / indoor | NOT_SUPPORTED | 0.0000 | 0.0000 | 15624 |
| har-pmd / outdoor | NOT_SUPPORTED | 0.0000 | 0.0000 | 15626 |
| All pooled epochs / indoor | 0.7236 | 0.0004 | 0.0008 | 930127 |
| All pooled epochs / outdoor | 0.9922 | 0.0029 | 0.0057 | 578433 |

All baseline reference epochs were Uncertain: both predicted-class columns are zero, reference supports are unchanged, accuracy/recall/F1 are zero and precision is undefined. The baseline full confusion matrices remain in its sealed archive.

ADVIO overlaps the documented bounded development calibration; it is not an independent holdout. The 50 outdoor→Indoor errors are retained. SHL also retains 86 outdoor→Indoor and 13 indoor→Outdoor errors. CIOD lacks physical timestamps for the temporal feature; HAR-PMD lacks observed GPS quality. No missing feature was invented to force a decision. The pooled corpus remains overwhelmingly Uncertain because CIOD dominates epoch counts. Operational decisions on compatible observations do not establish universal cross-device classifier accuracy.

## Source switching, exclusive ownership and coverage

| Dataset | Sources | Module attempts | EVALUATED | NOT_SUPPORTED | UNAVAILABLE | ENGINE_FAILURE |
|---|---:|---:|---:|---:|---:|---:|
| advio | 8 | 56 | 16 | 40 | 0 | 0 |
| caramaschi | 203 | 1421 | 401 | 1020 | 0 | 0 |
| ciod | 85 | 595 | 170 | 425 | 0 | 0 |
| fitrec-raw-prefix | 432 | 3024 | 432 | 2592 | 0 | 0 |
| har-pmd | 52 | 364 | 104 | 260 | 0 | 0 |
| hervanta | 3 | 21 | 6 | 15 | 0 | 0 |
| nantes-mixed | 1 | 7 | 1 | 6 | 0 | 0 |
| oxford-wpd | 12 | 84 | 18 | 66 | 0 | 0 |
| shl-running | 88 | 616 | 126 | 490 | 0 | 0 |
| tu-wien-cycling | 14 | 98 | 28 | 70 | 0 | 0 |
| tu-wien-walking | 10 | 70 | 20 | 50 | 0 | 0 |
| uliss-existing | 6 | 42 | 6 | 36 | 0 | 0 |

| Dataset | GPS accepted | GPS rejected | Source-label changes |
|---|---:|---:|---:|
| advio | 0 | 0 | 0 |
| caramaschi | 53931 | 5689 | 2113 |
| ciod | 0 | 0 | 0 |
| fitrec-raw-prefix | 0 | 203461 | 0 |
| har-pmd | 0 | 0 | 0 |
| hervanta | 17 | 172 | 2 |
| nantes-mixed | 305 | 124 | 24 |
| oxford-wpd | 0 | 0 | 0 |
| shl-running | 0 | 88485 | 0 |
| tu-wien-cycling | 1171 | 2359 | 52 |
| tu-wien-walking | 2718 | 606 | 66 |
| uliss-existing | 1562 | 383 | 52 |

The corrected outputs contain 2,309 source-label changes (including GPS↔unavailable), 58,390 checked credit spans, and 0 unexplained positive gains. Duplicate-custody diagnostics are supported for 230/914 source units and show 0.0 m confirmed duplicate credit there; 684 source units retain unknown custody. This is software interval evidence, not independently observed physical ownership. No backward output timestamps or decreasing cumulative distance were observed.

Nantes: two co-timed gains total 2.1329555475202 m in this corrected execution; 292 credit spans, 24 source-label changes, confirmed duplicate credit 0.0 m. These are valid GPS interval closures following co-timed step snapshots. The original audited 2.1321646358673547 m belongs to checkpoint74 and is preserved separately; neither coincidence is itself evidence of double counting.

Public native-count streams lack eligible captured fallback intervals/profile/reference distance. These data therefore do not establish physical GPS↔pedometer switching accuracy, pedometer distance coverage or crossing latency. Real Record software tests supply those integration scenarios with synthetic captures and the actual default classifier/arbiter, without substituting mocked environment outputs. [Continuation verification](adaptive_correction_closure_verification_20261206.json) records 29 Record tests, 11 fresh canonical worker exports, standard Flutter1122/6existing skips/0fail, Deno187, Python33/106/34 and analyzer0issues. Physical synchronization/background/lifecycle results remain NOT_TESTED.

The inherited `invalid_distance_n` diagnostic also counts explicit null distance on non-distance sensor snapshots. It is not a count of negative, fabricated or corrupt canonical metre totals. The scorer was not changed during frozen evaluation.

## Failure cases and completion boundary

| Recording | Baseline absolute error m | Corrected absolute error m |
|---|---:|---:|
| 8_4 | 574.0054 | 596.3376 |
| 3_8 | 498.2383 | 505.9034 |

The [distance-loss audit](ADAPTIVE_DISTANCE_LOSS_AUDIT_20261205.md) traces acquisition outages, admission, reanchoring, stationary suppression and Kalman reduction for these retained recordings. The corrected arbitration additionally enforces fresh support and two-capture recovery. The paired results measure the combined integration change; they do not isolate a causal contribution from each guard. No gap chord or invented fallback distance was added to close the large wheel-reference gaps.

The historical [PRE proxy comparison](AETRON_FINAL_RESEARCH_REPORT.md#15-historical-pre-thesis-proxy-versus-checkpoint74-comparison) and all earlier sealed runs remain unchanged. PRE is not an authenticated original thesis submission. Do not directly compare scores across the 1.1.0 and 1.2.0 methodologies as an algorithm effect.

The selected Caramaschi, Biernacki, Lißner/Huber, native pedometer and rule-based families are preserved. This completes the supported frozen host evaluation; it does not confer scientific superiority or production readiness. Identifiable [Android and unsigned iOS builds](ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json) retain runtime9c7800d2. Remaining work requires physical phones, measuring-wheel/manual-step/crossing references, and owner iOS signing/provisioning. Optional personal calibration must remain separate from final evaluation. No merge to main/ekf, backend deployment or physical result is claimed.

Archive and original run SHA-256: [paired publication receipt](adaptive_corrected_paired_receipt_20261206.json). The [sealed comparison archive](final_system_benchmark_evidence/compare-20261205T172318Z-e39fb5dcb466.tar.gz) contains the existing CLI Markdown/CSV/JSON and five SVG charts. To reproduce descriptive tables, extract the sealed runs and use `aetron-benchmark compare` or `summarize_final_research.py` with a fresh output path; existing evidence must not be overwritten.
