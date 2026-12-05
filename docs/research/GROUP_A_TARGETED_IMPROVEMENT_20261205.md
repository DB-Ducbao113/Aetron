# Group A targeted improvement — Round1

Owner-authorized scope2026-12-05. Reference executable `02d353c983696beb4e8750a4ba61508e99232b4a`; initial selection remains complete at development-candidate level. This is a targeted improvement round, not a new initial selection/provenance campaign. All earlier benchmark results/decisions remain at their original pins. DEVELOPMENT CANDIDATE—NOT FROZEN;1B SEALED;2 NOT TESTED.

## Round protocol and authorized requirements

Diagnose live WP02 admission/outlier decisions, WP05 accepted/sparse/gap edges and directly linked WP12 GNSS stillness. Preserve WP01 sensor/raw contracts, offline MovingPandas, acceptedGnss display, Haversine radii and S2. GroupB/C/D scientific algorithms remain fixed. Reuse existing reviews and screen additional original publications only for reproduced failure mechanisms. Every eligible replacement keeps original equations, coefficients, windows, thresholds and conditions; no fitting, arbitrary tuning or retraining. Component/source equivalence precedes matched development comparison and affected integrated replay. Each integrated candidate gets affected endpoint evaluation; one coordinated full1A follows the established final round configuration.

Measure distance MAPE/MAE/RMSE/signed bias, matched-reference position RMSE/P95/max, valid-fix retention, measurement availability, zero-reference stationary false meters, gaps/turns/recovery and processing latency. Preserve dataset membership and disclose unavailable support; Running distance has no matched ground truth. Separate Caramaschi missing profile/native step-distance coverage from GNSS error. MAPE bands only for eligible nonzero distance reference: <5% Good;5–10% inclusive Moderate;>10% Poor. Changed targeted GNSS outputs will be preregistered explicitly; locked math, step/source ownership, raw custody and unrelated outputs retain their contracts. No candidate selected solely by an aggregate score. If no eligible replacement exists, retain interim policy with exact prerequisite.

Implementation/review route: source-specific diagnosis → literature/compatibility → reference and mathematical reproduction → isolated component tests/matched comparison → dependency/regression review → affected1A → one final coordinated1A. The owner's detailed request supplies scope/criteria/authorization; no new product decisions or production approval are inferred.

## Component comparison

| WP | Initial method | Diagnosed problem | Candidate | Original source | Component benchmark | Integrated benchmark | Decision |
|---|---|---|---|---|---|---|---|
| WP02 live | Existing kinematic/admission chain using UI snapshot geometry | Point geometry and capture interval have different anchors | GA-R1-C1 current active-segment input; genuine startup fallback | Existing Aetron orchestration and official CLLocation coordinate/timestamp contract | Three real-Record RED→GREEN; unchanged math/thresholds |254 matched Record/Isar/worker sessions; final full1A1752/1752 verified | Select engineering correction with trade-offs |
| WP05 edge/gaps | Same Haversine and real-blackout non-credit | Unsupported gap chord used as predecessor bearing | Same C1 active-segment scope | Standard geometry and existing source-boundary contracts | First supported recovery5m restored; blackout still0m; startup5m preserved |254/254 worker agreement at1mm in both arms | Same C1 selection; no distance imputation |
| WP05 measurement bias | Coordinate-displacement distance | Noise can inflate short edges; sampling/turns can shorten paths | Ranacher2016; Rawstorn2014 mechanism studies |10.1080/13658816.2015.1086924;10.1371/journal.pone.0093693 | Diagnostic studies supply no faithful fixed-parameter live admission replacement | No new accuracy experiment for non-operational candidates | DIAGNOSTIC_ONLY; no borrowed thresholds |
| WP05 sparse gaps | Existing sparse source/timing policy | Missing intermediate direction/distance cannot be reconstructed from endpoints alone | Jiang2022 PDR/GNSS KF/FGO |10.1007/s10291-022-01260-0; official NOAA index | Blocked before implementation: actual per-step heading/stride, coefficient bundle and executable license unavailable | Not run; would cross GroupB ownership and W-only source domain | BLOCKED; keep existing policy, no synthetic gap meters |
| WP12 GNSS stillness | Interim accepted-fix radii/speed; reported-zero freeze, sparse suppression, conditional Apple cue | Tiny labels and true freezes are different; no Apple observations in frozen cohorts | Existing source screens reused, no newly eligible GNSS-only classifier | Existing source cards and parameters unchanged | Distinct cue/label/freeze counts retained | No native cue effects falsely inferred; static3/3 remain0m | Retain interim limitations; no new threshold/model |

[23-field original-source/compatibility cards](group_a_r1_literature_20261205.json) · [Exact paired metrics, receipts, coverage and limits](group_a_r1_component_comparison_20261205.json).

