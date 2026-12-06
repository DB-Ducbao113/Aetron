# Current research overview

**Official thesis: A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**

Research authority: [entrypoint](README.md). Consolidation base: `19b1693e4a12f73963511178a01da72e9276848e`. Selected runtime: `3cbc33331e02c2c84625c2c75f2353250857e62f`; frozen source fingerprint: `13d420957df637a8f51167e560721b11d42b9a81174d942309f5a1023b98241b`. The [freeze](FINAL_ENGINE_FREEZE.json) and [configuration](FINAL_CONFIGURATION_REGISTRY_20261206.json) remain unchanged. The Development Baseline is `9c7800d2e77475b801787752f089a97a8a2af6f7`.

## Problem, objectives and questions

Smartphone GPS quality varies, indoor reception can fail, native sensor reports arrive asynchronously, and displayed routes can differ from credited movement. A practical application must expose missing support, avoid double-counting distance and retain consistent live and saved workouts. The contribution is the literature-informed design, implementation, integration and evaluation of that application.

Objectives: provide activity-specific GPS processing; classify Indoor/Outdoor/Uncertain with explicit support; combine suitable GPS and native pedestrian fallback through one source policy; preserve exclusive distance ownership and canonical metrics; document adaptations and refine through bounded formative work; characterize compatible public recordings; and assess actual Android/iOS application performance with independent field references. All 32 requirements remain in the [unchanged matrix](FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md).

The research questions match manuscript Chapter 1:

1. How accurately and with what decision coverage can available sensors support rule-based Indoor, Outdoor and Uncertain classification?
2. How can one adaptive arbiter select GPS, supported Pedometer Fallback or Unavailable as observation quality changes, including outdoors?
3. How can the application maintain exclusive distance ownership and canonical metric consistency through source transitions, delayed reports, gaps and lifecycle changes?
4. What errors, coverage limits and unresolved failures remain on compatible activity, environment, switching and fallback endpoints?
5. How effectively does the frozen unified application operate in independently referenced Android/iOS field trials?

RQ1–RQ4 have scoped supporting computational/software evidence and unresolved empirical limitations. RQ5 remains unanswered by physical evidence. [Scope](THESIS_SCOPE.md) separates application features from scientifically evaluated endpoints.

## Methodology and development

