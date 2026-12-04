# Targeted Core Engine improvement register

**T5a draft · 2026-12-04 · DEVELOPMENT CANDIDATE — NOT FROZEN.** D1 is published at `40c7da4`. D2 edits are active in the main worktree and await their published/tested checkpoint. T4b PRE/POST values remain pending. The historical observations below retain their original runtime and scope. [Selection decisions](INITIAL_ALGORITHM_SELECTION.md) · [Pre-registered evaluation and guards](BENCHMARK_1A_REPORT.md)

| Entry | Endpoint / responsible components | Current disposition | Completion dependency |
|---|---|---|---|
| D1 · WP-03/04 | Display position; estimator dispatch | Implemented `40c7da4`, paired measurement pending | T4b with D2 and G-a–G-d |
| D2 · WP-11/14 | Step-lane distance and availability | Selected policy, main-worktree implementation pending publication | T3 tests/push, then T4b |
| G08 · WP-07/09 | Missing-GNSS Walking nuisance | FAIL; candidate adoption BLOCKED | Compatible input, mobile/license evidence, nuisance/true-walk/recovery evaluation |
| WP-16 | Walking client/worker distance | 111 residual historical disagreements; T5b diagnosis complete | Source-supported aligned claim evidence and later T4b membership |
| WP-12 | Stop/move and Auto-Pause support | Scientific replacement BLOCKED | Compatible causal short-stop/slow-motion labels and device timing |
| WP-13 | Indoor/outdoor advice | Classifier replacement BLOCKED | Compatible iOS channels and labeled doorway/reference support |
| WP-02.01 | Kinematic GNSS admission | EVIDENCE_GAP, freeze blocker | Source-supported admission policy and matched retention/error evidence |

## D1 — Live display source fidelity

