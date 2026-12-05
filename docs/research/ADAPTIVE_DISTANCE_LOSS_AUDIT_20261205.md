# Independent distance audit — baseline 74b190e

Reviewer: independent_audit (read-only source audit; no implementation authored).
Source pin: `74b190edf61bbd0d5612387dfbf68cede61d1efa`.
Isolated diagnostic checkout: `/private/tmp/aetron-distance-audit-20261205`.
Original implementation checkout was not modified. No commits, pushes or raw coordinates are included in this evidence directory.

## Findings

**[SHOULD FIX] Recovery bypasses GPS quality admission.** `lib/features/workout/domain/services/workout_tracking_engine.dart:401` returns `resetAnchor` when a reset is pending, before the accuracy/hard-speed checks at430/440. A Walking recovery fix with100m reported accuracy is accepted as an anchor although the activity maximum is50m. Independent regression fails with expected `skip`, actual `resetAnchor`. Move safety admission before reset authorization and verify repeated rejected fixes followed by valid recovery. This pre-existing defect matters to the latest valid-recovery requirement; it does not explain the large missing Caramaschi spans by itself.

**Nantes same-timestamp gains are valid co-timed observations.** `engine_replay.dart.in:68–75` copies existing distance into step snapshots; only GPS processing adds metres. At218000ms a step snapshot reports226.96803675066215m, then GPS closes217000–218000ms and adds1.4039676845085378m. At358000ms the equivalent357000–358000ms GPS interval adds0.7281969513588301m. Total2.1321646358673547m. Neither step event adds distance. These two gains are not duplicate accounting. `evaluation.py:219–245` merely compares adjacent exported snapshot timestamps and currently calls the sum “suspected duplicate distance.” Preserve the coincidence diagnostic and distinguish interval reuse/overlap using credited-event IDs and capture spans. Do not remove valid GPS distance to zero this diagnostic.

**Caramaschi8_4 is dominated by an observed GPS outage.**45GPS fixes,42accepted. Raw geometry657.127298m; removing raw gaps leaves104.773731m; admitted non-gap geometry97.993567m; actual Kalman distance86.994636m. The361.436s gap spans548.011834m and another19.663s gap spans4.341733m. No gap chord should be restored. Heading/tiny rejection and reanchoring account for6.780164m of further raw-geometry difference; filtering accounts for10.998931m. Selected stationary suppression is zero.

**Caramaschi3_8 combines sparse input, temporal inconsistency and conservative rejection.**34GPS fixes,27accepted. Raw geometry181.826565m; non-gap102.533516m; admitted non-gap46.471079m; actual Kalman42.761704m. Fourteen raw gaps total112.022s and79.293049m in excluded chords. Five heading rejections trigger five zero-credit next-fix anchors; rejection/reanchoring difference56.062437m and Kalman reduction3.709375m. Selected stationary suppression is zero. Publisher metadata duration177s agrees with GPS0–177.269s, but native events extend to370.137s and `testEnd` is371.535s. Whole-recording wheel reference541m has no timed wheel trace. Therefore the359.173435m difference between total wheel truth and raw GPS path cannot be identified as Kalman loss. Retain this difficult recording and explicit reference/input timing limitation.

The heading rule (`workout_tracking_engine.dart:544–563`) rejects a direction reversal over120degrees whenever the segment is under20m, irrespective of precision or temporal corroboration. That conservatively removes possible genuine turns in short walking routes; the available final-only reference cannot establish which rejected3_8 points are real. A precise known U-turn fixture is useful development verification, but no recording-specific threshold change is justified by this audit alone.

## Verification and reproducibility

Commands run:

```sh
git worktree add --detach /private/tmp/aetron-distance-audit-20261205 74b190edf61bbd0d5612387dfbf68cede61d1efa
flutter pub get --offline
AETRON_BENCHMARK_INPUT=/private/tmp/aetron-distance-audit-input.json AETRON_BENCHMARK_OUTPUT=/private/tmp/aetron-distance-audit-output.json flutter test --no-pub --concurrency=1 --reporter expanded test/independent_distance_audit_test.dart
flutter test --no-pub --concurrency=1 --reporter expanded test/independent_recovery_quality_test.dart
```

The first test passed (one batch/three recordings), reproducing all published final totals exactly. The second intentionally failed (one regression), establishing the quality bypass. The instrumented harness is archived as `diagnostic_replay.dart`; it is the existing74b190e benchmark template with additional event/decision/span diagnostics, not a replacement algorithm. The minimal failing regression is `recovery_quality_regression.dart`. `aggregate_audit.json` contains exact numerical decomposition and command evidence. Inputs were obtained through the existing adapters, stored only in scratch outside this evidence directory, with labels/references removed before replay. Raw Haversine is a source-geometry diagnostic, never independent ground truth.

## Proposed regression cases

1. Pending recovery/reset plus invalid accuracy or hard speed remains rejected; repeated bad fixes never authorize GPS; a valid fix anchors recovery without crediting its gap.
2. Co-timed step snapshot followed by GPS interval closure preserves valid GPS distance; swapping co-timed event order leaves final total unchanged.
3. Repeated GPS capture timestamp cannot close a second GPS interval; reused interval IDs and overlapping credited spans are detected separately from output snapshot coincidence.
4. Long missing GPS spans never produce chords; subsequent valid spans still accumulate; absent fallback inputs remain explicitly unavailable.
5. A precise, physically plausible known U-turn exposes the current direction-only rejection behavior for bounded development assessment without dataset-specific tuning.

## Scope and verdict

**REQUEST CHANGES for the recovery quality guard.** No duplicate fix is warranted for the two Nantes observations. Most8_4/3_8 loss is explainable by missing observations and conservative admission; no change to the selected Kalman equations or gap policy is warranted by these results.

This is domain-bridge verification. It does not establish complete Record source ownership, physical sensor accuracy, canonical persistence or mixed-route performance. Those require the integrated Record tests and physical evidence requested by the owner. No raw dataset eligibility or truth was changed, no missing route was inferred, and no application-wide approval is given.
