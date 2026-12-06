# Final Quality-Aware AETRON System Benchmark

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**. DSRM + FEDS; exposed supporting evaluation. Physical Android/iOS Field Evaluation remains **NOT_TESTED**.

The selected runtime is `3cbc33331e02c2c84625c2c75f2353250857e62f`, frozen before this replay. Development Baseline is preserved runtime `9c7800d2e77475b801787752f089a97a8a2af6f7`. No algorithm family was replaced. D1 fixes startup sensor admission/state contamination; H1 retains precision-supported short Walking turns. H2 removal of the heading rule was rejected for validation/stationary regressions.

## Outcome and interpretation

| Matched endpoint | Development Baseline | Refined Aetron | Difference |
|---|---:|---:|---:|
| Outdoor Walking MAPE | 11.5311 | 11.5225 | -0.0086 |
| Outdoor Cycling MAPE | 12.4983 | 12.4983 | 0.0000 |
| Walking step-count error | 0.9702 | 0.9702 | 0.0000 |
| Environment macro F1 | 0.3369 | 0.3369 | 0.0000 |
| Stationary false GPS distance | 2.4645 | 2.4645 | 0.0000 |

Walking equal-dataset MAPE improves by only **0.0085785 percentage points**. Caramaschi-only MAPE changes20.8415903→20.8244332% and MAE87.1967385→87.1016882m. One exposed recording (`2_1`) receives two additional admissions and18.8199456m, reducing its absolute error37.9524077→19.1324621m. All other scored distance recordings are unchanged. Complete-observation Caramaschi remains7.1672% MAPE; degraded remains34.4817%. No broad accuracy improvement or scientific acceptance is claimed.

Cycling MAPE12.4983%, environment dataset-balanced group Macro F1 0.336930/Uncertain70.2679%, Oxford scoped count MAPE0.9702% and stationary false distance2.4645m are unchanged. Missing independent Running speed/distance, native fallback metres, physical source transitions and mixed-route accuracy remain unsupported. More application features do not compensate for these unmeasured or poor endpoints.

## Freeze, custody and preservation

- Final run `run-20261206T042735Z-3dfdd67f55f2`: all **914 original source views**,12groups, **6,398 historical module attempts**,1,328 EVALUATED /5,070 NOT_SUPPORTED; **0 engine failures and0 UNAVAILABLE**.
- Scorer `263aea9fb5081589f0ffb986c773c0f4f63588080a8bb6b40377f64358aac046`; methodology `82ca242119defba87da15f2aac807379771c64fd5b0045274dd70dc7c453818b`; dataset manifest `d5493c8122b70cd45cd8667885cee51a1548c2c158a8550ece9caaba8ee3d3b8` exactly match baseline.
- Fixed input registry `58af4b7374d05907d43eaa3343eee7b3f1b6aedfe9fb24b49dd9e461a2e555ad`; no source-quality/category/eligibility/partition change across candidates.
- Original full-scope reports, corrected9c7800d2/checkpoint74 pair, historical PRE-proxy evidence and all rejected variants remain preserved. The6,398 grid is custody metadata, not the primary system-performance denominator.
- [Final machine report](quality_aware_final_20261206.json), [full endpoint tables and distributions](QUALITY_AWARE_FROZEN_ENDPOINT_TABLES_20261206.md), [matched comparison](quality_aware_frozen_comparison_20261206.json), [archive/identity receipt](quality_aware_final_receipt_20261206.json), [sealed archives](quality_aware_benchmark_evidence/README.md).

## Functional and quality-aware final table

Distance MAPE/MAE use the existing physical-group aggregation; Caramaschi retains legacy per-track groups because simultaneous shared-wheel session linkage is incomplete. Environment values below are **pooled epochs**, not independent trials or the dataset-balanced group summary above. Reference numbers are contextual unless equivalence is established; no directly comparable paper-performance target is available.

