# Selected engine formative evaluation — 2026-12-05

The final architecture directive authorizes parameter refinement within the locked families. This study evaluates the actual selected `CaramaschiWalkingFilter`; it does not reopen method selection. The [complete receipt](selected_walking_formative_20261205.json) preserves every candidate, recording, input/reference hash, source/tool hash, group, split, missing output and failure case. Runtime defaults were not changed.

## Observed limitation, baseline and search

The published process covariance does not establish how accurately every handset reports horizontal uncertainty, or how the real-time metre projection and initialization transfer to Aetron. The original configuration uses reported uncertainty unchanged, published Q, zero initial velocity and Aetron P0. A bounded engineering sensitivity uses reported standard uncertainty scales 0.5, 1 and 2 (variance scales 0.25, 1 and 4). These bounds test half/double uncertainty; they are neither published parameter defaults nor an inferred confidence-interval conversion. Q and the filter family stay fixed. Scaled uncertainty changes both observation R and initial position P0, explicitly as a coupled adaptation.

The objective and guards are executable in `calibrate_selected_walking.dart` before scoring. Rank equal-dataset relative distance MAE on the fit groups. Accept a change only if all available distance MAE, position RMSE, reference-derived corner position RMSE and stationary false-distance endpoints do not regress on fit and development-validation groups; coverage must be identical. Ties retain the original. This conservative acceptance rule is an Aetron research choice, not a paper result.

Reuse checksum-verified exposed Walking input/reference manifests. Admission is identical in every arm: original finite positive accuracy <=100 m, valid coordinates, chronological captures; gaps >5 s reanchor. No observations, timestamps or accuracy fields are fabricated. This component study bypasses Record's causal admission, source ledger, persistence and worker. Its distances are **not** final application or System Benchmark results.

Caramaschi has 203 attempted recordings grouped by its 19 participants: 12 participant groups fit, seven development validation. TU Wien has ten correlated phone views grouped by five physical acquisitions: three fit, two validation. Hervanta's three original static views share one collection group and are diagnostic only. Sorted group assignment and membership are retained. Previous exposure means neither partition is an independent validation cohort. Different devices from the same acquisition stay together; participant/device-generalization beyond available metadata is unsupported.

## Measured results and decision

Every arm attempts 216 recordings and retains the same 61,299 valid fixes. There are 211 recordings with at least two valid fixes; the five remaining attempts stay `UNAVAILABLE` with null errors in the receipt. Missing metrics are not zeros. MAE below averages recordings within physical/participant groups before equal group averaging; units are metres.

| Standard uncertainty scale | Caramaschi fit MAE | Caramaschi development-validation MAE | TU Wien fit MAE | TU Wien development-validation MAE | TU Wien development-validation position RMSE | Static false distance | All guards |
|---|---:|---:|---:|---:|---:|---:|---|
| 0.5 | 65.8400 | 63.1754 | 2.8577 | 7.8482 | 1.7217 | 0.3510 | FAIL |
| **1 (original, retained)** | **67.3871** | **64.5670** | **2.5184** | **7.1783** | **1.7257** | **0.3492** | PASS |
| 2 | 70.5347 | 67.7070 | 2.0972 | 6.2219 | 1.7403 | 0.3480 | FAIL |

Scale 0.5 reduces Caramaschi error but worsens TU Wien distance and static drift. Scale 2 improves TU Wien distance but increases Caramaschi error and TU Wien position/corner error. Its fit relative-MAE utility is lower (0.939738 versus baseline 1), yet it fails the endpoint guards. The original scale 1 is retained. No claim of an optimum outside this declared sensitivity grid is made. All signed errors, MAPE, per-recording failures and reference-derived response diagnostics remain in the receipt. Reference-derived trajectory lag is not physical sensor-to-screen latency.

## Other selected families and historical experiments

Running SHL/FitRec do not supply a compatible independent Running speed/distance reference. Accuracy-driven IIR calibration is `NOT_SUPPORTED`; retain the explicit engineering cutoff rather than optimize GPS against itself. Cycling retains the published causal quality subset; changing eligibility merely to discard difficult observations is not authorized by this search. Android Running still requires an actual separately measured person/device/gait profile; none is invented. Pratama Walking remains a population estimate.

The [historical environment search](ADAPTIVE_ENVIRONMENT_CALIBRATION.md) tested a magnetic-magnitude/light alternative and retained its poor transfer; no magnitude threshold is installed as if it were calibrated magnetic variance. The [historical One Euro study](ADAPTIVE_GPS_CALIBRATION.md) is preserved as development evidence for an inactive comparator, not evidence selecting the final Walking/Running/Cycling families. Physical calibration and future summative field sessions remain separate.

## Reproduction and actual verification

```sh
dart run tooling/verification/adaptive_tracking/calibrate_selected_walking.dart /path/to/exposed/global_system_search/confirm /tmp/selected-walking-formative.json
flutter test --no-pub test/selected_walking_formative_policy_test.dart test/final_selected_outdoor_filters_test.dart
flutter analyze --no-pub tooling/verification/adaptive_tracking/calibrate_selected_walking.dart test/selected_walking_formative_policy_test.dart
```

Actual checks: five Flutter tests passed, zero failures; scoped analyzer found no issues; `git diff --check` passed. Tests exercise missing endpoint rejection, distance/position regression tradeoffs, physical-group weighting and the selected filter's independent hand calculation. Initial analyzer reported two missing-brace style issues, corrected before publication. An initial receipt used a different matched-position field name from the shared aggregator; the field was corrected and the experiment regenerated. These corrections did not change estimates, membership or the retained parameter.
