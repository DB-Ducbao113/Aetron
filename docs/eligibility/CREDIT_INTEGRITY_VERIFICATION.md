# Workout eligibility credit integrity

Candidate branch: `fix/workout-eligibility-credit-integrity`.
Base: `a9ebd458` (raw GPS + eligibility integration). Code reviewed through
`306084e7`. The original four feature/integration refs remain unchanged.
No production migration, deployment, workout upload, or device installation.

## Defect reproduction and root cause

On a9ebd458, invoke the actual assessAchievementEligibility function with
walking/outdoor, recordedDistanceKm=10, rawGpsCount=1001, a valid 1200-second
2000-metre GPS segment, one 2400-step platform interval in those 1200 seconds,
zero unknown active time and no observed clock reversal. The original verdict
is Valid, reason outdoor_steps_and_gps_supported, cadence 120 spm. The old
policy checked only the 30-second / 100-metre positive evidence floor; its
consumer granted the entire recorded distance.

The actual worker canonical + eligibility integration tests now independently
construct 10 km of recorded distance and replay 2 km of aligned raw movement.
The result is Unverified, recorded distance remains 10 km, distance credit is
null/zero. With all 10 km aligned, the same path returns Valid with distance
10 km, duration 5000 seconds and steps 10000, but no calorie credit. Same-total
misaligned timestamps and large per-edge mismatches fail. Test entry point:
`backend/supabase/functions/deterministic-finalize-worker/eligibility_credit_integration_test.ts`.

## Evidence-to-credit contract

* Saving/history/raw measurements are not gated by eligibility. Existing
  canonical measurement computation, AEKF, filtering, route rendering, raw
  payload semantics and activity classification are unchanged.
* A new additive v1 eligibility_gps_edges archive in the adaptive ledger
  retains each positive GPS interval before coalescing, source epoch and
  support state. Its bounded capacity (100000) is an engineering resource
  limit; overflow suppresses eligibility without truncating recorded metrics.
* The backend independently replays admitted raw GPS through existing audit
  logic. Positive endpoints must identify unambiguous persisted rows, retain
  exact microsecond timestamps, have usable accuracy, explicit is_mocked=false,
  non-reversed device receipt time, and no future-admission flag. Distinct
  persisted row IDs sharing a millisecond fail closed. The client archive is
  interval/epoch evidence, not a cryptographically authenticated raw-ID list.
* The canonical adaptive archive must have passed its existing custody
  validation. Declared distinct raw fix count must match fetched rows. Every
  positive recorded interval must be owned by GPS, uniquely aligned to the
  independent replay and covered by platform steps. Extra independent
  positive intervals also fail the full alignment contract. The archived
  edges must sum to each recorded ownership interval and recorded distance.
* The existing 0.001 km + 1% raw distance convention in worker index.ts is
  reused as 1 m + 1% per matched edge and for the sum of absolute edge
  discrepancies. This is an engineering consistency allowance, not a
  scientifically calibrated device accuracy guarantee. The adaptive
  canonical numerical sum allowance remains 1e-10 * max(1, expected).
  Float serialization binding uses the existing float8 roundtrip tolerance
  on Flutter and exact binary64 numeric comparison in PostgreSQL.
* Distinguish recorded distance, independently replayed and aligned distance,
  unsupported recorded distance diagnostic, elapsed time, aligned moving
  time, stationary raw spans and unclassified intervals. No time-coverage
  multiplier, minimum of unrelated aggregates or automatic partial distance
  credit. Unavailable alignment is explicitly Unverified. A long stationary
  interval does not dilute an otherwise aligned distance or earn time credit.
* Activity consistency still uses the preexisting 100/140 spm and 30 s /
  100 m policy. Platform steps are corroboration, not attestation of gait,
  identity or physical authenticity. Cycling remains Unverified without
  independent pedal evidence; no speed-based motorcycle classification.
  Indoor pedestrian distance is Unverified pending an independent distance
  contract. Older aggregate-only adaptive snapshots cannot prove edge
  alignment and are Unverified; explicit server Legacy preserves historical
  credit, not inferred Legacy from missing metadata.
* Pending/Unverified/Invalid give zero credit. Valid requires distance and
  workout permission plus the exact bound recorded distance. Duration is
  independently permitted only for fully aligned elapsed/moving time; steps
  require complete aligned platform counts matching the saved count; calories
  remain false/null until a separate validated contract exists. PR permission
  also requires duration, and new timed-distance records require exact
  whole-workout distance/time rather than lap estimates or prorated timing.
