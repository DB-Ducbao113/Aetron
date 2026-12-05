> **Superseded scope/planning — 2026-12-05:** [AETRON_FINAL_RESEARCH_REPORT.md](AETRON_FINAL_RESEARCH_REPORT.md) is the current authoritative record under the owner’s final DSRM/FEDS directive. The approved activity-specific methods are locked; justified development parameter refinement is authorized. Android and iOS Field Evaluation is primary and remains unperformed. Compatible supporting System Benchmark endpoints proceed independently; missing inputs/references are `NOT_SUPPORTED`. Publish research checkpoints to `research/adaptive-tracking`; preserve `ekf`/`main`. Earlier conflicting directions, selection searches, blanket tuning restrictions and holdout/readiness prerequisites below are historical. Original evidence is retained, not deleted.

> **Governing owner update, 2026-12-05:** [Final core execution policy](FINAL_CORE_IMPLEMENTATION_20261205.md) authorizes the nine verified dataset groups for scoped execution after configuration freeze. No superiority, complete coverage, public holdout or physical calibration prerequisite. Assess only FitRec raw and Nantes/ULISS, then stop screening. Unsupported metrics are `NOT_SUPPORTED`; unperformed physical trials are `NOT_TESTED`. Earlier conflicting blockers below are historical.

# Adaptive tracking research plan

Status: implementation checkpoints in progress; no simplified-engine freeze or benchmark acceptance. Base: main 067b3591c2ba913d47c8323c65f6f50d8afa42c4. Preserve ekf as research archive. Actual changes, checks and unresolved gates are recorded in [ADAPTIVE_TRACKING_STATUS.md](ADAPTIVE_TRACKING_STATUS.md); dated selection discussions below retain their historical scope.

## Scope
Primary thesis contribution: deterministic rule-based environment classification and source arbitration for smartphone-only fitness tracking. Keep existing UI, persistence, sync, authentication and historical workouts. Outdoor walking/running/cycling; indoor walking/running; indoor cycling distance unavailable without a suitable sensor. Do not conflate weak GPS with indoor environment.

## Target pipeline
Native sensor acquisition -> input validation -> parallel GPS and motion lanes -> environment classification and source arbitration -> canonical interval ledger -> workout metrics -> UI/Isar/Supabase.
GPS lane: validation, causal One Euro filtering with sensor timestamps, explicit Haversine. The owner's updated directive below supersedes the earlier exclusive Kalman selection and prohibition on calibration. The bounded Kalman source audit is retained; do not prolong it. Compare author-default One Euro, validated raw fixes and the preserved pre-thesis method on development data. Use one filtered geometry for distance and display, with gaps explicitly represented.
Motion lane: native step count; iOS native distance if available; Android step length calibrated independently for walking and running. Handle cumulative counter resets, late batches, permission and availability. Never use steps for cycling.
Classifier: Indoor/Outdoor/Uncertain; source availability is independent of environment. Rule inputs and thresholds need traceable evidence or documented calibration, not invented literature attribution. FSM arbitration must allocate each time interval to at most one source, reset/reanchor on handover, avoid bridging unmeasured gaps, and preserve pause semantics. Unknown distance is not zero.
Metrics: time, distance, steps, speed, pace and estimated MET calories; explicit active vs gross energy convention. One versioned canonical result; backend validates/idempotently stores or deterministically replays identical contract, never silently substitutes independent metrics.

## Sources to verify before implementation
- Casiez et al. 2012, https://doi.org/10.1145/2207676.2208639 ; author code https://github.com/casiez/OneEuroFilter ; interaction-domain evidence is not GPS-distance validation. Record exact revision/license, equations, units and parameter provenance.
- MagIO https://doi.org/10.3390/mi9100534 : comparison/reference, not automatic adoption of learned classifier.
- https://doi.org/10.3390/s16091423 : walking step-length candidate only; do not extrapolate to running without evidence.
- Apple Core Motion CMPedometer and Android TYPE_STEP_COUNTER platform documentation.
- Gilgen-Ammann et al. https://doi.org/10.2196/17118 : outdoor distance validation design; measuring wheel reference.
- Reuse verified Haversine and MET references from ekf after audit.