| Evaluation Group / endpoint | Dataset | Quality Category | Reference Performance | Baseline | Refined Aetron | Target Attainment | Coverage | Interpretation |
|---|---|---|---|---|---|---|---|
| B01 gps_distance | caramaschi | Q1 | Kalman1D8.94% overall, unmatched cohort/conditions (partial context) | MAPE 7.1672%; MAE 26.5980 m | MAPE 7.1672%; MAE 26.5980 m | NOT_DECLARED (met/not-met counts null) | evaluated 99/99; sufficient reference 99 | Legacy track groups; not matched paper membership or independent validation |
| B01 gps_distance | caramaschi | Q2 | Kalman1D8.94% overall, unmatched cohort/conditions (partial context) | MAPE 34.5160%; MAE 147.7955 m | MAPE 34.4817%; MAE 147.6054 m | NOT_DECLARED (met/not-met counts null) | evaluated 99/99; sufficient reference 99 | Severe gaps/undercount remain; H1 changes one exposed recording |
| B01 gps_distance | caramaschi | Q3 | Kalman1D8.94% overall, unmatched cohort/conditions (partial context) | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/5; sufficient reference 5 | Missing required observation; unsupported output retained |
| B01 gps_distance | fitrec-raw-prefix | Q4 | No directly comparable numerical target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/432; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B01 gps_distance | nantes-mixed | Q4 | No directly comparable numerical target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/1; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B01 gps_distance | shl-running | Q4 | No directly comparable numerical target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/88; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B01 gps_distance | tu-wien-cycling | Q1 | Paper segmentation82% is not distance error (context only) | MAPE 12.4983%; MAE 20.1095 m | MAPE 12.4983%; MAE 20.1095 m | NOT_DECLARED (met/not-met counts null) | evaluated 14/14; sufficient reference 14 | Correlated views grouped; no physical application acceptance |
| B01 gps_distance | tu-wien-walking | Q1 | No directly comparable numerical target | MAPE 2.2207%; MAE 7.7832 m | MAPE 2.2207%; MAE 7.7832 m | NOT_DECLARED (met/not-met counts null) | evaluated 10/10; sufficient reference 10 | Correlated views grouped; no physical application acceptance |
| B01 gps_distance | uliss-existing | Q4 | No directly comparable numerical target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/6; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B02 fallback_distance | caramaschi | Q4 | No directly comparable numerical target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/198; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B02 fallback_distance | nantes-mixed | Q4 | No directly comparable numerical target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/1; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B02 fallback_distance | oxford-wpd | Q4 | No directly comparable numerical target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/12; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B02 native_capture | caramaschi | Q1 | API contracts; no universal native accuracy target | Input timestamp diagnostics only; capture measurement NOT_SUPPORTED | Input timestamp diagnostics only; capture measurement NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | Measurement NOT_SUPPORTED; input diagnostics retained | Native authority not exercised; raw valid counts are diagnostic rows only; scope JSON governs both columns |
| B02 native_capture | caramaschi | Q2 | API contracts; no universal native accuracy target | Input timestamp diagnostics only; capture measurement NOT_SUPPORTED | Input timestamp diagnostics only; capture measurement NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | Measurement NOT_SUPPORTED; input diagnostics retained | Native authority not exercised; raw valid counts are diagnostic rows only; scope JSON governs both columns |
| B02 native_capture | nantes-mixed | Q1 | API contracts; no universal native accuracy target | Input timestamp diagnostics only; capture measurement NOT_SUPPORTED | Input timestamp diagnostics only; capture measurement NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | Measurement NOT_SUPPORTED; input diagnostics retained | Native authority not exercised; raw valid counts are diagnostic rows only; scope JSON governs both columns |
| B02 native_capture | oxford-wpd | Q3 | API contracts; no universal native accuracy target | Input timestamp diagnostics only; capture measurement NOT_SUPPORTED | Input timestamp diagnostics only; capture measurement NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | Measurement NOT_SUPPORTED; input diagnostics retained | Native authority not exercised; raw valid counts are diagnostic rows only; scope JSON governs both columns |
| B02 step_count | caramaschi | Q4 | API contracts; no universal native accuracy target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/198; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B02 step_count | nantes-mixed | Q4 | API contracts; no universal native accuracy target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/1; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B02 step_count | oxford-wpd | Q1 | API contracts; no universal native accuracy target | MAPE 0.9702%; MAE 3.3333 steps | MAPE 0.9702%; MAE 3.3333 steps | NOT_DECLARED (met/not-met counts null) | evaluated 6/6; sufficient reference 6 | Hardware/reference-device totals only; not native API/manual footfall validation |
| B02 step_count | oxford-wpd | Q3 | API contracts; no universal native accuracy target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/6; sufficient reference 6 | Missing required observation; unsupported output retained |
| B03 environment | advio | Q1 | IODetector/SUNS different features/classes/units (context only) | pooled F1 0.7224; accuracy 54.1692% | pooled F1 0.7224; accuracy 54.1692% | NOT_DECLARED (met/not-met counts null) | matched 1619/1619; decisions 927/1619 | Correlated views grouped; no physical application acceptance |
| B03 environment | ciod | Q3 | IODetector/SUNS different features/classes/units (context only) | pooled F1 0.0000; accuracy 0.0000% | pooled F1 0.0000; accuracy 0.0000% | NOT_DECLARED (met/not-met counts null) | matched 1473287/1473287; decisions 0/1473287 | Missing joint inputs; abstentions retained as misses; conditional accuracy undefined |
| B03 environment | har-pmd | Q3 | IODetector/SUNS different features/classes/units (context only) | pooled F1 0.0000; accuracy 0.0000% | pooled F1 0.0000; accuracy 0.0000% | NOT_DECLARED (met/not-met counts null) | matched 31250/31250; decisions 0/31250 | Missing joint inputs; abstentions retained as misses; conditional accuracy undefined |
| B03 environment | shl-running | Q1 | IODetector/SUNS different features/classes/units (context only) | pooled F1 0.4805; accuracy 47.3378% | pooled F1 0.4805; accuracy 47.3378% | NOT_DECLARED (met/not-met counts null) | matched 2404/2404; decisions 1237/2404 | Correlated views grouped; no physical application acceptance |
| B03 environment | shl-running | Q4 | IODetector/SUNS different features/classes/units (context only) | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | matched 0/0; decisions 0/0 | Missing independent reference/scope; not a successful accuracy trial |
| B04 switching | caramaschi | Q4 | No directly comparable numerical target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/198; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B04 switching | nantes-mixed | Q4 | No directly comparable numerical target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/1; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B05 integrated | nantes-mixed | Q4 | No directly comparable numerical target | NOT_SUPPORTED | NOT_SUPPORTED | NOT_DECLARED (met/not-met counts null) | evaluated 0/1; sufficient reference 0 | Missing independent reference/scope; not a successful accuracy trial |
| B06 execution | advio | Q3 | No directly comparable numerical target | 8/8 diagnostic replays; 0 failures | 8/8 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 8/8 | Input/replay reliability; never measurement accuracy |
| B06 execution | caramaschi | Q2 | No directly comparable numerical target | 198/198 diagnostic replays; 0 failures | 198/198 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 198/198 | Input/replay reliability; never measurement accuracy |
| B06 execution | caramaschi | Q3 | No directly comparable numerical target | 5/5 diagnostic replays; 0 failures | 5/5 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 5/5 | Input/replay reliability; never measurement accuracy |
| B06 execution | ciod | Q3 | No directly comparable numerical target | 85/85 diagnostic replays; 0 failures | 85/85 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 85/85 | Input/replay reliability; never measurement accuracy |
| B06 execution | fitrec-raw-prefix | Q2 | No directly comparable numerical target | 432/432 diagnostic replays; 0 failures | 432/432 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 432/432 | Input/replay reliability; never measurement accuracy |
| B06 execution | har-pmd | Q3 | No directly comparable numerical target | 52/52 diagnostic replays; 0 failures | 52/52 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 52/52 | Input/replay reliability; never measurement accuracy |
| B06 execution | hervanta | Q2 | No directly comparable numerical target | 3/3 diagnostic replays; 0 failures | 3/3 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 3/3 | Input/replay reliability; never measurement accuracy |
| B06 execution | nantes-mixed | Q2 | No directly comparable numerical target | 1/1 diagnostic replays; 0 failures | 1/1 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 1/1 | Input/replay reliability; never measurement accuracy |
| B06 execution | oxford-wpd | Q2 | No directly comparable numerical target | 6/6 diagnostic replays; 0 failures | 6/6 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 6/6 | Input/replay reliability; never measurement accuracy |
| B06 execution | oxford-wpd | Q3 | No directly comparable numerical target | 6/6 diagnostic replays; 0 failures | 6/6 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 6/6 | Input/replay reliability; never measurement accuracy |
| B06 execution | shl-running | Q2 | No directly comparable numerical target | 88/88 diagnostic replays; 0 failures | 88/88 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 88/88 | Input/replay reliability; never measurement accuracy |
| B06 execution | tu-wien-cycling | Q2 | No directly comparable numerical target | 14/14 diagnostic replays; 0 failures | 14/14 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 14/14 | Input/replay reliability; never measurement accuracy |
| B06 execution | tu-wien-walking | Q2 | No directly comparable numerical target | 10/10 diagnostic replays; 0 failures | 10/10 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 10/10 | Input/replay reliability; never measurement accuracy |
| B06 execution | uliss-existing | Q2 | No directly comparable numerical target | 6/6 diagnostic replays; 0 failures | 6/6 diagnostic replays; 0 failures | Zero engine failures: all successful replay units meet (diagnostic only) | diagnostic replay 6/6 | Input/replay reliability; never measurement accuracy |
| B06 stationary | hervanta | Q1 | No directly comparable numerical target | false distance 2.4645 m | false distance 2.4645 m | NOT_DECLARED (met/not-met counts null) | evaluated 3/3; sufficient reference 3 | Publisher static scenario; no MAPE against zero |

