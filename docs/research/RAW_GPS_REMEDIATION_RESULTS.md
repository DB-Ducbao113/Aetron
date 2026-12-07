# Verified raw GPS remediation — final validation record

## Source and custody

- Research base: 370a4314. Imported the six investigation files from
  ef145ac1e4d887f419158383e4dfb9a3a3f9ef21. Production evidence: 1,706 HTTP
  400 requests between 15:47:11 and 16:19:14 ICT on 2026-12-07; five missing
  metadata fields confirmed in the table and audit view. Historical response
  body and exact installed binary fingerprint unavailable.
- Raw-only candidate: feat/raw-gps-sync-remediation at 1de8c07f. Reuses
  202612070001 from 70115a3f and exact acknowledgement 202612070004.
- Integration: 54d951b0, including a8c2b6da eligibility integration,
  40b7fc60 claim/revision/audit and UI authority corrections, 42036c6d
  release-gate merge, and 54d951b0 reusable backend probes.
- Preserved route rendering fa1e4231 and eligibility feature 02476863.
  The eligibility policy implementation is byte-identical to 02476863.
- Independently checked 1,682 Isar IDs, all original fields and 15,138
  binary64 values against the private JSONL export; 1,675 conflict identities,
  seven additional receipt events. Original backup hash
  963acbb58324500a38b2735a639548c0ba25cf09702d4b0b20b3ccc855a124a2;
  export hash bb12cfd36f96b76bbcadccbf13de6ba9dce75be715657f898183948379094066.
- Production read-only recheck: one workout, zero raw GPS, zero raw steps,
  zero jobs, zero segment audits, client_finished_pending_processing.
  Prior owner equality was verified. Production has not been reconciled.

## Actual test results

| Check | Result |
|---|---|
| Final integration Flutter analyzer | 0 issues |
| Full Flutter test at 54d951b0 | 1,391 pass, 25 skipped, 31 fail |
| Comparison to 370a4314 | Same 31 failing test identities; zero new failures |
| Final focused eligibility/refresh tests | 36 pass |
| Final custody-unavailable correction: eligibility and refresh | 33 pass, including new regression |
| Full Flutter rerun after custody correction | 1,391 pass, 25 skipped, 32 fail; one additional stale account-switch test expectation |
| Account-switch, eligibility and refresh rerun after updating that expectation | 40/40 pass; no further production-code change |
| Combined mobile release hold | Verified exit 1 before credential checks |
| Raw serializer and Isar metadata tests | 3 pass (includes 7,201 rows across reopen) |
| Legacy Isar d46d568f seed → integration verify | 1 pass each; synthetic database |
| Deno 2.9.7 | 32 linted files, 32 modules checked, 219 tests pass |
| PostgreSQL regressions | 9/9 suites pass (7 Supabase SQL, raw metadata fixture, dispatch retry fixture) |
| Actual authenticated localhost PostgREST | 25 scenario assertions pass |
| Full synthetic HTTP custody | 1,682 observations → 1,675 exact persisted keys; no duplicate rows |
| Node contract unit tests | 10/10 pass |
| Local migrated catalog and actual serializer manifest | PASS |
| Current hosted read-only catalog | Expected FAIL (exit 1): 10 missing table/view projections and missing RPC |

The independent backend tester reran the SQL/worker corrections before
54d951b0 was committed; subsequent merge and probe commits did not alter
the tested SQL or Deno implementation. The hosted REST gate stops at catalog
failure; no hosted authenticated QA token or hosted signed canary was used.
Local REST used synthetic signed JWTs in a disposable database, not the
original field account. Full Flutter remains non-green due to the same
baseline failures (missing research fixtures and baseline replay failures).
The custody correction's full rerun retained all 31 baseline failures and
exposed one outdated assertion expecting legacy credit when Isar was absent.
The assertion now checks the same owner's preserved history and pending
eligibility, and all 40 targeted tests passed. The full suite was not rerun
after this test-only expectation update; do not infer a new full-suite result.

## Review and release restrictions

The initial integration review flagged stale segment audits, mixed worker
rollback, server verdict shadowing, and an outdoor distance corroboration
policy concern. The claim nonce and revision are now checked before atomic
audit/metric/eligibility/job/log publication. Pending local raw evidence
withholds credit; missing dedicated server eligibility columns fail closed.
The deployment plan forbids resuming the dispatcher with an incompatible
old worker and retains additive schema on mobile rollback.

The outdoor policy review identified a case where a small supported GPS
distance may validate a substantially larger recorded distance. The user
explicitly excludes eligibility classification and achievement policy
changes; this is an unresolved integration release blocker, not a change
to policy. Do not describe this integration as production-ready.
The final custody correction preserves cloud history but withholds local
credit when Isar cannot certify raw custody. The combined release hold is
tracked and checked by both production packaging preflight and the deployment
workflow before linking to production. The existing signed nonexistent-job
canary proves authentication only; source/version compatibility and the
exercised nonce/revision RPC contract remain required before dispatcher resume.

Physical-device termination, background/resume and post-upgrade execution,
the signed hosted worker canary, and the original field identity/payload
reconciliation have not been completed. No production deployment, push,
device installation or field upload was performed. Use
RAW_GPS_REMEDIATION_DEPLOYMENT.md for the review/approval sequence.
