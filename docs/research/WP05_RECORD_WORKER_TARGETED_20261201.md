# WP-05 actual Record-to-worker following-leg diagnosis

**Submitted 2026-12-01.** Four Flutter assertions cover three authorized synthetic cases and fixture identity. The Deno runner executes the real canonical worker with the Dart finalizer's saved claim and raw archive. A second worker arm isolates the raw audit by clearing the client claim. [Fixture and commands](WP12_RECORD_EXECUTION_MANIFEST_20261201.md#authorized-wp-05-following-leg-extension) · [Trace and machine evidence](wp05_record_worker_targeted_results_20261201.json)

| Case | Record saved m | Worker final m | Worker raw-only m | Segment evidence |
|---|---:|---:|---:|---|
| First A, then conflicting B | 6.769946 | 6.769946 | 7 | Dropped zero-time leg still changed the next edge. Audit 6.83 m versus 6.76 m with A only. |
| First B, then conflicting A | 7.336459 | 7.336459 | 0 | Audit 7.26 m versus 7.33 m with B only. Existing speed rule classifies both as suspicious. |
| Pause and resume reseed | 6.679169 | 6.679169 | 4 | Record added zero on reseed, then 2.226 m on each following leg. The raw worker skipped the leg from its recovery-marked anchor. |

Both equal-time rows are in the archive. The worker sorts capture timestamps and suppresses identical coordinate duplicates. Its loop skips zero-duration legs but still indexes the preceding conflicting row for the following edge. Exact client km preservation held 3/3 while the raw audit differed.

## Proposed engineering correction

[Review patch](wp05_worker_equal_stamp_proposal_20261201.patch) keeps the first offered fix at each sorted timestamp for distance assessment. The archive stays intact. The regression compares exact segment audits to same-case first-only controls. Baseline **0/2** passes. With the patch **32/32** pass, including all 30 existing worker tests. The initial route-presence oracle was unsuitable because the already pinned speed audit withheld B-first display. Its negative run is preserved. The final oracle tests audited path independently of display. Client distance still matches in 3/3 worker runs under the patch. [Worker code](../../backend/supabase/functions/deterministic-finalize-worker/index.ts#L1245-L1398)

The patch remains a review artifact. Hosted equal-time ordering and the first positive-time leg after a recovery marker need separate contracts. Residual static Hervanta drift and protected evaluation remain open.