The companion machine tables give applicable units, reference-sufficient units, successful source replays, evaluated/valid rows, unsupported, unperformed, unavailable and failed counts. These are separate axes; execution failures may overlap unsupported endpoints. Evaluation coverage is evaluated eligible/applicable. Output coverage uses stated measurement opportunities, not every raw epoch or every dataset/module pair. Both configurations export222/222eligible GPS-distance terminal totals, but only220/222have credited-interval source support; two Caramaschi totals have no credited interval. Their errors stay scored, not excluded. The scope JSON preserves both output definitions; physical distance-time coverage remains NOT_SUPPORTED. GPS admission and terminal-output availability are not distance-time coverage. Native capture and B06 execution valid-row counts are diagnostics; [machine-readable scope annotations](quality_aware_reporting_scope_20261206.json) explicitly mark native measurement coverage NOT_SUPPORTED for both columns.

No justified universal threshold is imposed. APE bands5/10/15/20% are descriptive, with recording-level and grouped distributions in the endpoint tables/JSON. Zero-reference stationary data uses metres, never MAPE. NOT_SUPPORTED/NOT_TESTED is not success. Functional verification is separately24/32named applicable requirements:24software verified and8physical NOT_TESTED; see [the matrix](FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md).

## Environment decisions, coverage and missing features

