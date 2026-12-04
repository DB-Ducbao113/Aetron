# Automated Walking motion-integrity checkpoint

**2026-12-03 · Integrated on `ekf` after Phase 1 (`0b5c763`).** The candidate from [walking_stationary_oak_candidate_20261203.patch](walking_stationary_oak_candidate_20261203.patch) (`sha256: 54910e028ca6609b997601c799918c9f19a586fc75bdf6ed3d97aa53abbeedb1`) was independently re-verified across all 203 Caramaschi Walking workouts (`0` diffs vs selected control `ex-w-15552`, `0` triggers of `forestOak_stationary_observational` on Caramaschi) and integrated into `ekf` together with the matching `forestOak_stationary_observational` exclusion in the Deno deterministic finalizer. Targeted Flutter (`62 passed, 1 skipped` [env unset], `0 failed`), `flutter analyze --no-pub` (`0` issues), Deno worker (`153 passed, 0 failed`), and live PostgreSQL + PostgREST + Deno HTTP reconciliation (`STOCK_PG_OAK_OBS_OK`: `raw_step_intervals=2`, canonical `steps=3`) all passed. Missing-GNSS nuisance scenarios (including ShakeUnlock) remain explicitly unmasked (`G08` open). The frozen factorial archive retains its original pins. [Frozen scope](ARCHITECTURE_AWARE_FACTORIAL_PROTOCOL.md) · [Final factorial summary](ARCHITECTURE_FACTORIAL_FINAL_SUMMARY_20261203.md)

## Failure and scope

