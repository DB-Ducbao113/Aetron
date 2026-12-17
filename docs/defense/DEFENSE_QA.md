# Evidence-grounded defense questions and answers

Use [the current overview](../thesis/chapters/ch1_introduction.tex), [selected method table](../thesis/chapters/ch2_literature_review.tex) and [results](RESULTS_SUMMARY.md) as the authoritative companions. The selected runtime is `3cbc33331e02c2c84625c2c75f2353250857e62f`; physical outcomes remain NOT_TESTED.

## Why DSRM and FEDS?

The artifact is a useful mobile application whose design and evaluation must be explained together. DSRM organizes the problem, objectives, development, demonstration, evaluation and communication. FEDS makes the purpose and setting of each evaluation explicit: formative artificial development, frozen artificial supporting benchmark, and separate naturalistic physical assessment. This avoids treating software tests as real-world accuracy. Sources and episode mapping are in [methodology](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/AETRON_FINAL_RESEARCH_REPORT.md#2-research-methodology-dsrm-and-feds) and the thesis bibliography.

## Why these algorithms?

They provide understandable mechanisms matched to available inputs: Walking position uncertainty, Running observed-speed smoothing, causal bicycle GPS quality filtering, platform-native steps, supported stride estimates and corroborated environment rules. Their literature supports mechanisms, not automatic transfer of paper scores. Published parameters, causal engineering adaptations and development fits are separately declared. [Algorithm table](../thesis/chapters/ch2_literature_review.tex).

## Why not other algorithms?

The current selection follows the documented scoped development decisions. Historical AEKF/One Euro, custom step detectors and neural/HMM experiments are retained as comparison evidence, not active metric authority. H2 removal of the Walking heading rule was rejected for validation/stationary regressions; other sensitivity candidates also retained negative results. The evidence does not prove every alternative inferior. [Disposition ledger](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/ITERATIVE_REFINEMENT_LOG_20261206.md).

## Why Polyline6 instead of Polyline4 or Polyline5 for the route cache?

Separate current cache evidence (2026-12-14), outside the frozen measurement benchmark above: Polyline4 saved the most bytes in the tested set but collapsed 2,052 of 5,696 originally distinct adjacent pairs (36.025%) and inflated aggregate decoded geometric length by 9.909%. Polyline5 cost only 476 bytes more and reduced collapse to 58 pairs and length change to +0.327%. Polyline6 cost 8,687 bytes more than Polyline4 across 6,113 points, still reduced compact JSON size by 92.171%, collapsed no distinct adjacent pairs, and changed aggregate geometric length by +0.002%. This supports the existing choice for detailed route display, not an unconditional optimum or proof of the original selection rationale. Raw GPS and canonical workout distance are unaffected by this cache codec. [Mechanism, evidence and limitations](ROUTE_COMPRESSION_DECISION_20261214.md).

## What is the research contribution?

The contribution is the literature-informed application design, implementation and integration: one activity-aware engine, explicit uncertainty, adaptive supported sources, exclusive interval ownership, canonical saved results, parameter provenance and reproducible quality-aware evaluation. Established algorithms are components. A novel GPS filter, medical validation and global commercial superiority are not claimed. [Scope](../thesis/AUTHORING_BRIEF.md).

## Why combine GPS and pedometer?

GPS provides outdoor observations; native pedestrian measurements can support intervals with unsuitable GPS. A fallback requires valid captured native metres or native increments with a supported scale. Steps alone do not guarantee metres. The ledger assigns one source per captured interval so both cannot be added to the same interval. Physical fallback accuracy remains untested. [Code and native authority](CODE_WALKTHROUGH.md).

## How does environment classification influence switching?

It changes the quality condition for GPS, rather than creating movement. Indoor requires the existing strong-fix gates (18 m Walking, 16 m Running); strong valid GPS can still be used. Outdoor and Uncertain can use suitable fresh GPS. Weak outdoor GPS may use supported fallback without an Indoor label. After GPS support is lost, two new admitted captures reestablish it. Missing both sources yields Unavailable. Cycling bypasses pedestrian switching. [Shared arbiter](https://github.com/DB-Ducbao113/Aetron/blob/3cbc33331e02c2c84625c2c75f2353250857e62f/lib/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart).

## Why do some datasets produce poor results?

There are real algorithm/admission limitations as well as incomplete channels, gaps, mismatched references and development exposure. Caramaschi Q2 MAPE remains 34.4817%, versus Q1 7.1672%; severe undercount persists. CIOD/HAR lack the joint temporal/quality evidence and yield complete abstention. Difficult records remain in the corpus. Quality categories are fixed from inputs/references before candidate scoring, so they explain scope without excluding bad outcomes. [Full distributions](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/QUALITY_AWARE_FROZEN_ENDPOINT_TABLES_20261206.md).

## Why is Field Evaluation necessary?

Public-domain replay omits actual phone sensor APIs and Record's streaming preprocessor; it cannot establish phone-placement transfer, native counts/metres, real doorway timing, background continuity or live synchronization. New independent wheel/footfall/crossing references are required on Android and iOS. Calibration or tuning sessions must be separated from final evaluation. All physical results remain NOT_TESTED. [Checklist](PHYSICAL_FIELD_EVALUATION_CHECKLIST.md).

## What does 24/32 requirement verification mean?

Twenty-four named requirements have scoped software evidence; eight physical application requirements FR-25–FR-32 have no completed measurements. The denominator remains 32. The resulting 75% describes requirement verification coverage and is never an accuracy percentage. [All requirement IDs and evidence](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md).

## What is the difference between software verification and measurement accuracy?

Verification can establish that a credited interval has one owner, sums stay finite, pause gaps are not credited and final/worker totals agree. Accuracy asks how close the output is to independent measured truth. A consistently saved wrong estimate can pass software contracts while having high distance error. Execution coverage and classifier decision coverage are also distinct from accuracy. [Results interpretation](RESULTS_SUMMARY.md).

## How are parameters selected and refined?

Published Walking Q/H and Pratama coefficients retain their cited provenance. Initialization/projection, Running Butterworth coefficients, freshness/hysteresis and admission rules are engineering adaptations. Environment thresholds and Running RBDS stride coefficients are exposed development fits. The latter uses 84 trials/28 people, not native-phone validation. Bounded formative candidates are compared with fixed inputs and negative guards, then frozen before replay. This cleanup performs no tuning. [Frozen registry](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/FINAL_CONFIGURATION_REGISTRY_20261206.json), [refinement log](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/ITERATIVE_REFINEMENT_LOG_20261206.md).

## Does later application source use the same evaluated defaults?

No. This defense describes runtime3cbc3333 under its final freeze. Later research source8a22c0f7 changes defaults to P01/P02 bearing and AEKF; the subscription startup fix1a310ffc also postdates the benchmark. The thesis does not score those changes or attribute older results to them. Algorithm research and optimization are closed for this authoring stage. See [runtime identities](../thesis/appendices/appI_reproducibility.tex).

## What are the actual research limitations?

Exposed/correlated public recordings, missing independent Running/fallback/mixed-route references, substantial classifier abstention and false labels, severe degraded Walking errors, paper-to-causal adaptations, limited development population and absent physical phone evidence. Original Caramaschi full initialization/executable equivalence and original Biernacki coefficients were not established. The domain bridge differs from the full Record path. No universal accuracy threshold, population/medical/physiological-energy claim or production acceptance is established. [Limitations](../thesis/chapters/ch1_introduction.tex).

## Did the latest change solve tracking accuracy?

No. H1 changes one exposed recording and improves equal-dataset Walking MAPE by only 0.0085785 percentage points. Cycling, environment, Oxford count and stationary aggregate endpoints are unchanged. The older checkpoint74-to-baseline Walking regression, 9.5294% to 11.5311%, remains part of the result. Claims are limited to the recorded scope. [Final frozen report](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/FINAL_SYSTEM_BENCHMARK_QUALITY_AWARE_20261206.md).