| Dataset | Matched / reference epochs | Decision coverage | Conditional accuracy | Accuracy incl. abstention | Uncertain |
|---|---:|---:|---:|---:|---:|
| advio (Q1) | 1619/1619 | 57.2576% | 94.6063% | 54.1692% | 42.7424% |
| ciod (Q3) | 1473287/1473287 | 0.0000% | undefined | 0.0000% | 100.0000% |
| har-pmd (Q3) | 31250/31250 | 0.0000% | undefined | 0.0000% | 100.0000% |
| shl-running (Q1) | 2404/2404 | 51.4559% | 91.9968% | 47.3378% | 48.5441% |

ADVIO has50Outdoor→Indoor errors; SHL has86Outdoor→Indoor and13Indoor→Outdoor errors. CIOD/HAR-PMD remain100% Uncertain; their missing temporal/GPS features are Q3 missingness evidence, not successful independent accuracy validation. Pooled corpus Uncertain remains99.8566%, dominated by CIOD. Improving the operational default did not solve feature transfer or abstention. Class confusion, precision/recall/F1 and conditional-coverage pairs remain in the complete JSON.

## Remaining weaknesses and scope limits

- Caramaschi degraded GPS undercounts remain severe, including100% APE and the retained worst undercount596.3376m. Prior8_4/3_8 audits show long missing spans and reference/input timing mismatch. No gap chord, future interpolation or invented fallback distance is credited.
- Complete Q1 observations satisfy the predeclared bridge input contract; they do not guarantee accurate phone positions or exercise Record’s additional streaming preprocessing. TU Wien4ride/5route grouping and correlated reference tiers remain explicit.
- Published Walking4.06/13.03/8.94% results concern a169-recording/14-person cohort; release203/19 membership and conditions differ. Quality categories are not conventional/unconventional labels. [Reference matrix](SCIENTIFIC_REFERENCE_PERFORMANCE_MATRIX.md) records PARTIALLY_COMPARABLE/CONTEXT_ONLY/NOT_SUPPORTED comparisons without manufactured equivalence.
- Public native timing observations include resets and invalid capture stamps. The domain bridge forwards count totals but does not execute native capture authority or fallback metres; input availability is not capture continuity. Oxford compares six hardware/reference-device totals from one supported participant, not manual native-API accuracy.
- Nantes has neither independent mixed-route truth nor measured fallback scale. GPS-only/pedometer-only/quality-only/full-adaptive accuracy configurations are therefore NOT_SUPPORTED on that source. Actual Record configuration/transition fixtures are software evidence only.
- Confirmed duplicate-credit checks cover58,393emitted credited intervals with0confirmed duplicate metres;684source recordings lack confirmed-duplication evidence. Missing custody is unknown, not0; classifier snapshots with no distance field are not automatically invalid movement. Equal client/worker totals do not prove physical source ownership.

