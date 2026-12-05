# AETRON — Research-Driven Core Engine Master Plan

**Governing owner update — 2026-12-05:** The previous absolute prohibition on parameter adjustment is superseded by [the updated requirements](UPDATED_RESEARCH_REQUIREMENTS_20261205.md). Permit (A) original parameters, (B) another compatible publication's parameters, or (C) explicitly labeled Aetron adaptation with diagnosis, justified search range, predefined controlled protocol, unchanged baseline, matched development-selection/validation support where feasible, sensitivity/regression/dependency checks and reproducible receipts. Original-method reproduction still preserves original values; adaptations must not claim exact reproduction. Earlier no-fit/no-tune statements below remain historical and do not override this update. No arbitrary adjustment, predetermined-MAPE optimization, protected Benchmark 1B use or tuning on physical data later claimed independent. Consolidate completed A–C evidence without automatic reopening; apply the update to Group D. Final freeze, main merge and production require owner authorization.

**Research direction:** Context-Aware Recursive Bayesian Estimation for Indoor and Outdoor Activity Tracking  
**Hướng nghiên cứu:** Ước lượng Bayes đệ quy nhận biết ngữ cảnh cho theo dõi hoạt động trong nhà và ngoài trời.  
**Thesis title (unchanged):** A Mobile Fitness Tracking Application for Indoor and Outdoor Activities  
**Official research methodology:** Evidence-Driven Incremental Algorithm Selection and Targeted Improvement<br>
**Version:** 2.1 · 2026-12-04<br>
**Branch:** ekf  
**Research baseline:** f06a8a39d031115b739c81f4ad3d3da1efeff6df  
**Continuation checkpoint:** `9c907b2` on `origin/ekf` (latest runtime and evidence; v2.1 source-fidelity rule clarified).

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
| Research strategy | Select suitable source-backed components, integrate incrementally, measure development weaknesses and improve the responsible components |
| Exclusions | Android field validation, population-level accuracy claims, unsupported indoor cycling distance, clinical energy-expenditure validation |

The 2026-12-03 owner-approved architecture-aware factorial study completed 648 Walking, 270 Running and 1,440 Cycling configurations on the corresponding frozen cohorts. The study and original exhaustive registry preserve the exposed development evidence. Use the factorial results when they answer a component question under the current workflow. [Frozen protocol](ARCHITECTURE_AWARE_FACTORIAL_PROTOCOL.md) · [Registered configurations](architecture_factorial_registry_20261203.json)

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

## 4. Incremental Algorithm Selection and Integration

Classify each component by the responsibility under review. A work package can contain components in several classes. Preserve the audit's original finding IDs and labels to keep earlier results traceable.

| Classification | Required action |
|---|---|
| `STANDARD_METHOD` | Retain suitable standard mathematics and verify the actual implementation. Haversine and Joseph form can close their mathematical scope with numerical checks. |
| `PUBLISHED_ALGORITHM` | Reproduce the source and faithfully implement the eligible method. Verify numerical or behavioral equivalence, including assumptions and conditions of use. |
| `ALTERNATIVE_ALGORITHMS` | Screen and compare eligible alternatives under matched inputs, reference support and endpoint definitions. Select using provenance, applicability, coverage, latency and regressions as well as error. |
| `CUSTOM_ENGINEERING` | Retain Aetron's design authority over architecture, UI, lifecycle, storage, synchronization, sensor orchestration and application workflows. Verify the functional contract and any effect on measurement ownership or coverage. |
| `CUSTOM_HEURISTIC` | Replace unsupported measurement rules with defensible methods. Record exact blockers and interim runtime behavior while preserving required functionality. |

Scientific equations, coefficients, thresholds, model parameters and conditions need traceable provenance appropriate to the sensors, activity, estimand and runtime. Record mathematical equivalence, faithful reproduction, adaptation and engineering design at their actual scope. Independent parameter fitting, arbitrary calibration or threshold adjustment, and unsupported transfer between Walking, Running and Cycling are prohibited.

Credit satisfactory prior evidence at its recorded scope. Use the following sequence for the initial engine and its evaluation.

