# Workout eligibility: implementation status (2026-12-07)

## Contract and authority

The eligibility path leaves the recorded workout intact. Its recorded `distance_km`,
duration, route, steps and coverage remain independent from achievements.
`workout_sessions.achievement_eligibility_status` is the server-owned verdict
(version 1); `achievement_eligibility_reasons`, `achievement_eligibility_evidence`
and `achievement_eligibility_decided_at` record machine-readable provenance.
Previously server-finalized rows without an Unverified GPS verdict are
backfilled to `legacy` by the **proposed** migration; other existing rows and
new rows default to `pending`. A migration preview must explicitly review the
impact on historical goals before deployment. An authenticated client cannot
set or change the verdict.

```mermaid
stateDiagram-v2
    [*] --> Pending: new workout saved
    Pending --> Unverified: insufficient evidence / exhausted upload retries
    Pending --> Valid: independently supported server assessment (not yet implemented)
    Pending --> Invalid: sufficient negative server evidence (not yet implemented)
    Unverified --> Valid: evidence arrives and server re-evaluates
    Valid --> Invalid: authoritative reversal
    Invalid --> Valid: corrected authoritative re-evaluation
    Unverified --> Invalid: new decisive evidence
    Legacy --> Legacy: retain historical credit
```

The worker currently emits **Unverified** for new workouts when canonical
reconciliation finishes without independent proof of activity consistency.
This is intentionally conservative: a GPS-quality `verified` status cannot
establish that the recorded cycling was human-powered. No unsupported
speed threshold or motorcycle classifier has been introduced.

## Consumer behavior

`WorkoutEligibility` is the central policy. Pending, Unverified and Invalid
contribute zero to new fitness goals, streaks, achievement badges and personal
records. A server-issued Valid decision can contribute. Contributions are
recomputed from workout IDs, so repeated reads cannot create incremental credit.
The historical `legacy` status retains qualifying pre-migration awards; this
grandfather rule requires explicit product review before deployment, especially
for older rows without completed server processing.

Workout Summary and Details retain original measurements, show nonblocking
English verification text, and display zero credited distance while ineligible.
The Home weekly target and the user goal provider use eligible measurements.
General activity history continues showing recorded sessions.

## 2026-12-07 investigation case

The supplied cycling session `855d3394-c932-4f3c-8b5e-e5b1d1d738de`
reported 14.389 km, 1,919 seconds active, about 1,205 seconds supported moving,
54.001 seconds confirmed stationary, 660.323 seconds unknown, 26.985 km/h and
zero steps. Its processing was pending, with zero processing jobs and zero raw GPS
rows reported at inspection. The operator independently disclosed motorcycle use.
That disclosure is **not** an input to the classifier and does **not** establish
sensor-detection accuracy. Without completed server assessment, the appropriate
eligibility is Pending; missing observations may later produce Unverified.

## Validation and outstanding blockers

### Incremental hardening

- `WorkoutList.saveSession` now commits the pending workout to Isar before any
  remote upload attempt. A failed upload leaves a locally unsynced recording;
  successful upload updates its sync state. An isolated repository-provider test
  now verifies a simulated upload exception retains the recorded session locally
  and does not mark it synced. A separate same-owner token refresh test verifies
  the two local writes (unsynced then synced) remain under the original owner.
- Remote decoding strips client-controlled eligibility claims from route metadata
  and archived research audits. Without a dedicated server status field, a
  forged embedded `server/valid` claim is read as Pending. Existing historical
  records without embedded claims remain under the explicit legacy policy.
- New workout persistence now also replaces an embedded forged `server/valid`
  decision with client Pending before local save, preserving the measurements.
  A focused regression test covers this input boundary.
- Targeted `flutter test` covered 15 tests across eligibility, goals and
  achievements. `dart analyze` on both changed implementation units passed.

- Dart analyzer passed on changed eligibility/UI units; policy tests covered
  pending, valid, unverified, invalid, legacy, client-forged status, duplicates,
  reversal, and a motorcycle-like fixture. These are synthetic policy tests.
- Existing achievement, personal-record, goal, summary and details regression
  tests passed (146 tests across six selected files including the policy suite).
- Latest focused run: 22 tests passed across eligibility, achievement evaluation,
  user goal lifecycle and weekly distance goal; `dart analyze` of the modified
  eligibility service and test returned no issues.
- Workout-list concurrency/ownership suite passed all 18 tests after updating
  its prior single-write expectation to the new local-first two-write sequence;
  `dart analyze` of that test passed. This mock does not verify a real Isar
  transaction, a network reconnect replay or a production Supabase round-trip.
- PostgreSQL migration and Edge Function behavior have not been tested against
  a local Supabase instance or deployed. No production migration was applied.
- No real-device baseline/candidate classification study was performed.
- A valid activity classifier, authoritative re-evaluation job, reliable
  missing-upload replay, server-backed badge ledger, explicit reason-display
  mapping, exhaustive cross-screen consumer audit, and visual device screenshots
  remain outstanding. New workouts deliberately cannot reach Valid yet.
- Offline tampering of an on-device cache may affect transient UI; server-owned
  credits must ultimately be computed and persisted server-side before relying
  on achievements as security-sensitive results.

## Rollout order

Review and test the migration in an isolated Supabase database, verify RLS and
authenticated UPSERT behavior, deploy it before the updated worker/client, then
test offline replay and Pending-to-Valid transitions with independent activity
evidence. Existing achievements must remain unchanged until the legacy policy
is explicitly approved.