## Before/after benchmark (matched254 affected-session experiment)

| Activity | Dataset | Initial result | Improved result | Difference | Coverage | Decision |
|---|---|---|---|---|---|---|
| walking | TuWienWalk | MAPE1.3470%; MAE2.059m; RMSE2.762m; bias+1.796m | MAPE1.2724%; MAE2.270m; RMSE3.012m; bias+2.021m | -0.0746pp | n=10/10; Good | MAPE improves; MAE/RMSE and positive bias worsen |
| walking | PedROAM | MAPE7.4769%; MAE54.233m; RMSE56.446m; bias+54.233m | MAPE7.4496%; MAE54.442m; RMSE56.920m; bias+54.442m | -0.0273pp | n=4/4; Moderate | MAPE improves; MAE/RMSE and positive bias worsen |
| walking | Caramaschi:integrated | MAPE15.3182%; MAE57.191m; RMSE101.132m; bias-30.478m | MAPE15.7795%; MAE58.508m; RMSE101.356m; bias-32.952m | +0.4613pp | n=146/146; Poor | Adverse trade-off disclosed |
| walking | Caramaschi:partial | MAPE21.1439%; MAE107.877m; RMSE159.272m; bias-107.157m | MAPE19.9956%; MAE101.817m; RMSE147.727m; bias-100.971m | -1.1483pp | n=52/57; Poor | Improves |
| cycling | TuWienBike:phase_code_native | MAPE14.4595%; MAE24.485m; RMSE37.964m; bias-4.147m | MAPE14.3481%; MAE24.203m; RMSE37.851m; bias-4.421m | -0.1114pp | n=10/10; Poor | MAPE/MAE/RMSE improve; signed undercount bias worsens |
| cycling | TuWienBike:phase_code_masked | MAPE16.9913%; MAE26.957m; RMSE44.558m; bias-1.688m | MAPE16.8799%; MAE26.674m; RMSE44.441m; bias-1.961m | -0.1114pp | n=10/10; Poor | MAPE/MAE/RMSE improve; signed undercount bias worsens |
| cycling | TuWienBike:phase_native | MAPE5.5293%; MAE2.465m; RMSE3.308m; bias+1.913m | MAPE4.1877%; MAE1.867m; RMSE2.316m; bias+1.315m | -1.3416pp | n=4/4; Good | Improves |
| cycling | TuWienBike:phase_masked | MAPE5.5293%; MAE2.465m; RMSE3.308m; bias+1.913m | MAPE4.1877%; MAE1.867m; RMSE2.316m; bias+1.315m | -1.3416pp | n=4/4; Good | Improves |
| cycling | TuWienBike:all_28 | MAPE12.8122%; MAE19.076m; RMSE35.028m; bias-1.537m | MAPE12.3493%; MAE18.704m; RMSE34.908m; bias-1.903m | -0.4629pp | n=28/28; Poor | MAPE/MAE/RMSE improve; signed undercount bias worsens |

Selection is not based on one aggregate score. C1 restores coherent capture support and excludes unsupported gap headings, fixes 3 separate production behaviors, and improves Walking TU Wien MAPE, partial Caramaschi distance error, and Cycling distance endpoints, with separate per-metric trade-offs. It also worsens integrated Caramaschi15.3182→15.7795% (MAE57.191→58.508m); combined eligible Caramaschi16.8482→16.8867%. Four integrated availability downgrades NET comprise8 available→partial plus4 partial→available, while eligible memberships146/52 and5 unavailable partial cases stay unchanged. One partial session changes indoor→outdoor through existing source lanes. No source profile/native pedometer distance is fabricated. These are disclosed adverse trade-offs, not a universal accuracy claim or a retuning opportunity.

Position means the existing held/display marker at registered reference epochs, not retained-fix measurement error or a new estimator. On1535 common TU Wien Walking epochs RMSE2.9970→2.4552m and max19.765→16.913m; PedROAM RMSE16.7201→16.7217m. Across5784 common Cycling epochs RMSE5.7668→5.7952m and MAE4.3347→4.3669m worsen, P95 improves11.7165→11.5396m and max remains50.759m. No reference epochs are dropped. Exact strata/counts, valid-fix retention and full host recording/save time per offered event (includes instrumentation/Isar I/O, not isolated or phone latency) are in the receipt. Hervanta stationary false distance stays0/0/0m. ULISS is retained as an unchanged non-target guard, with no new scope/accuracy claim. Running ground truth remains UNAVAILABLE.