1. **Literature Review** — trace the measurement problem, available source methods, assumptions and existing evidence.
2. **Establish Algorithm Selection Criteria** — record task requirements and applicable criteria in §5 before screening.
3. **Screen and Select Suitable Published Algorithms** — choose eligible methods for each component using the source and application contract. Retain verified standard mathematics and legitimate engineering designs.
4. **Reproduce Original Methods** — replay original artifacts and datasets where available. Record missing artifacts and the permitted evidence scope.
5. **Implement Faithfully in Dart** — reuse existing ports where equivalent. Preserve source parameters and procedures and the required Swift or worker interfaces.
6. **Verify Numerical and Behavioral Equivalence** — compare against pinned reference calculations and behavior, including missing-input and causal boundaries.
7. **Integrate the Initial Core Engine** — wire verified components into the actual Record, storage and worker paths as applicable. Freeze each accepted component at its implementation checkpoint.
8. **Benchmark 1A — Development Dataset** — evaluate the integrated initial engine on registered existing development cohorts.
9. **Diagnose Weaknesses and Make Targeted Improvements** — apply the loop below to measured weaknesses and their dependencies.
10. **Freeze the Improved Core Engine** — pin the runtime commit, algorithm dispatch, model artifacts, parameters, build and evaluation protocols.
11. **Benchmark 1B — Independent Dataset** — evaluate the frozen engine on eligible protected data under the approved custody protocol.
12. **Benchmark 2 — Real-world Evaluation** — collect and assess physical-device evidence against appropriate ground truth under §11.

Choose suitable source-backed methods before extensive system benchmarking. A verified standard method or a single suitable published method can satisfy a stage. Engineering decisions require contract and regression evidence. Preserve necessary runtime behavior where a replacement is blocked, with the exact open finding and evidence needed.

### Owner correction — component selection locks before evaluation (2026-12-05)

The current objective is a scientifically referenced, technically compatible and functionally complete initial WP-01–WP-16 configuration. Define each required function, reuse official-source and implementation evidence, select suitable methods, preserve source equations/parameters/processing conditions, and verify mathematics, faithful runtime wiring and cross-component compatibility. Development MAE/RMSE/F1 superiority over an unsupported Aetron implementation is **not an initial selection requirement**. Published and prior performance inform suitability and trade-offs; worse error alone is not rejection. Reconsider earlier performance-only vetoes without restarting research or comprehensive audits.

Lock verified standards, suitable methods, platform contracts and legitimate engineering at their demonstrated scopes. Use `LOCKED_SELECTION`, `PARTIALLY_LOCKED`, `OPEN_SELECTION`, `BLOCKED` and `DIAGNOSTIC_ONLY`; never label unsupported interim rules a completed scientific selection. A lock is not final scientific acceptance or production approval, and weak downstream metrics do not reopen it. Resolve only explicit dependencies in groups A (WP02/05/12), B (WP07/09/10/11), C (WP12/13/14), D (WP15/16), with one implementation owner per shared file. The [component lock register](COMPONENT_SELECTION_LOCKS_20261205.md) records methods, parameters, checkpoints, dependencies, evidence scopes and genuine prerequisites.

Complete the eligible selected configuration before one coordinated Benchmark 1A characterization. Targeted optimization is a separate later phase. Preserve previous results and genuine source/input/causality/license/functional blockers. Benchmark 1B stays sealed; no main merge or production deployment. The Binding Source-Fidelity Rule below remains unchanged.

### Targeted improvement after Benchmark 1A

**Owner Group D continuation and bounded completion, 2026-12-05.** The final WP-15/16 pass starts from synchronized `78d3c66`, preserves Groups A/B/C and retains selected executable `5ce3e84`. Official Compendium/original-publication review, actual descriptor/age input checks, scientific-audit procedure screening, deterministic controls and existing Round1 archive reanalysis establish no eligible replacement under current inputs. All bounded A–D passes are closed; unsupported metric/audit rules and all scientific/physical limitations remain explicit. Reuse Round1 because runtime configuration is unchanged. Prepare the [consolidated selection inventory](CONSOLIDATED_SELECTION_INVENTORY_20261205.md) for subsequent owner freeze-readiness review, without declaring final scientific acceptance or freeze. Benchmark1B stays SEALED,2 NOT TESTED; no main merge/deploy. [Group D report](GROUP_D_TARGETED_IMPROVEMENT_20261205.md) · [Verification receipt](group_d_verification_20261205.json)

