> **Owner quality-aware continuation — 6 December 2026:** DSRM/FEDS continues under the refinement brief plus governing§21. Current frozen runtime3cbc3333 preserves selected families and the unified application; D1/H1 bounded refinement is recorded in [the log](ITERATIVE_REFINEMENT_LOG_20261206.md). [Input-defined quality protocol](QUALITY_AWARE_SYSTEM_BENCHMARK_PROTOCOL.md), [baseline](DEVELOPMENT_BASELINE_QUALITY_AWARE_20261206.md), [reference comparisons](SCIENTIFIC_REFERENCE_PERFORMANCE_MATRIX.md) and [requirement matrix](FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md) supersede conflicting older restrictions. Replacement still requires component-specific evidence and owner approval. Research publication only to research/adaptive-tracking; main/ekf/production remain preserved. Physical assessment is NOT_TESTED; release gates remain open.

> **Active owner correction — 2026-12-06:** Unified runtime `9c7800d2` and its frozen configuration completed the corrected paired System Benchmark: each engine has 914 source units / 6398 module attempts, 1328 EVALUATED / 5070 NOT_SUPPORTED / 0 failures or unavailable outputs. [Current paired results](ADAPTIVE_CORRECTED_SYSTEM_BENCHMARK_20261206.md) retain the Walking regression, high Uncertain coverage limits and unsupported metrics. [Current handoff](ADAPTIVE_TRACKING_HANDOFF_20261206.md) supersedes interrupted-run instructions. Physical evaluation is NOT_TESTED; owner iOS signing/provisioning remains required. Publish only to `research/adaptive-tracking`; preserve `ekf`/`main`.

> **Superseded scope/planning — 2026-12-05:** [AETRON_FINAL_RESEARCH_REPORT.md](AETRON_FINAL_RESEARCH_REPORT.md) is the current authoritative record under the owner’s final DSRM/FEDS directive. The approved activity-specific methods are locked; justified development parameter refinement is authorized. Android and iOS Field Evaluation is primary and remains unperformed. Compatible supporting System Benchmark endpoints proceed independently; missing inputs/references are `NOT_SUPPORTED`. Publish research checkpoints to `research/adaptive-tracking`; preserve `ekf`/`main`. Earlier conflicting directions, selection searches, blanket tuning restrictions and holdout/readiness prerequisites below are historical. Original evidence is retained, not deleted.

# Current research scope — owner final directive

The active LaTeX thesis is [docs/thesis/main.tex](../thesis/main.tex), with [document verification](../thesis/THESIS_BUILD_VALIDATION_REPORT.md). It reorganizes the authoritative consolidated report into the institutional manuscript; historical plans below remain preserved.

Use [AETRON_FINAL_RESEARCH_REPORT.md](AETRON_FINAL_RESEARCH_REPORT.md) for the DSRM/FEDS research question, approved algorithms, architecture, equations, licenses, code mapping, adaptations, formative protocol/results, software verification, dataset metric coverage, final supporting System Benchmark, comparison and primary Android/iOS Field Evaluation.

**Current scoped host execution complete:** runtime `9c7800d2` and checkpoint `74b190e` were replayed with the same frozen v1.2.0 adapters/scorer across all 12 admitted groups. [Paired summary](adaptive_corrected_system_benchmark_20261206.json), [report](ADAPTIVE_CORRECTED_SYSTEM_BENCHMARK_20261206.md) and [publication receipts](adaptive_corrected_paired_receipt_20261206.json) retain exact seals, coverage, exposed-data status, negative outcomes and source identities. The historical `f89db54f`/PRE v1.1.0 [paired results](final_system_benchmark_native_20261205.json) remain unchanged. Android profile and unsigned iOS builds retain the current runtime; optional personal calibration is separate from evaluation. Physical evaluation and iOS signing remain pending. Host completion grants no scientific acceptance, main/ekf integration or production authorization.

The task is application design, implementation, integration and empirical evaluation. Algorithm families are fixed; scientifically justified parameter calibration is authorized. Preserve all exposure, unsupported endpoints, negative results and original evidence. Freeze the actual selected runtime and manifests before final replay and physical evaluation. Compatible computation continues while physical collection is pending. Publish verified checkpoints only to `research/adaptive-tracking`; do not restart sixteen work packages or create Benchmark 1A/1B. No main/ekf integration or production deployment is authorized by this directive.

---

# Historical master plan (retained)

# AETRON — Research-Driven Core Engine Master Plan

**Research direction:** Context-Aware Recursive Bayesian Estimation for Indoor and Outdoor Activity Tracking  
**Hướng nghiên cứu:** Ước lượng Bayes đệ quy nhận biết ngữ cảnh cho theo dõi hoạt động trong nhà và ngoài trời.  
**Thesis title (unchanged):** A Mobile Fitness Tracking Application for Indoor and Outdoor Activities  
**Execution strategy:** Scientific Revalidation, Algorithm Selection & Public Dataset-Based Evaluation  
**Version:** 1.1 — 2026-11-30 (full detailed plan; Part B appended)  
**Branch:** ekf  
**Research baseline:** f06a8a39d031115b739c81f4ad3d3da1efeff6df  
**Status:** Approved scope; P0 audit pending. No scientific gate is deemed passed solely by approving this plan.

**Reading order:** Part A — governance and overview; Part B — complete detailed Vietnamese execution plan. Both apply; Part B expands existing scope and identifiers.

## 1. Scope and governing direction

This plan implements the previously established [Unified Research Direction](../plans/UNIFIED_RESEARCH_DIRECTION.md), not a new thesis title. The system estimates motion from noisy asynchronous smartphone observations: GNSS, inertial signals, steps and environmental context. Indoor/outdoor, stationary/moving and activity mode determine the reliability and interpretation of observations. Recursive Bayesian estimation is the overarching research framework, not a requirement to force every signal-processing, metric or persistence algorithm into a Kalman filter.

The proposed Cartesian constant-velocity Bayesian framework and the current heading-based four-state EKF are distinct. The current runtime has not been demonstrated to use the entire Unified Bayesian Estimator. Combining published components is an Aetron system design/adaptation, not a faithful reproduction of a single publication. The historical H1–H4 hypotheses remain research hypotheses; they may be rejected by evidence. Changes to the hypothesis protocol must be versioned before final evaluation.

| Scope | Decision |
|---|---|
| Platform | iOS only for implementation evaluation and physical-device claims |
| Activities | Walking, Running, Cycling; indoor/outdoor only where supported by the selected activity |
| Scientific evaluation | Public labeled research datasets, reference implementations, computational reproduction, independent replay |
| Physical device testing | One iPhone, three workout records in one possible field outing, 14 representative scenarios distributed across modes |
| Primary data collection | No large-scale data collection, recruitment, RTK purchase or laboratory calorimetry required |
| Application | Preserve existing UI/UX, product behavior, storage and backend contracts unless evidence-supported core changes are necessary |
| Research strategy | Revalidate and selectively refactor; no wholesale rebuild |
| Exclusions | Android field validation, population-level accuracy claims, unsupported indoor cycling distance, clinical energy-expenditure validation |

The 2026-12-03 owner-approved architecture-aware factorial design governs the remaining exposed primary development comparisons. Its initial scope is 648 Walking, 270 Running and all 1,440 Cycling configurations, with the corresponding full frozen cohort per configuration. The original exhaustive registry remains the historical record. Dependency and interaction findings can expand the reduced scope before selection. [Frozen protocol](ARCHITECTURE_AWARE_FACTORIAL_PROTOCOL.md) · [Registered configurations](architecture_factorial_registry_20261203.json)

## 2. Research questions and hypotheses

- RQ1: How closely can Aetron reproduce published results under equivalent protocols and justified tolerances?
- RQ2: Which GNSS processing and distance-estimation methods are most appropriate for the three modes on the evaluated datasets?
- RQ3: What errors arise in step detection, cadence, step length and step-based distance during GNSS outages?
- RQ4: How do environmental context, stop/move estimation and sensor switching affect tracking continuity and distance?
- RQ5: Can selected methods operate together on iOS without unacceptable functional regressions?

Preserve the unified-direction hypotheses H1 (robust/adaptive GNSS estimation), H2 (IMM stop/move), H3 (PDR pseudo-observation during outages), H4 (component ablation). Compare them with existing runtime and suitable simple baselines on held-out data; reject unsupported hypotheses. Do not label an untested architecture as the final implemented system.

## 3. Core Engine business decomposition

| Domain | Responsibility |
|---|---|
| D01 Data Acquisition | GNSS, IMU, native step sensors, timestamp, units and availability |
| D02 Signal Processing | Preprocessing, missing samples, noise, outlier and observation quality |
| D03 Recognition | Steps, motion state, indoor/outdoor |
| D04 State Estimation | Position, velocity, uncertainty, recursive estimation |
| D05 Trajectory | Display smoothing, gap reconstruction, route quality |
| D06 Metrics | Distance, speed, pace, cadence, step length, time, energy |
| D07 Orchestration | Activity-specific policies, sensor switching, fallback, Auto-Pause, lifecycle |
| D08 Result Validation | Finalization, persistence, audit, Verified, consistency |

This is a business map, not a mandatory folder reorganization. Trace every measurement-affecting rule through its actual runtime call site.

## 4. Research policy (mandatory)

1. Start from the business problem, not a paper or algorithm name. Reuse existing evidence first.
2. No unsupported measurement heuristics or arbitrary constants. Every measurement-affecting equation, threshold and rule requires a source, a justified calibration protocol, or an explicitly documented engineering requirement and validation.
3. Prefer licensed author implementations; otherwise reproduce equations faithfully and verify numerical/behavioral parity. Document all changes in sensor channels, sampling, windowing, causal behavior and parameters.
4. Distinguish reference code, faithful reimplementation, research adaptation and a proposed method. Engineering glue is allowed; it must not be mislabeled as a published scientific method.
5. Compare published benchmarks using the same cohort, ground truth, preprocessing, splits and metric definitions. If artifacts are unavailable, record BLOCKED/NOT REPRODUCED, not a fabricated comparison.
6. Freeze metric definitions, tolerances, split and selection rules before final testing. Fit/tune only on training/validation data. Split by participant/session/device where appropriate; do not leak overlapping windows.
7. Ground truth is evaluation-only at inference; report coverage, missing samples, excluded sessions, uncertainty, negative findings and all relevant strata.
8. Use the same input and timestamps for paired comparisons; separate algorithm accuracy from integration, display and persistence.
9. Benchmark actual Dart/Swift/worker code and current runtime configuration, not only a separate Python demonstration.
10. No production default replacement until evidence, integration and regression gates pass. Keep the current baseline when candidates fail; if current behavior is defective, document and resolve or explicitly restrict the claim.
11. No large-scale primary data requirement. Use public datasets with suitable reference labels and report unavailable combinations; synthetic tests verify behavior, not real-world accuracy.
12. Protect private route data and participant information. Commit only licensed/public redistributable artifacts or anonymized summaries, manifests and reproducible scripts; no raw personal GPS traces, tokens, database backups or restricted datasets.

## 5. Paper selection and feasibility

### 5.1 Hard checks

A candidate must have a credible and traceable source, a clear method, relevance to the target task, feasible iPhone inputs, valid license for reused code and a realistic evaluation protocol. Real-time tasks require a causal method or an explicitly validated causal adaptation. For empirical methods, ground truth and a quantitative benchmark must be available from a suitable source. Theoretical papers/specifications may instead have numerical examples and reference implementations.

Preference: public original dataset + labels + author code > public original dataset + full method > reference code without original data (independent evaluation only) > incomplete artifacts. Exclude methods requiring inaccessible sensors or large primary studies unless a suitable public-data alternative exists. Do not discard useful theoretical references merely because they lack empirical datasets.