## Execution gates
1. Inventory current main runtime and ekf reusable components, including Flutter/native/worker consumers and persisted schema. Map 16 WP to the simplified pipeline; no deletion until callers and historical compatibility are checked.
2. Select a coherent algorithm set before benchmarking. Record paper/code revision, license, dataset, scope, parameters and adaptation. No unsupported defaults; separate tuning from held-out evaluation.
3. Algorithm Implementation Verification (replaces Benchmark 1A): verify source revision/license, equations, parameter provenance, units, timestamps, initialization and edge cases. For ported algorithms, compare Dart outputs to the reference code on representative deterministic test vectors with justified numerical tolerances; reuse existing verified ports and tests where applicable. For native APIs, verify platform integration contracts; for formulas, use independently calculated expected values. Full paper dataset reruns, reproduction of published scores, and isolated algorithm ranking are not required. Document any intentional adaptation and unverifiable reference behavior; do not claim paper reproduction or domain-specific accuracy from code parity.
4. Implement canonical lane and arbitration contract, with regression tests for timestamps, gaps, late batches, handover, pauses, restarts, missing sensors, cycling, and client/worker parity. Keep legacy path until integration is verified.
5. System Benchmark (formerly Benchmark 1B): independent end-to-end replay on held-out fixtures; compare GPS-only, pedometer-only (walking/running), adaptive and existing production baseline where possible. Report distance error, coverage, classification F1/confusion, switch latency, stationary false distance, duplicate intervals and consistency. No forced superiority.
6. Field evaluation: measuring wheel for distance, manual steps, independently labelled indoor/outdoor transitions, open sky/urban/indoor, both transition directions, weak outdoor GPS and stillness. Report MAPE for nonzero reference, MAE/bias, per-mode results, missing coverage and limitations; stationary absolute false distance. Separate predeclared target from observed result. Repeat trials, record devices and settings.
7. Run Flutter/native/backend regression and sync/recovery tests. No main merge or deployment until reviewed and authorized.

## Deferred
Complex map matching, custom step detectors, additional ML, and per-WP optimization unless necessary to resolve a demonstrated failure. This plan does not assert that Kalman or any alternative is superior on Aetron.

## Selection and implementation direction (2026-12-05)
Owner direction: prioritize appropriate methods with a clear paper, comparative evaluation and accessible reference implementation; port and verify code, integrate once, then run the existing independent System Benchmark. No full paper reproduction. Standard formulas and platform API contracts need not have comparative papers. No mandatory superiority over every comparator.
- One Euro reference (now selected under the latest directive): https://github.com/casiez/OneEuroFilter includes groundTruth.csv for port verification. Pin exact code and license before reuse; audit existing ekf port before writing another. Published jitter/lag comparisons are not GPS accuracy evidence. Validate actual W/R/C applicability on System Benchmark.
- IODetector reference: https://doi.org/10.1145/2426656.2426668 ; https://github.com/zhoupf/IODetector . Android light/cellular/magnetic channels are not universally available on iOS; do not claim faithful cross-platform port with missing inputs. Retain rule-based classification focus and explicitly document adaptations.
- Smartphone distance-specific comparison: https://doi.org/10.3390/s24082632 (walking 6MWT, measuring wheel, Alpha-Beta/Kalman variants). Not evidence for running or cycling.
- Reuse audited ekf Haversine, native sensor/counter contracts, Pratama Eq.3 walking candidate, native distance, exclusive source ownership and MET formula; inspect actual dependencies before cherry-picking. Prefer native steps for both walking and running. Android running distance remains unresolved; no fabricated stride coefficients. Preserve unavailable coverage and exclude pedestrian distance for cycling.
- Reuse existing independent System Benchmark protocol/fixtures; preserve held-out data and do not tune to pass its results. Compare complete systems, including GPS-only and pedometer-only where applicable, rather than reranking every isolated algorithm. Report failures and limitations, no forced pass.
Execution blocker this session: local coding tunnel unavailable (NOT_FOUND, client disconnected). No runtime changes or benchmark execution claimed.

## Historical owner decision — Kalman GPS filtering (SUPERSEDED by latest directive)
Kalman Filter is selected as the GPS filtering family for the new runtime, replacing the original pre-thesis confidence-based blending. One Euro is optional comparator only; do not cascade both. Prefer one causal linear 2D position/velocity model for W/R/C, with exact reference implementation, license, state, Q/R/P0, initialization, sensor accuracy semantics, irregular timestamp and gap handling audited before final selection. Inspect previous ekf implementations/tests for reusable code without carrying unsupported tuning. Caramaschi et al. (2024), https://doi.org/10.3390/s24082632, compares Kalman variants in outdoor smartphone walking; running/cycling transfer and code availability remain to be verified. Calibrate only on independent development traces using predeclared metrics (distance MAE/MAPE, bias, stationary drift, corner behavior, coverage); preserve held-out System Benchmark and field tests. Compare validated raw GNSS and pre-thesis configuration with the chosen Kalman configuration, keeping other components constant for attribution; report adverse results and avoid claiming general superiority. No runtime implementation or parameter freeze in this documentation change.

## Mandatory original-author baseline and parameter provenance
Owner requirement: avoid repeating November's independently hand-tuned Kalman parameters. Before selecting a concrete Kalman variant, inspect the original application paper and author implementation/supplement, pin revision/license and exact locations for F/H/Q/R/P0, state, initialization, time-step handling and all thresholds. Prefer a reference with complete runnable code and configuration or an unambiguous published specification. If a parameter or input is missing, disclose it and either select another complete reference or explicitly seek owner approval for a documented adaptation; never attribute invented defaults to the authors. Keep Original Kalman (reference configuration) separate from Calibrated Kalman (Aetron development-data calibration). Record parameter-by-parameter before/after, provenance, optimization objective, dataset split, and verification tests. Compare on untouched System Benchmark with other pipeline components held constant. No paper reproduction required. Do not import historical November or ekf tuning as author defaults. This is a selection requirement, not a claim that a complete reference has been found.

