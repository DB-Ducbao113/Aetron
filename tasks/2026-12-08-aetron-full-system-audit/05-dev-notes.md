# Gate 5 — developer evidence (BLOCKED at independent review)

Owner: `developer` + `flutter-developer`.
Scoped defect P1: generic Internet checker falsely implies the
Field RC's private Supabase LAN origin is reachable. The owner code is
`lib/core/providers/connectivity_providers.dart`; upload retry
consumer in `workout_providers.dart` remains unchanged.

## Work units and evidence

1. **RED:** new `test/field_backend_reachability_test.dart` failed
   with missing `isBackendOriginReachable` and
   `backendReachabilityStream` symbols. Recorded in ignored
   `build/architecture-audit/field-backend-reachability-red.log`.
2. **Minimal correction:** field-only health probe, 3-second timeout,
   status distinct transitions at 15-second sequential intervals;
   ordinary builds use the original Internet checker.
3. **GREEN:** four field-mode tests PASS, including injected compile
   flag and actual isolated local QA health endpoint:
   `build/architecture-audit/full-system-field-mode.log`.
4. **Regression:** 86/86 focused tests, Dart analyzer zero errors,
   architecture 14/14. Complete unfiltered Flutter suite executes
   1,521 test identities, with the two unchanged original Isar failures.
5. **Build/Field:** source commit `cf9ff3f0`, documentation source
   `d2c8fa5f`; subsequent web-compatibility source fix
   `ffb6c13a` isolates `dart:io` behind conditional native import.
   Flutter Web release build PASS, native Field mode tests 4/4 PASS.
   Final signed Field RC6 is built from `ffb6c13a`.

Scientific engines, raw IDs, database schemas, backend worker
contracts and regular production connection behavior were preserved.
The full Flutter suite run during parallel Xcode compilation recorded
an additional benchmark latency failure without altering its threshold;
the same isolated benchmark passed and the uncontended full suite
returned to 1,494 passed, two original Isar failures and 25 skipped.

## Reviewer handoff

The tool rejected independent worker allocation with
`WORKTREE_STORAGE_UNAVAILABLE`. The maker cannot independently
approve its own source. See `05-code-review.md`; Gate 5 remains
unapproved regardless of local tests.
