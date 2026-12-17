# Activity verification pipeline upgrade — local worker handoff

Task: task_88b85f810b45. Dispatch: ctx_62efc6397b56.
Maker: term_bb70b9eb-3568-4a90-a1e4-0a46d4b484bc. Date: 2026-12-14.
Baseline: 7c660d68, supplied explicitly by the coordinator after the initially
created worktree at 067b3591 lacked the eligibility implementation.
Branch: DB-Ducbao113/activity-verify-e2e. Local candidate only; no remote push.

## Scope and authority

The dispatched task is the implementation contract: extend corroboration for
indoor walking/running and outdoor cycling, bind complete canonical energy,
and retain server ownership and metric binding. This is a continuation at
Developer Gate 5, with backend-developer and flutter-developer capabilities.
Independent code review, security acceptance and live release remain with the
coordinator and their assigned reviewers. No helper workers were started.
No UI copy, responsive layout, migrations, authentication or processing RPCs
were changed. Existing architecture and numeric binding conventions were reused.

Agent Company OS root: /Users/baobungbu/Vibe Coding/agent-company-os.
Methodology commit: f32d96450f27bbc00a0853ac49b1eeccf005075d.
The filesystem skill discovery found 68 skills excluding the virtual environment.
Selected: skills/developer/SKILL.md, skills-it/skills/backend-developer/SKILL.md,
skills-it/skills/flutter-developer/SKILL.md; intake was inspected for continuation
routing, and the local Orca orchestration skill was used for worker mail.
The authoritative dispatch forbids push and deployment, superseding the generic
AGENTS.md publication instruction. Fetch origin succeeded; origin/ekf does not
exist in this clone. The coordinator authorized the clean baseline reset.
No PROJECT-PROFILE.md, task STATUS.md or approved gate/spec artifacts were found
in this worktree. MASTER_RESEARCH_PLAN.md and RESEARCH_EXECUTION_STATUS.md were
present on the initial main baseline but absent on the selected baseline.
No independent gate PASS or scientific acceptance is claimed here.

## Full verification chain audit

1. Record stop freezes sensor state and the finalization snapshot, saves the
   original UUID locally, then publishes the finished UI state. See
   record_session_lifecycle_feature.dart and workout_session_finalizer.dart.
   Saving a workout remains separate from whether it earns credit.
2. Mobile DefaultRecordRemoteSessionSync uses the durable local outbox;
   web flushes raw evidence after creating the remote workout shell. A failed
   raw upload or queue operation does not mark the session synced.
3. WorkoutRepositoryImpl._uploadPendingWorkouts checks the active owner, saves
   the shell, uploads GPS/steps, requires the raw backlog to be empty and the
   declared GPS custody to match, then enqueues deterministic processing.
   Checkpoint-scoped evidence is preserved; account changes cancel recovery.
4. WorkoutProcessingRemoteDataSource enqueues workout_processing_jobs using
   deterministic_finalize and handles existing jobs/unique-index races.
   workouts-end also supports server enqueue; the lifecycle trigger and raw
   evidence revisions provide later reevaluation rather than client credit.
5. The worker requires an authorized internal dispatch request and matching job
   nonce, claims the job, pages raw evidence, scopes checkpoints, and defers
   incomplete uploads within its existing retry budget. computeCanonicalMetrics
   validates the canonical adaptive archive and coverage independently of credit.
6. evaluateWorkoutCredit independently replays outdoor raw GPS. Only an integrity
   checked adaptive snapshot with matching declared raw counts and recorded
   distance is exposed to accepted-edge alignment. Canonical caloriesKcal is now
   passed explicitly to assessAchievementEligibility, rather than reading an
   arbitrary client-supplied calorie field inside the eligibility policy.
7. Outdoor walking/running retain the existing platform-step and replayed-GPS
   alignment gates: sustained support >=30 s and >=100 m, 100/140 spm cadence,
   zero unknown active time, compatible clocks, no reversal, no dropped or
   abnormal moving segments, and selected scientific reconciliation. Each
   archived positive edge must match the replay; aggregate totals cannot replace
   interval alignment. Stationary spans do not earn outdoor duration/PR credit.
8. Indoor walking/running now require >=30 s of nonoverlapping in-session OS
   step intervals, valid cadence for each interval, exact declared/recorded step
   counts, and a consistent active/moving/stationary/pause partition with aligned
   step coverage and compatible clocks. Workout/steps are credited; distance is
   optional and bound only when positive finite and available/partial_estimate.
   Duration binds the recorded active duration to the nonpaused wall span; PR
   follows duration. Indoor distance is an estimate, not an independent measure
   of stride length. Outdoor cycling applies the same GPS replay and edge gates
   without requiring or crediting steps. Indoor cycling still abstains.