Forest Oak estimates a rounded count per bout and supplies inferred motion spans. A standing phone shake can provide rhythmic acceleration even with zero purposeful locomotion. In a fresh stock-detector spot check of the existing fixed WP-07 fixture, the first registered standing diagnostic again produced **7** steps against its structural zero reference. The first hand recording for each of the two Oxford participants produced 326/338 against labelled counts of 326/340. These three spot checks matched archived author-port counts. They exercise detector behavior without GNSS. The prior matched runtime archive records Walking positives in **78/290 standing and 77/290 seated** ShakeUnlock workouts. Across both postures 108 workouts saved positive client meters, which the worker rejected. The existing V2 SVM and RF-40 trials suppressed nuisance counts and lost genuine Walking counts, with the paired qualified CiTIUS validation MAE worsening from 2.60 to 4.63 and 4.67 steps per bout. [WP-07 records](wp07_results_20261201.json) · [Runtime nuisance audit](CLOSURE_INTEGRITY_AUDIT_20261203.md#false-step-and-stationary-motion-findings) · [Matched V2 retention results](v2_locomotion/INTEGRATED_FALSE_MOTION_RESULTS.md#genuine-walking-and-transition-evidence)

The targeted issue is the Record authority boundary. The stock `_onStepUpdate` checks the fresh stationary GPS lock when crediting Oak moving-time and fallback meters. It increments the official step count and cadence and forwards positive steps to the legacy environment and IOD before the distance guard. The same count reaches the raw step rows and can be credited independently by the deterministic worker. The stock Flutter test reproduced five credited steps inside an already bracketed stationary interval. [Record consumer](../../lib/features/workout/presentation/screens/record/record_providers.dart#L1777) · [GPS stationarity contract](../../lib/features/workout/domain/services/workout_tracking_engine.dart#L146) · [Worker step resolution](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L1470)

## Candidate

- Apply the existing qualified stationary GPS intervals to the **captured support of the whole Walking Oak batch**. A batch needs reported timing, an unchanged active GPS epoch, complete coverage of every valid span, and zero overlapping admitted GPS-motion edges. Its reported delta must equal the new cumulative increment. Use already ingested evidence and the existing five-second maximum span between paired stationary fixes. A single recent GPS fix cannot bracket a detector batch. There is no new threshold or classifier.
- Preserve the raw count under `forestOak_stationary_observational` and consume the cumulative frontier so that the observation cannot reappear as official steps during recovery. Exclude that exact source from canonical steps and from satisfying authoritative-step custody on the candidate worker. The candidate leaves partial, missing, mixed, future or clock-ambiguous support eligible under the existing Record path. Existing GPS distance ownership and fallback continue to apply. Native, Oxford, Running and Cycling stay outside the rule.
- The potential correction covers GNSS-backed stationary disagreement. ShakeUnlock supplies no synchronized GNSS in its nuisance recordings. It still exposes a detector-level issue in missing-GNSS conditions. G08 remains open. Carry this candidate forward only with paired final-app regression on the selected profile. A changed Walking count, source transition, motion support or distance may affect the frozen selection evidence. Review such differences separately and preserve the frozen results. The raw-source contract needs the matching worker before rollout, and storage/retry and owner-run physical tests still need evidence.

## Automated checks

The engineering replay reuses the existing Record clock and persistence seam with a fixed 12-second Walking timeline. It supplies 1 Hz stationary fixes through 6.1 s and an Oak batch spanning 2.1–5.1 s. It then supplies a partially unbracketed onset, a mixed batch spanning stationary and 0.35 m/s slow-motion evidence, and recovery at 0.8–1.2 m/s. Capture support and receipts are explicit in the patch. This is synthetic event/consumer evidence, with no human locomotion accuracy or hardware timing claim.

| Check | Baseline | Isolated candidate |
| --- | --- | --- |
| Targeted Flutter Record replay | Fail, stationary case returned 5 with expected 0 | 1 passed. Stationary raw 5, official 0, cadence 0, moving seconds 0 and step meters 0. Two unbracketed, three mixed-slow and four recovery steps produce nine saved steps. Recovery reports 66 spm and positive GPS distance. Captured worker inputs retain all 14 raw counts across four intervals with the stationary source explicit. |
| Deno worker regression | Fail, observation-only raw row returned five canonical steps with expected 0 | 51 scoped regressions passed, including standalone observational count exclusion, preservation of three real Oak steps and incomplete-authoritative-upload deferral. |
| Pure Dart core spot check | Exposed fixture SHA-256 `e6ef56c2a3ab1eb580919907c1ff6804f4a203b97334976993a8efc3fc50964b` | 3/3 archived author counts matched. First standing ShakeUnlock row and each participant's hand-held Oxford record. 0.76 s wall, 275,628,032 B process peak RSS. |

The red and green checks used the same stationary frames and expected result. Two later recovery fixes in the green test were adjusted from implausible GNSS jumps to stepwise displacements with corresponding speed. At 8.1 s stock Record had accepted 0.67 m on the unchanged slow-motion portion. The candidate reached 3.01 m at 11.1 s on the final recovery trace. The synthetic Record harness captures local persistence-boundary values and worker payloads, with Deno run against separate synthetic worker fixtures. A native Isar, database and hosted round trip for the new source remain untested. The isolated red/green Flutter runs checked host resource headroom before admission. The single cold compiler run sampled about 0.93 GiB process-tree RSS in one observation.

Reproduce from a clean detached copy of the pinned source with the locally cached dependencies. Apply the patch only in that checkout.

```sh
git apply --check docs/research/walking_stationary_oak_candidate_20261203.patch
git apply docs/research/walking_stationary_oak_candidate_20261203.patch
flutter pub get --offline
flutter test --no-pub --concurrency=1 --reporter expanded \
  --dart-define=FLOWFIT_DEBUG_LOCATION=false \
  --dart-define=FLOWFIT_DEBUG_MOCK_PLAYBACK=false \
  --plain-name 'Walking rejects fully bracketed stationary Oak counts and keeps recovery' \
  test/wp12_record_causal_replay_test.dart
deno test --cached-only \
  backend/supabase/functions/deterministic-finalize-worker/index_test.ts \
  backend/supabase/functions/deterministic-finalize-worker/equal_stamp_anchor_test.ts \
  backend/supabase/functions/deterministic-finalize-worker/future_at_receipt_audit_test.ts
```
