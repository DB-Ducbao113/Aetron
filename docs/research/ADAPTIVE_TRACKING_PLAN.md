# Adaptive tracking research plan

Status: proposed architecture; no runtime change or benchmark claim. Base: main 067b3591c2ba913d47c8323c65f6f50d8afa42c4. Preserve ekf as research archive.

## Scope
Primary thesis contribution: deterministic rule-based environment classification and source arbitration for smartphone-only fitness tracking. Keep existing UI, persistence, sync, authentication and historical workouts. Outdoor walking/running/cycling; indoor walking/running; indoor cycling distance unavailable without a suitable sensor. Do not conflate weak GPS with indoor environment.

## Target pipeline
Native sensor acquisition -> input validation -> parallel GPS and motion lanes -> environment classification and source arbitration -> canonical interval ledger -> workout metrics -> UI/Isar/Supabase.
GPS lane: validation, candidate One Euro filter in metric coordinates using sensor timestamps, explicit Haversine. Compare against existing GPS implementation and unfiltered validated fixes before adoption. Use a single accepted route geometry for distance and display, with gaps explicitly represented; never add a second independent distance calculation.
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
Complex map matching, custom step detectors, additional ML, and per-WP optimization unless necessary to resolve a demonstrated failure. This plan does not assert that One Euro or any candidate is superior on Aetron.

## Selection and implementation direction (2026-12-05)
Owner direction: prioritize appropriate methods with a clear paper, comparative evaluation and accessible reference implementation; port and verify code, integrate once, then run the existing independent System Benchmark. No full paper reproduction. Standard formulas and platform API contracts need not have comparative papers. No mandatory superiority over every comparator.
- One Euro candidate: https://github.com/casiez/OneEuroFilter includes groundTruth.csv for port verification. Pin exact code and license before reuse; audit existing ekf port before writing another. Published jitter/lag comparisons are not GPS accuracy evidence. Validate actual W/R/C applicability on System Benchmark.
- IODetector reference: https://doi.org/10.1145/2426656.2426668 ; https://github.com/zhoupf/IODetector . Android light/cellular/magnetic channels are not universally available on iOS; do not claim faithful cross-platform port with missing inputs. Retain rule-based classification focus and explicitly document adaptations.
- Smartphone distance-specific comparison: https://doi.org/10.3390/s24082632 (walking 6MWT, measuring wheel, Alpha-Beta/Kalman variants). Not evidence for running or cycling.
- Reuse audited ekf Haversine, native sensor/counter contracts, Pratama Eq.3 walking candidate, native distance, exclusive source ownership and MET formula; inspect actual dependencies before cherry-picking. Prefer native steps for both walking and running. Android running distance remains unresolved; no fabricated stride coefficients. Preserve unavailable coverage and exclude pedestrian distance for cycling.
- Reuse existing independent System Benchmark protocol/fixtures; preserve held-out data and do not tune to pass its results. Compare complete systems, including GPS-only and pedometer-only where applicable, rather than reranking every isolated algorithm. Report failures and limitations, no forced pass.
Execution blocker this session: local coding tunnel unavailable (NOT_FOUND, client disconnected). No runtime changes or benchmark execution claimed.
