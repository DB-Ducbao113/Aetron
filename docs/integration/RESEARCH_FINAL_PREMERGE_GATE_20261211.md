# Research/final-refinement — pre-merge gate

Status: **BLOCKED**. This is a source-and-test review, not a merge approval.

## Follow-up cleanup on research (2026-12-11)

These are later verified results; earlier findings below describe the pre-cleanup baseline.

- Preserved the exact dirty P01/EKF/P02 research source as a checkpoint. Historical comparator code and the product's validated measurement engine were not merged.
- Brought over the product's verified native-step custody/fixture-clock contract, GPS eligibility evidence, and WP12 expectations. WP12 replay: **70 PASS**, previously four failures.
- Moved trajectory preparation and coverage/calorie assembly from the finalizer into separate cohesive helpers. Moved diagnostics and iOS Live Activity publishing out of the record notifier. The finalizer fell from 892 to approximately 502 lines; the notifier remains a large coordinator and is **not** fully decomposed.
- Extracted navigation routes, history state and Aetron design tokens. Moved GPS gap model into the domain; all cyclic imports and the domain-to-presentation dependency were removed.
- Built `scripts/architecture/run_checks.py` with Dart AST source inventory, boundary checks and 13 negative/positive controls. Result: **326 Dart files, zero import cycles, zero boundary violations; 13 tests PASS**.
- `flutter analyze --no-pub`: **PASS, no issues**. Self-contained suite `flutter test --no-pub --exclude-tags external-data --concurrency=4 test`: **1,369 PASS, 6 SKIP, zero FAIL**.
- Remaining design debt: roughly 3,200 lines in `record_providers.dart`, explicit research comparator modes, external datasets/device evidence and Algorithm Lab still pinned to a different worktree. These must not be labeled fully clean or scientifically validated. No product/fix_fe merge.

## Source custody

- Canonical product: `integration/final-system-rc` at `a1f9f49d` (unauthorized fast-forward reversed).
- Research: `research/final-refinement` at `b30d0fa2`, plus 19 modified tracked `lib/test` files, one untracked P01/P02 test and separately modified `AGENTS.md`.
- Isolated copy: `review/research-final-audit-20261211`; copied only the 19 research source/test edits and the new P01/P02 test. Original research, product, and fix_fe worktrees are not modified by this review.
- Relative committed history: product has 69 exclusive commits; research has one exclusive commit. Product also has newer database, raw-custody, eligibility and finalization contracts. Do not merge whole branches or replace this newer product baseline.

## Verified

- `flutter analyze --no-pub` on the actual dirty research checkout: **PASS**.
- 9 selected suites covering P01/EKF/P02, GNSS correction, preprocessing, startup lock and distance admission: **53 PASS**.
- Broad self-contained suite `flutter test --no-pub --exclude-tags external-data --concurrency=4 test`: **1,365 PASS, 6 SKIP, 4 FAIL**.
- WP12 replay, independently rerun: **68 PASS, 4 FAIL** on dirty research and on clean committed `b30d0fa2`; **72 PASS** on canonical product `a1f9f49d`.
- All four WP12 failures are pre-existing on the committed research baseline, not demonstrated to have been introduced by the current uncommitted 19-file changes.
- Product commit `7d435445` reconciles the four replay expectations with strict verified-vs-observed step custody, prevents crediting uncorroborated native counts and fixes fixture-clock alignment. Carry over its validated behavioral contract, **not** blindly its historical diff.
- A non-mutating Dart AST import scan of research found **318 Dart files, 1,203 edges and 3 import cycles (20/4/2 files)**.
- `dart format --output=none --set-exit-if-changed` found one unformatted research test: `test/trajectory_preprocessing_runtime_integration_test.dart`.

## Clean Code blockers

1. `record_providers.dart`: 3,314 lines, 49 imports, function body up to 359 lines and decision complexity up to 91. Still mixes sensor acquisition, filtering, distance/source policy, persistence and notifier/UI coordination.
2. `workout_session_finalizer.dart`: 892 lines, largest method 608 lines and decision complexity 112. Batch trajectory, canonical accounting, raw custody and archive preparation need test-backed ownership boundaries.
3. `gps_smoothing_service.dart`: 725 lines, with nine algorithm variants including optional historical comparators in a product-facing file. Default activity factory is four-state EKF plus P02 bearing ledger; optional alternatives require caller and test inventory before relocation.
4. Three import cycles remain, including a 20-node navigation/notification cycle crossing `lib/core`, plus shared Aetron UI (4) and history widgets (2).
5. The root `AGENTS.md` has contradictory Orca effort directives (`high` and `xhigh`); resolve independently from runtime code.
6. Algorithm Lab `build.py` is explicitly pinned to `.worktrees/unified-core-recovery`. Its `--audit` and `--check` PASS, but it does **not** review dirty research. **17/35 lessons** reference paths modified in research. Do not claim that site documents the active scientific candidate.

## Verified runtime and outstanding evidence

- Record selects `gpsSmoothingFactoryProvider` on start, then `GpsSmoothingService.forActivity(activityType)`.
- Walking, Running and Cycling default to `ekf4State`, P02 correction and exclusive bearing-based distance. Comparator factories and flags are opt-in; names in source alone do not prove active runtime use.
- Modified P01 processing, startup-lock seeding, shared correction engine, covariance handling, GPS gap decisions and finalizer input sanitization passed focused automated tests.
- **Not yet verified:** new research against product's latest raw-custody/eligibility and backend contracts; complete production regression suite after rebasing; field GPS error, indoor/outdoor switch, physical anti-shake, native iOS/Android sensor lifecycle, latency/resource use and external-data benchmarks.
- No scientific algorithm promotion, destructive cleanup, production release or merge is authorized by these results.

## Exit gates before any merge

Resolve WP12 contract drift against the latest product source, eliminate import cycles, reduce the two oversized coordinators without changing measurement results, inventory/remove or isolate optional comparators only when safe, update Algorithm Lab from the exact selected source, pass focused and whole-suite tests, and establish physical-device evidence separately. Keep the canonical product and user-owned dirty worktrees untouched until an explicitly approved integration.
