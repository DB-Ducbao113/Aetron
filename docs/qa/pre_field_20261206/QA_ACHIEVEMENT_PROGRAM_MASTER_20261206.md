# QA: Program Master completion evidence guard (2026-12-06)

**Status:** Isolated source fix, pending independent code review and rebuilt native QA execution. QA Lead retains ownership of `cases.json`, release decisions, commits and pushes. This document does not upgrade PROF-06 or the pre-field gate.

## Defect and observed native evidence

At Android Debug `1.0.1(6120613)` the QA account with ten saved outdoor workouts displayed **4/18 unlocked badges**, including **Chiến Binh Giáo Án / Program Master**. The badge advertises *Complete a structured training program*. The QA workouts have ordinary GPS data and lap splits; there is no independently recorded program completion. A real native Badges screenshot shows the falsely unlocked badge: private evidence `qa-evidence-20261206/captures/ANDW2-20261206-PROF06-6120613-vi-all-scroll-2.png` (full native UI tree with the same basename and `.xml`). Filter screenshots for earned and unearned categories and Records are indexed in `ANDW2-20261206-PROF06-6120613-native-badges-receipt.json`.

Before this fix `AchievementEvaluator.evaluateAchievements` used `hasAiSync = any(lapSplits.isNotEmpty || gpsAnalysis.validDistanceKm > 0)` to unlock `program_master`. These are ordinary workout telemetry conditions and say nothing about completing a guided program. This caused the observed false unlock.

## Persisted data contract audit

- `lib/features/workout/domain/entities/structured_running_program.dart` and `running_programs_screen.dart` define four guided programs and their steps. They define a program specification, not a completion record.
- `lib/features/workout/presentation/screens/record/record_screen.dart` holds `_isGuidedProgramCompleted` and step progress in widget state. Finishing the last interval sets this transient flag; manually skipping the final step also sets it. Neither path commits a validated completion event.
- `WorkoutSession` has no program ID, completed steps, status or completion timestamp. `LocalWorkout` (Isar) and `WorkoutSessionModel` (remote mapping) contain no such fields, and `workout_session_finalizer.dart` cannot persist a completion event in the workout it constructs.
- `routeMatchMetricsJson` is algorithm/route metadata with no defined authenticated program-completion schema. A user-supplied or unrelated JSON key must not be treated as proof.

**Resolution within ownership:** Keep the existing `program_master` badge and its title, target, tier and description, but calculate `currentValue: 0` and `isUnlocked: false` while no authoritative persisted completion proof exists. Removed the misleading `hasAiSync` predicate. All other badge predicates and the 18-badge catalog are unchanged. No schema, backend, UI, account or QA fixture changes.

**Future unlock requirement:** A separate design must define a durable, owner-bound program-completion record with a known program ID/version, sufficient step completion evidence, completed timestamp, skip policy, and synchronization/reconciliation semantics. Then the evaluator can use verified data from the authoritative source. Workout distance, ordinary lap splits, GPS analysis and unvalidated freeform JSON are insufficient.

## Regression evidence

From clean QA source `1dcf0516`, `test/achievement_program_master_evidence_test.dart` was introduced *before* modifying the evaluator. The three tests failed RED because the old evaluator unlocked Program Master on (1) splits plus GPS, (2) either signal individually, and (3) unvalidated route metadata. After the guarded implementation, the new three tests passed. Existing evaluator, achievements screen and structured-program tests passed in the same focused run: **14/14 PASS**. The ordinary outdoor-workout fixture confirms legitimate First Signal and GPS Locked still unlock, the badge catalog remains 18, and Program Master remains locked with zero progress.

The first post-fix test run had an independent test-fixture time-of-day error: UTC 13:00 maps to evening locally and unlocked the unrelated Night Strider badge. The fixture was corrected to local noon; final focused run passed all 14 tests. No production rule was weakened to hide this failure.

## Risks and native acceptance still outstanding

- Removing a false unlock from the computed catalog may change the QA account's visible total **4/18 → 3/18** and badge progress or next-milestone placement. This is the expected correction, *not* a tested native result. Previously displayed earned status will disappear after a rebuilt app loads the same saved account; do not modify the underlying workout data.
- Users who truly completed a guided program in the current version will not receive this badge until the product persists verifiable completion evidence. There is presently no reliable way for this evaluator to distinguish those users. This limitation is deliberate and documented; it must be fixed with an explicit completion contract rather than telemetry heuristics.
- PROF-06 remains subject to **independent source review, a new provenance-matched Android APK, same-account native screenshots/XML showing Program Master locked and corrected badge count, and verification that other earned/unearned filters and Records still work**. The old Android screenshot remains accurate evidence of the pre-fix defect only.
- No claim of physical activity accuracy, backend/program persistence, native PASS or QA release readiness follows from unit tests.

**Files in isolated candidate:** `lib/features/profile/domain/services/achievement_evaluator.dart`, `test/achievement_program_master_evidence_test.dart`, and this document. No commit or push authorized for this worker.
