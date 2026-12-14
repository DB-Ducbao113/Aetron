# Research summary for the thesis defense

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**

Aetron addresses inconsistent smartphone observation quality across outdoor and indoor activity. GPS may degrade, native reports may arrive late, and a route preview must not create extra distance. The research artifact is a practical application that integrates established methods and preserves consistent workout metrics from acquisition to saved results.

The objectives are activity-specific Walking/Running/Cycling processing, explicit environment uncertainty, supported native pedestrian fallback, adaptive source switching, exclusive interval ownership, reproducible evaluation and independent Android/iOS field assessment. The contribution is the application's design, integration, documented causal adaptations and evidence-grounded evaluation. It is not a claim of a new optimal filter or clinical measurement validity.

DSRM connects problem, objectives, design/development, demonstration, evaluation and communication. FEDS separates formative/summative purpose from artificial/naturalistic setting. Iterative formative development retains defects, regressions and rejected candidates. The frozen System Benchmark supports empirical characterization on exposed public data; new independent physical sessions remain the primary naturalistic summative assessment. [Methodology and questions](../thesis/chapters/ch1_introduction.tex).

One Unified Workout Engine uses activity-specific GPS processing, actual native steps/metres when supported, joint rule-based environment classification, one pedestrian source arbiter and an exclusive distance ledger. Cycling is GPS-only. Activity, environment and selected distance source are separate concepts. [Scope](../thesis/AUTHORING_BRIEF.md), [algorithm table](../thesis/appendices/appC_parameters.tex), [code walkthrough](CODE_WALKTHROUGH.md).

The evidence publication is `6995939ec06e9c94e421622305ccdca07237733c`; evaluated runtime is `3cbc33331e02c2c84625c2c75f2353250857e62f`. Current supported results include Walking equal-dataset MAPE 11.522549%, Cycling MAPE 12.4983%, and environment dataset-balanced group macro-F1 0.336930 with 70.2679% group Uncertain. The latest Walking benefit is only 0.0085785 percentage points and localized to one exposed recording. Earlier regressions and poor strata remain visible. [Results with denominators](RESULTS_SUMMARY.md).

The application has 24/32 software-verified requirements (75% traceability coverage), not 75% tracking accuracy. Eight physical application requirements remain NOT_TESTED. Independent Running/fallback/mixed-route accuracy and physical transition timing are unsupported by the present public corpus. No physical results are fabricated. The manuscript and computational work provide a reviewable checkpoint; final physical efficacy and production acceptance remain open. [Field checklist](PHYSICAL_FIELD_EVALUATION_CHECKLIST.md).

The authoring scope is frozen3cbc3333. LaterP01/P02/AEKF defaults at8a22c0f7 and subscriptionstartupfix1a310ffc are outside this benchmark. The official five-chapter [thesis](../thesis/main.tex) reserves ten field tables forFR25–32. No further algorithm optimization is part of final authoring.
