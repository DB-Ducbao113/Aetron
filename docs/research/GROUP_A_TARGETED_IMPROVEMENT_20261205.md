# Group A targeted improvement — Round1

Owner-authorized scope2026-12-05. Reference executable `02d353c983696beb4e8750a4ba61508e99232b4a`; initial selection remains complete at development-candidate level. This is a targeted improvement round, not a new initial selection/provenance campaign. All earlier benchmark results/decisions remain at their original pins. DEVELOPMENT CANDIDATE—NOT FROZEN;1B SEALED;2 NOT TESTED.

## Round protocol and authorized requirements

Diagnose live WP02 admission/outlier decisions, WP05 accepted/sparse/gap edges and directly linked WP12 GNSS stillness. Preserve WP01 sensor/raw contracts, offline MovingPandas, acceptedGnss display, Haversine radii and S2. GroupB/C/D scientific algorithms remain fixed. Reuse existing reviews and screen additional original publications only for reproduced failure mechanisms. Every eligible replacement keeps original equations, coefficients, windows, thresholds and conditions; no fitting, arbitrary tuning or retraining. Component/source equivalence precedes matched development comparison and affected integrated replay. Each integrated candidate gets affected endpoint evaluation; one coordinated full1A follows the established final round configuration.

Measure distance MAPE/MAE/RMSE/signed bias, matched-reference position RMSE/P95/max, valid-fix retention, measurement availability, zero-reference stationary false meters, gaps/turns/recovery and processing latency. Preserve dataset membership and disclose unavailable support; Running distance has no matched ground truth. Separate Caramaschi missing profile/native step-distance coverage from GNSS error. MAPE bands only for eligible nonzero distance reference: <5% Good;5–10% inclusive Moderate;>10% Poor. Changed targeted GNSS outputs will be preregistered explicitly; locked math, step/source ownership, raw custody and unrelated outputs retain their contracts. No candidate selected solely by an aggregate score. If no eligible replacement exists, retain interim policy with exact prerequisite.

Implementation/review route: source-specific diagnosis → literature/compatibility → reference and mathematical reproduction → isolated component tests/matched comparison → dependency/regression review → affected1A → one final coordinated1A. The owner's detailed request supplies scope/criteria/authorization; no new product decisions or production approval are inferred.

## Component comparison (pending diagnosis)

| WP | Initial method | Diagnosed problem | Candidate | Original source | Component benchmark | Integrated benchmark | Decision |
|---|---|---|---|---|---|---|---|
| WP02/05/12 | Baseline live interim admission/edge/stillness policies; verified scopes locked | IN_PROGRESS: trace source decisions on fixed cohorts | Not selected | Existing screens reused; additional mechanism-specific review pending | Pending | Baseline coordinated receipt retained | Investigation active; no change adopted |

## Before/after benchmark

| Activity | Dataset | Initial result | Improved result | Difference | Coverage | Decision |
|---|---|---|---|---|---|---|
| walking | TuWienWalk | MAPE1.3470%; MAE2.0594m; RMSE2.7625m; bias+1.7956m | Pending | Pending | {'available': 10, 'partial_estimate': 0, 'unavailable': 0} | Baseline only |
| walking | PedROAM | MAPE7.4769%; MAE54.2333m; RMSE56.4457m; bias+54.2333m | Pending | Pending | {'available': 4, 'partial_estimate': 0, 'unavailable': 0} | Baseline only |
| walking | Caramaschi:integrated | MAPE15.3182%; MAE57.1909m; RMSE101.1324m; bias-30.4781m | Pending | Pending | {'available': 110, 'partial_estimate': 36, 'unavailable': 0} | Baseline only |
| walking | Caramaschi:partial | MAPE21.1439%; MAE107.8772m; RMSE159.2723m; bias-107.1569m | Pending | Pending | {'available': 40, 'partial_estimate': 12, 'unavailable': 5} | Baseline only |
| cycling | TuWienBike:phase_code_native | MAPE14.4595%; MAE24.4850m; RMSE37.9635m; bias-4.1473m | Pending | Pending | {'available': 10, 'partial_estimate': 0, 'unavailable': 0} | Baseline only |
| cycling | TuWienBike:phase_code_masked | MAPE16.9913%; MAE26.9566m; RMSE44.5581m; bias-1.6876m | Pending | Pending | {'available': 10, 'partial_estimate': 0, 'unavailable': 0} | Baseline only |
| cycling | TuWienBike:all_28 | MAPE12.8122%; MAE19.0764m; RMSE35.0276m; bias-1.5373m | Pending | Pending | {'available': 28, 'partial_estimate': 0, 'unavailable': 0} | Baseline only |

Exact initial metrics/support: [immutable coordinated1A receipt](benchmark_1a_coordinated_final_20261205.json). Investigation status is not a claim of improvement or scientific acceptance.

## Diagnosis checkpoint (GA-R1-0)

A fresh254-session observation-only baseline trace at02d353c reproduces every prioritized initial MAPE exactly at1e-10 verification tolerance. It covers203 Caramaschi,10 TU Wien Walking,4 PedROAM,28 Cycling,3 static Hervanta and6 ULISS guard cases, with all source/reference membership fixed. This is affected development replay, not a second full1A. [Initial aggregate trace receipt](group_a_r1_initial_diagnosis_20261205.json). Internal raw observations stay outside git.

A reproduced input-consistency defect mixes5-second UI snapshot geometry with a distance anchor/capture time advanced at every fix. Flattened snapshot history also supplies a bearing across an explicitly unsupported gap. With actual production flags, synthetic precise Cycling15m/s at1Hz credits165m instead of180m; first5m recovery leg receives0m while the gap itself correctly receives0m. Both defects disappear when admission consumes the current active-segment knots; no coefficient, threshold, sampling window or position estimator is changed. The causal experiment is benchmarked separately before adoption. The first default Flutter test invocation had debug-location mode enabled; its straight case passed and recovery failed. Repeating with explicit production flags reproduces both REDs; flags are fixed for matched replay.

Baseline decision counts must not be mistaken for classified true outliers: Caramaschi2117 heading rejects and1020 gaps (87 legacy gap decisions without a raw blackout); Cycling1327 heading rejects and3497 tiny skips. Stillness is split into tiny-fix live labels, actual reported-zero freezes, sparse-chord suppression and original Apple cue. No native Apple motion observations exist in the frozen cohorts, so Apple contributes0 such edges here. Caramaschi has no host owner profile/native pedometer distance; unavailable and partial support are retained explicitly instead of being treated as Haversine error or successful zero.