**Owner Group C continuation and bounded completion, 2026-12-05.** Groups A/B remain closed at `5ce3e84`. The authorized WP-12/13/14 pass prioritizes iOS-compatible IOD failure attribution and original-source screening, reuses Group A stop-method evidence and preserves scoped Apple motion, Auto-Pause, solar and exclusive source/recovery contracts. The completed pass retains the runtime: no eligible replacement supports integration without missing inputs/artifacts/procedures or prohibited fitting. Scientific stillness/IOD remain unresolved; bounded Group C research is closed and Group D is next. The observation-only SHL diagnosis preserves archived measurements, and the existing full Round 1 Benchmark 1A remains integrated evidence. No final freeze, protected Benchmark 1B opening, main merge or production deployment. [Group C report](GROUP_C_TARGETED_IMPROVEMENT_20261205.md) · [Candidate decisions](group_c_candidate_screen_20261205.json)

**Owner continuation, 2026-12-05.** Group A selection scope is closed at `5ce3e84`, using Round 1 integrated evidence and Round 2 screening `99f66da`. Group B targeted work covers WP-07 Walking steps, WP-09 nuisance suppression and unsupported WP-10 observation windows. Reuse the existing screens and diagnose G08 before selecting a replacement. Retain suitable existing methods when no eligible improvement is supported, with scientific limitations explicit. Preserve all Group A history and the verified WP-08, WP-10 arithmetic/native, WP-11 and WP-14 scopes. Run affected Benchmark 1A after eligible runtime changes and a full integrated Benchmark 1A only for a materially changed configuration. [Selection history](INITIAL_ALGORITHM_SELECTION.md#owner-selection-closure-and-round-history--2026-12-05) · [Completed bounded Group B pass](GROUP_B_TARGETED_IMPROVEMENT_20261205.md), retaining the same executable with G08 and cadence-policy limitations explicit.

1. Diagnose the responsible component and its dependencies.
2. Establish a specific improvement objective and the guard metrics.
3. Search for suitable published alternatives, starting with the existing literature and results.
4. Screen candidates against §5.
5. Verify the source implementation and numerical or behavioral equivalence.
6. Run an isolated Component Benchmark on matched development inputs.
7. Select and integrate an eligible replacement.
8. Run the affected integration and regression tests.
9. Repeat the relevant Benchmark 1A measurements.
10. Retain or reject the replacement based on the evidence and record the rationale and trade-offs.

Keep unrelated components fixed. Conduct an interaction experiment only for a specific dependency or interaction hypothesis. The historical exhaustive factorial search is complete and remains available for evidence reuse. Targeted improvement selects better-supported methods with their published parameters and procedures. Independent fitting and arbitrary threshold or coefficient adjustment are prohibited.

Reuse the [125 findings](SCIENTIFIC_PARAMETER_PROVENANCE_AUDIT.md), the [55-group remediation evidence and current 35-group backlog](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md), literature reviews, implementations, source reproductions, dataset and benchmark receipts, integrated replays and regressions. Retain the 35 historical open groups as a provenance/evidence register; use the current findings disposition and Benchmark 1A weaknesses to prioritize targeted work, not a blanket algorithm replacement backlog. Preserve existing results and negative findings. Repeat prior work only to verify changed code, investigate a methodological flaw or answer a specific unresolved question.

### System setup selection and findings governance (owner clarification)

Aetron defines its own application selection criteria, trade-offs and integration architecture. Choose a suitable **initial setup** of algorithms and mode-specific dispatch, using the criteria in §5 and existing component/interaction evidence. The setup can combine methods from different publications; no single publication must reproduce the entire pipeline. Distinguish source algorithm fidelity from Aetron's application adaptation and system design. Application acceptance margins are project decisions with rationale, fixed before the relevant comparison; they are not published algorithm parameters or universal accuracy claims.

After initial setup selection and integration, Benchmark 1A is the basis for prioritizing improvements. Diagnose weaknesses, choose compatible alternatives, verify the source, and compare affected endpoints against the pinned control. No independent fitting or arbitrary adjustment of scientific parameters, and no blanket requirement to replace every custom or non-identical component. Retained interim measurement assumptions must be disclosed and cannot be claimed as author-validated; unresolved acceptance gates remain binding.

Use the [current findings disposition](SCIENTIFIC_PARAMETER_PROVENANCE_REMEDIATION.md#current-findings-disposition--setup-selection-and-targeted-improvement-plan-v21) and [execution ledger](RESEARCH_EXECUTION_STATUS.md) for priorities. The historical 35 unresolved provenance groups are a traceability/evidence count, not 35 required algorithm replacements or a measure of setup progress. Track selected setup, verified subpaths, measured weaknesses, evidence gaps and release gates separately. The full exposed replay at `1188b35` and subsequent scoped ingress/ordering fixes are the current evidence; do not claim a full replay of the later checkpoint. Keep Benchmark 1B sealed until a candidate is frozen under the agreed gates.

**VN:** Aetron tự xác lập tiêu chí chọn thuật toán, lựa chọn cấu hình theo môn và thiết kế sự kết hợp giữa các tầng. Sau khi tích hợp cấu hình ban đầu, dùng Benchmark 1A để xác định chỉ số yếu, truy nguyên và thay thế/cải tiến có mục tiêu. Không xem 35 nhóm lịch sử là 35 lỗi hoặc 35 thuật toán bắt buộc thay. Phân biệt thiết kế hệ thống với hệ số đo lường thiếu căn cứ; giữ nguyên bằng chứng và giới hạn, không tự fit/tune. Chưa mở Benchmark 1B khi chưa freeze.

### Binding source-fidelity rule (owner clarification)

**Current interpretation:** Source traceability, original reference values and honest fidelity labels remain binding. The later owner update above supersedes this section's historical absolute parameter-change ban. Verified Aetron adaptations follow the controlled A/B/C process and preserve original results and unsuccessful experiments separately.

Aetron owns the system design: requirements, architecture, component selection, combinations, mode dispatch, interfaces, source ownership, data transport, clock validation, storage, presentation, fallback orchestration, and evaluation criteria. These choices need engineering rationale and appropriate integration tests, not a single paper prescribing the entire system.

Every selected scientific algorithm or measurement method must cite a traceable official source (original publication, author-released code/model or official mathematical/platform specification). Preserve the source equations, numerical coefficients, thresholds, weights, model artifacts, measurement conditions and prescribed processing procedure. Do not independently fit, tune, substitute or modify source numbers to improve the Aetron benchmark. Preserve the original published results verbatim in evidence records; report reproduced, component and Aetron results separately. A documented adaptation is not permission to change source parameters. Unit conversion, numerical precision and engineering input validation are allowed when they preserve the relevant source semantics and are verified. A change to the algorithm's signal support, boundary handling, sampling or segmentation that changes its mathematical output is a method-fidelity question, not automatically an engineering exemption.

If source parameters are missing, the required inputs are unavailable, or a method is unsuitable for Aetron, screen another published method rather than invent missing numbers or alter published values. Existing unsupported measurement assumptions may remain only as explicitly interim behavior to preserve functionality; they are not an accepted source-backed final configuration. Preserve open evidence and acceptance gates. If source code and published summary disagree, retain both and document the discrepancy without forcing either result to match.

**VN — Quy tắc bắt buộc:** Aetron được tự chọn thuật toán, cấu trúc và cách kết hợp các tầng theo nhu cầu ứng dụng. Khi sử dụng thuật toán khoa học phải có tham chiếu nguồn chính thức và giữ nguyên công thức, hệ số, ngưỡng, trọng số, điều kiện xử lý và số liệu công bố của tác giả. Không tự fit/tune hay sửa số để cải thiện benchmark. Nếu không phù hợp, chọn phương pháp khác. Chỉ tự thiết kế phần hệ thống; không biến thay đổi ảnh hưởng phép đo thành ngoại lệ thiết kế. Thông số hiện hành thiếu nguồn vẫn là tạm thời, không phải lựa chọn khoa học cuối cùng.

## 5. Paper selection and feasibility

### 5.1 Hard checks

A candidate must have a credible and traceable source, a clear method, relevance to the target task, feasible iPhone inputs, valid license for reused code and a realistic evaluation protocol. Real-time tasks require a causal method or an explicitly validated causal adaptation. For empirical methods, ground truth and a quantitative benchmark must be available from a suitable source. Theoretical papers/specifications may instead have numerical examples and reference implementations.

Preference: public original dataset + labels + author code > public original dataset + full method > reference code without original data (independent evaluation only) > incomplete artifacts. Exclude methods requiring inaccessible sensors or large primary studies unless a suitable public-data alternative exists. Do not discard useful theoretical references merely because they lack empirical datasets.

### 5.2 Initial selection criteria

| Criterion | Decision evidence |
|---|---|
| Scientific provenance | Traceable source, equations, parameters and author-defined procedure in the intended domain. |
| Reproducibility | Pinned artifacts, license, environment, compatible original test protocol or a documented reference oracle and limitation. |
| Sensor and input compatibility | Required channels, units, sampling, timing, missingness, and metadata actually available at the runtime call site. |
| Activity compatibility | Source handling of the relevant activity, intensity, carry condition, and indoor/outdoor context. |
| Real-time feasibility | Causal availability, batching and publication delay against the component requirement. |
| Computational cost | Expected and measured cost where applicable, including CPU, memory and latency on the target path. |
| Published performance | Compatible endpoints, cohorts, baselines, uncertainty and adverse cases. |
| Integration compatibility | Ownership, interface and persistence contracts, required functionality, coverage and affected regressions. |

Record each relevant criterion and the reason for selection, conditional use or deferral. Hard checks override rankings. The earlier weighted rubric remains historical evidence.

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

B01–B08 retain their historical evidence identifiers. Benchmark 1A, 1B and 2 describe the evaluation phases. Apply the relevant evidence types, record any inapplicable checks and rationale, and freeze metrics, tolerances, membership, support and decision rules before scoring. Keep ground truth with the evaluator and report exclusions, uncertainty and failures.

### Benchmark 1A — Development Dataset

Reuse the existing registered development cohorts and runtimes to evaluate the integrated Core Engine. Measure position, distance, step-count, cadence and step-length accuracy where supported by matched references. Measure stationary and moving-state detection, indoor/outdoor classification, measurement coverage, and processing latency. Evaluate energy estimates where valid energy references exist and report table and formula verification at their own scope. Record endpoints with insufficient reference or input support. Identify weak endpoints and trace them through the responsible components and dependencies. Repeat affected metrics after a targeted change. Run full integrated PRE/POST replay at meaningful integration checkpoints.

### Benchmark 1B — Independent Dataset

Freeze the approved engine, parameters, build and evaluation protocol before accessing protected evaluation payloads. Follow the registered cohort, prior-exposure, matching and custody checks. Benchmark 1B estimates generalization. Algorithm selection, tuning and diagnostic improvement use development data. If a subsequent algorithm change is required, record the exposure and remove that cohort from untouched independent status. Identify an eligible, unexposed cohort and freeze the revised engine before its independent evaluation. Preserve the results for the original frozen engine.

### Benchmark 2 — Real-world Evaluation

Evaluate the frozen Aetron build on physical devices using the approved [field protocol](app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md) and §11. Record ground truth appropriate to each claimed endpoint, including reference instrument, calibration, timing and uncertainty. Keep device functional acceptance and measurement error at their recorded scopes. Finalize the mobile and backend acceptance evidence before release.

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

Sources: [Inventory](AETRON_ALGORITHM_INVENTORY_20261130.md), [Automated validation](AUTOMATED_ALGORITHM_VALIDATION_20261130.md), [GPS end-to-end](GPS_FROM_SENSOR_TO_SAVED_RESULT.md), [Published method benchmark](PUBLISHED_METHOD_BENCHMARK_20261128.md), [Paper audit](APP_PAPER_REPRODUCTION_AUDIT_20261129.md). Historical configurations differ. The completed P0 review resolved the effective defaults for its scope. Consult the execution ledger for subsequent runtime pins and evidence.

## 8. Research work packages

The following table preserves the original WP scope and research questions. Apply the workflow in §4 to each relevant component. Use prior Paper Cards, benchmarks and decisions as evidence. The continuation directions in §10 define the current implementation work.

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
| P0 Baseline and evidence inventory | Reuse the completed audit, frozen baselines, registry and tolerances | Starting evidence for implementation checkpoints |
| P1 Sensor contract | WP-01 | Input contract and data adapters validated |
| P2 GNSS research | WP-02–06 | Paper comparisons, common-input replay, adoption decisions |
| P3 Motion research | WP-07–12 | Steps, cadence, length and stop/move decisions; high priority Xu and false motion |
| P4 IOD | WP-13 | iOS-specific model and advisory/active decision |
| P5 Orchestration | WP-14 | Depends on selected GNSS/motion/IOD components; transition and distance accounting tests |
| P6 Metrics/persistence | WP-15–16 | Consistent record/save/worker with accuracy evidence separate |
| P7 Scientific regression | Use Benchmark 1A to diagnose weaknesses, verify targeted changes, freeze the improved engine and run Benchmark 1B after custody approval | Frozen runtime and reproducible development and independent evidence within their scopes |
| P8 Real-world evaluation | Benchmark 2 on the frozen build under the approved physical protocol, including three Record sessions and 14 scenarios | Device evidence with ground truth, uncertainty and PASS/FAIL/NOT TESTED dispositions |
| P9 Thesis closure | Trace results to claims; update thesis and limitations | Final report, decision register and versioned evidence |

The phase map preserves the dependency graph. WP-01 feeds WP-02–04. GNSS admission and state estimation feed WP-05, WP-06 and WP-12. WP-07/08 feed WP-09/10 and WP-10 feeds WP-11. WP-13 provides advisory context to WP-14. WP-14 preserves source authority for WP-15/16. Independent components can proceed while a dependent measurement remains blocked. Use affected Benchmark 1A measurements after each targeted change and a full integrated replay at meaningful checkpoints. Benchmark 1B and Benchmark 2 use the frozen improved configuration.

| WP | Implementation continuation |
|---|---|
| WP-01 | Preserve verified sensor contracts. |
| WP-02 | Resolve unsupported GPS cleaning rules in streaming and batch. |
| WP-03 | Evaluate and integrate eligible GNSS observation correction. |
| WP-04 | Evaluate and integrate eligible state-estimation methods on the admitted observations. |
| WP-05 | Keep verified Haversine arithmetic and resolve unsupported edge-selection rules separately. |
| WP-06 | Keep verified interpolation components and resolve the Cycling adaptation. |
| WP-07 | Resolve Forest Oak streaming differences or integrate an eligible replacement. |
| WP-08 | Preserve native step-count authority and the documented Xu observer. |
| WP-09 | Address false motion and G08 independently of observer attribution. |
| WP-10 | Implement defensible cadence on matching count/time support and resolve unsupported burst filtering. |
| WP-11 | Replace independently fitted step-length coefficients when published methods fit the actual inputs and activity. |
| WP-12 | Evaluate scientific stillness detection independently of application Auto-Pause workflow. |
| WP-13 | Integrate eligible environment-classification and solar-position components. |
| WP-14 | Preserve legitimate sensor orchestration and verify handoffs without double counting. |
| WP-15 | Implement source-backed activity classification and energy calculations. |
| WP-16 | Resolve unsupported measurement audit rules and preserve backend architecture. |

The directions specify work to resolve and leave algorithm choices to the evidence.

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

Component progress uses `NOT_STARTED`, `RESEARCHED`, `VERIFIED`, `SELECTED`, `INTEGRATED`, `COMPLETE`, and `BLOCKED`. The [execution ledger](RESEARCH_EXECUTION_STATUS.md#3-component-implementation-ledger) defines these states and records provenance, implementation, benchmark, and integration evidence in distinct columns. PASS/FAIL/BLOCKED/N/A/NOT RUN remain evidence results. Prior supervisor verdicts remain historical decisions.

### Agent execution and change control

Trace the actual runtime and reuse the completed work. When evidence establishes eligibility, select the method and implement it on `ekf` immediately. Verify against source, run the applicable comparison and integration regression, record the method, parameters, tests and commit, then freeze that component and continue to the next eligible one. Document the exact blocker and leave the gate open where prerequisite evidence is missing. Repeat only checks affected by the change or required to establish acceptance of the new combination.

The owner has authorized evidence-supported implementation and integration on the research branch under this plan. Protected evaluation remains subject to existing membership, custody and protocol review. The owner retains scientific claim and release authority. Scope and release gates still require their existing authorizations. Follow repository synchronization instructions for every checkpoint.

## 13. Repository deliverables and closure

Reuse existing [provenance table](../plans/ALGORITHM_PROVENANCE_TABLE.md), inventory, evidence criteria, paper audit, published benchmark, GPS replay, validation report and existing SDDs. Consolidate rather than duplicate documents. Maintain one paper/dataset/benchmark registry (existing files may serve), decision records and the execution status ledger. Each result links to a commit and dataset manifest; raw personal or restricted data stay out of public Git.

Final release conditions:
- All essential WP gates resolved within the approved scope and limitations; optional candidates may remain deferred.
- Every important measurement decision has provenance, applicable evidence and documented limitations.
- Original-paper claims have direct same-protocol comparison and justified tolerance; unavailable artifacts are clearly labeled.
- Independent data evaluation covers all supported modes to the extent appropriate datasets exist; missing mode-specific evidence restricts accuracy claims.
- Complete Benchmark 1A and the affected targeted comparisons. Freeze the improved Core Engine and complete Benchmark 1B and Benchmark 2 under their evidence and custody protocols. Complete mobile and backend acceptance before merging to `main` or deploying production.
- Three iPhone records and 14 scenarios documented with actual outcomes and retest where required.
- Thesis distinguishes original method reproduction, independent benchmark, engineering adaptation and functional verification. No population-level or physiological accuracy claims unsupported by evidence.
- Historical unified research direction and thesis title remain intact; architecture claims reflect actual selected methods, not unimplemented plans.

## 14. Current execution

Publish this plan and ledger, then continue runtime implementation from the existing evidence. Keep the verified `ekf` components and close eligible slices independently. Use the registered integrated replays as the starting Benchmark 1A evidence. Track the weak endpoint, responsible component, isolated evidence, affected runtime results, remaining blockers and published commit at each checkpoint. Benchmark 1B and Benchmark 2 remain subject to their freeze and acceptance gates.

### Methodology references

- [ACM Artifact Review and Badging](https://www.acm.org/publications/policies/artifact-review-and-badging-current) — reproducibility and artifact assessment.
- [National Academies, Reproducibility and Replicability in Science (2019)](https://doi.org/10.17226/25303) — distinction between computational reproducibility and replication using new data.
- [INTERLIVE step-count validation](https://bjsm.bmj.com/content/55/14/780) — reference for validation design; the reduced iPhone protocol is not claimed to satisfy full INTERLIVE validation.

All scoring weights, suggested tolerances, phase names and gate structures are project-specific planning conventions. They must be justified and finalized for each WP before final evaluation.

---

# PHẦN B — MASTER PLAN CHI TIẾT TIẾNG VIỆT

Phần B giữ nghiệp vụ, tiêu chí, giao thức và kết quả lịch sử của P0–P9, WP-01–16, B01–08, G01–09 và F01–14. Với công việc hiện tại, áp dụng quy trình triển khai tại §4, §10, §12 và ledger. Tái sử dụng P0 và các benchmark đã hoàn tất.

## B01. Phạm vi và định hướng chính thức

**Thesis title:** A Mobile Fitness Tracking Application for Indoor and Outdoor Activities.

**Unified research direction:** Context-Aware Recursive Bayesian Estimation for Indoor and Outdoor Activity Tracking — Ước lượng Bayes đệ quy nhận biết ngữ cảnh cho theo dõi hoạt động trong nhà và ngoài trời.

**Phương pháp nghiên cứu chính thức:** Evidence-Driven Incremental Algorithm Selection and Targeted Improvement (lựa chọn thuật toán theo từng thành phần và cải tiến có mục tiêu dựa trên bằng chứng). Design Science Research là khung thiết kế luận văn.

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
| RP-03 | Không magic numbers: từng threshold, hệ số, Q/R/P, window, unit, condition có provenance phù hợp. Không tự fit hoặc tùy ý hiệu chỉnh. |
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

### B03.2. 18 tiêu chí sàng lọc benchmark theo phạm vi áp dụng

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

Rubric lịch sử: credibility 15, business relevance 15, dataset/benchmark availability 25, reproducibility 25, iOS feasibility 10, solo-thesis feasibility 10. Dùng tiêu chí hiện hành tại §5.2 cho vòng lựa chọn và cải tiến tiếp theo.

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
- Replay đúng timestamp order và causal constraints. Ground truth tách khỏi observations. Tách cửa sổ chồng lấp, participant, session và device theo giao thức. Khóa protected holdout trước khi chọn. Không tự fit hoặc tune tham số.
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

Các mục P0–P9 dưới đây giữ phạm vi và hồ sơ lịch sử. Quy trình thực hiện tiếp theo tại §4. Benchmark 1A dùng dữ liệu development để phát hiện điểm yếu, sau đó cải tiến từng thành phần. Đóng băng cấu hình trước Benchmark 1B trên tập independent đủ điều kiện. Benchmark 2 đo trên thiết bị thật theo giao thức hiện trường đã duyệt.

### P0 — Baseline & Scientific Audit (hồ sơ lịch sử)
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
- [ ] Compare eligible estimators on matched development inputs for the affected endpoint.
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
- [ ] Dùng Benchmark 1A và kiểm chứng thành phần để xử lý điểm yếu liên quan.
- [ ] Ghi kết quả bất lợi và chỉ kiểm tương tác có giả thuyết cụ thể.
- [ ] Chạy Benchmark 1B để đánh giá generalization của cấu hình đã khóa.
- [ ] Run affected/full regression and resolve critical failures.
- [ ] Final evidence package with reproducible manifests.
**Exit:** review-approved scientific evidence within claims.

### P8 — iPhone Functional Validation
- [ ] Final build fingerprint, device/setup.
- [ ] Walking 8, Running 3, Cycling 3 scenarios.
- [ ] Benchmark 2 với ground truth phù hợp, evidence theo scenario/core workflow và retest liên quan.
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

### B11.1. Hướng dẫn triển khai trên `ekf`

Đọc cả hai phần và ledger. Tái sử dụng 35 nhóm mở như backlog khắc phục. Dựa vào §4 để chọn, tái lập, triển khai và kiểm chứng từng thành phần, sau đó tích hợp Core Engine ban đầu. Dùng Benchmark 1A để định vị nguyên nhân và kiểm tra cải tiến có mục tiêu. Giữ cố định thành phần ngoài phạm vi và ghi commit cho mỗi thay đổi đã kiểm chứng. Khi bị chặn, ghi điều kiện còn thiếu và tiếp tục thành phần độc lập.

Giữ chức năng, quy tắc custody, quyết định trước đây và kết quả bất lợi. Không tự fit, không chỉnh ngưỡng tùy ý, không chuyển tham số sang môn khác khi thiếu căn cứ, không tạo số tái lập và không dùng dữ liệu chọn thuật toán cho đánh giá protected.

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

Supervisor checks actual GitHub diff, effective flags, code paths, paper/metric alignment, per-session evidence and commands, baseline differences and regression. Use ledger review packet (WP, owner, base/candidate SHA, Y/Y'/Z1/Z2/Z3, original protocol count, tolerance, artifacts, gates, changes, tests, limitations, next task). Owner authorization covers eligible research-branch integration under §12. Scientific acceptance, protected cohort review and production release keep their existing gates.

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

## B14. Triển khai tiếp từ chứng cứ hiện có

Cập nhật kế hoạch và ledger trước. Tích hợp các thành phần đủ điều kiện và đẩy từng checkpoint đã kiểm chứng lên `origin/ekf`. Dùng dữ liệu development hiện có cho Benchmark 1A và cải tiến theo nguyên nhân. Đóng băng cấu hình trước khi mở dữ liệu Benchmark 1B. Hoàn tất Benchmark 2 trên thiết bị thật và các cổng nghiệm thu mobile/backend theo §13.

## B15. Campaign deliverable references

- [Initial algorithm selection](INITIAL_ALGORITHM_SELECTION.md)
- [Algorithm parameter registry](ALGORITHM_PARAMETER_REGISTRY.md)
- [Algorithm reproduction matrix](ALGORITHM_REPRODUCTION_MATRIX.md)
- [Core Engine integration matrix](CORE_ENGINE_INTEGRATION_MATRIX.md)
- [Benchmark 1A report](BENCHMARK_1A_REPORT.md)
- [Targeted improvement register](TARGETED_IMPROVEMENT_REGISTER.md)
- [Benchmark 1B report](BENCHMARK_1B_REPORT.md)
- [Benchmark 2 report](BENCHMARK_2_REPORT.md)
- [Core Engine freeze manifest](CORE_ENGINE_FREEZE_MANIFEST.md) (`DEVELOPMENT CANDIDATE — NOT FROZEN`).
- [Execution coordination board](EXECUTION_COORDINATION_BOARD.md)
