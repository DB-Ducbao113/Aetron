# Independent runtime re-review — APPROVE

Reviewer: independent_audit, independent of production implementation. Base98f29e61; final reviewed file identities are in `runtime_rereview_source_sha256.json`. The source roster includes runtime, canonical worker, related tests and generated Record fixtures. Only a startup-stride explanatory comment changed after the last GREEN run; its behavior is identical. Implementation checkout remained read-only throughout this review.

## Stage1 — previously open findings closed

1. **Canonical worker rejection — CLOSED.** The whitelist now admits the selected Android/iOS Pratama labels only for Walking and the selected Android/iOS RBDS development labels only for Running. Unsupported Android native metres, transferred iOS personal calibration and arbitrary source labels remain rejected. Existing Android personal calibration still requires its reference. Actual regenerated Record fixtures include missing-speed Running and mixed Walking/Running workouts. The previously failing actual Record payload now passes `computeCanonicalMetrics` and preserves its canonical0.030570984152520048km result.
2. **Android calibration transfer to iOS — CLOSED.** `_personalRunningStepMeters` now returns null unless the actual source is `androidStepCounter`. iOS may use valid native metre intervals or an eligible supporting stride strategy, without inheriting an Android-counter calibration.
3. **Unsupported native metre capability — CLOSED.** Native metre authority is iOS-only. Record's availability gate now also requires iOS source, finite nonnegative native metres, an actual start/capture span and a nonfuture capture. Android reported metre fields cannot establish a measurement capability.
4. **Prior recovery findings remain CLOSED.** GPS reset anchors follow safety quality checks; lost GPS usability resets recovery support so changing labels cannot recycle old captures; Running requires a usable GNSS speed before GPS can own speed-derived distance. Actual Record branches cannot override an arbiter-selected fallback source with coordinate-only admission.

The narrow Oak coverage correction accepts positive captured activity-time support in active `unavailable` distance epochs. Distance authority remains in the separate exclusive ledger; a missing distance scale no longer erases independently supported activity time. Paused epochs remain excluded. The actual legacy Record coverage regression covering complete/partial/aggregate-only/reversed-wall-clock support passes.

No algorithm-family replacement, new coefficient fit, fabricated channel, custom step detector or second distance accumulator was introduced. The Running model remains bounded by its existing height/cadence domain and explicitly identified as an exposed treadmill-development adaptation, with physical/native-distance transfer still untested.

## Independent verification

Ran in isolated `/private/tmp/aetron-distance-audit-20261205`, using copied reviewed source:

```sh
flutter test --no-pub --concurrency=1 --reporter expanded test/independent_running_missing_speed_record_test.dart test/independent_arbiter_oscillation_test.dart test/adaptive_source_arbiter_test.dart test/adaptive_gps_recovery_quality_test.dart test/adaptive_distance_accounting_test.dart test/adaptive_native_distance_test.dart test/wp12_record_causal_replay_test.dart
flutter test --no-pub --concurrency=1 --reporter expanded test/independent_running_missing_speed_record_test.dart test/wp12_record_causal_replay_test.dart
deno test --cached-only --allow-env --allow-read --allow-net backend/supabase/functions/deterministic-finalize-worker/adaptive_canonical_test.ts /private/tmp/aetron-correction-audit/independent_fallback_provenance_test.ts
deno run --cached-only --allow-read --allow-env --allow-net /private/tmp/aetron-correction-audit/independent_running_worker_roundtrip.ts
flutter test --no-pub --concurrency=1 --reporter expanded test/p6_measurement_coverage_contract_test.dart
flutter test --no-pub --concurrency=1 --reporter expanded test/p6_m1_m3_m4_metrics_contract_test.dart --plain-name 'Oak step fallback'
```

Results: targeted runtime47pass; final small availability-gate/Record rerun29pass; canonical worker/provenance41pass, including8independent tampering cases; direct previously failing worker payload PASS; shared coverage63pass; exact legacy Oak Record regression1pass. All zero failures. The commands overlap and must not be added as independent totals. Exact log paths and results are in `runtime_rereview_approved.json`.

Wrong-gait source labels, unsupported source names, tampered per-source totals, mismatched summary labels and missing personal calibration provenance were independently rejected. The actual new development-fallback fixtures were accepted with canonical totals intact. Source ownership, delayed/reset/pause handling and repeated switches were verified through the relevant unit and Record tests, without claiming physical sensor accuracy.

## Stage2 and verdict

The fixes remain localized, reuse the existing services/ledger and preserve source-specific provenance. Related deterministic tests exercise the defects rather than mirroring implementation. This re-review found no remaining actionable runtime defect in scope. The parent-reported complete Flutter1119pass/6declaredskip, Deno186 and analyzer0 results were not independently rerun in full; this review independently reran the related checks listed above.

**APPROVE — unified runtime correction and canonical worker acceptance only.** No blocking or open findings remain in this review. Pending benchmark adapter changes, corrected configuration freeze, benchmark comparison/results, final platform build receipts and primary physical Field Evaluation are outside this approval. No merge, deployment, scientific superiority or whole-application independent validation is implied.
