# Refinement: November P01/P02 on the December application

Owner direction: prioritize product functions, restore the tuned November EKF + P02 candidate on this isolated refinement branch, retain December's integrated architecture and keep alternatives available. Do not merge to dev/main or deploy before verification.

## Evidence and scope

Historical report: [P01/P02 active runtime, November 18](https://github.com/DB-Ducbao113/Aetron/blob/2469d381c3d90a6abf2d39943bb18b456661cdcf/docs/research/P01_P02_ACTIVE_RUNTIME_20261118.md). The TU Wien component replay reported 1.336400% adjacent matched path distance error and 3.431657 m position RMSE for coordinate-bearing P01 + tuned P02, versus 4.150474% and 2.113212 m for raw GPS. It was exposed Walking development evidence, not total workout MAPE, independent validation, or proof across sports. The historical Cycling SnapperGPS comparison was unfavorable to AEKF (P01 + EKF 13.412%, P01 + AEKF 15.180%, adjacent-distance metric on a limited common mask). Source confidence was a proxy and speed/heading were missing.

## Small integration change

- Keep the current P01 admission, raw persistence, GNSS continuity, D1/H1 safety, EKF and AdaptiveGnssCorrectionEngine implementations; do not copy the old app.
- Default Walking, Running, Cycling on this branch to the existing 4-state EKF with P02 enabled, coordinate bearing fallback and constructor process noise std 0.6/1.2/0.5. Native course is not used in this candidate's smoothing, and its raw recording is retained. Use the existing 2 m coordinate-bearing gate.
- Candidate identifier: `aekf_4state_p02_bearing_ledger_v1`. This identifies a new integration, not the exact historical runtime or a validated improvement.
- Feed eligible corrected GPS edge distance through December's existing selected-distance path into AdaptiveDistanceLedger. Preserve the P02 stationary guard, effective measurement accuracy and the exclusive source/interval rules. Recovery/segment breaks do not credit missing distance.
- Keep pedometer (including native distance/step estimation), IOD, source arbiter, ledger, finalizer, UI, local database, backend and prior outdoor processors. The canonical contract checks interval/totals consistency, not independent server re-execution of P02 or physical accuracy.
- December comparator: build with `--dart-define=AETRON_USE_DECEMBER_GPS=true`. Explicit old debug algorithm overrides remain available when the December comparator is not selected. Existing explicit GpsSmoothingService constructor callers retain their original behavior.
- This increment does not restore the November save-time distance recomputation. The December ledger is the distance authority. It also does not change thresholds, fit new parameters, or modify production Supabase.

## Verification gate

Added candidate-selection, coordinate-bearing independence, stationary and reanchor tests; preserved December-specific tests by selecting that comparator explicitly. Flutter/Dart SDK is unavailable in the authoring environment, so these tests, compilation, actual Record replay, physical pilot and worker/hosted parity have not been executed. Before collecting evaluation data, run:

```sh
flutter analyze
flutter test test/gnss_research_runtime_selection_test.dart test/production_build_config_test.dart test/gps_smoothing_service_test.dart test/gnss_correction_runtime_integration_test.dart test/quality_aware_gps_admission_test.dart test/adaptive_canonical_integration_test.dart test/gps_raw_signal_continuity_test.dart
```

Run existing Record lifecycle replay and compare both profiles against identical input sessions, including recovery, pause, weak GPS and stationary. Verify local and hosted canonical results in an isolated environment; do not requeue production workouts. Complete WP01 receipt/heading-accuracy capture and trial replay connection before measured outdoor trials. Use three separately collected outdoor activity groups with measured wheel distance for development and withheld evaluation. Field-test indoor and switching directly. No claim that the old 1.34% transfers to this implementation.