9. The worker submits metrics, eligibility and job completion through the existing
   service-only atomic publication RPC with nonce/raw-revision fences. Late raw
   evidence suspends old credit and requeues evaluation. ScientificResultMetadata
   reads dedicated server eligibility columns, stripping client route/audit
   verdicts. WorkoutEligibility accepts only server authority and complete typed
   contracts, checks all enabled scalar bindings against the canonical session,
   rejects mismatches, and suppresses contradictory duplicate snapshots.

Calories are credited only for a finite positive canonical value with coverage
metric_availability.calories == available; partial/unavailable energy stays false
with a null binding. The client now accepts positive bound calories using its
existing float8 serialization tolerance. It also accepts indoor step credit when
distance is disabled, while still requiring a workout and either distance or step
support. No permissions are inferred from sport labels or displayed metrics.

## Verification evidence and requirement mapping

All coordinates and owners in the integration fixtures are synthetic. The new
integration tests call the real computeCanonicalMetrics and evaluateWorkoutCredit
functions; they do not mock the eligibility decision. Handler tests in the wider
suite use existing test doubles. These results are local code verification,
not a live database transaction, production worker, field workout or device E2E.

| Requirement | Test coverage | Local result |
| --- | --- | --- |
| Outdoor walk/run and energy binding | Policy and canonical-worker activity matrix; full replay alignment; elapsed and step bindings | PASS |
| Indoor walk/run | Both sports, OS source/count equality, cadence boundary, short/missing/stationary/low-cadence/overlap/coverage/clock rejection; optional distance | PASS |
| Outdoor cycling | GPS-only valid contract, steps false/null, inclusive movement floors, indoor abstention, raw count/replay/distance mismatch, abnormal speeds and dropped segments | PASS |
| Complete versus partial/unavailable calories | All five supported activity/mode combinations through canonical worker; positive, zero, negative, nonfinite and missing energy; client tampering | PASS |
| Server authority and forged metrics | Existing dedicated-column/route forgery regressions; new positive calorie bindings and client-authority rejection; duplicate/revocation and pending-save behavior | PASS |
| Recovery and achievements | Requested achievement_evaluator_test.dart and f1_record_sync_recovery_fixes_test.dart run unchanged | PASS |

Commands and observed output:

```text
# Before implementation, existing baseline suites:
deno test --allow-env --allow-read --allow-net backend/supabase/functions/deterministic-finalize-worker/
ok | 223 passed | 0 failed (1s)
flutter test --no-pub test/workout_eligibility_test.dart test/achievement_evaluator_test.dart test/f1_record_sync_recovery_fixes_test.dart
00:18 +69: All tests passed!

# RED: new policy tests, before behavior changes (only additive input type declared):
deno test --allow-env --allow-read --allow-net backend/supabase/functions/deterministic-finalize-worker/achievement_eligibility_policy_test.ts
FAILED | 14 passed | 4 failed (93ms)
# Failures: complete canonical calories; indoor walk/run; optional indoor distance;
# outdoor cycling. Expected valid/true, observed unverified/false.

# RED: new client tests, before parser changes:
flutter test --no-pub test/workout_eligibility_test.dart
00:00 +26 -2: Some tests failed.
# Failures: bound server calories for supported activities; indoor step credit
# without distance. Existing parser rejected both contracts.

# Additional baseline replay: new real-worker integration tests with exactly
# 7c660d68 index.ts and policy temporarily restored, then restored to the fix:
deno test --allow-env --allow-read --allow-net backend/supabase/functions/deterministic-finalize-worker/eligibility_credit_integration_test.ts
FAILED | 13 passed | 2 failed (177ms)
# Positive matrix and partial-calorie activity matrix failed on the baseline.

# GREEN: final complete worker suite (also includes all negative regressions):
deno test --allow-env --allow-read --allow-net backend/supabase/functions/deterministic-finalize-worker/
ok | 236 passed | 0 failed (570ms)

# GREEN: all three requested Flutter test files:
flutter test --no-pub test/workout_eligibility_test.dart test/achievement_evaluator_test.dart test/f1_record_sync_recovery_fixes_test.dart
00:12 +72: All tests passed!

flutter analyze --no-pub lib test
No issues found! (ran in 3.7s)

# From backend/supabase/functions/deterministic-finalize-worker:
deno lint
Checked 19 files

git diff --check
# exit 0, no output
```