The correction preserves scientific implementations/parameters, not every GNSS-derived outcome. Expected targeted differences include admitted sets, distance/speed/moving support, gap/turn/recovery behavior, marker/reconstruction knots, coverage and GNSS-driven lane/mode outcomes. Captured GPS values/membership/order and raw step intervals remain invariant; state-derived GPS recovery tags change as detailed below. Step counts/source authority, native distance exclusivity and locked mathematics remain invariant. The source timing relationship is supported by [Apple capture timestamp](https://developer.apple.com/documentation/corelocation/cllocation/timestamp) and [coordinate contract](https://developer.apple.com/documentation/corelocation/cllocation/coordinate); this is an application input-consistency repair, not a newly published filter or new covariance model.

Before publication of source, full Flutter1110 pass/6 skip/0 fail, analyzer0, Swift parsePASS,15 affected production-flag contracts and7 receipt-tamper tests pass; independent review approves product and confirms actual254 Isar readbacks/worker agreements in both arms. The original startup-empty variant was rejected and corrected before adoption. One coordinated full1A has now completed on5ce3e84; exact scope and guards are recorded below.

## Diagnosis checkpoint (GA-R1-0)

A fresh254-session observation-only baseline trace at02d353c reproduces every prioritized initial MAPE exactly at1e-10 verification tolerance. It covers203 Caramaschi,10 TU Wien Walking,4 PedROAM,28 Cycling,3 static Hervanta and6 ULISS guard cases, with all source/reference membership fixed. This is affected development replay, not a second full1A. [Initial aggregate trace receipt](group_a_r1_initial_diagnosis_20261205.json). Internal raw observations stay outside git.

A reproduced input-consistency defect mixes5-second UI snapshot geometry with a distance anchor/capture time advanced at every fix. Flattened snapshot history also supplies a bearing across an explicitly unsupported gap. With actual production flags, synthetic precise Cycling15m/s at1Hz credits165m instead of180m; first5m recovery leg receives0m while the gap itself correctly receives0m. Both defects disappear when admission consumes the current active-segment knots; no coefficient, threshold, sampling window or position estimator is changed. The causal experiment is benchmarked separately before adoption. The first default Flutter test invocation had debug-location mode enabled; its straight case passed and recovery failed. Repeating with explicit production flags reproduces both REDs; flags are fixed for matched replay.

Baseline decision counts must not be mistaken for classified true outliers: Caramaschi2117 heading rejects and1020 gaps (87 legacy gap decisions without a raw blackout); Cycling1327 heading rejects and3497 tiny skips. Stillness is split into tiny-fix live labels, actual reported-zero freezes, sparse-chord suppression and original Apple cue. Admission retention in the receipt means admitted route fixes divided by raw Isar fixes; it is not labeled valid-fix classification precision. Caramaschi wheel truth is a terminal total, so individual gap/turn meter error cannot be uniquely decomposed without a matched per-fix reference. No native Apple motion observations exist in the frozen cohorts, so Apple contributes0 such edges here. Caramaschi has no host owner profile/native pedometer distance; unavailable and partial support are retained explicitly instead of being treated as Haversine error or successful zero.

## Final integrated Benchmark1A and handoff

Executable `5ce3e8404de5d2a4ab85b13097134c138ec90552`; initial executable/selection `02d353c983696beb4e8750a4ba61508e99232b4a` remains the Round1 baseline. One coordinated full replay completed all1752 fixed development sessions (1044 Walking,680 Running,28 Cycling), with actual default application code, Isar readback and unchanged worker transport/instrumentation. There was no second full replay. All254 targeted terminal results match the validated injected component variant across exported fields except host timing and the diagnostic ledger; the before/after table above is therefore also the measured post-integration result. [Final complete aggregate receipt](benchmark_1a_group_a_round1_20261205.json).

| Final check | Actual result and scope |
|---|---|
| Algorithm dispatch | acceptedGnss W/R/C, existing eligible S2; no source parameters changed |
| Persistence / reconciliation | Isar1752/1752; client/worker distance1752/1752 within1mm (W1044,R680,C28) |
| Steps / cadence / step-distance authority | No step-count, cadence epoch, step-distance, step-source, calorie or Xu change in scoped full comparison; GroupB implementations unchanged |
| Captured sensor custody | Exact sample membership/order, coordinates/timestamps/measurement values and raw step intervals preserved; byte identity of enriched payloads is not claimed |
| Targeted recovery enrichment |22 raw GPS `device_source` changes across5 sessions, limited to ordinary stream↔recovery stream (21 forward,1 reverse). Fresh02d254 directly confirms10 of these changes in1 Caramaschi case. Labels are consumed in worker recovery audit and are not cosmetic. Canonical results are verified; full segment-audit output is not exported |
| Coverage / lane / pause outcomes | Carintegrated8 available→partial and4 partial→available;1 partial mode indoor→outdoor. Fresh254 has10 source-lane histories changed and1 auto-pause count3→2; these follow changed GNSS admission, with lane algorithms/ownership fixed |
| Classifier scope | Raw-input environmental classifier observations and indoor F1 stay unchanged; directly linked GNSS stillness has the adverse result below |
| Static and missing truth | Hervanta0/0/0m false distance;5 Carpartial unavailable remain unavailable; Running distance reference UNAVAILABLE |
| Verification | Flutter1110 pass/6 skip/0 fail;15 affected production contracts; analyzer0; SwiftparsePASS;16 receipt/membership/raw-metadata integrity testsPASS |

The first strict whole-archive hash guard reported5 differences. Inspection localized every difference to the22 state-derived recovery labels. The final guard still rejects any captured-value, membership/order, raw-step or unrelated provenance change; it permits only the two documented stream/recovery labels. This is an explicitly reported targeted GNSS audit outcome, not a raw-identity PASS or a widened numerical tolerance. One startup-lock defect in the initial proposal was also independently reproduced and fixed before source adoption.

Full invariant comparison uses the locally retained archived `2073864` execution, tied to the published B8 receipt and limited equivalence evidence against the pinned `9f6a36e` control. SC-A3 independently executed that same control configuration/frozen corpus and published scoped equality to02d353c; those control executions have different terminal hashes/timings. This is not represented as a fresh02d1752 baseline run. Fresh02d254 is the primary target endpoint baseline, with exact common input/reference bytes. Reconstruction changes are attributed from that fresh comparison, not from the older207 source whose offline cleaner differs.

The directly published initial SHL88 reference comparison has GNSS stillness F1 **17.1998%→16.7094%** (TP164→163,FP1562→1607,FN17→18,TN78521→78476), with unchanged99.0987% coverage. Moving F1 changes99.3813%→99.3236%; indoor F1 remains0%. This is an adverse WP12 outcome of changed admission support; no classifier parameter was changed and no Running-distance accuracy claim is made. The correction remains justified by input/clock/segment correctness and measured target gains with these quantified costs, rather than one aggregate score.

Host full recording/save latency includes observation instrumentation, computation and Isar I/O; the following observed numbers are not a phone-latency or causal speedup claim:

| Activity | Sessions | Host p50 ms | Host p95 ms | Host max ms |
|---|---|---|---|---|
| walking | 1044 | 21.873 | 210.378 | 784.720 |
| running | 680 | 39.834 | 834.230 | 4000.372 |
| cycling | 28 | 104.846 | 216.533 | 419.779 |

Remaining blockers: live scientific outlier/stillness thresholds and sparse-edge applicability remain interim; source-complete replacements were not fabricated. PDR gap filling lacks compatible actual step-heading/stride inputs and verified source bundle/license. Caramaschi profile/native distance inputs remain absent. Tight turns and noise still need a suitable original method at current inputs; the existing reversal gate is unchanged. Poor endpoint ratings, G08 FAIL, Benchmark1B SEALED and Benchmark2 NOT TESTED remain. No model retraining, main merge, deployment or freeze occurred. Round1 is complete as a scoped engineering improvement with disclosed costs, not scientific acceptance of all interim policies.

Reproduction (local raw artifacts remain outside git):

```sh
python3 tooling/verification/integrated_benchmark/group_a_round1.py prepare /Users/baobungbu/Aetron/tooling/data/final_integrated_app /tmp/aetron-group-a-r1/pre
python3 tooling/verification/integrated_benchmark/group_a_round1.py trace /tmp/aetron-group-a-r1/pre /tmp/aetron-group-a-r1-baseline 02d353c983696beb4e8750a4ba61508e99232b4a
python3 tooling/verification/integrated_benchmark/group_a_round1_score.py /tmp/aetron-group-a-r1/pre /tmp/aetron-group-a-r1/candidate /tmp/aetron-group-a-r1/candidate-comparison.json
python3 tooling/verification/integrated_benchmark/final_replay.py run /tmp/aetron-group-a-r1/full /tmp/aetron-group-a-r1-final 5ce3e8404de5d2a4ab85b13097134c138ec90552 --manifest /tmp/aetron-group-a-r1/full/input_manifest.json
python3 tooling/verification/integrated_benchmark/group_a_round1_final.py /tmp/aetron-group-a-r1/full /var/folders/_k/24_gf0hj5z16w4l3whtq8z2r0000gn/T/aetron-agent-b-b8-final.qtyyivaw/final-candidate /tmp/aetron-group-a-r1/candidate /tmp/aetron-group-a-r1/full-verification.json 5ce3e8404de5d2a4ab85b13097134c138ec90552
python3 -W error::ResourceWarning -m unittest discover -s tooling/verification/integrated_benchmark -p test_group_a_round1_score.py
```

Candidate trace uses the same prepared inputs in a separate output directory and `--live-anchor-candidate`; it is explicitly identified as an injected variant in its receipt. Final source uses normal defaults. Historical receipts, initial configuration/decisions and old Benchmark1A report are unchanged. The coordination board owns execution serialization; do not rerun the full command concurrently.
