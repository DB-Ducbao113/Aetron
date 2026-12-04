# WP-02 and WP-03 fixed GNSS factor diagnostics

The two independent approval scopes share the exact old ten-route Walking phase-RTK mask and 2,694 common epochs. All previous per-route comparator values match exactly, excluding the new correction counters. Fixed comparisons use no assumed valid course field. The legacy forced-course sensitivity stays separate. [WP-02 manifest and rows](wp02_factor_targeted_results_20261201.json) · [WP-03 manifest and rows](wp03_factor_targeted_results_20261201.json)

## WP-02 streaming P01

Independently bypassing the P01 accuracy, implied acceleration, heading reversal and gap comparisons changed none of the old ten-route per-route metrics. Each had **10.180802 m** RMSE and **2,574** route-admitted fixes from 3,396 raw samples with the same P02-off downstream filter. The stock harness keeps held outputs on common position support. Raw continuity and the legacy gate remain enabled, so the P01-only gap omission cannot bypass their independent handling.

The test disables one predicate by supplying an infinite upper bound to that P01 comparison. Current runtime constants stay intact. The speed cap also enters the heading reversal predicate, so replacing that cap would confound the two. A truly isolated speed-only predicate and the retrospective P01 branches require their own small runner. The observed no-effect result leaves stationary drift, genuine slow movement and outlier retention open.

## WP-03 P02 factors

The fixed gated-only branch retains the critical NIS gate and disables inflation, heading deadband, turn scaling and consecutive recovery. Each remaining arm disables a single existing switch. Correction calls below are actual Dart engine outputs, distinguished from wrapper admission and held output.

| Arm | RMSE m | Correction rejections |
|---|---:|---:|
| Raw | 2.113212 | Outside engine |
| P01 fixed / P02 off | 10.180802 | Outside engine |
| P01 fixed / full P02 | 3.431657 | 2 |
| Gated only | 3.428274 | 2 |
| Without critical gate | 3.361903 | 0 |
| Without inflation | 3.428099 | 2 |
| Without heading deadband | 3.431578 | 2 |
| Without turn scaling | 3.431750 | 2 |
| Without consecutive recovery | 3.431657 | 2 |

Each instrumented branch records 2,564 correction calls. Full P02 returned 189 heading-deadband outputs, 2,343 nominal, six inflated, 24 turn-adapted and two rejected. Removing the gate also changes the existing eligibility for the inflation branch. The relatively small exposed differences and lack of genuine transient or iPhone reference labels do not justify choosing an arm. Piché numerical parity remains scoped, and the original-table discrepancy stays open. [Existing mathematical evidence](WP03_RESULTS_20261201.md) · [Actual host harness](../../tooling/benchmark/gnss_p01_p02_active_replay_test.dart)

**DEFER admission or correction policy changes.** Preserve Z3 blockage and the existing upstream accuracy and runtime constraints.