The default Running Heading EKF and Cycling Cartesian CV depended on interim Q/R, gates, re-anchor and noise settings. Direct admitted GNSS provides an eligible display path using the platform position contract. The diagnostic comparators and previous mode-specific position trade-offs remain recorded in the selection evidence. D1 selects `acceptedGnss` for W/R/C display while canonical GNSS distance retains its accepted-edge owner. S2 reconstruction remains display-only. [Parameter provenance](ALGORITHM_PARAMETER_REGISTRY.md#wp-03--wp-04--gnss-correction--state-estimation) · [Direct-display comparison](gnss_direct_display_replay_20261204.json)

The implementation commit `40c7da4` records Flutter analysis with zero issues, 1,046 passing Flutter tests with six skips, and 155 passing Deno tests. These are published checks from that checkpoint. Its independent accuracy and physical performance gates remain open. The scoped Cycling comparator has an adverse phase-plus-code maximum error trade-off (50.76 m direct versus 33.60 m CV); Running lacks matched position truth. [Implementation and checks](https://github.com/DB-Ducbao113/Aetron/commit/40c7da4)

| Required paired result | PRE | POST | State |
|---|---|---|---|
| Position MAE/RMSE/P95/max, matched support by cohort/mode | Pending T4b | Pending T4b | Pending |
| GNSS-owned edge conservation on eligible sessions | Pending T4b | Pending T4b | Guard G-b |
| Independent count/time and scope invariants | Pending T4b | Pending T4b | Guards G-a/G-c |

## D2 — Step-distance source fidelity

The historical path used Aetron-fitted Walking/Running coefficients, population means and legacy stride constants. The selected replacement uses the published Pratama Eq. 3 Walking height estimate on valid owner-bound height/group input. Walking without that profile and all Running use available valid Apple cumulative pedometer distance deltas. The remaining step-distance state is `unavailable`, with zero meters credited and steps retained. Cycling excludes pedestrian-derived distance. [Selection and applicability](INITIAL_ALGORITHM_SELECTION.md) · [Original equation and candidate review](WP11_METHOD_SELECTION.md)

The decision applies across indoor and GNSS-outage lanes, independent of cadence. Provenance IDs are `pratama_2012_eq3`, `apple_cmpedometer_distance` and `unavailable`. Eligible native deltas require platform availability and finite nonnegative monotonic cumulative values with per-session baselines. Alternatives reviewed include Tian, Renaudin, Zrenner and Malisoux, whose missing per-step timing, coefficients, same-foot events or independent speed prevent their present live adoption. Historical SLEDataset2/RBDS fitting evidence retains its development role. T3's implementation SHA and check results await publication.

| Required paired result | PRE | POST | State |
|---|---|---|---|
| Terminal distance error and availability, per mode/cohort | Pending T4b | Pending T4b | Pending |
| Step count equality on 1,752 IDs | Pending T4b | Pending T4b | Guard G-a |
| Missing-profile/no-native support loss, including Running | Pending T4b | Pending T4b | Report availability explicitly |
| Walking worker mismatch counts and new/resolved IDs | Pending T4b | Pending T4b | Guard G-d ceiling 117 |

## G08 — Missing-GNSS Walking nuisance

Historical ShakeUnlock runs credited nuisance steps in 77/290 seated and 78/290 standing trials. Forest Oak remains interim. These observations identify the detector/Record-credit chain as the next diagnostic scope. Preserve nuisance counts alongside genuine slow-Walking retention, pause/resume and recovery support. Source-backed count parity alone leaves the G08 failure open. [Walking closure evidence](WALKING_MOTION_TARGETED_CLOSURE_20261203.md)

Robust SmartStep is a screened alternative. The pinned author demo matched 20,745 per-row decisions with unchanged weights and the 0.0028 anomaly cutoff. It produced 171 Robust SmartStep steps while the author aggregate table records 179 against 170 video-corrected steps. The table's 20 trials have descriptive Robust SmartStep MAE 28.75 steps; full-table replay remains unestablished. The Aetron same-input control produced 157 steps and an estimated 118.388 m, with distance reference unavailable. Preserve each result's role. [Author screen and feasibility receipt](wp09_robust_smartstep_screen_20261204.json)

Adoption is **BLOCKED** by synchronized/calibrated six-axis input, licensing and target execution evidence. The current capture requests acceleration every 10 ms while advisory gyro requests 200 ms and retains magnitude without per-axis timestamp support. The author's nominal 100 Hz connector consumes calibrated co-timed rows without alignment/resampling; its demo averages 110.52 Hz. The root license is AGPL-3.0, README wording names GPLv3, and model terms remain unresolved. The three unchanged ONNX files total 6,349,822 bytes. Host static checks leave classifier mobile support unknown, all three original graphs lack a Core ML recommendation, and iOS parity/resource/timing evidence is pending. The next eligible comparison requires the supported input path and matched nuisance, true-walk and recovery references. [Pinned input, rights and mobile findings](wp09_robust_smartstep_screen_20261204.json)

## WP-16 — Client and worker distance

The historical host replay had 117 Walking discrepancies. PostgreSQL-key projection removed six identical duplicate GNSS rows in six Caramaschi cases, resolving those six and retaining 111 (55 seated-shake, 53 standing-shake, three Cambridge). Client values, worker counts/time/energy and the remaining 1,746 worker outputs matched the control. The replay-tool custody correction is published at `4fb9739`; T5b's trace and independently reproduced receipt are at `1a50f4a`. [Custody correction](walking_worker_gps_custody_20261204.json) · [T5b trace](CAMBRIDGE_WORKER_TRACE_20261204.md)

Cambridge/024 and /086 produce 3.3933 and 3.6626 m/s when their archived distance is divided by 8 and 7 supported moving seconds, above the existing 3 m/s worker ceiling. Cambridge/110 has zero supported moving time. All three agree on counts/time, have zero GNSS rows, and use an unaligned aggregate step-distance estimate. Worker outputs zero canonical meters with the archived rejection reason. The diagnostic closes root-cause tracing for these three cases. Corrective acceptance requires source-supported aligned distance ownership evidence. D2's later abstention behavior and T4b outcomes must be measured on their published pins. [Machine predicates and hashes](cambridge_worker_trace_20261204.json)

## WP-12 — Stillness and Auto-Pause

Historical SHL Running stillness F1 is 17.20%. Existing GNSS stillness thresholds remain interim, while the Auto-Pause timer workflow has engineering fixtures. Alternatives include StopFinder, Spang STAGA, POSMIT and IMM. Batch/future-context requirements, long stay support, slow-Walking misclassification and missing compatible causal exercise labels leave replacement **BLOCKED**. The 3 s step fallback and 8 s watchdog need actual delivered-input/clock evidence. Use matched short stops, slow motion, outages and resume boundaries before selecting a causal replacement. [Method review](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md#wp-12--stillness-detection-and-auto-pause--1201-và-liên-hệ-0207) · [Initial selection](INITIAL_ALGORITHM_SELECTION.md)

## WP-13 — Indoor/outdoor classification

Historical SHL Running indoor F1 is 0.00%, with 169 indoor positives missed in the reported scope. NOAA/USNO solar geometry has scoped source verification. CIOD/HMM transition/emission settings and missing live iOS lux/C/N0/doorway labels leave classifier replacement **BLOCKED**. Alternatives reviewed include DeepIOD, Yoo, MagIO and CIOD. IOD remains advisory. The next eligible experiment needs a compatible observed sensor profile and independent labeled transitions with measured clock support. [Method and input review](DEEPIOD_METHOD_REPRODUCTION_REPORT.md) · [Historical integrated observations](RESEARCH_EXECUTION_STATUS.md#benchmark-1a-after-incremental-algorithm-selection--2026-12-04)

## WP-02.01 — Admission evidence gap

Interim speed, acceleration, accuracy, minimum-segment and gap thresholds govern admitted GNSS support and therefore remain a freeze-blocking **EVIDENCE_GAP** after D1. MovingPandas OutlierCleaner/IqrCleaner and TRDM were screened. Whole-trace quantile/batch fitting and unsupported causal or matched-retention benefit leave live replacement open. Required evidence includes labeled outliers/valid fixes, slow motion, turns, short stops and per-mode distance/position/coverage guards, plus the faithful method's input/support contract. The published parameter registry carries the current numerical settings and exact runtime locations. [Parameter registry](ALGORITHM_PARAMETER_REGISTRY.md#wp-02--gps-preprocessing) · [Candidate and negative findings](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md)

## Remaining completion

T4b must fill the D1/D2 tables, exact runtime/command receipt, all four guards and the endpoint weakness table before final T5a closure. The register's blocked entries retain their current evidence limits. Benchmark 1B remains BLOCKED and the physical roster remains NOT TESTED. T6b records the complete candidate configuration and blockers after its dependencies are published. [Benchmark 1B](BENCHMARK_1B_REPORT.md) · [Benchmark 2](BENCHMARK_2_REPORT.md)

## T7d — Separate live, batch, edge, stillness and iOS-IOD dispositions

| Scope | Candidate evidence | Disposition and remaining input |
|---|---|---|
| 02.01/.02/.04 live admission | MovingPandas Outlier/IQR and TRDM use complete traces | EVIDENCE_GAP for a faithful causal replacement; platform validity remains verified |
| 02.06 batch median | MovingPandas existing parity and negative matched RTK retention; TRDM modelling protocol | EVIDENCE_GAP for adopting a replacement with preserved turns/coverage |
| 02.07 batch stays | StopFinder source dwell and STAGA future-context analyses | EVIDENCE_GAP on batch stay labels and dynamic/short-static trade-offs |
| 05.02 live sparse edges | Salvi 6MWT comparator and verified geometry primitives | EVIDENCE_GAP on all-mode edge ownership and sparse support |
| 05.05 legacy/batch edges | Separate source/time/admission audit | EVIDENCE_GAP; arithmetic parity supplies no edge-selection validity |
| 12.01 causal short-stop | StopFinder/STAGA source fidelity with incompatible dwell/latency support | BLOCKED on causal workout labels and delivered sensor timing; shared stationary dependency retained |
| 13.02–13.05 iOS light-free | IODetector/DeepIOD source and input screens | BLOCKED on actual modalities, checkpoints and doorway references |

Eight 23-field cards reuse verified author pins, source comparisons and negative findings. The screen keeps source adaptive procedures distinct from independent fitting. No candidate establishes a source-faithful improvement under the present live/input/support contract. The focused host checks passed **38**, skipped **1** solar external-data case and failed **0**. The Crossref metadata request for the STAGA paper returned HTTP 429; its complete citation was verified from the publisher instead. [Cards](ALGORITHM_RESEARCH_CARDS_20261205.md) · [Branch-level receipt](wp02051213_candidate_screen_20261205.json) · [Existing source and negative evidence](SCIENTIFIC_METHOD_REPLACEMENT_REPORT.md)

## T7e — WP-16.04/.05 custody and audit-rule review

Storage identity, raw completeness, timestamp provenance and versioned client reconciliation have deterministic contract evidence. Raw gap/accuracy/segment cutoffs and pace/speed classification retain **EVIDENCE_GAP**. In the existing Cycling fixture, approximately 120 s/km (30 km/h) produces `suspicious_fast_for_cycling` and zero canonical raw distance because the pace lies below 180 s/km, even while speed lies below 72 km/h. This is a reproduced behavioral control and an unresolved applicability limitation. [Rule inventory and observed fixture](wp16_audit_rules_review_20261205.json)

The three focused worker suites passed **55 tests with 0 failures**, including the Cycling fixture, future-at-receipt exclusion and equal-stamp anchor behavior. The current Bergman DOI fetch was unavailable; its previously recorded dataset-screening scope supplies no validation of the current all-mode pace bands. A future audit replacement requires labeled legitimate/error cases, source-supported support rules and a compatibility decision for archived/modern claims. Retain raw custody, reported estimates, canonical selection and audit reasons as distinct evidence. The candidate manifest must carry both 16.04 and 16.05 as open limitations.
