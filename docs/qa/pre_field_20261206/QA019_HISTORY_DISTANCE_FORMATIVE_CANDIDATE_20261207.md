# QA-019 adjacent History period-distance truth — candidate, 2026-12-07

**Disposition: UNMERGED EXPERIMENT / INDEPENDENT REVIEW REQUIRED.** This is a verified source-level candidate in isolated `/aetron/.agent-qa-history-truth-20261207`, based on `b7e6897ffdfc386a96dae8d6699660b78f0390f5` from `research/adaptive-tracking`. Reviewable **local-only detached commit**: `dffcc82592b3c08fd08f1390ef07321cc5bd31d5` (not pushed or merged into the selected runtime). It does not close `STATS-07`, `HIST-04`, QA-019 or any native case. It does not alter a canonical workout metric, the active Native Pedometer or GPS tracking. The app field readiness gate remains NOT READY.

## Evidence that drove this experiment

On a separate authenticated Android QA Debug app with native Walking/Running Save, History presented a **`0.0 KM` period total** while individual workouts presented unsupported/unknown distance as `-- KM`. The actual selected History aggregation added every stored `distanceKm` as if each scalar had measurement support, including legacy unqualified zero and malformed coverage. An isolated test of a legacy-zero-only saved History record independently reproduces `0.0` in the period telemetry: RED `test/kinetic_calendar_screen_test.dart`, test name `legacy zero-only History leaves total distance unavailable`, result **1 FAIL**; private log `.qa_history_red.log`, SHA-256 `2cc6c7552b1596c45758444753b602b8377b9cca70cb63dcd12f16731e53baa3`.

## Implementation proposed for independent source review

1. In `lib/features/history/presentation/screens/calendar_screen.dart`, resolve each workout's versioned measurement coverage. Add only finite nonnegative values passing the existing distance display gate; never add malformed, unavailable or nonapplicable scalar. Treat a legacy/unspecified **zero** as unsupported rather than measured zero. Preserve finite legacy positive scalar as compatibility data but mark the period incomplete, without upgrading it to verified. Treat explicit `available` **zero** as measured zero, and supported `partialEstimate` as a partial subtotal. Suppress claimed aggregate pace when any contributing workout lacks full distance support.
2. In `lib/features/history/presentation/widgets/kinetic_history_telemetry_bento.dart`, expose `hasDistance` and `distanceIncomplete` on the view-only summary. For all-unknown distance display `—` and `Unavailable`/`Chưa có dữ liệu`; for mixed/partial known values display the subtotal with `Partial distance`/`Dữ liệu một phần`. Preserve decimal number and km→mi unit conversion only on supported numeric data. Preserve app's existing period/workout counts and historical duration/energy calculations.
3. Add full `CalendarScreen` integration controls for legacy zero, confirmed measured zero, malformed positive scalar, partial-estimate coverage, plus a 320×640/1.3× text-scale unit-and-language matrix (VI/EN × km/mi). Use the repository's *existing independent* P6 coverage fixture payloads `V02_confirmed_zero_gps_stationary` and `V03_partial_oak_wall_reversal_walking` instead of inventing coverage evidence.

The three-file candidate's post-format, post-responsive-test `git diff --binary` SHA-256 is **`fcd40c41800780cf01da1b71b0774cdbc362d585e6909a7d3c66f57a39f9650d`**. This hash labels only the isolated review diff; it is not a selected runtime fingerprint or physical build identity.

## Actual available validation

| Test | Result | Boundary |
|---|---|---|
| RED legacy-zero CalendarScreen before source correction | **1 FAIL**, misleading `0.0` displayed | Actual source defect reproduction at host widget level |
| Candidate full `test/kinetic_calendar_screen_test.dart` including responsive 320px/1.3×, VI/EN, km/mi | **16 PASS, 0 FAIL**; log SHA-256 `509928026e89f343b6911b649015e4cd35499735a19c26b6da1cde976d658d15` | Candidate widget/integration only; no native install |
| `flutter analyze --no-pub` after latest source/test patch | **0 issues**; log SHA-256 `69481981c1a55b54f55e8fd8a21c41454f25f001a17a11e455ea1091a93d7637` | Analyzer; unmerged worktree |
| **Final** standard Flutter suite after the additional 320px test (same source) | **1229 PASS, 6 SKIP, 0 FAIL**; log `.qa_history_final_full_flutter.log`, SHA-256 `3e260ccfaa934e3e75348829727a7349ba67846791c4cdce2aa099cfe505ec4f` | Source-level regression only; no signed native application run |
| Selected-source backend Deno worker/measurement/security controls | **100 PASS, 0 FAIL** | Read-only local tests; no server worker dispatch |
| Selected-source Python integrated System Benchmark contract/field importer | **122 PASS, 0 FAIL** | Contract and synthetic fixtures; not real field performance |

## Required independent review and native acceptance

Review `isLegacyZero`, explicit available-zero, positive historical compatibility scalar, incomplete/mixed periods, prior-period comparisons, local timezone ranges and future workout exclusions. Keep QA-019 weekday/Analytics card candidate from the separate `QA019_WEEKDAY_DISTANCE_CANDIDATE_REVIEW_20261207.md` under `REQUEST_CHANGES`: its known partial/zero/previous-period problems are **not** fixed by this History-only candidate. Coordinate a single truthful measurement policy across the actual History and Analytics surfaces before integrating. Native test must use authenticated E/Z/S independent source labels in both languages, Week/Month/Year, old/future exclusions, km/mi, safe backend reconciliation and selected app visual constraints.

Original private Android UI/Isar/backend captures and actual source snapshots are described in `QA_RESUME_20261207_EXECUTION_RECEIPT.md`; they cannot be upgraded to a native candidate PASS because this code has not been installed there. Independent reviewer access was unavailable from this Chat On Steroids session (`AGENTS_NO_CHAT`); no independent audit was fabricated. Do not stage or merge this experiment into selected `research/adaptive-tracking` without a separate review. Canonical 277 lab and 16 physical case statuses stay unchanged.
