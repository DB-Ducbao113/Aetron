# Production backend hotfix deployment

**4 December 2026 (ICT).** The owner authorized the scoped backend deployment after the actual production backup and isolated restore passed at `9d8c781`. [PR #17](https://github.com/DB-Ducbao113/Aetron/pull/17) merged candidate `3a0bf94b9f935a96000dca850282be84a5aa8872` into `main` at `067b3591c2ba913d47c8323c65f6f50d8afa42c4`. All five required candidate jobs passed before merge. The merge target was `58d7812b3675c900979f6b27de2d3ebd37277420`. [Candidate CI](https://github.com/DB-Ducbao113/Aetron/actions/runs/47262635554) · [Verified production recovery](FINAL_PRODUCTION_BACKEND_READINESS_20261204.md)

## Deployment and integrity

- The operator verified the authenticated production project `xsqptdzselqyefpmdozz`, active dispatcher, existing RLS and duplicate key, and the Vault dispatch target. The encrypted production backup was 47 minutes old at preflight. Database and Storage checksums matched. The production dry run listed only `202612020001_preserve_raw_gps_admission_flags.sql`.
- The dispatcher pause began at **13:00:43 ICT** and the drain completed at **13:00:49 ICT**. The migration advanced the ledger from 34 to 35. The exact GPS duplicate key remained present. The audit view accepted only the service role, the admission sidecar had RLS, and its trigger was active.
- The four functions deployed in the order below. The downloaded production entrypoints and imports matched both the pinned source and the staging-tested bundles. The untouched functions' version and gateway configuration inventory matched before and after.
- Both worker canaries travelled through production `pg_net` and received HTTP 200 with `noop/job_not_found`. Dispatch resumed at **13:01:43 ICT**. An eight-workout historical sample matched before and after the deployment by workout digest and GPS, step and job counts.

| Deployment order | Function | Prior → deployed version | Deployed entrypoint SHA-256 |
| --- | --- | --- | --- |
| 1 | `deterministic-finalize-worker` | 15 → 16 | `e076fdf721b1cae885bcaa9484627b353843653a2e21844391ab6bf91a4d7f14` |
| 2 | `route-correction-worker` | 13 → 14 | `cdb3be36a4a46cf25c43faf942bf633b3bcd5b980a87da35f39048da3a921fd4` |
| 3 | `workouts-start` | 12 → 13 | `82f49acec790260e0eb354dfefac1c4be3c1525f151d778658ee7f5c39fbf035` |
| 4 | `gps-track` | 12 → 13 | `9576c6136a7644303dd571852f98dc37b56edbeafbc8787ebb0885a4e1e723a3` |

The owner preserved the selected Core Engine algorithms. Recovery email delivery, G08, G06/Z3 and P8 remain separate workstreams under the scoped authorization. [Recorded rollout and rollback order](BACKEND_HOTFIX_PRODUCTION_PACKAGE_20261204.md)

## Production smoke

| Check | Result |
| --- | --- |
| Workout UUID | **PASS.** `workouts-start` returned HTTP 200 and persisted a generated UUIDv4 under the authenticated owner in Walking, Running and Cycling. Invalid activity returned HTTP 400. |
| GPS duplicate acknowledgement | **PASS.** Exact replay and mixed replay returned HTTP 200. Four unique samples persisted and the original speed was preserved. Malformed input returned HTTP 400, and a different authenticated account got HTTP 404. |
| Walking | **PASS.** Production cron finalized 16 m, 28 steps and 1 kcal after eight GPS fixes and seven step intervals. |
| Running | **PASS.** Production cron finalized 34 m, 42 steps and 3 kcal for the synthetic 75 kg profile. Eight GPS fixes and seven step intervals persisted. |
| Cycling | **PASS.** Production stored the claimed 90.56225487872777 m exactly as float8 `3fb72f1682f4c664`. The raw GPS audit retained 75 m, and the client archive remained intact. Both the deterministic and route worker completed. |
| Ownership and processing | **PASS.** Owner reads succeeded. The second account and anonymous requests saw no rows for the workout, raw GPS, step intervals or jobs. Each of the four normal cron deliveries consumed one dispatch and one processing attempt. Duplicate terminal enqueues returned HTTP 409, with job rows unchanged. |
| Cleanup and existing data | **PASS.** Cleanup removed four synthetic accounts and five workouts across both runs. Readback confirmed their absence across 11 related tables. The historical workout sample matched again following the successful smoke, and no historical workload was queued for recalculation. |

The first smoke run passed GPS acknowledgement, then stopped when the production schema rejected an incomplete synthetic profile with HTTP 400. The repeat supplied the required height, age and gender for a new synthetic profile and passed the full smoke. No production schema change was needed for that fixture.

The final migration dry run returned up to date. The dispatcher remained active with a successful recent cron run. Rollback bundles remain checksum-verified and available. No rollback was needed. The post-merge CI run passed all five jobs. [Main CI](https://github.com/DB-Ducbao113/Aetron/actions/runs/47277871647) · [Machine-readable deployment receipt](system_verification_evidence/production-backend-hotfix-deployment-20261204.json)
