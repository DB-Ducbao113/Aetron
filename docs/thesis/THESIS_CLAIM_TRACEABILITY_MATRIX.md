# Thesis claim traceability — final authoring

Current evidence context: [snapshot](review/quality_aware_snapshot.json), runtime **3cbc33331e02c2c84625c2c75f2353250857e62f**, evidence publication **6995939ec06e9c94e421622305ccdca07237733c**. All research artifact paths below resolve at that immutable publication unless a different commit is stated. Historical [source](review/source_snapshot.json) and [benchmark](review/benchmark_snapshot.json) snapshots retain their original identities. Local authoring commits and later research source are not evaluated runtimes.

| Claim / requirement | Manuscript location | Exact source / endpoint boundary |
|---|---|---|
| Title, five English chapters, integrated application contribution | Cover, Abstract, Ch1, Ch5 | Owner's final directive and two explicit Gate0 answers; existing institutional metadata preserved |
| DSRM/FEDS | Ch1, Ch4, figure3 | Peffers DOI10.2753/MIS0742-1222240302; Hevner10.2307/25148625; Venable10.1057/ejis.2014.36 (2016issue/2014online) |
| Inherited methods vs Aetron adaptations | Ch2 synthesis/selection; Ch3 equations; AppC–D | Original cited papers + frozen Dart/native source + FINAL_CONFIGURATION_REGISTRY_20261206.json; no algorithm invention claim |
| Activity/environment/source separation, GPS priority, outdoor pedestrian fallback, GPS-only Cycling | Ch3, figures1–2 | frozen adaptive_source_arbiter.dart, adaptive_distance_ledger.dart, workout_tracking_engine.dart, Record motion accounting |
| Walking/IIR/Haversine equations and engineering constants | Ch3; AppC | frozen adaptive/selected_outdoor_filters.dart, gps_smoothing_service.dart, workout_tracking_engine.dart; source hash roster363files |
| Native observations, supported fallback and optional personal profile | Ch2–3; AppC–D | native_step_sensor_adapter.dart, Android StepSensorHandler.kt, iOS AetronStepSensorPlugin.swift, research_*_step_length.dart; no personal physical profile installed |
| Temporal rules/feature/threshold provenance | Ch3; Ch4 formative | adaptive_temporal_default_development_20261205.json; temporal_environment_classifier.dart; ADVIO FIT/development-validation exposure retained |
| Lifecycle, finalization, local Isar, worker consistency | Ch3; Ch4software | frozen Record/finalizer and backend adaptive_canonical_contract.ts; host fixtures establish contracts only, not physical/cloud efficacy |
| Walking sensitivity,480config historical environment,84trial/28person Running model | Ch4formative; AppG | selected_walking_formative_20261205.json; adaptive_environment_development_20261205.json; wp11_results_20261201.json; original component grouping/reference coupling retained |
| D1/H1 selected,H2 rejected | Ch4formative; AppC | ITERATIVE_REFINEMENT_LOG_20261206.md; bounded_admission_refinement_20261206.json; fixed partitions/input support; no authoring-stage tuning |
| Final distance, bias, adverse undercounts and source counts | Ch4current_distance_results; Ch5 | quality_aware_frozen_comparison_20261206.json candidate + sealed final run; CaramaschiMAPE20.8244332%,MAE87.1016882m; TUW2.2206643%,Cycling12.4982588%; acceptance53933/rejection5687; unsupported spans retained |
| Q1/Q2Walking error7.1672/34.4817% | Ch4quality_aware_results | quality_aware_final_20261206.json; categories fixed from inputs; paper169/14 vsrelease203/19 not matched cohort |
| 914views/6398attempts/1328evaluated/5070unsupported/0executionfailures | Ch4system | final sealedrun;914operational coverageunits included, no independent trial or accuracy denominator implied |
| 222terminal outputs vs220credited-support outputs | Ch4system | quality_aware_reporting_scope_20261206.json; physical distance-time coverage NOT_SUPPORTED |
| Classifier group means/confusion/conditional accuracy and abstention | Ch4environment_results/confusion_results; Ch5 | finalrun recomputed, quality_aware_final_20261206.json; group and pooled summaries kept separate; CIOD/HAR100%Uncertain,MacroF1zero retained |
| FitRec203461quality rejections/432prefixrecords | Ch4diagnosis/system | review/fitrec_input_audit.json + finalrun; raw speed key is not authenticated speed/reference; no missing accuracy imputation |
| Nantes2co-timedgains2.13295555m/24sourcechanges,292intervals | Ch4diagnosis/system | finalrun distance-accountingdiagnostics; historical2.1321646359m audit remains separately attributed; no independent crossing truth |
| Current58393checkedintervals,230known/684unknownrecordings,0confirmedduplicatemetres | Ch4system; Ch5 | sealed finalrun; unknown custody is not zero; historical58390 belongs to9c only |
| Matched Walking11.531127→11.522549%,0.0085785pp gain | Ch4current_comparison_results; Ch5 | quality_aware_frozen_comparison_20261206.json,9c→3cbc same1.2.0scorer; one exposed recording changes |
| Historical preceding-Full-Thesis/PRE comparisons | Ch4comparison; AppJ | original 74→9c pair and v1.1.0 PREproxy52b774a8 separately pinned; no direct final-PRE superiority |
| Final software counts, skips and historical failures | Ch4software; AppH | SOFTWARE_VERIFICATION_QUALITY_AWARE_20261206.md + quality_aware_refinement_verification_20261206.json; suites overlap; author receipts not rerun by typesetting |
| Builds/signing limits | Ch4software | QUALITY_AWARE_FIELD_BUILD_RECEIPT_20261206.json; Android/unsignediOS compile; no installation; iOSsigning blocked at recorded checkpoint |
| FR01–24software,FR25–32NOT_TESTED | Ch4software/field; tenfieldtables | functional_requirement_coverage_20261206.json; requirement counts never tracking accuracy |
| Field references/metrics/protocol | Ch4field; AppF | ADAPTIVE_FIELD_EVALUATION.md + INTERLIVE10.1136/bjsports-2020-103147; all physical results absent; membership/repetitions must be fixed beforecollection |
| Later code is outside evaluated scope | Ch1,Ch3,Ch5,AppI–J | 8a22c0f7 GPSdefaults and1a310ffc subscriptionstartupfix cited at original sources; no finalbenchmark attributed to them |
| Strict evidence/build checks | AppH–I; validation report | check_evidence.py materializes699snapshot, verifieshashes,seals,scorer and9numerictables; validate_document.py checks source/build; independent audit kept under taskfolder |

Original source links and DOI metadata are in references.bib. Numerical tables are checked against recomputed original archives, including the historical tables; the frozen scorer is unchanged. Physical result source: **none**. Later physical data must supply trial/build/reference provenance before any table is populated.
