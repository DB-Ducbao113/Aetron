# Aetron workout eligibility — implementation and verification

Updated: 2026-12-07. Branch: `feat/workout-eligibility`; baseline `859a2e8d`.
This report describes the local candidate only. No production migration,
release, research worktree merge or production worker deployment occurred.

**Historical baseline:** the subsequent isolated credit-integrity candidate
supersedes the positive-evidence and contribution rules below. See
[CREDIT_INTEGRITY_VERIFICATION.md](CREDIT_INTEGRITY_VERIFICATION.md) for
the new contract, regression results, and current release decision.

## Contract and authority

Recorded measurements (distance, duration, speed, calories, steps, route and
raw observations) are independent of goal/achievement eligibility. Saving a
workout is always permitted. The worker publishes server-owned eligibility
in `workout_sessions.achievement_eligibility_*`, version 1. The dedicated
columns carry `status`, `version`, JSONB `reasons`, JSONB `evidence` and
`decided_at`. Measurement validity and `processing_status` remain distinct.

| Eligibility | Saved in history | Goal/PR/achievement credit |
| --- | --- | --- |
| Pending | Yes | Zero |
| Valid | Yes | Recorded eligible metrics |
| Unverified | Yes | Zero |
| Invalid | Yes | Zero |
| Legacy | Yes | Preserves pre-migration awards |

```mermaid
stateDiagram-v2
  [*] --> Pending: finalized new session
  Pending --> Valid: sufficient supported positive evidence
  Pending --> Unverified: ambiguous evidence or terminal retry failure
  Pending --> Invalid: independently established contradiction (future capability)
  Unverified --> Valid: late evidence and successful recheck
  Valid --> Unverified: authoritative recheck no longer sufficient
  Valid --> Invalid: authoritative negative reevaluation
  Invalid --> Valid: authoritative evidence correction
  Unverified --> Invalid: sufficient contradictory evidence
  Legacy --> Legacy: grandfather protection
```

`Invalid` is an available authoritative state, but **there is no automatic
motorized-transport or other negative classifier in this candidate**. Current
phone telemetry cannot establish a trustworthy negative decision. The engine
therefore abstains (`Unverified`) where negative evidence is insufficient.
The SQL integration suite verifies the authorized state transition machinery,
not the accuracy of an unavailable negative classifier.

## Version 1 positive-evidence policy

Pure function:
`backend/supabase/functions/deterministic-finalize-worker/achievement_eligibility_policy.ts`.

- **Walking:** 30 seconds or more of nonoverlapping, in-session platform step
  intervals, observed step cadence at least 100 steps/minute, recorded positive
  distance, validated coverage with zero unknown active time and no wall-clock
  reversal. Outdoor walking additionally requires replayed GPS segment evidence
  with 30 seconds and 100 metres of accepted movement, no suspicious/invalid
  segment and no dropped segment.
- **Running:** same requirements using at least 140 steps/minute, following
  the published walk-to-run cadence transition predictor. Outdoor running requires the independent
  GPS corroboration as above; indoor running can qualify from platform step data.
- **Indoor walking/running:** GPS is optional. Positive support means sustained
  OS step evidence, not independent proof of stride length or exact indoor distance.
- **Cycling:** always `Unverified` under the available sensor contract because
  there is no trustworthy pedal cadence/power source. Normal cycling, electric
  assist, elite athletes, downhill cycling and motorcycles overlap under speed,
  acceleration and GNSS distributions. No speed shortcut asserts cheating.
- **Unsupported activities, missing/untrusted source, clock reversal, insufficient
  coverage, stale or overlapping step intervals, missing GPS evidence and
  unreconciled client measurements:** `Unverified`, never automatic `Invalid`.

The step source must be a recognized platform sensor stream
(`androidStepCounter`, `iosCoreMotion`, `pedometerPlugin`). Research observational
step detectors are insufficient for automatic positive eligibility. The worker
reuses the existing GPS segment-audit logic for a separate evidence check when
the adaptive canonical measurement branch has no audit rows. It does **not**
replace canonical distance or change GPS filtering, route rendering, geometry,
AEKF or step-distance scientific processing.

**Scientific provenance:** Tudor-Locke et al. (2019), CADENCE-Adults,
https://doi.org/10.1186/s12966-019-0769-6, supports **100 steps/minute** as a
moderate-intensity heuristic for adults 21–40. A separate walk-to-run study,
https://pubmed.ncbi.nlm.nih.gov/37336086/, reports a **140 steps/minute**
transition predictor in its controlled sample. Neither demonstrates reliable
sport identity classification from uploaded smartphone intervals. The
30-second / 100-metre support condition is a **conservative product policy**
using the worker's existing 30-second / 100-metre GPS audit buckets, not a
published classifier. More diverse users, slow walkers and unusual gait patterns
may remain `Unverified`; no accuracy or precision claims are made.

## Worker, database and retry lifecycle

The worker checks the authenticated dispatch nonce and service authority,
loads complete paged raw GPS/step observations and reconciles scientific metrics.
The final metrics, eligibility decision, completion log and completed-job status
commit in one service-role-only SQL transaction. Every raw GPS/step INSERT batch
advances a server-owned revision, serialized against that transaction. A worker
with an older revision requeues its running job, and later evidence after a
completed job suspends the old credit until a new evaluation finishes. Segment
audits are persisted before this atomic commit. On missing raw observations,
the worker defers within the existing three-attempt budget. Exhaustion changes
Pending to Unverified with machine-readable reason and raw evidence counts.