Raw logs on this machine: /tmp/activity-deno-baseline.log,
/tmp/activity-deno-red.log, /tmp/activity-integration-red.log,
/tmp/activity-deno-green.log, /tmp/activity-flutter-baseline.log,
/tmp/activity-flutter-red.log, /tmp/activity-flutter-final.log,
/tmp/activity-analyze-final.log and /tmp/activity-deno-lint.log.
The movement boundary fixture uses exactly representable subdivisions to test
100 m inclusively without widening the existing floating-point movement gate.

## Live runtime/deployment inspection — NO-GO

Live deployment status: NOT DEPLOYED. Production Supabase was not contacted;
no production database, worker, dispatcher, credential or device state was
changed. No remote push was performed. Live source version and health remain
UNVERIFIED. No deployment command, production canary or migration was executed.

A concrete database compatibility blocker exists in
backend/supabase/migrations/202612070005_workout_credit_contract_integrity.sql.
is_valid_workout_credit_contract_v1 requires distance=true, calories=false and
calories_kcal=null, and has no canonical-calorie parameter. Consequently the
new calorie-enabled contracts and indoor contracts without distance would fail
publication against that schema even though the pure worker tests pass.
Do not deploy this worker alone. A separately scoped additive migration and SQL/
REST integration tests must bind calorie credit to the same row calories_kcal,
permit the reviewed indoor distance exclusion, preserve false/null exclusions,
positive/finite checks, server-only ownership and nonce/revision atomicity.
Existing migrations were left intact as required by the dispatch allowlist.

Before any authorized live verification:

1. Independently review the final worker/mobile contract and additive SQL upgrade;
   verify the actual target migration ledger, existing worker version, rollback
   pair and pending research release gates. Existing docs/eligibility/
   CREDIT_INTEGRITY_VERIFICATION.md already records a combined release hold.
2. Validate the compatible schema, RLS, atomic finish RPC, raw custody, late-evidence
   revision fencing and all activity/calorie contracts against an isolated actual
   PostgreSQL/PostgREST/Edge Runtime stack. These new contracts were not tested
   through the old SQL constraint in this task.
3. Inspect .github/workflows/deploy_supabase.yml and the documented recovery
   sequence. The workflow is manual and main-only with a production environment;
   it checks a release-hold file, secret presence, vault dispatcher configuration,
   migrations, schema contract, dispatcher pause/drain and signed worker canaries.
   No workflow was triggered here. Presence of the workflow is not authorization.
4. The configured function uses verify_jwt=false because authorizedWorkoutDispatcher
   performs dedicated internal authentication. Runtime requires SUPABASE_URL,
   SUPABASE_SERVICE_ROLE_KEY (or AETRON_SERVICE_ROLE_KEY), and
   AETRON_WORKER_DISPATCH_SECRET consistent with the dispatcher vault secret and
   project_url. Inspect names/configuration without exposing values.
5. Only after explicit release authorization, deploy matching schema/worker/mobile
   versions with dispatcher paused and claims drained, attest deployed source,
   run authorized synthetic full job/nonce/revision publication checks, then
   restore dispatch. A signed nonexistent-job noop checks authentication only;
   it cannot prove the deployed policy or calorie credit. Preserve original data.

Scientific limit: uploaded OS source labels are not cryptographic attestation;
GPS speed/heading cannot distinguish bicycles from all motorized transport.
The policy rejects existing abnormal segment/speed evidence and labels accepted
cycling as GPS corroboration, not pedal evidence or a validated transport-mode
classifier. Smartphone telemetry can be fabricated. Energy is a canonical
estimate, not calorimetry; indoor distance is a platform-supported estimate.
No accuracy, field acceptance rate or scientific readiness is asserted.

## Handoff state

Implementation and requested local checks are ready for independent review.
Release remains blocked by the SQL compatibility work and live verification.
The coordinator owns gate/spec reconstruction and independent acceptance; this
worker does not mark any gate PASS. The local commit is an unpublished handoff,
not publication on ekf or authorization for main.

Formal governance diagnostics: verify-spec: exit 1; verify-gate: exit 1.
The validators were run against this worker handoff receipt because no approved
spec/gate artifacts exist here; they correctly reject it as a substitute for
those artifacts (missing SPEC sections, canonical gate matrix, checklist and
independent checker). Logs: /tmp/activity-spec-validator.log and
/tmp/activity-gate-validator.log. These are unresolved governance checks, not
functional test failures or a passed acceptance gate. The coordinator must
reconcile the real upstream spec, artifacts and independent review.