DSRM organizes problem identification, objectives, design/development, demonstration, evaluation and communication. FEDS distinguishes formative versus summative purpose and artificial versus naturalistic setting. These are applied to a practical application artifact, without requiring invention of a novel filter. Sources: Peffers et al., DOI `10.2753/MIS0742-1222240302`; Hevner et al., `10.2307/25148625`; Venable et al., `10.1057/ejis.2014.36`, as cited and discussed in the [manuscript bibliography](../thesis/references.bib) and [methodology account](AETRON_FINAL_RESEARCH_REPORT.md#2-research-methodology-dsrm-and-feds).

Iterative Development and Formative Evaluation diagnose defects, compare bounded parameter/policy variants and retain negative findings. Existing sensitivity work retained the original Walking configuration after regressions. The latest bounded iteration accepted D1 startup sensor validation and H1 precision-supported short Walking turns; H2 removal of the heading rule was rejected. These refinements were already completed before this consolidation. The frozen System Benchmark has a summative purpose for that configuration in an artificial setting, using **exposed development data**. It does not become independent validation because the runtime is frozen. Optional calibration/pilot field sessions are formative/naturalistic; new separate final sessions are summative/naturalistic. [Refinement log](ITERATIVE_REFINEMENT_LOG_20261206.md), [dispositions](consolidation/SCIENTIFIC_DISPOSITIONS.md).

Conditional Algorithm Reselection remains component-specific: investigate defects, integration, parameters and dataset compatibility; exhaust bounded refinement; establish an intrinsic justified requirement failure; obtain owner approval before replacing the affected method. This documentation checkpoint changes no algorithm or parameter.

## Final architecture and selected methods

One **Unified Workout Engine** separates activity, environment and distance source. Walking/Running use selected GPS processing, native pedometer fallback, a joint rule classifier, `AdaptiveSourceArbiter` and `AdaptiveDistanceLedger`. Cycling remains outdoor/GPS-only. Environment is advisory: strong GPS can remain usable indoors; a GPS outage outdoors can require fallback; unsupported fallback yields Unavailable. Route geometry does not create another distance contribution.

```mermaid
flowchart TD
  G[Native GPS observations] --> V[Acquisition and safe admission]
  V --> P[Walking Kalman / Running IIR / Cycling GPS quality subset]
  N[Native pedestrian counter and optional iOS metres] --> F[Supported activity fallback]
  E[Fresh GPS quality and temporal magnetic evidence; optional light] --> C[Indoor / Outdoor / Uncertain rules]
  P --> A[Shared pedestrian source arbiter; Cycling GPS-only]
  F --> A
  C --> A
  A --> L[Exclusive captured-interval ledger]
  L --> R[Live state and canonical finalization]
  R --> S[Local persistence; remote save and worker reconciliation]
  V --> M[Observed route geometry]
```

Selected methods: Caramaschi position/velocity Kalman adaptation for Walking; Biernacki-inspired two-stage speed IIR for Running; Lißner–Huber causal quality subset plus Haversine for Cycling; actual Apple/Android native steps; valid captured iOS metres or supported activity step estimates; IODetector/SUNS-inspired joint temporal rules; and Aetron engineering arbitration/exclusive accounting. The [single algorithm table](ALGORITHM_AND_CODE_MAP.md) gives formulas, exact code, rationale, provenance and limitations. Published, engineering-adapted, development-calibrated, inherited and unsupported/pending parameters are distinguished in the unchanged structured registry.

## Evaluation and current numerical status

The Quality-Aware System Benchmark retains six groups: B01 GPS Tracking; B02 Native Pedometer Fallback; B03 Environment Classification; B04 Adaptive Source Switching; B05 Integrated Workout Tracking; B06 System Reliability. Quality is endpoint-specific and input/reference-defined: Q1 complete required inputs; Q2 present but degraded; Q3 missing required measurement channels; Q4 absent/incompatible independent accuracy reference, taking precedence for accuracy. Candidate error never sets quality. No unfavorable recording is removed. [Protocol](QUALITY_AWARE_SYSTEM_BENCHMARK_PROTOCOL.md), [fixed compatibility registry](DATASET_COMPATIBILITY_AND_QUALITY_REGISTRY.md).

| Endpoint | Current result | Interpretation |
|---|---:|---|
| Walking equal-dataset distance MAPE | 11.522549% | Baseline 11.531127%; gain 0.0085785 percentage points, localized to one exposed recording |
| Caramaschi distance MAPE | 20.8244332% | Q1 7.1672%; Q2 34.4817%, severe undercount remains |
| TU Wien Walking distance MAPE | 2.2207% | 10 recording views grouped into 5 physical groups |
| TU Wien Cycling distance MAPE | 12.4983% | 14 correlated views grouped into 4 rides; unchanged |
| Oxford scoped count MAPE | 0.9702% | Hardware/reference-device endpoint; no manual/native-API validation |
| Environment dataset-balanced group macro-F1 | 0.336930 | Group Uncertain 70.2679%; pooled Uncertain 99.8566% |
| Hervanta stationary false GPS distance | 2.4645 m | Mean over retained stationary windows; unchanged |
| Functional requirements | 24/32 software-verified (75%) | Traceability coverage; **not tracking accuracy** |
| Physical Field Evaluation | NOT_TESTED | FR-25–FR-32 remain unperformed |

Original execution custody: 914 source views in 12 groups, 6,398 historical module attempts, 1,328 EVALUATED and 5,070 NOT_SUPPORTED, zero engine failures/unavailable outputs. These are not primary system-performance denominators. Full MAE/RMSE/bias/distributions and endpoint-specific coverage are in [results](../defense/RESULTS_SUMMARY.md) and the unchanged machine reports. The older checkpoint74 → Development Baseline Walking regression, 9.5294% → 11.5311%, is retained; the latest small improvement does not erase it.

Recorded software evidence includes 1,129 standard Flutter passes, six existing skips, zero failures; 201 Deno passes; 122 System Benchmark Python, 33 adaptive Python and 35 application-evaluator passes, plus overlapping focused/Record checks. These are **previous recorded results**, not new executions by this consolidation. [Receipt-backed report](SOFTWARE_VERIFICATION_QUALITY_AWARE_20261206.md). New reruns are separately recorded in [consolidation verification](consolidation/FINAL_VERIFICATION_REPORT.md). Existing all-tag missing-fixture failures are not relabeled green.

## Limitations and remaining work

Public recordings are exposed, correlated and channel/reference-limited. The public Dart domain bridge omits Record's streaming preprocessor, so bridge error is not whole-app accuracy. Original Caramaschi full initialization and Biernacki coefficients were not established; causal adaptations are explicit. Running fallback coefficients are development-fitted with limited population/placement transfer. Rule thresholds have venue-development exposure, substantial abstention and false Indoor errors. No universal accuracy target is justified; target attainment remains NOT_DECLARED. Unsupported accuracy stays NOT_SUPPORTED rather than zero.

Independent Running speed/distance, native fallback metres/manual footfalls, timed physical transitions, mixed-route accuracy and real device background/synchronization still need evidence. Physical Android/iOS evaluation remains NOT_TESTED; prepared unsigned iOS output does not resolve missing account/provisioning. No clinical, physiological-energy, global-optimality, commercial-superiority or production-readiness conclusion follows. Use the [field checklist](../defense/PHYSICAL_FIELD_EVALUATION_CHECKLIST.md); freeze build/configuration and separate calibration from final evaluation. Reproducibility and immutable origins are in the [archive manifest](consolidation/ARCHIVAL_MANIFEST.md).
