# AETRON — Research-Driven Core Engine Master Plan

**Research direction:** Context-Aware Recursive Bayesian Estimation for Indoor and Outdoor Activity Tracking  
**Hướng nghiên cứu:** Ước lượng Bayes đệ quy nhận biết ngữ cảnh cho theo dõi hoạt động trong nhà và ngoài trời.  
**Thesis title (unchanged):** A Mobile Fitness Tracking Application for Indoor and Outdoor Activities  
**Execution strategy:** Scientific Revalidation, Algorithm Selection & Public Dataset-Based Evaluation  
**Version:** 1.0 — 2026-11-30  
**Branch:** ekf  
**Research baseline:** f06a8a39d031115b739c81f4ad3d3da1efeff6df  
**Status:** Approved scope; P0 audit pending. No scientific gate is deemed passed solely by approving this plan.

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
