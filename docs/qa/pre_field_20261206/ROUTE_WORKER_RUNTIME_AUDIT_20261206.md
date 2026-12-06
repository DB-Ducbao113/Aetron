# Route correction runtime audit — 2026-12-06

**Result: route job ready but queued; QA runtime unavailable; no map-matching or gap-credit PASS.** This is a read-only investigation of the preserved QA backend, not a production or physical-device verification.

## Scoped workout and job

- Isolated iOS Walking `dee6e4aa-8bda-484b-a4cd-d36dcd9949f5`: remote workout `client_finalized`, metrics version 2. The signed deterministic-finalize job `548bc3b8-9d1b-42ad-a7ed-1bf6531f2b36` completed once, with its independent pre/post custody in [resumption dispatch](QA_RESUMPTION_DISPATCH_20261206.md).
- Different route job `5a16a8e0-c0c6-4f15-ae16-d4b40da70568`: `queued`, attempts 0, dispatch attempts 0, `dispatch_nonce` NULL; dependency is fulfilled and its `dispatch_after` is due. `routeCorrectionReady` in `backend/supabase/functions/route-correction-worker/index.ts` evaluates true at this state.
- The 139 GPS rows contain a measured **57.426 s timestamp gap** and approximately **264.950 m raw endpoint displacement** across it. Client saved 0.183248787453134 km. Raw endpoint distance, unfiltered haversine and client filtered route are different observables. No independently verified route geometry or segment-audit oracle exists for crediting the gap.

## Confirmed runtime blockers

1. The private QA-only `run-worker.py` proxy claims support for `/route-correction-worker` in its documentation, but its effective request handler routes only `deterministic-finalize-worker` and eight existing shims. It starts no route-correction Deno process. A request to the route path on the shared QA gateway would be rejected as an unknown function. The existing worker processes, ports and foreign jobs were left unchanged.
2. The current QA PostgreSQL function `public.dispatch_workout_processing_jobs` is the **signed-HMAC** implementation associated with `backend/supabase/migrations/202611200001_bound_workout_dispatch_and_cron_history.sql`, which supersedes an older Bearer-oriented migration. The minute cron is present, but QA `vault.secrets` has no `project_url` or `workout_dispatch_secret`. The live dispatcher returns without sending jobs. A successful cron invocation is therefore not a successful worker execution.
3. `backend/supabase/functions/route-correction-worker/index.ts` requires a queued exact job ID, workout ID, nonce and fresh timestamp under the route-worker-specific HMAC label. For this workout, the stored client scientific reconciliation means the intended handler branch is `completed / scientific_server_audit_preserved`. The current `routeMatchingAvailable` is false; this branch does not establish a verified map match, alter measured geometry or independently validate a long gap.

## Safe isolated verification contract

The read-only investigation and cached Deno auth/route tests passed (3 PASS). A bounded QA-only route handler can be launched on a distinct localhost port using an isolated copy of the frozen source with an explicitly validated QA port; the default non-QA startup behavior must remain unchanged. Importing the existing module into a generic shim alone will not start `Deno.serve` because startup is guarded by `import.meta.main`.

Before any future **separately authorized** per-UUID dispatch, independently verify the isolated handler's process identity and `GET`/bad-HMAC rejection, snapshot the current DB and foreign-job/workout hashes, check the exact job and owner, perform one atomic nonce claim with a robust SQL result parser, then send at most one signed route-only POST and recheck job custody and unmodified foreign rows. Enabling Vault or the batch cron in this shared environment risks dispatching unrelated queued jobs and is outside this QA scope.

Even if the route job completes on the archival path, **MAP-05 and REC-W07 remain NOT_TESTED until an independent gap-credit oracle and valid native behavior evidence exist**. `QA-001` Anti-Shake remains open and pre-field is NOT READY. Private runtime credentials, raw device data and SQL snapshots stay outside Git.
