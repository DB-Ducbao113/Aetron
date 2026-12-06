# AETRON QA resumption — work allocation, 2026-12-06

**Owner-authorized resumption / execution in progress / PRE-FIELD NOT READY.** The previous stop is superseded only as permission to continue execution. Prior test verdicts stay unchanged until new evidence is reviewed and entered into `cases.json` by the QA Lead.

Post-resumption QA Lead verdicts are recorded only in the canonical ledger: iOS `HIST-05` PASS after seven native Details/Isar/remote readbacks, Android `AUTH-17` PASS after a genuine GMS Google sign-in screen and OS cancellation on an isolated new AVD, Android `NAV-05` and `PERF-02` PASS after native filter and 20-switch receipt reconciliation, and iOS `MAP-02` PASS after combined live style/3D and saved map imagery controls. The reviewed tally is now **232 PASS / 5 FAIL / 1 BLOCKED / 39 NOT_TESTED**, with **237/277 PASS-or-FAIL executed**; **45 laboratory pairs** still need action. New native regressions `QA-015` (fallback unit mismatch; source corrected, independent review approved) and `QA-016` (Android Record start CTA occluded; source independently approved) are tracked in `DEFECT_DETAILS.md`; neither is a new PASS.

An independent [QA-001 motion candidate audit](MOTION_CANDIDATE_INDEPENDENT_AUDIT.md) found two passing synthetic controls and three failing boundary hypotheses, including false rejection of late native steps using stale inertial data. The candidate is **not accepted**; no new anti-shake validation or physical PASS follows from isolated host controls. The QA-016 native overlap is reproducible as a failed Android nested-Scaffold widget test; source correction has been independently APPROVED, but rebuilt native retest is still pending.

## Pinned checkpoint

- Source: `origin/research/adaptive-tracking` at `2bd660f6f725f489ecd89e53bbfdbf70fe3718d8`; the existing independent motion candidate remains unaccepted and is not installed in the approved native QA build.
- Lab inventory: **277 applicable pairs**, with **227 PASS, 5 FAIL, 2 BLOCKED, 43 NOT_TESTED**; **232 executed (83.75%)**. The 50 pairs requiring action are 43 not run + 2 blocked + 5 failed. `TRK-12` is `NOT_SUPPORTED` and excluded from the 277.
- Platforms: iOS `111 PASS / 15 NOT_TESTED`; Android `94 PASS / 3 FAIL / 1 BLOCKED / 28 NOT_TESTED`; Host `22 PASS / 2 FAIL / 1 BLOCKED`.
- An additional **16 physical-device pairs** (`ANTI-07`–`ANTI-14` × iOS/Android) remain `NOT_TESTED` and are **outside** the 277 simulator/host denominator. Hardware accuracy and background reliability cannot be accepted from simulated events.
- Authoritative ledger: `cases.json`; generated reports: `tooling/verification/application_qa/report.py`. No coordinator or worker may infer a new PASS from an intention to tap, a green unit test, or a saved workout awaiting finalization.

## Active assignments (one owner per platform/stream)