* Authoritative evidence.credit_contract v1 includes six boolean flags
  (distance, duration, steps, calories, workout, personal_records) and four
  scalar bindings (distance_km, duration_sec, steps_count, calories_kcal).
  Allowed numeric fields must be positive, finite and match the published
  metric; disabled fields are explicitly null. The migration demotes malformed
  previously Valid decisions to Unverified, leaving their measurements intact.
* The existing atomic publication RPC, nonce, revisions and late-evidence
  job lifecycle remain the authority. The new SQL constraint rejects old or
  mismatched Valid results atomically. Flutter credit parsing fails closed;
  aggregates deduplicate stable owner/session identities and suppress
  contradictory snapshots. Bound durationSec, not coverage-derived elapsed
  time, drives credited time and pace. Each telemetry metric aggregates its
  own permissions; unavailable calories do not erase valid distance.

## Implementation and review

| Commit | Scope |
| --- | --- |
| 5ed1ecb3 | PostgreSQL bound credit constraint and lifecycle fixtures |
| e708722e | Accepted-edge archive, independent replay alignment, integration tests |
| 405797f4 | Metric-specific consumer policy |
| b8fd7bf5 | Bind numeric permissions to canonical metrics |
| f7076eb2 | Exact whole-workout PR evidence and today statistics |
| 5bef749e | Explicit Legacy UI fixtures; reject zero-valued Valid bindings |
| f549565b | Bound duration in Home/Analytics/pace; independent telemetry metrics; regression fixtures |
| 306084e7 | Remove unused import |

Independent worker-8 review of f7076eb2: APPROVE for scoped unsupported-credit
integrity, with a nonblocking concern about coverage-derived duration.
Worker-3 review of 5bef749e: REQUEST_CHANGES on that concrete consumer gap.
Worker-3 rereview of f549565b: APPROVE, prior finding resolved; 306084e7 only
removes an unused import. Both reviews are scoped source review, not
production authorization. Worker-8 ran actual isolated SQL and REST tests.

## Validation evidence

* Actual Deno policy and worker integration: 23/23 targeted; complete functions
  suite 231/231; lint 34 files clean.
* Disposable PG17 database through migration 005: 8/8 SQL suites PASS. Verified
  malformed contract rejection and atomic rollback, exact binary64 binding,
  migration of old malformed Valid without metric changes, late evidence,
  revision and claim protection. Existing authenticated PostgREST suite:
  27/27 assertions; synthetic raw custody 1682 observations, 1675 persisted
  identities, zero duplicate inserts. 1002 REST JSON float rendering
  differences are diagnostics, not server-side identity mismatches.
* Initial complete Flutter run at f7076eb2: 1394 passed, 25 skipped, 51
  failed (31 known baseline and 20 old implicit-Legacy UI fixtures).
  After explicit Legacy and positive-binding validation: 1405 passed, 25
  skipped, 40 failed (31 baseline and 9 fixtures still permitting zero
  steps with a true permission). All 50 targeted UI tests passed after
  the first fixture correction; subsequent binding/consumer corrections
  passed 96 targeted tests including pace mismatch and independent telemetry.
* Final Flutter analyzer at 306084e7: no issues.
* Final complete Flutter suite at 306084e7: 1416 passed, 25 skipped, 31
  failed. Compared normalized failing test identities against the recorded
  370a4314 raw-sync baseline: all 31 match, zero additional failures and zero
  baseline-only failures. Remaining failures include unavailable research
  datasets/model parity fixtures, device database inspection fixtures and
  four existing WP12 replay cases. These are not a green suite.

## Limits and release decision

**NO-GO for production deployment.** The original field workout and original
raw evidence have not been uploaded, reconciled or reprocessed in this task.
The synthetic positive worker fixtures demonstrate logic, not the real
physical-device acceptance rate. No claim of sensor authenticity, field
accuracy, motorcycle detection, or physical-device lifecycle validation.
The full measurement/research baseline has known failures; a passing focused
suite is insufficient to lift the combined release hold.

Keep the combined release hold active; migration 005 and its corresponding
worker/mobile contract must be reviewed and released together, with dispatcher
paused until matching deployed worker/RPC version is verified. Old worker
Valid outputs lack the new contract and will be rejected. Old mobile
binaries may not enforce per-metric credit and are not safe combined rollback
targets. Preserve raw data and existing schema. No production changes.

The complete changed-file list is reproducible with
`git diff --name-status a9ebd458..HEAD` from the fix worktree.