## Historical scope lock — unchanged original Kalman configuration (SUPERSEDED)
Supersedes earlier proposed Kalman calibration for this iteration. Select a concrete author reference only after verifying complete original model/configuration and compatible input; port faithfully and verify implementation. Keep author Q/R/P0 and their original computation rules unchanged (including dynamic measurement covariance if specified). No Aetron-specific Kalman parameter tuning or invented defaults; concentrate development on validation, indoor distance, environment classification and exclusive source switching. System Benchmark evaluates the integrated result without forcing a pass. If the original reference is incomplete or incompatible, disclose the blocker and select a different complete reference rather than silently adapting it. Caramaschi 2024 describes walking-only evaluation and 1 Hz resampling; the linked repository is explicitly published for classification models, not established as the original Kalman implementation. It is a candidate source, not a verified runnable Kalman baseline. No runtime changes or benchmark results claimed.

## Dataset-first evaluation preparation
Use [SYSTEM_DATASET_PREPARATION.json](SYSTEM_DATASET_PREPARATION.json) as the inventory of historical scoped evidence and prioritized new/gap candidates. Reuse existing integrated replay tooling from ekf; prepare adapters only for real observed channels and valid ground truth. Prioritize Environment Classification, Running distance, indoor native distance and timestamped source-switch transitions. Catalogue readiness is not local payload readiness or held-out approval. Report per-dataset metrics, comparable macro averages, worst-case datasets and coverage, with development/exposure separate from independent test results. No local data provisioning or scoring was performed in this session because the development tunnel is unavailable.

## Binding owner update — calibration and One Euro fallback (2026-12-05)

This section overrides earlier requirements to keep every original parameter
unchanged, restrict One Euro to a comparator, or block the whole system on a
missing Kalman/EKF/AEKF configuration. Preserve the concurrently published
Tracelet software baseline `f413da4` and its existing selector; it has a complete
configuration but no demonstrated fitness-specific paper validation. Do not
repeat the source search. Add the calibrated alternative from Casiez, Roussel & Vogel (2012), DOI
[10.1145/2207676.2208639](https://doi.org/10.1145/2207676.2208639), official
[OneEuroFilter source](https://github.com/casiez/OneEuroFilter), pinned at
`3e2b68b692be3465444057698819ac258ddcdc71` (Python BSD-3-Clause).

Preserve the mathematical structure. Verify the existing ekf default comparator
before extending it to variable `min_cutoff`, `beta`, `d_cutoff`. Author defaults
are a separately reported baseline; GPS coordinates/units and Aetron calibration
are adaptations. Calibration may change scientifically motivated parameters
throughout the system, particularly filtering and rule-based classification,
using labeled **development** data. Keep baseline, bounds, grouped splits,
search method, dataset-wise outcomes and sensitivity in the
[calibration protocol](ADAPTIVE_CALIBRATION_PROTOCOL.md).

Prefer one common W/R/C configuration. Activity-specific variants require
measured evidence. Do not fabricate absent reference distance, position, corner,
stationary, latency or native-counter labels. GPS weakness alone cannot imply
Indoor. Report classification Accuracy, Macro F1 and per-class precision/recall,
including abstention coverage; measure physical transition latency only from
appropriate timed truth. Preserve a more suitable baseline when search does
not improve the measured trade-offs across multiple development datasets.

Prioritize classifier → source FSM → canonical client/persistence/worker
integration. No Benchmark 1A or full original-paper reproduction. After the
complete core and parameters are frozen, run the independent multi-dataset
System Benchmark, report compatible per-dataset/macro metrics, then Field
Evaluation. Exposed development data remain exposed; test-driven retuning
invalidates an independence claim. No production merge/deployment is authorized.

## Implemented development candidate — 2026-12-05

The latest calibration directive takes precedence over every historical absolute parameter lock above. Tracelet remains a verified software comparator; its missing application-specific scientific comparison means it does not satisfy the original complete selection requirement. Use official One Euro equations with one common development configuration: min_cutoff=0.25 Hz, beta=0, d_cutoff=1 Hz; retain original 1/0/1 baseline. Selection uses the registered 90-configuration grouped multi-dataset development grid, not independent test outcomes. Full receipts, sensitivity and negative positional/lag findings are in [GPS calibration](ADAPTIVE_GPS_CALIBRATION.md).

The implemented tri-state classifier keeps unavailable/uncalibrated channels Uncertain. The 480-point absolute-magnitude alternative transferred poorly and is [not adopted](ADAPTIVE_ENVIRONMENT_CALIBRATION.md). Native capture spans and exclusive interval custody now supply the [canonical result contract](ADAPTIVE_CANONICAL_CONTRACT.md), with code verification through actual Record, Isar serialization and worker JSON. No Benchmark 1A, complete paper rerun, protected final-test fitting or production deployment is authorized by these development checkpoints. Whole-core freeze, independently owned multi-dataset evaluation and physical Field Evaluation remain separate outstanding gates.