### 5.2 Proposed selection rubric (not a scientific standard)

| Criterion | Weight |
|---|---:|
| Scientific credibility | 15 |
| Business relevance | 15 |
| Benchmark and dataset availability | 25 |
| Reproducibility | 25 |
| iOS feasibility | 10 |
| Solo-thesis resource feasibility | 10 |

85–100 priority; 70–84 candidate; 50–69 conditional; below 50 low priority. Hard checks override scoring. Record the rationale per criterion; scores are planning aids, not evidence of accuracy.

### 5.3 Required Paper Research Card

For each shortlisted method record:
- ID, full citation/DOI, paper sections, equations, tables/figures, task and modes.
- Original algorithm, input/output, sampling, assumptions, parameters, limits, causal/offline behavior.
- Author code URL, commit/version, license; original dataset URL/version/checksum, access/license, sensor channels and ground truth.
- **Number of distinct original benchmark protocols**, number of datasets, participants, devices, sessions, strata, metrics, baselines and author results. Count protocols separately from metrics.
- Which original protocols can be reproduced, partially reproduced or cannot be reproduced, and why.
- Exact reproduction commands, preprocessing, splits, metric definitions, tolerance rationale and comparison procedure.
- Independent dataset, ground truth, comparator methods and ablation plan.
- Whether any new data collection is necessary; public-data alternative, iOS compatibility and resource cost.
- Existing runtime path, fidelity classification, differences, parameter provenance and planned integration.
- Published result, author/reference replay, Aetron component/runtime results, independent results, decision, limitations.

## 6. Evidence and benchmark protocol

Extend [ALGORITHM_EVIDENCE_CRITERIA](ALGORITHM_EVIDENCE_CRITERIA.md) without losing historical records.

| Symbol | Evidence |
|---|---|
| X | Original scientific method or official specification |
| Y | Published benchmark, numerical example or reference output |
| Y' | Author code replay or independently derived reference replay |
| Z1 | Aetron isolated algorithm on the original protocol |
| Z2 | Aetron actual runtime path on the equivalent protocol or a separately identified integration replay |
| Z3 | Independent held-out dataset evaluation of Aetron and baselines |
| F | Minimal iOS functional validation (not a population-level scientific benchmark) |

Keep Y→Y' and Y'→Z1 separate to distinguish original reproducibility from porting errors; Z1→Z2 isolates adapter and orchestration effects. Where Y' is independently reconstructed rather than author code, label it. Do not subtract incomparable results or claim a different dataset reproduces Y.

| ID | Benchmark type |
|---|---|
| B01 | Mathematical/numerical verification |
| B02 | Reference implementation parity |
| B03 | Original paper reproduction |
| B04 | Independent dataset benchmark |
| B05 | Comparative benchmark on identical inputs |
| B06 | Ablation / sensitivity study |
| B07 | End-to-end runtime replay |
| B08 | iPhone functional and limited performance verification |

B01–B07 are automated when feasible. B08 applies at system level. Not every method requires every type: document N/A and rationale. Record test counts, units, sample/cohort counts, uncertainty and run IDs.

### 6.1 Acceptance criteria

Reproduction and adoption are separate gates. Proposed screening margins: accuracy/F1 absolute difference 2 percentage points; RMSE/MAE relative difference 5%; deterministic numerical tolerance appropriate to precision (e.g. 1e-10 for the existing NIS parity test). These are project proposals, not universal scientific thresholds. Freeze task-specific tolerances with reasons before final evaluation. Near-zero reference error requires an absolute margin. Report confidence intervals/variation when the sample and design permit, and paired errors by session or participant rather than treating correlated epochs as independent. A better result on another protocol does not prove reproduction. Adoption requires acceptable primary-task performance, no critical regression in safety/validity of measurements, and acceptable latency/coverage.

### 6.2 Fidelity and evidence classifications

Fidelity: L0 unsupported; L1 author implementation; L2 faithful reimplementation; L3 documented adaptation; L4 proposed method. Evidence (independent of fidelity): E0 source; E1 formula; E2 parity; E3 original reproduction; E4 independent evaluation; E5 integrated replay; E6 iOS functional test at system level. Large-scale validation is outside scope. Track each evidence gate individually; a later gate does not imply an earlier one passed. Mark PASS/FAIL/BLOCKED/N/A/NOT RUN with links.

### 6.3 Benchmark reproducibility manifest

Each run must record WP/algorithm ID, Git SHA and dirty-state, effective feature flags/mode, reference SHA, dataset version/hash, split manifest, dependency versions, random seed(s), commands, sensor/preprocessing assumptions, metric definitions, exclusions/coverage, baseline outputs and results. Store machine-readable per-session outputs plus summary and failure analysis. Existing local-only logs must be regenerated or made accessible through licensed summaries; do not claim they were independently verified by reading a report.

## 7. Starting baseline — 2026-11-30

The repository reports (not independently rerun for this plan):
- NIS parity on 20,000 2D inputs, numerical error ≤1e-10; Piché simulation still differs.
- P01 on 2,694 TU Wien walking epochs: same 10.18 m RMSE enabled/disabled, zero additional removals in that experiment.
- Position RMSE raw / Fixed Alpha / AEKF: TU Wien walking 2.06/9.41/2.61 m; cycling 5.15/7.30/7.47 m; PedROAM walking 16.09/56.21/16.45 m.
- Distance segment mean absolute percentage error: TU Wien walk 1.14%, PedROAM walk 7.63%, TU Wien cycle 14.43%. Stationary Hervanta 4/6 zero-distance segments, two residual distances 10.35 m and 3.05 m.
- P03 S2 vs linear interpolation: 2.116 vs 2.108 m walking, 4.481 vs 4.448 m cycling, 3,255 hidden RTK epochs.
- Forest Oak Dart/Python parity 504/509 records, max difference one step. Adapter false steps in 97/290 ShakeUnlock trials vs Oxford 289/290; PedEval published cohort preparation unresolved.
- Xu paper/current: 98.94%/98.69% flat running; 98.35%/86.24% free-hand. False steps in 289/290 ShakeUnlock trials.
- ULISS historical cadence MAE 19.23 spm (app window) vs 7.64 spm (spectral reference); step-length MAE 10.95 vs height baseline 9.54 cm. Recheck actual current cadence branch.
- IOD iOS profile Macro-F1 ADVIO 85.79%, CIOD 76.36%, HAR-PMD 48.46%; sensor inputs and protocols differ.
- MET parity 35 codes/38 checks; 24/24 GPS segments preserve distance across record/save/worker.
- Latest reported software suite 850 pass / 21 skipped / 4 failed; Deno 35 pass. Xu stationary-noise failure is a known behavioral issue.

Sources: [Inventory](AETRON_ALGORITHM_INVENTORY_20261130.md), [Automated validation](AUTOMATED_ALGORITHM_VALIDATION_20261130.md), [GPS end-to-end](GPS_FROM_SENSOR_TO_SAVED_RESULT.md), [Published method benchmark](PUBLISHED_METHOD_BENCHMARK_20261128.md), [Paper audit](APP_PAPER_REPRODUCTION_AUDIT_20261129.md). Historical configurations differ; P0 must resolve the effective default and rerun decisive tests before acceptance.

## 8. Research work packages

All WPs must audit existing implementation, complete relevant Paper Cards, establish benchmark feasibility, run applicable B01–B07, decide KEEP/ADOPT/REJECT/DEFER/BLOCKED, then integrate only evidence-supported changes. The table defines the minimum specific scope; sources are candidates to verify, not pre-approved replacements.