Migrations (proposed, not applied to production):

1. `202612070002_workout_achievement_eligibility.sql`: server-owned columns,
   revision counters, client forgery guard and explicit `legacy` protection.
2. `202612070003_workout_eligibility_lifecycle.sql`: after-finalization enqueue,
   no-job backfill, terminal failure reconciliation, a restricted owner recheck
   RPC, service-only atomic worker finalization and statement-level revision
   triggers after newly uploaded raw GPS/step batches. Raw revisions use database
   insertion ordering, independent of client-supplied `ingested_at` values. The
   active-job uniqueness index prevents duplicate queued/running
   work. New raw evidence may reevaluate Unverified, Valid or Invalid; legacy
   snapshots remain grandfathered.

Delayed sync automatically requests another server evaluation as new raw rows
arrive, without relying on an app process remaining alive after upload. A
server result is loaded by `ScientificResultMetadata.fromRemote`, which ignores
client-writable embedded `achievement_eligibility` claims. The Isar cache
merges remote metadata when refreshing already-synced local sessions. Until
authoritative refresh, newly saved local sessions remain Pending.

## Goals, consumers and UI

`WorkoutEligibility.credited` centrally filters eligible sessions and
deduplicates by stable workout UUID. It supports policy transitions through
recomputation, not increment-only local counters. Consumers now include:

- Distance/workout/calorie goal progress (weekly/monthly), Home weekly distance,
  streaks, achievement badges, personal records and Profile achievement totals.
- Analytics performance story, trend comparison, telemetry, activity mix and
  recovery guidance now receive credited sessions.
- Summary and Details preserve recorded metrics and display a non-blocking
  English warning, credited distance 0 km and a supported reason, when ineligible.
- History retains every workout and shows a small Pending/Unverified/Ineligible
  indicator; its original recorded metrics remain visible.

The existing `GoalType` model implements distance, workouts and calories.
There are no first-class step or duration goal types in this branch. It would
be misleading to claim that step/duration goals have been independently tested.
General workout history remains a record of all captured activity, including
ineligible activities.

## Investigation case — 2026-12-07

Workout `855d3394-c932-4f3c-8b5e-e5b1d1d738de` was recorded as outdoor
cycling. The operator disclosed motorcycle transport for this field test; that
disclosure is ground truth **for investigation only**, not data available to
the deployed classifier. Previously reported measurements: 14.389 km,
26.985 km/h, partial coverage, 660.323 seconds unknown active time, observed
wall-clock reversal and zero backend GPS rows and processing jobs at inspection.
The current live production state has **not** been read in this change.

The intended lifecycle is Pending while awaiting server processing, then
Unverified if the evidence remains insufficient. Raw measurements and history
remain intact; credited distance is zero. `Invalid` is not inferred from this
workout ID, speed or developer disclosure. No motorized-transport detection
accuracy can be established by this one case.

## Reproducible verification

- Deno: `deno test --allow-net --allow-read backend/supabase/functions/deterministic-finalize-worker`
  — **130 passed, 0 failed**. `deno check` for worker index passed.
- Isolated Supabase PostgreSQL 17: all migrations applied via `supabase start`
  and `supabase db reset` in an isolated QA config. The transaction-rollback
  test `backend/supabase/tests/workout_eligibility_lifecycle.sql` passed.
  Its assertions cover auto-enqueue, duplicate suppression, owner RLS,
  authenticated forged status, raw observation ownership, terminal failure,
  late upload/requeue, authorized idempotent recheck, reversal, unchanged
  measured distance and legacy preservation.
- Flutter focused tests cover remote decision transitions, duplicate workouts,
  local-first offline save, account isolation, reset/restart behavior, goal and
  achievement calculations and widget-level warning content. The selected
  14-file regression suite passed **126 tests, 0 failed**. Dart analysis of
  the changed Flutter units returned no issues. Test harnesses include local
  Isar fault-injection and delayed remote responses, not live production replay.
- None of these results is a physical-device classification study. No labeled
  walking/running/cycling field dataset, false-positive estimate, precision,
  recall or real-device verification screenshots are claimed.

## Remaining scientific and release limitations

1. GNSS and step records uploaded by clients are not cryptographically
   attested. Server-owned eligibility blocks forged verdict fields but cannot
   prevent fabricated raw telemetry. A server-side immutable reward ledger
   is not yet implemented; local UI caches remain a presentation layer.
2. The 100 walking cadence and 140 walk-to-run transition heuristics can misclassify
   slow/atypical walking or fast walking versus running. The policy is deliberately
   conservative until physical reference trials establish thresholds for the app.
3. Cycling identification is unresolved without trusted pedaling/motion evidence;
   product policy favors Unverified over potentially false accusations.
4. Indoor distance remains a model estimate, not independently verified from
   the uploaded step intervals. Calorie measurement accuracy is also unresolved.
5. Production connectivity, actual raw GPS upload health, iOS/Android device
   transitions, account reinstallation, simulator screenshots and final field
   classification accuracy are not verified by this local database exercise.

Deployment must follow owner review of legacy policy, test migrations against
production-like staging, deploy database migration before worker/client updates,
and run authorized end-to-end device validation. No production changes in this task.