## Formative selection, verification and field handoff

The [bounded log](ITERATIVE_REFINEMENT_LOG_20261206.md) records all D1/H1/H2 hypotheses, fixed grouped partitions, results and stopping policy. H2 worsens TU Wien group MAE7.7832→11.4943m and stationary false distance2.4645→3.1896m despite lower Caramaschi error; it is rejected. Prior Kalman uncertainty/environment/Running development evidence is reused without new pseudo-truth fitting. Missing data/cohort mismatch does not establish intrinsic method failure; owner§21 does not justify reopening selection here.

[Software verification](SOFTWARE_VERIFICATION_QUALITY_AWARE_20261206.md): standard Flutter1,129PASS/6existingSKIP/0FAIL; Record32PASS/14exports; explicit production-flag Record3PASS; Deno201PASS; benchmark Python122PASS; adaptive Python33PASS; field evaluator35PASS; analyzer0issues. Overlapping suites are not summed. Historical27missing-fixture failures and every new debugging/review failure remain recorded separately. Independent review verified the originalbaseline, selected candidate math and source behavior; final numerical closure is recorded with this checkpoint.

[Prepared builds](QUALITY_AWARE_FIELD_BUILD_RECEIPT_20261206.json) contain Android profile and unsigned iOS profile with real-location/mockfalse. Signed iOS attempts are blocked by missing app/extension profiles and Xcode account authentication. No app installation, production deployment or physical measurement occurred. [Field protocol](ADAPTIVE_FIELD_EVALUATION.md) covers wheel-referenced outdoor activities, shared fallback, both/repeated transitions, mixed-route total, stationary/native steps, background/lifecycle and persistence/synchronization. The new observed-output bridge scores actual exports/video against independent references without host replay; its tests do not create field evidence.

## Deliverables and traceability

| Required deliverable | Artifact |
|---|---|
| Scientific reference performance matrix | [Original-source review](SCIENTIFIC_REFERENCE_PERFORMANCE_MATRIX.md) |
| Quality-aware protocol | [Predeclared protocol](QUALITY_AWARE_SYSTEM_BENCHMARK_PROTOCOL.md) |
| Compatibility/quality registry | [Registry](DATASET_COMPATIBILITY_AND_QUALITY_REGISTRY.md) / [914-view machine registry](dataset_quality_registry_20261206.json) |
| Development Baseline | [Baseline report](DEVELOPMENT_BASELINE_QUALITY_AWARE_20261206.md) |
| Refinement/calibration log | [Full log](ITERATIVE_REFINEMENT_LOG_20261206.md) / [all variants](bounded_admission_refinement_20261206.json) |
| Final configuration/algorithm registry | [Structured provenance](FINAL_CONFIGURATION_REGISTRY_20261206.json) / [freeze](FINAL_ENGINE_FREEZE.json) |
| Final System Benchmark | This report, sealed outputs, comparison and scope annotations |
| Functional/performance coverage | [Named matrix](FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md) |
| Software verification | [Report](SOFTWARE_VERIFICATION_QUALITY_AWARE_20261206.md) / [actual results](quality_aware_refinement_verification_20261206.json) |
| Physical field protocol | [Prepared collection and actual-emission analysis](ADAPTIVE_FIELD_EVALUATION.md) |
| Thesis documentation | [Manuscript/traceability](../thesis/README.md) |

Reproduction: extract the preserved baseline and final archives into separate fresh directories, use the existing `aetron-benchmark compare`, `summarize_final_research.py BASELINE CANDIDATE OUTPUT`, and `PYTHONPATH=tooling/verification/integrated_benchmark python3 -m system_benchmark.quality_aware report --registry docs/research/dataset_quality_registry_20261206.json --run RUN/run.json --output NEW.json`. Apply the same native-capture diagnostic scope annotations to both columns. Never overwrite sealed evidence.