| WP | Business problem / existing method | Sources and data | Main evaluation / acceptance |
|---|---|---|---|
| WP-01 Sensor input | Native acquisition, units, resampling, timestamp, missing data | Apple Core Location/Core Motion; Oxford, Xu, ULISS, TU Wien | Check units, sampling jitter, monotonicity, dropped samples, permissions, actual iOS sensor availability; freeze input contract |
| WP-02 GPS preprocessing | P01 kinematic rules, median/MAD, continuity and stay segmentation | Zheng, Li, Adhinugraha; TU Wien, PedROAM, Hervanta | Audit every threshold; P01 on/off on same inputs; valid-point rejection, position/distance error, labeled outlier precision/recall where possible; separate streaming/batch |
| WP-03 GNSS correction | NIS and adaptive Q/R | [Piché](https://doi.org/10.1002/acs.2571), IGG-III, IAE; TU Wien, PedROAM, SnapperGPS | Reproduce Piché simulations where possible; NIS numerical parity; Q/R/heading gate ablation; RMSE, distance, coverage |
| WP-04 State estimation | Heading-based AEKF vs Cartesian CV and robust alternatives | [Kalman](https://doi.org/10.1115/1.3662552), IGG-III/IAE and actual motion-model sources; TU Wien, PedROAM, SnapperGPS | Raw, Fixed Alpha, legacy AEKF, candidates under matched inputs; RMSE, P95, distance; no assumption EKF wins; test H1 |
| WP-05 GPS distance | Accepted-edge accumulation, geodesic calculation, stationary distance | [Salvi](https://doi.org/10.2196/13756), [Ogris](https://doi.org/10.1515/cdbme-2022-1057), [6MWT 2024](https://doi.org/10.3390/s24082632); TU Wien, PedROAM, Hervanta | MAE, signed bias, relative error for nonzero routes, false meters for stationary cases; running-specific labeled GNSS dataset search; do not claim running accuracy if unavailable |
| WP-06 Reconstruction | Fritsch–Carlson S2 display interpolation | [Fritsch–Carlson](https://doi.org/10.1137/0717021); TU Wien RTK | Verify example and compare linear/Hermite at masked epochs; stratify gap lengths/turns; display-only, never add synthetic distance without new evidence |
| WP-07 Walking steps | Forest Oak | [Straczkiewicz](https://doi.org/10.2196/47646), Oxford WPD; PedEval, Oxford, Cambridge, ShakeUnlock | Resolve published cohort preparation; Python/Dart parity, adapter latency, step error and false steps; preserve core if supported |
| WP-08 Running steps | Xu streaming adaptation | [Xu](https://doi.org/10.3390/rs14122926), 50 original recordings, ShakeUnlock, independent running data if available | Diagnose free-hand 12.11 pp deficit, FIR/resampling/window/peaks, offline vs causal replay; compare previous version without blindly restoring heuristic |
| WP-09 False motion | False steps and false displacement | Forest Oak, Xu, stationary evidence, DePedo candidate; ShakeUnlock, HAPT, Hervanta, PedEval | False steps/min, false meters, true-step recall/slow walk and recovery; no blanket suppression of genuine motion |
| WP-10 Cadence | Oak/OS cadence, window fallback | [Renaudin](https://doi.org/10.3390/s120708507); Oxford, ULISS, compatible running dataset | MAE spm, latency and changing cadence; compare actual current branches to spectral method, not just historical window |
| WP-11 Step length | Height/cadence models for walking/running | Renaudin Eq. 8; ULISS, SLEDataset2, RBDS | Per-person held-out MAE cm, total distance error/bias, height-based baseline; do not equate per-step MAE to original route error |
| WP-12 Stop/Auto-Pause | Causal motion state, time accumulation | [Spang](https://doi.org/10.5194/isprs-archives-XLVIII-4-W1-2022-435-2022), Zheng, [IMM](https://doi.org/10.1109/9.1299); STAGA, compatible high-rate labeled data | F1, false pause/resume, onset latency, moving time; distinguish offline vs causal; test 10s Oak output vs 3s step-fallback condition; H2 |
| WP-13 iOS IOD | Multisensor/HMM and environmental context | DeepIOD, MagIO, [CAP-ALSTM](https://doi.org/10.1109/JIOT.2022.3190555); CIOD, HAR-PMD, ADVIO | Original protocol if feasible; per-class metrics, macro-F1, missing-channel and domain-shift analysis; transition delay with labels; advisory-only if reliability insufficient |
| WP-14 Fusion/fallback | GPS outage/recovery, PDR, IOD switching | [GNSS/PDR](https://doi.org/10.1134/S2075108720020054), Renaudin, Unified Bayesian candidate; ULISS and synchronized data | GNSS-only vs step-only vs fusion; outage drift/total distance, no double counting, H3/H4; cycling must never add step distance; no fake synchronized inputs |
| WP-15 Metrics | Speed, pace, moving time, lap, MET | [Adult Compendium 2024](https://doi.org/10.1016/j.jshs.2023.10.010), mathematical definitions | Formula/table parity, unit and time consistency, walking/running/cycling MET; label kcal as estimate, no physiological accuracy claim without suitable evidence |
| WP-16 Finalization | Local save, Supabase worker, audit/Verified, route encoding | Data contract, [Google Polyline](https://developers.google.com/maps/documentation/utilities/polylinealgorithm), existing replay | Consistency, serialization, verification false accepts/rejects when labeled; separate accuracy from persistence; verify local QA vs production scope |

Optional: Newson–Krumm map matching (Seattle) and expanded unified estimator are not release prerequisites unless business requirements and evidence justify them. Keep experimental flags off by default until approved.

### Activity coverage

All three modes: GNSS acquisition, preprocessing, observation correction, estimation, distance, route display, time, speed, activity-specific MET, session finalization. Walking and Running: distinct step detectors/parameters, cadence, step length and step fallback. Cycling: GPS-based distance; no pedestrian step-derived distance. IOD may provide advisory context in cycling; do not imply indoor cycling distance is supported. Stop detection and kinematic limits must be evaluated by mode. Common code does not imply common accuracy.

## 9. Dataset registry and gap audit

Existing research references 18 sources: TU Wien, PedROAM, SnapperGPS, Hervanta, Oxford WPD, Cambridge, PedEval, Xu, ShakeUnlock, HAPT, ULISS, SLEDataset2, RBDS, STAGA, CIOD, HAR-PMD, ADVIO and Seattle. Verify access, labels, license, version and usable channels for each; this count is not proof of availability or independence.

Priority gaps: running GNSS distance with reference distance/trajectory; high-rate causal stop/move labels; synchronized GNSS+IMU with reference position/distance; iOS-compatible doorway transition labels. Seek public alternatives first. If none is feasible, record BLOCKED, use narrowly scoped component/synthetic functional tests and limit claims. Do not require the student to build a large dataset.

## 10. Execution roadmap and dependencies

| Phase | Work | Entry / exit deliverable |
|---|---|---|
| P0 Baseline and full audit | Freeze source and configs; inventory all decisions, datasets, tests, existing plans; establish registry and tolerances | Source of truth + evidence gap matrix; no runtime changes |
| P1 Sensor contract | WP-01 | Input contract and data adapters validated |
| P2 GNSS research | WP-02–06 | Paper comparisons, common-input replay, adoption decisions |
| P3 Motion research | WP-07–12 | Steps, cadence, length and stop/move decisions; high priority Xu and false motion |
| P4 IOD | WP-13 | iOS-specific model and advisory/active decision |
| P5 Orchestration | WP-14 | Depends on selected GNSS/motion/IOD components; transition and distance accounting tests |
| P6 Metrics/persistence | WP-15–16 | Consistent record/save/worker with accuracy evidence separate |
| P7 Scientific regression | Freeze selected algorithms/config, run final held-out benchmark, ablation and all impacted regression tests | Reproducible final evidence package; no unresolved critical measurement defects |
| P8 iOS functional validation | Three Record sessions, 14 distributed scenarios | Device report with PASS/FAIL/NOT TESTED |
| P9 Thesis closure | Trace results to claims; update thesis and limitations | Final report, decision register and versioned evidence |

P2, P3 and P4 may run in parallel after P1, with separate write ownership. P5 waits for their decisions. Stop/move integration may need GNSS outputs from P2. Do not interpret priority as permission to bypass prerequisites. Critical risks: GPS distance, Xu running, false motion, Auto-Pause. High: sensor contracts, GNSS stages, Oak adapter, cadence/step length, IOD/fallback. Lower: reconstruction display and already-verified specifications. Optional: map matching/new fusion expansions.

## 11. Agreed iPhone field protocol

One physical iPhone, three separate records, one possible outing. Scientific accuracy is primarily evaluated with labeled public datasets. The field protocol checks functional behavior and provides only limited pilot evidence. Suggested duration 45–60 minutes excluding preparation, not a durability study.

| Record | Scenario | Expected observation |
|---|---|---|
| R01 Walking | F01 stand still | No unexplained increase of active distance/steps; record residuals |
| R01 Walking | F02 shake phone while stationary | Observe false steps and distance |
| R01 Walking | F03 slow walk 100 counted steps | Actual steps registered, comparison with manual count |
| R01 Walking | F04 normal walk on known-length route if feasible | Distance/pace and route behave plausibly; record reference method |
| R01 Walking | F05 change walking speed | Cadence/pace respond |
| R01 Walking | F06 walk–stop–resume | Auto-Pause/Resume and moving time |
| R01 Walking | F07 shake then walk | Detect genuine walking after shake |
| R01 Walking | F10 outdoor–indoor–outdoor | Observe IOD and source behavior consistent with selected design |
| R02 Running | F08 run known-length segment | Running detector, GPS, speed/pace |
| R02 Running | F11 weak GNSS if available | Loss/recovery and running fallback |
| R02 Running | F12 lock screen while recording | Background recording continues |
| R03 Cycling | F09 cycle known-length route | Cycling speed/distance, no step-derived meters |
| R03 Cycling | F13 temporarily disconnect/reconnect network | Local save and synchronization; operate phone only while safely stopped |
| R03 Cycling | F14 continuous ride | Short-session stability, battery/RAM observations if available |

On every record check Start, Pause/Resume, Stop, Summary, History, local persistence and cloud sync (where available). Use one final build and record SHA/config, iPhone model/iOS, record IDs, scenario time ranges, expected/actual output, screenshots/logs and PASS/FAIL/NOT TESTED. Record active vs total kcal according to defined metric semantics. Do not manufacture a weak GNSS scenario or claim field accuracy for unobserved conditions. No public posting of personal routes. Any critical failure requires fix, impacted regression and retest of affected scenario(s); do not repeat all 14 unnecessarily.

## 12. Work package acceptance and supervision

Use [RESEARCH_EXECUTION_STATUS.md](RESEARCH_EXECUTION_STATUS.md) as the live review ledger. Each WP and phase must have a responsible agent/owner, current SHA, evidence links, unresolved blockers and next action. Never mark complete based only on a prose claim, compile success, or a paper citation.

### Standard gates

| Gate | Required evidence |
|---|---|
| G01 | Business requirement, modes, current runtime and input/output |
| G02 | Paper/official source, artifact and license checks |
| G03 | Equations, parameter provenance and fidelity category |
| G04 | Frozen protocol, metrics, split, tolerances and baselines |
| G05 | Y/Y'/Z1 reproduction comparison or explicit blocker/N/A |
| G06 | Independent paired benchmark and ablation where applicable |
| G07 | Decision with trade-offs and failures; no cherry-picking |
| G08 | Z2 actual runtime replay and impacted mode regression |
| G09 | Traceability, run manifest, reproducible commands and limitations |

Review states: NOT STARTED, IN PROGRESS, READY FOR REVIEW, CHANGES REQUIRED, ACCEPTED, BLOCKED, DEFERRED. A gate status is PASS/FAIL/BLOCKED/N/A/NOT RUN. An accepted WP may have scoped limitations only if the owner explicitly approves the claim restriction; a critical unsupported measurement behavior cannot pass by being documented.

### Agent execution and change control

1. Read existing repository instructions and research documents; report HEAD, working-tree state, relevant files and baseline.
2. Audit business problem and current method, then verify existing papers and datasets before searching alternatives.
3. Submit Paper Cards and protocol/tolerance/split for review before final scoring. Do not tune on final holdout.
4. Reproduce, compare, diagnose deviations and provide per-session results. Select KEEP/ADOPT/REJECT/DEFER/BLOCKED.
5. Obtain project-owner approval for changing scientific defaults or expanding scope; isolate experiments behind existing flags when feasible.
6. Integrate approved changes with minimal diff, test actual runtime and affected modes. Do not change layout or unrelated platform features.
7. Update evidence, provenance, ledger and next action; commit a coherent reviewable change. Never overwrite historical negative results.

Supervisor review at each phase/WP checkpoint: inspect diff and effective configuration, verify source/metric alignment, sample evidence and commands, compare with pinned baseline, identify critical failures, issue ACCEPTED/CHANGES REQUIRED/BLOCKED with reasons and next tasks. The owner makes final adoption/release decisions. A commit is not equivalent to accepted scientific evidence. Review is performed when invoked or when an explicitly configured monitoring task runs; this file does not establish background monitoring.

## 13. Repository deliverables and closure

Reuse existing [provenance table](../plans/ALGORITHM_PROVENANCE_TABLE.md), inventory, evidence criteria, paper audit, published benchmark, GPS replay, validation report and existing SDDs. Consolidate rather than duplicate documents. Maintain one paper/dataset/benchmark registry (existing files may serve), decision records and the execution status ledger. Each result links to a commit and dataset manifest; raw personal or restricted data stay out of public Git.

Final release conditions:
- All essential WP gates resolved within the approved scope and limitations; optional candidates may remain deferred.
- Every important measurement decision has provenance, applicable evidence and documented limitations.
- Original-paper claims have direct same-protocol comparison and justified tolerance; unavailable artifacts are clearly labeled.
- Independent data evaluation covers all supported modes to the extent appropriate datasets exist; missing mode-specific evidence restricts accuracy claims.
- Integrated replay checks distance, step fallback, stop/move, IOD, persistence and regression; no unresolved critical measurement error.
- Three iPhone records and 14 scenarios documented with actual outcomes and retest where required.
- Thesis distinguishes original method reproduction, independent benchmark, engineering adaptation and functional verification. No population-level or physiological accuracy claims unsupported by evidence.
- Historical unified research direction and thesis title remain intact; architecture claims reflect actual selected methods, not unimplemented plans.

## 14. Initial action

Begin P0, not a rewrite. Audit all current runtime paths and existing evidence at the pinned baseline; validate dataset/benchmark availability; identify stale reports, missing artifacts and critical regressions. Submit the inventory/gap matrix and ordered WP assignments before changing algorithm defaults.

### Methodology references

- [ACM Artifact Review and Badging](https://www.acm.org/publications/policies/artifact-review-and-badging-current) — reproducibility and artifact assessment.
- [National Academies, Reproducibility and Replicability in Science (2019)](https://doi.org/10.17226/25303) — distinction between computational reproducibility and replication using new data.
- [INTERLIVE step-count validation](https://bjsm.bmj.com/content/55/14/780) — reference for validation design; the reduced iPhone protocol is not claimed to satisfy full INTERLIVE validation.

All scoring weights, suggested tolerances, phase names and gate structures are project-specific planning conventions. They must be justified and finalized for each WP before final evaluation.

---

# PHẦN B — MASTER PLAN CHI TIẾT TIẾNG VIỆT

Bản mở rộng ngày 30/11/2026 theo yêu cầu chủ dự án. Phần A được giữ nguyên để agent đã nhận P0 tiếp tục làm việc. Phần B bổ sung đầy đủ nghiệp vụ, tiêu chí, giao thức, tasks, đầu ra và nghiệm thu. Giữ nguyên các ID P0–P9, WP-01–16, B01–08, G01–09, F01–14. Không restart P0, không ghi đè tiến độ của agent, không thay đổi thuật toán production trong P0.

## B01. Phạm vi và định hướng chính thức

**Thesis title:** A Mobile Fitness Tracking Application for Indoor and Outdoor Activities.

**Unified research direction:** Context-Aware Recursive Bayesian Estimation for Indoor and Outdoor Activity Tracking — Ước lượng Bayes đệ quy nhận biết ngữ cảnh cho theo dõi hoạt động trong nhà và ngoài trời.

**Methodology:** Research-Driven Software Engineering with Scientific Traceability and Empirical Validation; Public Dataset-Based Algorithm Evaluation.

**Execution strategy:** Scientific Revalidation, Algorithm Selection & Selective Refactoring.

Giữ tên luận văn và hướng nghiên cứu theo [UNIFIED_RESEARCH_DIRECTION.md](../plans/UNIFIED_RESEARCH_DIRECTION.md). Bayesian estimation là khung nghiên cứu tổng quát: GNSS ngoài trời, bước/PDR khi thiếu GNSS, stationary/moving và indoor/outdoor là trạng thái/ngữ cảnh. Kiểm chứng H1–H4; không giả định mọi giả thuyết đúng. Mô hình heading-based EKF hiện tại và ứng viên Cartesian CV Unified Bayesian Estimator là khác nhau. Không tuyên bố toàn bộ mô hình thống nhất đã chạy live nếu chưa chứng minh call path. Việc ghép nhiều paper là đóng góp thiết kế hệ thống Aetron, không phải tái lập một paper duy nhất. Không ép thuật toán bước, spline, MET, lưu trữ phải thuộc họ Kalman.

| Hạng mục | Phạm vi đã chốt |
|---|---|
| Nền tảng đánh giá | iOS, một iPhone |
| Mode | Walking, Running, Cycling |
| Môi trường | Indoor/Outdoor và chuyển đổi trong phạm vi từng mode hỗ trợ; Cycling không dùng step-based distance |
| Phương pháp khoa học | Original paper, author code, labeled public dataset, independent replay, comparative benchmark, ablation |
| Device test | 3 Record, 14 kịch bản, có thể cùng một buổi |
| Tự thu dataset quy mô lớn | Không; không tuyển người, không bắt buộc RTK/calorimetry |
| Android | Ngoài phạm vi field validation; dataset Android chỉ làm đối chứng nếu phù hợp |
| UI/UX | Không redesign, không thay layout |
| Backend | Giữ hợp đồng dữ liệu; chỉ sửa logic liên quan kết quả đo khi có evidence |
| Rebuild | Không; giữ nền tảng nghiên cứu và code hiện có |
| Kết luận | Giới hạn theo dataset, protocol, mode, iPhone đã thử; không suy rộng dân số hoặc clinical accuracy |

### B01.1. Mục tiêu

1. Scientific Foundation: mọi quyết định đo lường có căn cứ khoa học hoặc đặc tả hợp lệ.
2. Scientific Reproduction: đối chiếu benchmark bài gốc trong tolerance được xác định trước.
3. Algorithm Selection: chọn bằng thực nghiệm, không chọn vì tên gọi/độ phức tạp.
4. System Integration: các thành phần phối hợp đúng trong cả ba mode.
5. Reproducibility: kết quả truy xuất tới commit, dataset, cấu hình, lệnh và metric.

### B01.2. Phân rã Core Engine

| Domain | Nghiệp vụ cần kiểm kê | Đầu ra |
|---|---|---|
| D01 Data Acquisition | GPS/GNSS, accelerometer, gyro, magnetometer, barometer, native step/motion, permission, timestamp, sample rate, units | Quan sát hợp lệ, missing channels |
| D02 Signal Processing | Noise, outliers, preprocessing, resampling, quality gates, continuity | Quan sát được accept/reject/downweight và lý do |
| D03 Recognition | Step detection, false motion, stop/move, indoor/outdoor | Step events, cadence, motion/environment labels |
| D04 State Estimation | Position, velocity, heading, uncertainty, NIS, adaptive Q/R, fusion | Estimated state và độ tin cậy |
| D05 Trajectory | Smoothing, segmentation, gap reconstruction, route rendering, optional map matching | Tuyến đo và tuyến hiển thị tách biệt |
| D06 Metrics | Distance, speed, pace, cadence, step length, moving/elapsed time, energy, laps | Chỉ số đúng đơn vị và mode |
| D07 Orchestration | Start/Stop, Pause/Resume, source selection, fallback, outage/recovery, IOD | Chuyển trạng thái và nguồn đúng |
| D08 Validation | Finalizer, local save, sync, worker, audit/Verified, encoding | Kết quả nhất quán, traceable |

Core Engine là hệ thống tổng thể. GPS Pipeline là luồng xử lý GPS bên trong. Algorithm Layer là các phương pháp toán học/thống kê/xử lý tín hiệu phục vụ nhiều nghiệp vụ. Đây là phân rã chức năng, không yêu cầu tạo tám thư mục hay reorganize toàn bộ repo.

## B02. Research Policy đầy đủ

| ID | Quy định |
|---|---|
| RP-01 | Bắt đầu từ nghiệp vụ, input/output, mode, failure modes, không bắt đầu từ tên paper. |
| RP-02 | Không tự chế thuật toán đo lường thiếu căn cứ; nếu đề xuất phương pháp mới, ghi đúng L4 và kiểm chứng. |
| RP-03 | Không magic numbers: từng threshold, hệ số, Q/R/P, window, unit, condition có provenance hoặc calibration hợp lệ. |
| RP-04 | Ưu tiên code tác giả có license; pin commit/dependencies. |
| RP-05 | Chuyển ngôn ngữ phải có parity; streaming adaptation đánh giá riêng. |
| RP-06 | So benchmark với bài gốc khi artifact đủ; thiếu artifact ghi NOT REPRODUCED/BLOCKED. |
| RP-07 | Khóa tolerance trước final test. |
| RP-08 | Đánh giá independent dataset cho các thuật toán đo lường chính. |
| RP-09 | Không dùng ground truth tại inference. |
| RP-10 | Không tune trên final test; tránh leakage participant/session/device và overlapping windows. |
| RP-11 | Giữ negative results, failure cases, exclusions, coverage. |
| RP-12 | Không đổi default vì paper mới có accuracy cao hơn trên protocol khác. |
| RP-13 | Benchmark đúng code runtime thực tế, adapter, provider, effective flags, finalizer/worker. |
| RP-14 | Không yêu cầu thu dataset quy mô lớn; ưu tiên public data. |
| RP-15 | Không mở rộng UI/UX/platform/product scope. |

Scientific Algorithm cần paper/đặc tả toán học; Engineering Logic cần contract và kiểm thử; Application Logic cần yêu cầu nghiệp vụ và test. Engineering rule ảnh hưởng kết quả đo phải được đánh giá khoa học. Không cấm tự viết code; cấm tự đặt phương pháp thiếu căn cứ rồi gán nhãn nghiên cứu.

## B03. Paper Selection Framework — đầy đủ

### B03.1. Năm nhóm tiêu chí

| Nhóm | Yêu cầu |
|---|---|
| A Scientific Credibility | Nguồn xuất bản, phản biện, DOI/citation truy xuất được, model, assumptions, limitations |
| B Implementation Feasibility | Source code, equations, parameters, weights, license, causal/offline, sensor channels, sampling, iOS runtime |
| C Benchmark Availability | Original dataset, GT, protocol, metrics, baselines, published results, strata |
| D Reproducibility | Artifact đầy đủ, reference replay, original protocol, tolerance và parity |
| E Real-world Applicability | Smartphone, activity modes, domain shift, missing channels, latency, solo-thesis resources |

### B03.2. 18 tiêu chí benchmark bắt buộc cho mỗi paper

| ID | Câu hỏi | Đầu ra |
|---|---|---|
| BM-01 | Có bao nhiêu loại giao thức/phép benchmark? | Protocol list; không đếm metric thành protocol |
| BM-02 | Bao nhiêu dataset? | Dataset và train/validation/test roles |
| BM-03 | Bao nhiêu đối tượng, phiên, thiết bị, điều kiện? | Counts và strata |
| BM-04 | Dataset gốc tải/sử dụng được không? | URL/version/checksum/license hoặc blocker |
| BM-05 | Ground truth thu bằng cách nào? | Label/reference instrument/synchronization |
| BM-06 | Những metric nào? | Formula, unit, aggregation |
| BM-07 | Kết quả theo nhóm hay chỉ trung bình? | Tables/figures và subgroup values |
| BM-08 | Baseline nào? | Phương pháp và kết quả |
| BM-09 | Có benchmark code chính thức? | Repo/SHA/dependencies hoặc missing |
| BM-10 | Có chạy lại đúng protocol không? | Yes/partial/no và commands |
| BM-11 | Cùng split, preprocessing, metric không? | Frozen protocol |
| BM-12 | Có independent dataset không? | Source, independence, GT compatibility |
| BM-13 | Có kiểm chứng trên iOS không? | Sensor feasibility và device scope |
| BM-14 | Có phải tự thu data? | Yes/no/conditional; public alternative |
| BM-15 | Cần thiết bị chuyên dụng? | Equipment và giải pháp dataset |
| BM-16 | Tolerance tái lập bao nhiêu? | Margin/rationale/equivalence procedure |
| BM-17 | Có đo latency/CPU/RAM/pin? | Runtime benchmark plan, desktop/device separation |
| BM-18 | Có đo ca thất bại? | Failure cases, negative results, coverage |

### B03.3. Rubric và hard gates

Credibility 15, business relevance 15, dataset/benchmark availability 25, reproducibility 25, iOS feasibility 10, solo-thesis feasibility 10. 85–100 ưu tiên; 70–84 ứng viên; 50–69 có điều kiện; dưới 50 không ưu tiên. Đây là rubric dự án, không phải tiêu chuẩn khoa học; hard gates override điểm.

| Artifact class | Quyết định |
|---|---|
| A: Paper + code + original data + ground truth | Ưu tiên |
| B: Paper + data, thiếu code | Faithful reimplementation và independent reference |
| C: Paper + code, thiếu original data | Independent evaluation; không tuyên bố reproduced Y |
| D: Chỉ paper | Empirical priority thấp; theoretical reference có thể dùng numerical examples |
| E: Cần thu data lớn/thiết bị không tiếp cận | Ngoài scope nếu không có alternative |

Không chọn phương pháp dùng sensor iPhone không có, mô hình không rõ, dữ liệu không có GT phù hợp, code không có quyền tái sử dụng hoặc phương pháp offline cho live nếu chưa validate causal adaptation. Paper offline có thể là comparator hoặc hậu xử lý. Không lấy accuracy cao từ sensor gắn chân làm bằng chứng trực tiếp cho smartphone cầm tay.

### B03.4. Paper Research Card template

```markdown
# Paper Research Card — [ID]
## A. Identification
- Title, authors, year, publication venue, DOI:
- Exact sections / equations / tables / figures:
- Business problem, activity modes, environment:
## B. Scientific Method
- Algorithm, mathematical model, input/output and units:
- Original parameters, assumptions, initialization:
- Sampling rate, causal/offline, known limitations:
## C. Artifacts
- Author repository, commit, dependencies, license:
- Original dataset, URL, version, checksum, license:
- Ground truth method, sensors, sampling, synchronization:
## D. Original Benchmark
- Number of distinct benchmark protocols:
- Number of datasets, participants, devices, recordings:
- Original preprocessing, split, metrics and aggregation:
- Published results Y by table/figure/stratum:
- Baseline methods/results:
## E. Aetron Benchmark
- Reproducible protocols / unavailable protocols / reasons:
- Author code replay Y' and commands:
- Aetron algorithm Z1:
- Aetron actual runtime Z2:
- Independent datasets Z3:
- Comparative baselines, ablation, tolerance rationale, uncertainty:
## F. Resource Feasibility
- Can benchmark run automatically?
- New data collection required? Equipment?
- iPhone compatibility, causal operation, CPU/RAM/latency:
## G. Aetron Implementation
- Existing files, call sites, flags:
- Fidelity L0–L4, parameter provenance:
- Differences from original and integration requirements:
## H. Decision
- Selection score with rationale:
- Y/Y'/Z1/Z2/Z3 and deviations:
- Evidence gates, failures, coverage, commands:
- KEEP / ADOPT / REJECT / DEFER / BLOCKED:
- Limits and claims permitted, reviewer:
```

Forest Oak là ví dụ phải phân biệt giao thức so giữa vị trí thiết bị, số bước quan sát và thiết bị thương mại; xác minh đúng paper, không lấy một dataset PedEval để tuyên bố tái lập toàn bộ paper.

## B04. Scientific Benchmark Framework

### B04.1. Chuỗi bằng chứng

| Mốc | Nội dung | Mục tiêu |
|---|---|---|
| X | Scientific Method | Paper/section/equation/model |
| Y | Published Benchmark | Số tác giả, GT, metric, protocol |
| Y' | Author/Reference Replay | Kết quả chạy lại code tác giả hoặc independent reference được ghi nhãn |
| Z1 | Aetron Algorithm | Mã component trên original protocol |
| Z2 | Aetron Runtime | Mã actual runtime qua adapter/provider/finalizer |
| Z3 | Independent Evaluation | Held-out dataset, matched baselines/ablation |
| F | iOS Functional Validation | 1 iPhone, 3 records, 14 scenarios |

Y→Y' phát hiện lỗi giao thức hoặc artifact; Y'→Z1 phát hiện lỗi port; Z1→Z2 phát hiện integration, sampling/windowing và orchestration. Z3 đánh giá generalization. Không trừ số liệu khác dataset, cohort, metric, sensor hoặc preprocessing rồi gọi là reproduction.

### B04.2. Tám loại benchmark

| ID | Loại | Cách kiểm chứng | Tự thu data? |
|---|---|---|---|
| B01 | Mathematical Verification | Equation, numerical example, invariants | Không |
| B02 | Reference Parity | Same input, intermediate/output parity | Không |
| B03 | Original Reproduction | Y/Y'/Z1 theo same protocol | Không nếu artifacts đủ |
| B04 | Independent Dataset | Held-out data, GT, per-session result | Không nếu public dataset phù hợp |
| B05 | Comparative | Current, raw/simple, published alternatives on identical inputs | Không |
| B06 | Ablation/Sensitivity | Bật/tắt từng component và controlled variations | Không |
| B07 | End-to-End Replay | Actual runtime, record→save→worker | Không nếu data phù hợp |
| B08 | iOS Functional/Performance | Ba Record và 14 kịch bản | Một buổi đơn giản |

Không phải tất cả paper cần đủ tám loại. Đánh dấu N/A kèm lý do. B01–B07 ưu tiên tự động; B08 ở cấp hệ thống. Synthetic integration không thay thế empirical accuracy.

### B04.3. Ground truth và metric theo nghiệp vụ

| Nghiệp vụ | Ground truth | Metric | Dữ liệu |
|---|---|---|---|
| GPS position | RTK/reference trajectory | RMSE, MAE, P95, coverage | TU Wien, PedROAM, SnapperGPS |
| GPS distance | Reference route length | MAE m, signed bias, relative error | TU Wien, PedROAM; running gap |
| Static GPS | Static/tripod label | False meters, drift, zero-distance ratio | Hervanta |
| Steps walking | Manual/video count | Count MAE, bias, relative error | Oxford, Cambridge, PedEval |
| Steps running | Author reference count | Original accuracy definition, count error | Xu, independent running data |
| False steps | Nonwalking/shake labels | False steps/min, % false trials | ShakeUnlock, HAPT |
| Cadence | Reference step timestamps | MAE spm, transition delay | Oxford, ULISS |
| Step length | Reference step lengths/route | MAE cm/step, total distance error | ULISS, SLEDataset2, RBDS |
| Stop/move | Time-aligned motion labels | Precision/recall/F1, false pause/resume, latency | STAGA, high-rate gap |
| IOD | Environment/door timestamps | Macro-F1, class recall, confusion, delay | CIOD, HAR-PMD, ADVIO |
| Outage/PDR | Synchronized reference trajectory | Displacement RMSE, drift, distance error | ULISS, synchronized data gap |
| Reconstruction | Hidden RTK epochs | RMSE by gap length and turns | TU Wien |
| MET | Reference table/formula | Lookup parity, estimate semantics | Adult Compendium 2024 |
| Persistence | Data contract | Consistency, exact encoding, audit behavior | Runtime replay/local QA |
| Mobile performance | Actual device logs | Latency, CPU, RAM, battery observations | iPhone |

Ground truth bằng 0 không dùng MAPE; dùng absolute false meters. Không tính step precision/recall nếu chỉ có total count. Không coi stop labels suy từ RTK speed là human-observed ground truth; ghi rule và sensitivity.

### B04.4. Tolerance và adoption

| Metric | Screening margin ban đầu |
|---|---|
| Accuracy/F1 | Absolute difference 2 percentage points |
| RMSE/MAE | Relative difference 5%; near-zero dùng absolute tolerance |
| Deterministic math | Precision-appropriate tolerance, ví dụ NIS 1e-10 |
| Encoding | Reference parity ở cùng precision |
| ML | Seed variation, confidence intervals, cohort/stratum |
| Runtime | Budget riêng theo nghiệp vụ |

Các margin là đề xuất, không phải chuẩn phổ quát; khóa theo độ phân giải reference, variability và ý nghĩa nghiệp vụ trước final test. So per-session/participant paired metrics; uncertainty khi khả thi. Không coi phép trừ đơn giản là formal equivalence test.

- Reproduction Gate: so Y/Y'/Z1 same protocol trong margin, giải thích mismatch.
- Adoption Gate: so current/baseline trên data giữ riêng, primary outcome, critical regressions, latency, coverage và trade-off.
- Kết quả tốt hơn trên dataset khác không chứng minh reproduction.
- Xu example: 98.35% paper vs 86.24% Aetron free-hand = -12.11 pp; vượt screening margin; phải điều tra chứ không chọn version 96.87% cũ chỉ vì số đẹp hơn.

### B04.5. Fidelity / Evidence

L0 unsupported heuristic; L1 author code; L2 faithful reimplementation; L3 research adaptation; L4 proposed method. Fidelity không phải thang chất lượng.

E0 source; E1 math; E2 parity; E3 reproduction; E4 independent evaluation; E5 integrated replay; E6 functional device at system level. Large-scale field scientific validation ngoài scope. Gate độc lập: E5 không chứng minh E3. PASS/FAIL/BLOCKED/N/A/NOT RUN với evidence.

### B04.6. Benchmark run manifest và replay

- WP/algorithm ID, commit, dirty-state, mode, effective flags, reference commit, dependencies, seed.
- Dataset URL/version/checksum/license, split theo participant/session/device, channels, GT, preprocessing, timestamps, units.
- Metric formula, tolerance, comparator, command, per-session outputs, coverage/exclusions, failure cases, aggregation, uncertainty.
- Y/Y'/Z1/Z2/Z3 labels, output hashes, report paths, reviewer.
- Replay đúng timestamp order và causal constraints. Ground truth tách khỏi observations. Không leak overlapping windows; fit/tune validation only; test holdout khóa trước.
- Không commit raw restricted data, secrets, GPS cá nhân hay DB backup. Local-only logs cần reproducible commands hoặc permitted summary.

## B05. Current research status và baseline

Nguồn: [Evidence Criteria](ALGORITHM_EVIDENCE_CRITERIA.md), [Inventory](AETRON_ALGORITHM_INVENTORY_20261130.md), [Paper Audit](APP_PAPER_REPRODUCTION_AUDIT_20261129.md), [Published Benchmark](PUBLISHED_METHOD_BENCHMARK_20261128.md), [GPS to Saved Result](GPS_FROM_SENSOR_TO_SAVED_RESULT.md), [Automated Validation](AUTOMATED_ALGORITHM_VALIDATION_20261130.md).

| Domain | Đã có | Thiếu |
|---|---|---|
| Acquisition | Native GPS/IMU adapters | iOS input contract và rate/unit validation |
| Signal | P01, kinematic/median/MAD | Provenance và ablation từng rule |
| Recognition | Forest Oak, Xu, IOD, stop candidates | Xu deficit, false motion, domain shift |
| Estimation | AEKF/NIS, IGG-III/IAE, unified candidate | Full model comparison, actual runtime |
| Trajectory | S2, polyline, map matching candidate | Display/gap policy |
| Metrics | Distance, cadence, step length, MET | Indoor/fallback total distance, running GNSS |
| Orchestration | GPS/step fallback, IOD, pause | Timing conflict, source transitions |
| Validation | Replay/worker/Verified | Accuracy vs consistency, QA vs production |

| Thuật toán | Baseline được báo cáo | Hướng xử lý |
|---|---|---|
| P01 | 2694 epochs; 10.18m RMSE on/off; 0 additional removals | Tách rule |
| NIS | 20k inputs, <=1e-10; Piché simulation upper crossings 2.49/26.23/39.63% | Reproduce table 1/2, adaptive R/Q |
| AEKF | TU Wien walk raw/alpha/AEKF 2.06/9.41/2.61m; cycle 5.15/7.30/7.47m; PedROAM 16.09/56.21/16.45m | Không giả định thắng raw |
| Distance | 1.14% TU Wien walk, 7.63% PedROAM walk, 14.43% TU Wien cycle | Mode-specific evidence |
| Static | Hervanta 4/6 zero vs 2/6; residual 10.35m, 3.05m | False distance vs slow motion |
| P03 | 3255 masked RTK; S2/linear 2.116/2.108m walk, 4.481/4.448m cycle | Display-only |
| Forest Oak | 504/509 parity, max 1 step; Oxford accuracy 92.91%; Cambridge weighted error 23.67% vs Oxford 17.83% | PedEval mismatch, adapter timing |
| False steps | Oak 97/290, Oxford/Xu 289/290; Oxford 11649 vs Oak 1208 false steps | Preserve true motion |
| Xu | Flat 98.69 vs 98.94%; free-hand 86.24 vs 98.35%; previous 96.87% | Critical root cause |
| Cadence | Historical ULISS app 19.23 vs spectral 7.64 spm | Re-run actual Oak/OS/window |
| Step length | ULISS 10.95 vs height baseline 9.54cm; SLEDataset2 8.61cm, RBDS 17.80cm | Original total-distance metric |
| Auto-Pause | Spang 97.40 vs paper 97.10% batch; causal Zheng 95.68% F1, median delay 120s; IMM candidate 93.74% | Actual causal runtime F1/latency absent |
| iOS IOD | ADVIO 85.79%, CIOD 76.36%, HAR-PMD 48.46% Macro-F1 | Missing channels/domain shift |
| PDR | 28 ULISS 10s gaps, gyro displacement RMSE 4.11m | Full fusion not proven |
| MET | 35 codes/38 checks | Estimated kcal only |
| Polyline | 14 segments, latest 2228 points, max deviation 0.074m | Revalidate precision/contract |
| Newson–Krumm | Seattle candidate, disabled | Optional |
| Persistence | 24/24 GPS replay preserve km; Deno 35 pass | Verify accuracy separately |
| Flutter | 850 pass, 21 skip, 4 fail | Classify failures; Xu stationary noise |

Các con số là historical reports, có thể khác cấu hình/dirty tree, không phải kết quả mới ở HEAD hiện tại. P0 xác minh lại. Không gán % hoàn thành thiếu căn cứ.

KEEP (baseline): Forest Oak core, verified math, P03 display, MET, Polyline, existing replay/harness/storage. REVALIDATE: P01/P02/EKF, distance, IOD, step length/cadence. INVESTIGATE: Xu, false steps/static drift, Auto-Pause/fallback. DEFER: optional map matching/expanded fusion unless evidence supports. Không coi KEEP là automatic pass.

## B06. 16 Research Work Packages — nhiệm vụ chi tiết

Mỗi WP bắt buộc: business specification → runtime audit → existing research → paper cards → frozen benchmark protocol → Y/Y'/Z1 comparisons → Z3/ablation → decision → approved integration → Z2/regression → limitations/ledger. Các nhiệm vụ sau là kế hoạch, không phải tuyên bố đã hoàn thành.

### WP-01 — Sensor Data Acquisition

**Nghiệp vụ:** dữ liệu vào đúng đơn vị, timestamp, sensor profile. **Current:** location tracking service, step tracking service, native iOS bridges, research adapters, IOD collectors và dataset adapters. **Nguồn:** Apple Core Location/Core Motion, sensor protocol Oxford/Oak/Xu/ULISS/TU Wien.

Tasks:
1. Liệt kê GNSS fix fields, accuracy/speed/heading validity, IMU channels, native steps, barometer/magnetometer khi có; không giả định iOS có light/raw GNSS.
2. Trace permission, startup lock, foreground/background, timestamp monotonicity, g↔m/s², degrees/radians, sampling and coordinate frame.
3. Verify resampling, missing/duplicate/out-of-order samples, batching, shutdown/flush và event timing.
4. Đối chiếu yêu cầu từng paper với sensor profile; unavailable channels ghi đúng, không tự sinh data.
5. Chuẩn hóa dataset adapters và manifests, giữ GT ngoài observations.

**Benchmark:** B01/B02 reference khi applicable, B07 contract replay; sample rate, unit parity, jitter, dropout/duplication, continuity. Device sample rate chỉ đo thực tế B08. **Acceptance:** input contract cho từng mode/paper, không còn unit/timestamp mismatch. **Deliverable:** Sensor Input Contract & Data Validation Tests. Dependency P0.

### WP-02 — GPS Preprocessing (P01)

**Current:** streaming/batch preprocessing, kinematic limits, median/MAD, stay point, continuity. **Nguồn:** Zheng, Li, Adhinugraha; kiểm tra chính xác paper, không đánh đồng angle/MAD với convex-hull implementation.

Tasks:
1. Tách startup fix, accuracy/age, speed/acceleration/heading, statistical gates, move/stay/outage.
2. Inventory mọi threshold theo Walking/Running/Cycling, source section hoặc adaptation và calibration.
3. Reproduce reference protocol/examples; offline methods chấm riêng.
4. P01 off/on cùng fix sequence và downstream estimator; từng rule ablation, log reject reasons.
5. Raw/current/candidate trên TU Wien, PedROAM, Hervanta, running data nếu có.
6. Check slow walk, turns, genuine acceleration, weak GNSS, outage/recovery; distinguish absent fix vs rejected fix.

**Benchmark:** RMSE/MAE/P95, coverage, valid point rejection, distance error, false meters, outlier precision/recall nếu có nhãn. Historical same RMSE 10.18m không kết luận P01 vô ích mọi trường hợp. **Acceptance:** từng rule có provenance/necessity/effect; không loại genuine motion thiếu căn cứ. **Deliverable:** P01 Reproduction & Ablation Report.

### WP-03 — GNSS Error Correction (P02)

**Current:** NIS, Adaptive R/Q, low-speed heading gate. **Nguồn:** [Piché](https://doi.org/10.1002/acs.2571), IGG-III, IAE theo research direction.

Tasks: verify innovation covariance/NIS dimensions/chi-square assumptions; giữ 20k parity test; reproduce Piché table 1/2 đúng simulation model/seeds/protocol; analyze Y vs Y' discrepancy; tách NIS rejection, R inflation, Q adaptation, heading gate và reacquisition; ablate từng component trên clean/noisy public GNSS and separately synthetic cases; truy xuất mọi threshold.
**Benchmark:** numerical parity, crossing/calibration rate, RMSE/P95, distance, coverage, rejection. Clean vs spike/noise không trộn. **Acceptance:** tách hiệu quả NIS và adaptive filter; không gán R/Q adaptation cho Piché khi không có. **Deliverable:** P02 Scientific Decision Report.

### WP-04 — Position & State Estimation

**Current:** heading-state AEKF (x,y,v,theta), candidate Cartesian CV, robust/IAE, Unified Bayesian Estimator. **Nguồn:** [Kalman 1960](https://doi.org/10.1115/1.3662552), nonlinear motion model, IGG-III/IAE; H1/H4.

Tasks: trace state/observation/Jacobians/Q/R/P/init/dt/projection/angle wrap; independent mathematical verification; compare raw, Fixed Alpha historical, current AEKF, CV and robust candidates on same epochs/input P01; evaluate position and distance separately; stratify mode, receiver, signal conditions when labeled; test covariance stability/recovery/runtime; H1/H4 verdict.

| Cohort | Raw RMSE m | Fixed Alpha m | AEKF m |
|---|---:|---:|---:|
| TU Wien walk | 2.06 | 9.41 | 2.61 |
| TU Wien cycle | 5.15 | 7.30 | 7.47 |
| PedROAM walk | 16.09 | 56.21 | 16.45 |

**Acceptance:** select based on primary objective, trade-off/coverage, not EKF name. No claim of superiority from smoother visual track. **Deliverable:** State Model + Paired Benchmark + Decision.

### WP-05 — GPS Distance Estimation (Critical)

**Current:** geodesic calculation, accepted-edge rules; record uses pre-smoothed accepted edges, P03 display-only. **Nguồn:** [Salvi 2020](https://doi.org/10.2196/13756), [Ogris 2022](https://doi.org/10.1515/cdbme-2022-1057), [6MWT 2024](https://doi.org/10.3390/s24082632), Ranacher; verify artifacts.

Tasks:
1. Trace raw→accepted edges→live km→finalizer→worker, distinguish GPS/step/display.
2. Verify geodesic calculation units, duplicates, jumps, gaps, slow motion, curves, cycling speed.
3. Reproduce original distance protocol if accessible; Salvi 13.39m MAE from 30 trials/8 phones in inventory is not directly comparable to TU Wien %.
4. Raw, Fixed Alpha where appropriate, current, Salvi and candidates on same input/reference.
5. Search labeled running-specific GNSS distance/trajectory data; do not reuse walking as proof.
6. Stationary Hervanta false meters vs genuine slow walking.
7. Distance conservation across source switch/pause/save.

**Benchmark:** MAE m, signed bias, mean absolute % nonzero routes, coverage, static false meters, per-session. **Acceptance:** justified edge accumulation and mode-specific evidence or restricted claim; no duplicate distance. **Deliverable:** GPS Distance Decision & Accounting Report.

### WP-06 — Trajectory Reconstruction (P03)

**Current:** Fritsch–Carlson S2 vs linear/Hermite, short gap policy. **Nguồn:** [Fritsch–Carlson](https://doi.org/10.1137/0717021), Fig.4d.

Tasks: verify example, slopes/monotonicity and parity; mask RTK using fixed gap windows; same 3255 hidden epochs if available; compare linear/Hermite, gap duration/turn/static strata; audit 2–15s window and long-gap refusal; mark synthetic points; no use of future interpolated points in causal live evaluation.
**Benchmark:** S2 vs linear walking 2.116 vs 2.108m, cycling 4.481 vs 4.448m historical; overshoot/continuity/display checks. **Acceptance:** justified display-only method, no addition of synthetic km without independent evidence. **Deliverable:** Reconstruction Evidence Report. Map matching separate optional task.

### WP-07 — Walking Step Detection

**Current:** Forest Oak CWT, Oxford WPD baseline, native adapter fallback. **Nguồn:** [Straczkiewicz 2023](https://doi.org/10.2196/47646), Oxford/Salvi. Pin author Python and dependencies.

Tasks:
1. Reconcile published PedEval cohort and public labels; verify units, axis magnitude, 10Hz grid, CWT parameters.
2. Author replay original protocols; Y/Y' by activity, explain cohort mismatch.
3. Re-run Dart parity 504/509 max one step, investigate mismatches.
4. Core vs adapter, 10s bouts, missing-sample splits, pause/end flush, latency.
5. Oxford/Oak/native where feasible on Oxford, Cambridge, PedEval; negatives ShakeUnlock/HAPT.
6. Regular/irregular/slow walking, placement, per-stratum errors.

**Benchmark:** step count MAE/bias/accuracy, false steps/min and reporting latency. Oak historical Oxford accuracy 92.91%, Cambridge weighted error 23.67 vs Oxford 17.83; PedEval overall error 12.29 vs Oxford 12.21, different groups. **Acceptance:** preserve core when supported, prove adapter behavior and trade-off; no universal superiority claim. **Deliverable:** Walking Step Decision.

### WP-08 — Running Step Detection (Critical)

**Current:** Xu FIR, frequency identification, adaptive peak/window streaming adaptation; extra variance gate removed; stationary noise regression. **Nguồn:** [Xu 2022](https://doi.org/10.3390/rs14122926), Table 5, 50 original recordings.

| Group | Paper | Previous | Current reported | Difference |
|---|---:|---:|---:|---:|
| Flat running | 98.94% | 98.46% | 98.69% | -0.25 pp |
| Free-hand | 98.35% | 96.87% | 86.24% | -12.11 pp |

Tasks: verify reference counts/data discrepancy; reconstruct original protocol; inspect FIR/coefficients/rate, frequency, peaks, boundary windows, stride assumptions; compare offline reference→streaming→adapter; isolate removed gate, don't blindly restore; analyze 50 records individually; independent running data; ShakeUnlock/HAPT and true running recall; regression stationary noise.
**Benchmark:** same original accuracy, per-record count error, event metric when labeled, false steps/min, latency. **Acceptance:** resolve material deviation or explicitly reject/replace/limit; no critical stationary false-motion defect. **Deliverable:** Xu Discrepancy Report & Running Decision.

### WP-09 — False Motion / False Step Detection (Critical)

**Current:** Forest Oak, Xu, stationary GPS evidence; check latest code because historical StepMotionGate/Core Motion count gates may be superseded. **Nguồn:** published non-step detection; DePedo candidate only after artifact verification.

Tasks: stationary/shake/HAPT negative cases and Hervanta false distance; slow walk, shake→walk, stop→resume, phone placement true motion; distinguish count/distance/time effects; tune candidate only validation; don't blanket reject IMU when GPS weak; synchronized data gap -> component tests plus separately labeled synthetic integration.
**Benchmark:** false steps/min, any-false trial ratio, false meters, true-step count/recall, recovery latency. Oak 97/290 vs Oxford/Xu 289/290; Oxford 11649 vs Oak 1208 false steps; no full solution claim.
**Acceptance:** lower false motion without unacceptable genuine motion loss. **Deliverable:** False Motion Trade-off Report.

### WP-10 — Cadence Estimation

**Current:** Oak/OS cadence, window fallback 6s historically. **Nguồn:** [Renaudin](https://doi.org/10.3390/s120708507) Eq.11 spectral; Oxford/ULISS/compatible running data.

Tasks: trace current source selection; distinguish native vs event rate; reference spectral replay; compare actual Oak/OS/window vs candidate on same labeled timestamps; changes of pace, startup, gaps, stop, latency; effect on step length.
**Benchmark:** MAE spm, delay, stability; historical ULISS app 19.23 vs spectral 7.64 spm, Oxford 11.20 spm separate protocol. Re-run default after Oak.
**Acceptance:** mode-appropriate causal cadence, do not imply cycling pedal cadence from pedestrian steps. **Deliverable:** Cadence Decision.

### WP-11 — Step Length & Indoor Distance

**Current:** Renaudin Eq.8 shape, fit coefficients separately walking/running, fallback length. **Nguồn:** Renaudin 2012, NavCube 5.7% common / 4.2% personalized total distance; ULISS, SLEDataset2, RBDS.

Tasks: audit coefficients/training split, height units/profile fallback; original total-distance benchmark if accessible; held-out subject evaluation; compare fixed/height/cadence-adaptive; true vs estimated cadence error propagation; actual step detector→cadence→length→total meters; speed/gaps.
**Benchmark:** MAE cm/step and total distance bias/relative error, per-person; historical ULISS 10.95 vs 9.54cm baseline; SLEDataset2 8.61cm, RBDS 17.80cm separate.
**Acceptance:** total distance evidence, mode-specific coefficients; no step-based Cycling. **Deliverable:** Indoor Distance & Step Length Report.

### WP-12 — Stop Detection & Auto-Pause (Critical)

**Current:** GPS/step rules, timers/Record state. **Nguồn:** [Spang](https://doi.org/10.5194/isprs-archives-XLVIII-4-W1-2022-435-2022), Zheng, [IMM](https://doi.org/10.1109/9.1299); STAGA/high-rate label search; H2.

Tasks: trace GPS/fallback/manual pause/missing fix/time; reproduce batch comparator separately (Spang paper 97.10/replay 97.40 F1, lookahead/min stop); causal Zheng 95.68 F1/120s median delay and IMM 93.74 historical; actual causal runtime replay; investigate Oak 10s reporting vs 3s fallback timeout and 8s indoor watchdog, do not equate pending batch to stationary; slow motion, true stop, resume, lost fix while moving, elapsed/moving time/kcal; seek high-rate public labels, synthetic timing separate.
**Benchmark:** F1/precision/recall, event/epoch definition, false pause/resume, latency, moving-time error.
**Acceptance:** no false pause due merely to pending steps; do not optimize F1 at expense of usable latency. **Deliverable:** Stop/Motion Decision and integration regression.

### WP-13 — Indoor/Outdoor Detection (iOS)

**Current:** iOS multisensor/HMM, advisory context. **Nguồn:** DeepIOD, MagIO, [CAP-ALSTM](https://doi.org/10.1109/JIOT.2022.3190555); CIOD/HAR-PMD/ADVIO.

Tasks: verify actual iOS channels and feature definitions, missing light/GNSS/barometer; reproduce original model where artifacts permit, distinguish reduced-channel retraining from original; split session/device; compare classifiers and temporal smoothing, calibration, missing channels/domain shift; doorway delay when labeled; assess wrong IOD impact on source decisions; keep advisory if active routing lacks evidence; don't equate indoor with no GNSS.
**Benchmark:** Macro-F1, class recall, confusion, coverage, transition latency; iOS profiles ADVIO 85.79, CIOD 76.36, HAR-PMD 48.46%; some are Android-derived input profiles, not actual iPhone.
**Acceptance:** iOS-compatible decision, explicit advisory/active scope and limits. **Deliverable:** iOS IOD Report.

### WP-14 — Sensor Fusion & GPS Fallback

**Current:** GPS/step fallback, IOD controller, PDR/unified candidate. **Nguồn:** [GNSS/PDR](https://doi.org/10.1134/S2075108720020054), Renaudin, Bayesian/IMM; ULISS and synchronized data; H3/H4.

Tasks: define source state machine and invariants; GNSS absent vs rejected, recovery anchor, step batch/flush and pause; compare GNSS-only/step-only/velocity hold/PDR gyro/fusion where compatible; hide GT from inference; mask observations not references; IOD advisory vs active ablation; never add pedestrian meters in Cycling; avoid overlap double count and lost first/last steps; separate position PDR vs scalar distance fallback.
**Benchmark:** displacement RMSE/drift by outage length, total-distance error, transition delay, coverage, missing/duplicate meters. Historical 28 ULISS 10s gaps gyro RMSE 4.11 vs velocity hold 5.91m; total distance not uniformly improved.
**Acceptance:** deterministic switching, actual runtime evidence, no duplicate meters, defer if no support. **Deliverable:** Core Engine Integration Specification.

### WP-15 — Workout Metrics & Energy

**Current:** distance, speed, pace, moving/elapsed time, steps/cadence, laps, MET. **Nguồn:** [Adult Compendium 2024](https://doi.org/10.1016/j.jshs.2023.10.010), mathematical definitions. Historical 35 codes/38 checks.

Tasks: units, zero speed/pace, pause/resume time, mode-specific speed bands, gaps/nearest MET choice, weight/time input, active vs total kcal, app/worker parity, split totals; stationarity semantics; avoid physiological accuracy claim without calorimetry.
**Benchmark:** formula/table/cross-language parity, invariant and runtime replay all three modes. Speed/distance accuracy from earlier WPs.
**Acceptance:** correct sourced estimate, no incorrect time/mode inflation. **Deliverable:** Metrics Provenance & Consistency Report.

### WP-16 — Result Validation & Persistence

**Current:** finalizer, Isar/SQLite, Supabase worker, audit/Verified, Polyline. **Nguồn:** data contract, [Google Polyline](https://developers.google.com/maps/documentation/utilities/polylinealgorithm).

Tasks: trace Record→finalizer→Summary/History→sync→worker; canonical metrics ownership and audit separation; retries/idempotency, offline/reconnect, partial outage, pause/end flush; exact km/kcal policy by mode; codec parity precision; Verified false accept/reject where labeled; local QA vs production; don't confuse consistency with accuracy.
**Benchmark:** 24/24 historical distance conservation, 35 Deno pass, current pinned replay/local HTTP, route codec and exact data contract.
**Acceptance:** no silent metric change/data loss/duplicate record, traceable verification, privacy. **Deliverable:** Result Integrity & Validation Report.

## B07. Coverage Matrix

C = shared, S = activity-specific, A = advisory/conditional, N/A = not applicable. Shared code still requires mode-specific datasets where motion changes results.

| Component | Walking | Running | Cycling |
|---|---|---|---|
| GNSS acquisition | C | C | C |
| P01/P02/EKF | C/S | C/S | C/S |
| GPS distance | C/S | C/S | C/S |
| Trajectory display | C | C | C |
| Step detection | S Forest Oak | S Xu | N/A |
| False step/cadence | S | S | N/A |
| Step length | S walking | S running | N/A |
| Indoor step distance | S | S | N/A |
| Auto-Pause | S | S | S |
| IOD | C/A | C/A | A |
| Step fallback | S | S | N/A |
| MET | S | S | S |
| Persistence/encoding | C | C | C |

Không dùng một Record walking để chứng minh chạy/đạp đã được test. Có thể tái sử dụng trace kiểm tra shared formula/serialization, không thay mode-specific scientific evidence.

## B08. Dataset Registry

| Dataset | Nghiệp vụ | Reference cần xác minh |
|---|---|---|
| TU Wien | GPS, distance, trajectory | RTK phase/code and cohorts |
| PedROAM | Walking GNSS | Reference trajectory/timestamp |
| SnapperGPS | Cycling GNSS | Reference trajectory, receiver domain |
| Hervanta | Stationary/motion | Tripod/static labels |
| Oxford WPD | Steps/cadence | Reference counts, original 12 recordings |
| Cambridge | Steps | Labeled counts, participant/placement |
| PedEval | Steps regular/irregular | Video labels, cohort mismatch |
| Xu | Running steps | Table 5, 50 recordings |
| ShakeUnlock | False steps | Shake trials |
| HAPT | Nonwalking | Activity labels |
| ULISS | Cadence, step length, PDR | Reference step/trajectory, sensor placement |
| SLEDataset2 | Walking step length | Reference length, held-out subjects |
| RBDS | Running step length | Reference length, held-out subjects |
| STAGA | Stop/moving | Labels, rate, batch protocol |
| CIOD | IOD | Labels, channels, original split |
| HAR-PMD | Independent IOD | Labels, channel mismatch |
| ADVIO | iOS-related IOD/position | Trajectory/context, doorway labels |
| Seattle | Optional map matching | Reference route |

18 sources identified, not verified access/license/independence. Registry fields: URL, version, checksum, license, acquisition command, counts/devices, sensors, GT, split, original/independent role, WP, access/blocker. Priority gaps: running GNSS; high-rate stop/move; synchronized GNSS+IMU reference; iOS doorway labels. Public alternatives first; if unavailable, limit claims, do not require student to build a large dataset.

## B09. Full execution roadmap

### P0 — Baseline & Scientific Audit (đang giao agent)
- [ ] Pin HEAD, dirty state, dependency/tool versions, flags.
- [ ] Read repository policies, research direction, reports, existing SDDs/tests.
- [ ] Trace actual sensor-to-saved flows for all three modes.
- [ ] Inventory functions, equations, constants, decisions, call sites, active/research status, L/E classification.
- [ ] Map existing evidence Y/Y'/Z1/Z2/Z3; stale/dirty runs and missing artifacts.
- [ ] Verify dataset access/license/GT/channel/splits, gap matrix.
- [ ] Rerun decisive baseline tests on current config, analyze failures/skips.
- [ ] Propose per-WP protocol/tolerance, holdout and assignments.
- [ ] Submit gap matrix and status ledger for review; no production algorithm edits.
**Exit:** baseline + evidence gap matrix; no assumption all algorithms accepted.

### P1 — Sensor Input (WP-01)
- [ ] iOS profile, permission/background, timestamp/rate/units.
- [ ] Paper input requirements and dataset adapter contract.
- [ ] Missing/resampling/coordinate tests.
**Exit:** validated Sensor Input Contract.

### P2 — GNSS (WP-02–06)
- [ ] P01/P02 threshold/provenance and reference verification.
- [ ] Full estimator comparison on matched data.
- [ ] Distance replay and mode-specific coverage.
- [ ] P03 reconstruction/display-only decision.
- [ ] Original/independent/ablation results and review.
**Exit:** GPS Pipeline Decision Report.

### P3 — Motion (WP-07–12)
- [ ] Oak parity and adapter, Xu deficit, false motion.
- [ ] Cadence and step length original/independent/total meters.
- [ ] Causal stop/move and delayed-event interaction.
- [ ] Affected mode regression and review.
**Exit:** Motion Processing Decision Report.

### P4 — iOS IOD (WP-13)
- [ ] Verify source, sensors, datasets.
- [ ] Original reproduction where possible and independent shift.
- [ ] Temporal/missing-channel ablation, advisory/active decision.
**Exit:** iOS IOD Decision Report.

### P5 — Fusion & Orchestration (WP-14)
- [ ] Integrate approved P2/P3/P4.
- [ ] Outage/recovery, PDR/fallback, IOD and Auto-Pause.
- [ ] Source accounting invariants; no step distance Cycling.
**Exit:** integration specification and actual runtime replay.

### P6 — Metrics & Persistence (WP-15–16)
- [ ] Speed/pace/time/MET and unit semantics.
- [ ] Record/save/worker, sync, audit/Verified, accuracy vs consistency.
- [ ] Regression/data contract.
**Exit:** Result Consistency & Validation Report.

### P7 — Final Scientific Regression
- [ ] Freeze final code/config/parameters/holdout.
- [ ] Reproduce original and independent comparative benchmarks.
- [ ] H1–H4 ablation and integrated replay; retain negative results.
- [ ] Run affected/full regression and resolve critical failures.
- [ ] Final evidence package with reproducible manifests.
**Exit:** review-approved scientific evidence within claims.

### P8 — iPhone Functional Validation
- [ ] Final build fingerprint, device/setup.
- [ ] Walking 8, Running 3, Cycling 3 scenarios.
- [ ] Evidence per scenario/core workflow, fix and impacted retest.
**Exit:** iPhone Test Report with PASS/FAIL/NOT TESTED.

### P9 — Thesis & Research Closure
- [ ] Final decisions, provenance and traceability.
- [ ] Literature Review, System Design, Evaluation, Limitations, Conclusion aligned with runtime.
- [ ] Preserve negative findings and unavailable protocols.
- [ ] Owner review and final release/evidence package.
**Exit:** every claim traceable to code/data.

Dependency: P0→P1→parallel P2/P3/P4→P5→P6→P7→P8→P9. WP-12 may need P2 outputs, WP-11 depends on WP-07/08/10. Separate agent ownership.

| Priority | WP | Lý do |
|---|---|---|
| Critical | 05 GPS distance | Core metric all modes |
| Critical | 08 Running steps | -12.11 pp free-hand deficit |
| Critical | 09 False motion | Fake activity data |
| Critical | 12 Auto-Pause | Time, kcal, fallback |
| High | 01–04 | Sensor/GNSS foundations |
| High | 07,10,11 | Steps, cadence, indoor distance |
| High | 13,14 | Environment and source transition |
| Medium | 06,15,16 | Display and verified specifications |
| Optional | Map matching/expanded fusion | Not release prerequisite |

Priority không override dependencies. Không reset P0 chỉ vì tài liệu được mở rộng.

## B10. Agreed 14-scenario iOS protocol

One iPhone, three separate records, one possible outing. Scientific accuracy from public labeled datasets. Field test is functional/pilot, not population-level science. Suggested 45–60 min excluding preparation (Walking 20–25; Running 10–15; Cycling 15–20), not durability test or mandatory duration.

| Record | Scenario | Action / expected observation |
|---|---|---|
| R01 Walking | F01 | Đứng yên, khoảng 5 phút nếu thuận tiện; không tăng steps/active meters bất thường; kcal according to semantics |
| R01 Walking | F02 | Đứng lắc máy; quan sát false steps/meters/pause |
| R01 Walking | F03 | Đi chậm, đếm 100 bước; compare manual count |
| R01 Walking | F04 | Đi bình thường trên đoạn biết chiều dài nếu có; distance/pace/route |
| R01 Walking | F05 | Thay đổi tốc độ/nhịp; cadence/pace response |
| R01 Walking | F06 | Đi→dừng→đi tiếp; Auto-Pause/Resume, moving time |
| R01 Walking | F07 | Lắc máy→đi; genuine motion recovery |
| R01 Walking | F10 | Ngoài→trong→ngoài; IOD và fallback/hint đúng design |
| R02 Running | F08 | Chạy tuyến biết chiều dài; running detector, GPS, pace |
| R02 Running | F11 | Qua vùng GNSS yếu nếu có; loss/recovery, fallback; NOT TESTED nếu không có |
| R02 Running | F12 | Khóa màn hình; background recording continuity |
| R03 Cycling | F09 | Đạp xe tuyến xác định; GPS speed/distance, no step meters |
| R03 Cycling | F13 | Mất mạng rồi kết nối lại; local save/sync, no duplicate |
| R03 Cycling | F14 | Ghi liên tục; stability, crash/hang, RAM/pin nếu đo được |

Thao tác điện thoại khi đạp xe chỉ lúc dừng an toàn. Mỗi Record xác nhận Start, GPS Tracking, Live Distance, Speed/Pace, Pause/Resume, Calories Estimate, Stop, Summary, History, local save và cloud sync. Không tính thành 14 bài mới. Không bắt buộc thu thêm một dataset lớn. Sử dụng existing capture/logs nếu có; không cần build Research Capture Mode mới.

### B10.1. Evidence template

```text
Build SHA / effective config:
iPhone model / iOS:
Record ID / mode:
Scenario / timestamp range:
Setup / reference method (manual count or known route):
Expected / actual:
Observed steps / distance / time / state:
Evidence screenshot / existing log / cloud outcome:
PASS / FAIL / NOT TESTED:
Issue / retest:
Claim limitations:
```

Freeze functional pass expectations before test. Use observed results, not invented data. Record active vs total kcal correctly. Retest affected scenarios after critical fixes; no need to repeat all 14 without impact. INTERLIVE is a design reference, not a claim of full protocol. Do not commit personal raw route traces.

## B11. Repository deliverables and agent workflow

| Logical document | Action |
|---|---|
| MASTER_RESEARCH_PLAN.md | Governing full plan |
| RESEARCH_EXECUTION_STATUS.md | Live phase/WP/gate/test ledger |
| CORE_ENGINE_BUSINESS_SPEC | Actual functions/inputs/outputs/modes |
| PAPER_SELECTION_POLICY | RP-01–15, BM-01–18, rubric |
| ALGORITHM_EVIDENCE_CRITERIA.md | Extend X/Y/Y'/Z1/Z2/Z3/F |
| PAPER_REGISTRY | Cards, protocol count, citations |
| DATASET_REGISTRY | Data access/license/hash/labels/splits |
| BENCHMARK_REGISTRY | Run manifests and commands |
| ALGORITHM_PROVENANCE_TABLE | Equations/constants/call sites |
| AETRON_ALGORITHM_INVENTORY | Full runtime inventory |
| PUBLISHED_METHOD_BENCHMARK | Original/reference reproduction |
| APP_PAPER_REPRODUCTION_AUDIT | Tolerance/discrepancies/status |
| AUTOMATED_ALGORITHM_VALIDATION | Pinned test results |
| ALGORITHM_DECISION_RECORD | KEEP/ADOPT/REJECT/DEFER/BLOCKED |
| IOS_FUNCTIONAL_TEST_PROTOCOL | 3 Record / 14 actual results |
| FINAL_RESEARCH_REPORT | Evidence, claims, limitations |

Reuse existing docs/research, docs/plans, tooling/benchmark, test and actual thesis paths. Logical document names need not become separate files if existing equivalent. Do not duplicate or erase negative findings.

### B11.1. Mandatory agent instruction

```text
Read MASTER_RESEARCH_PLAN.md (both parts), RESEARCH_EXECUTION_STATUS.md,
UNIFIED_RESEARCH_DIRECTION.md and repository policies.

Repository DB-Ducbao113/Aetron, branch ekf.
iOS; Walking, Running, Cycling.
Scientific evaluation with public labeled datasets.
Field validation: one iPhone, three records, fourteen scenarios.

1. Inspect current runtime, configuration and existing research.
2. Define business problem, inputs, outputs, assumptions, limitations.
3. Audit all equations, parameters, thresholds and measurement decisions.
4. Review existing papers before seeking candidates.
5. Complete Paper Research Cards.
6. Verify author code, original dataset, ground truth, license, protocols.
7. Freeze metrics, splits, tolerance, baselines and selection rules.
8. Reproduce original benchmark when artifacts permit.
9. Compare Y, Y', Z1, Z2, Z3, labeling protocols correctly.
10. Investigate discrepancies before changes.
11. Independent evaluation and applicable ablation.
12. KEEP / ADOPT / REJECT / DEFER / BLOCKED with evidence.
13. Implement only approved evidence-supported changes.
14. Benchmark actual runtime path.
15. Run integration/regression tests for affected modes.
16. Update traceability, provenance, report, limitations and ledger.

Prohibited: unsupported heuristics, fabricated reproduction,
incomparable metrics as proof, ground truth at inference,
test-set tuning, hiding failures, unrelated UI/platform changes,
large-scale primary collection, calling adaptations faithful reproductions.
Deliverables: audit, cards, artifact verification, protocol,
reproduction/independent results, ablation if applicable, decision,
runtime/regression evidence, limitations.
```

## B12. Scientific gates, supervision and Definition of Done

| Gate | Acceptance |
|---|---|
| G01 Business | Exact task/input/output/modes/actual path |
| G02 Research | Source/artifact/license verified |
| G03 Provenance | Equations, parameters, assumptions, fidelity |
| G04 Protocol | Frozen metric, splits, tolerance, baselines, feasibility |
| G05 Reproduction | Y/Y'/Z1 same protocol, deviation/analysis or explicit blocker/N/A |
| G06 Independent | Held-out paired evaluation/ablation |
| G07 Decision | Evidence-based decision, failures and trade-offs |
| G08 Runtime | Actual Z2 and affected-mode integration/regression |
| G09 Documentation | Commit/dataset/run manifests, commands, limits |

Statuses PASS/FAIL/BLOCKED/N/A/NOT RUN with evidence. Review verdict ACCEPTED/CHANGES REQUIRED/BLOCKED. Missing artifacts cannot be marked PASS; owner may approve restricted claim, not fake reproduction. Critical defect cannot be closed by documentation.

Supervisor checks actual GitHub diff, effective flags, code paths, paper/metric alignment, per-session evidence and commands, baseline differences and regression. Use ledger review packet (WP, owner, base/candidate SHA, Y/Y'/Z1/Z2/Z3, original protocol count, tolerance, artifacts, gates, changes, tests, limitations, next task). Owner approves default changes; agent does not self-approve. Review on request, not automatic background monitoring.

### B12.1. Final acceptance checklist

- [ ] Full Core Engine inventory and mode coverage.
- [ ] 16 essential WPs with reviewed decisions; optional deferred.
- [ ] Paper Cards or mathematical/specification evidence.
- [ ] Every claimed reproduction directly compares published benchmark within justified tolerance.
- [ ] Every important measurement rule has provenance/validation and disposition.
- [ ] Independent mode-specific evidence where datasets exist; restrict unsupported claims.
- [ ] GPS/step/IOD/Auto-Pause interaction and causal runtime replay.
- [ ] Approved algorithm decisions, negative results retained.
- [ ] No unresolved critical measurement defect; regression closure.
- [ ] 3 Record, 14 iPhone scenarios actual statuses and affected retests.
- [ ] Record/Summary/History/cloud consistency under contract.
- [ ] Final results traceable to commit/config/dataset/commands.
- [ ] Thesis reflects actual architecture and claims.

## B13. Research questions and thesis contribution

| RQ | Câu hỏi |
|---|---|
| RQ1 | Aetron tái lập paper gốc đến mức nào trong tolerance? |
| RQ2 | GNSS nào phù hợp walking/running/cycling trên evaluated datasets? |
| RQ3 | Step/cadence/length/fallback đạt sai số nào khi thiếu GNSS? |
| RQ4 | IOD/stop/move/source orchestration ảnh hưởng continuity/distance thế nào? |
| RQ5 | Các phương pháp được chọn có tích hợp hoạt động đúng trên iOS? |

Preserve H1 robust/adaptive GNSS; H2 IMM stop/move; H3 PDR pseudo-observation; H4 ablation. Hypotheses not guaranteed. Contribution: integration of published methods, reproducible scientific selection, context-aware architecture, public dataset benchmarks and trade-offs, actual runtime evaluation. Không bắt buộc phát minh thuật toán mới. Không tuyên bố novelty của công thức đã công bố.

Literature Review traces sources; System Design describes selected actual paths; Evaluation separates reproduction, independent results, ablation, integrated replay and functional tests; limitations include sensor/domain gaps, one iPhone, no population/clinical validation. Title unchanged.

## B14. Immediate instruction to current P0 agent

Continue the assigned P0, using the same baseline and ledger. Do not restart or overwrite in-progress changes. Read this appendix as additional detail, not a scope change. Submit actual-runtime inventory, evidence gap matrix, dataset feasibility, protocol/tolerance proposals, baseline failures and ordered WP assignments. No production algorithm changes during P0; P1 follows scientific review. Historical evidence is reused after verification.