| Owner | Assigned pairs | Work | Isolation and acceptance requirement |
|---|---:|---|---|
| `worker-1`, iOS native | 15 NOT_TESTED | `AUTH-16`, `HIST-05`, `MAP-02`, `MAP-05`, `MAP-06`, `SET-03`, `DATA-06`, `DATA-07`, `UI-03`, `UI-04`, `REC-W05`, `REC-W07`, `REC-R05`, `REC-C05`, `REC-C07` | Own the primary iOS QA simulator; reconcile the unfinished Walking History/worker receipt before credit; account deletion only with a disposable account |
| `worker-2`, Android native | 28 NOT_TESTED + 3 FAIL | `AUTH-16`, `NAV-05`, `HIST-04`, `HIST-05`, `HIST-06`, `STATS-02`–`STATS-06`, `MAP-04`, `MAP-05`, `PROF-06`, `SET-04`, `PERM-01`, `DATA-06`, `DATA-07`, `LIFE-05`, `UI-03`–`UI-05`, `PERF-02`, `PERF-04`, `REC-W04`, `REC-W05`, `REC-W07`, `REC-R05`, `REC-R07`; retest `UI-01`, `UI-02`, `STATS-07` | Own emulator `5580`; review QA-012 corrected runtime provenance and QA-007 saved-date oracle before updating a FAIL |
| `worker-3`, motion engineer | 2 FAIL + 1 BLOCKED | `ANTI-01`, `ANTI-02`, `ANTI-04` and impacted `ANTI-03/05/06` regression | Own isolated dirty candidate; preserve Native Pedometer choice; independent reviewer must accept native and worker custody, and physical gait validity is still unproven |
| `worker-4`, backend/fixtures | Support `AUTH-17` Android BLOCKED and iOS/Android data cases | Google Play Services isolated fixture; HTTPS/gateway; queue and signed canonical worker; API/token snapshots | Does not independently set PASS. No shared backend mutation, dispatcher start, or fault flags without QA Lead's exclusive window |
| `worker-5`, independent QA | Review all 50 pairs and candidate proof | Verify screenshot, full UI tree, database/API custody, source fingerprint, claims and defect disposition | Read-only audit; authors may not self-approve source changes or mark physical results |
| Prime, QA Lead | Canonical 277-pair inventory | Coordinate exclusive test windows, accept/reject receipts, record defects, update `cases.json`, generate and publish QA reports | Sole writer to canonical ledger and report output; publish accepted checkpoints only to `origin/research/adaptive-tracking` |

## Execution priority and shared-resource gates

1. **Read-only preflight:** ensure devices, installed build identity, local storage/queued jobs and private evidence are intact. Existing iOS Walking record and all queued processing jobs must not be overwritten or implicitly drained. A read-only check at resumed execution observed 14 queued deterministic-finalize and 18 queued route-correction jobs; recheck live queue before any specific dispatch.
2. **Non-destructive parallel runs:** iOS History/units/maps/UI and Android Analytics/History/UI with separate test accounts and independently computed numeric oracles. These do not need shared backend faults or GPS replay.
3. **Exclusive backend windows:** only one platform at a time for `503`, delayed requests, token refresh, account deletion, worker signed dispatch, or shared fixture changes. QA Lead controls the window; record pre/post backend state and release the window with faults cleared.
4. **GPS-dependent native runs:** record the exact platform location/source state and observed missingness, ensure replay is stopped/cleared afterward; do not equate stopping coordinate input with loss of OS GPS service. Save one session UUID and compare client Isar/raw rows with the real canonical worker before claim.
5. **Motion candidate and independent review:** compare stationary false credit **and** legitimate Walking/Running/treadmill retention and recovery across native adapter, Record, finalizer and worker. Record residual errors and source fingerprints; preserve `QA-001 OPEN` until acceptance conditions actually pass. Execute relevant System Benchmark endpoints again if tracking behavior changes.
6. **Final regression:** run affected Flutter/Deno/host suites and analyzer, verify each evidence manifest entry/path/hash, regenerate eight reports from `cases.json`. A case remains FAIL/BLOCKED/NOT_TESTED if any mandatory receipt is absent.

## Minimum worker receipt

For every case–platform pair: case ID and platform, installed native build/source SHA and fingerprint, account/fixture identity without secrets, steps and oracle, expected versus actual result, screenshot plus full accessibility tree/XML (or native/host request/response receipts), Isar/remote/worker UUID and numeric comparisons when relevant, command exit status, curated evidence path and SHA-256, defect/retest link and remaining scope. Distinguish simulator, native sensor, injected events, physical measurement and host-only observations explicitly.

Keep all credentials, tokens, signed URLs, raw private traces, device database images and backend dumps outside Git. Preserve `ekf`, `main`, original dirty candidate and the existing pending queue. Any push must be followed by `git fetch origin` and an ancestry check; no publication or production deployment is authorized.
