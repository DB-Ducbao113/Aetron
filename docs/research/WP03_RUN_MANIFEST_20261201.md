# WP-03 — Frozen execution manifest

**Run `WP03-2b75c28-20261201` · approval and clean executable pin `2b75c282c246f9100769b49591f61375e2a756fc` · frozen before execution.** Concurrent workspace changes are research documents only. Flutter 3.47.1 rev 6655482ec0 and Dart 3.13.1, arm64 macOS host with release-location flag.

| Arm | Freeze for execution |
|---|---|
| NIS | Exact existing `gnss_piche_consistency_benchmark_test.dart` test “Aetron NIS agrees with Piché Eq. 7 on correlated 2D innovations”, seed 2571, 20,000 vectors, fixed innovation covariance `[[13,2],[2,8]]` plus Euclidean whitened oracle, absolute ≤1e−10 for this domain only. Preserve all printed tail counts. No calibration claim. |
| Piché Tables 1–3 | Same pin and named diagnostic, seed 2571, 500 independent 100-step simulated trajectories per q/r setting. Keep both prior/posterior and both tails. Table 2 frozen branches are printed 5-step bounds, exact-χ²₅ bounds and 10-step printed-bound sensitivity; preserve separate denominators. Report empirical upper/lower percentages per setting/estimator. Current output is aggregate across trajectories; no within-window inference or invented trajectory-level confidence interval. Withhold exact paper single realization and equivalence claim. [Piché](https://doi.org/10.1002/acs.2571) · [Paper model review and local author-manuscript SHA](WP03_G04_20261201.md) |
| Existing integration | `gnss_correction_unit_test.dart` and `gnss_correction_runtime_integration_test.dart` pinned test literals, defaults and asserts only, no new numeric tolerances. |
| Exposed comparison | Reuse WP-02 frozen shared TU_WIEN_WALK active output: raw/P01 EKF P02-off/P01 plus default P02 same phase-RTK epochs and held-last policy; optional course sensitivity explicitly unverified and kept separate. Exact input digest, reference clock, exclusions, relative counts, primary position RMSE and secondary MAE/coverage from WP-02. [Shared run](WP02_RUN_MANIFEST_20261201.md) |
| Withheld | No ready conforming stock harness for isolated public gated-only, inflation, turn Q, deadband and re-anchor ablations with approved masks, flags and a valid speed/course profile. Do not run old benchmark with unapproved simulated OSM or historical personal captures. Targeted addendum for runnable ablation instrument, exact masks, branch disambiguation and per-trajectory output where needed. Running and protected inference/adoption blocked. |

```sh
export PATH="$HOME/development/flutter/bin:$PATH"
out=/tmp/aetron-g04-2b75c28/wp03
flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false test/gnss_piche_consistency_benchmark_test.dart > "$out/piche.log" 2>&1
flutter test --no-pub --concurrency=1 --reporter json --dart-define=FLOWFIT_DEBUG_LOCATION=false test/gnss_correction_unit_test.dart test/gnss_correction_runtime_integration_test.dart > "$out/deterministic.jsonl" 2>&1
```
