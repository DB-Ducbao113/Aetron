# Owner-requested stop and progress review — 2026-12-06

**STOPPED BY OWNER / QA INCOMPLETE / PRE-FIELD NOT READY.** The owner requested stopping execution and reviewing progress. No additional test, VM refresh, worker dispatch, build or product-code change was performed after that request. This checkpoint reconciles already completed and independently reviewed evidence only. Resume requires a new owner instruction.

## Final ledger at stop

| Environment | PASS | FAIL | BLOCKED | NOT_TESTED | Executed/applicable |
|---|---:|---:|---:|---:|---:|
| iOS | 111 | 0 | 0 | 15 | 111/126 |
| Android | 94 | 3 | 1 | 28 | 97/126 |
| Host | 22 | 2 | 1 | 0 | 24/25 |
| Lab total | 227 | 5 | 2 | 43 | 232/277 |

**83.75% executed**, versus227/277 at handover:five additional pairs received results. Three temporarily exposed iOS regressions were also corrected and retested. Fifty pairs still need action:43 unexecuted,2 blocked and5 failed. One hostNOT_SUPPORTED stays outside277;16 physical pairs remainNOT_TESTED separately.

Completed iOS continuation: HIST-04 History ranges, ONB-02 Back/Skip with explicit fresh-device provenance, PERF-04 limited120-row usability, HIST-08/QA-011 exact deletion custody, UI-05/QA-014 OS-large-text usability. STATS-02/STATS-04/QA-013 dated-chart regressions were fixed and retested. Source fixes were independently reviewed; native original screenshots/full trees and the122-row oracle were independently reviewed again.

The3 latest native PASS results were available privately but had not been reconciled into the published232-pair ledger. This stop checkpoint replaces those3 FAIL results with PASS, retains their history and publishes the reviewed evidence. It does not invent additional execution or close unfinished cases.

## Verification already completed

- Integrated standardFlutter: **1188 PASS /6 SKIP /0 FAIL**, exit0; analyzer0issues; DebugSimulator6120612 build successful. No new application suite was run during this stop review.
- QA-013: actual EN/VI trailing7/30-day totals60.642km/42sessions, Mon40/Sun20.642; currentYear180.642km/82sessions, Mon40/Sun140.642. Correct selected-period footers. Existing rolling period policy preserved; calendar-month behavior is not claimed.
- QA-014: actualaccessibility-extra-large Home/Details overflow markers absent; seven core views, Adjust and vertical/horizontal chart scrolling usable. Cosmetic supporting-label/footer ellipses and wrapped numeric hero remain; no fullWCAG claim. Pro restoredlarge/English/Metric/Light.
- Installed6120612 source6140ec60, fingerprint77c28430cf6ebea5dae1db411fb5fc52e6c88ff2971db29c1f9506ee944f28e1, corrected ad-hoc Simulator executableSHA2560dd9ab603269086f3d67a638748afa3db6f4012c75cb7e1acebd678fa133339f. The earlier unbound-signature artifact is superseded. Session persistence across6120610→6120612 update remainsUNVERIFIED; authentication code/config was unchanged, and no definite product cause was established. Do not infer a product fix from the fixture-signature correction.
- QA-011: exactly3 fixture UUIDs removed;142 surviving local14-field exports and152 complete remote rows unchanged; originaluser1 twelve complete rows/rawcount dictionaries unchanged. Complete localIsarserialization is not claimed.503 tombstone survived process restart and retried natively; local-store thrown-error coverage remains host-only.

## Fifteen iOS pairs still uncompleted

| Area | IDs | What remains |
|---|---|---|
| Account/data | AUTH-16, DATA-06, DATA-07, HIST-05 | Disposable account deletion; authenticatedAPI isolation; real native token refresh then save; final reconciliation of all7 saved-record readbacks. |
| Workout controls/recovery | REC-W05, REC-R05, REC-C05, REC-W07, REC-C07 | Final durable/worker and gap-credit checks for Walking; Running/Cycling rapid controls and Cycling loss/recovery. |
| Maps | MAP-02, MAP-05, MAP-06 | Actual styles/3D toggles; source/route gap custody; controlled fresh-tile failure plus usable save/recovery. |
| Units/layout/states | SET-03, UI-03, UI-04 | Live/Summary unit conversion; controlled loading/error/empty/retry; complete small-screen save→populated Details flow. |

Partial evidence retained, **not counted PASS**:

- Small simulator28358169: new disposable owner28fc2ba0, native Walking UUIDdee6e4aa-8bda-484b-a4cd-d36dcd9949f5 saved and visible inHistory:0.183248787453134km/193s. Backendstatusclient_finished_pending_processing; deterministic_finalize androute_correction_finalize bothqueued. Worker restart/pin and signed dispatch were only planned and **not performed**. No canonical comparison or final no-gap-credit conclusion exists.
- Walking double-start and two pause/resume cycles produced one session. ActualGPSGood→WeakGPS after6.4s→GPSGood observed. Finish/Summary/History captured. Details-selector assertion failed because the card's native label includes a date prefix; it did not prove a missing saved record. Keep REC-W05/07,MAP-05,UI-04 partial until remaining evidence is verified.
- Pro B→A→B UI completed and before/after backend snapshots unchanged. AuthenticatedAPI isolation unfinished. All7 ADetails opened/scrolled; final machine/independent evidence reconciliation unfinished. LocalA export has8cached rows versus7UI/backend; extra historical syncedRunning31008d95 preserved, not silently deleted or accepted as a defect.
- DATA-07: discovery only; noVM connection/evaluation/native refresh executed. MAP-06: source/testability research only; no tile-client mutation or offline-tile test executed. A backend503 would not establish unavailable map tiles.

## Remaining failures/blockers

- FAIL: ANTI-01/02 host(QA-001); UI-01/02 Android(QA-012, reported retest still needs ledger reconciliation); STATS-07 Android(QA-007).
- BLOCKED: AUTH-17 Android requires a GMS-capable fixture; ANTI-04 host requires supported rejection/recovery evidence. QA-001 remainsOPEN; the original dirty motion candidate was neither changed nor installed by this continuation.
- Android28 unexecuted pairs and physical16 unexecuted pairs remain. No pre-field, main merge or production release authorization is implied.

## Stopped environment and continuation sources

Root-owned fresh/Pro drivers ended via their stop operation; GPS replay on28358169 cleared. Legacy idleA7driver and Pro console capture stopped. No active networkfault flags remain. Existing databases/checkpoints, simulator apps, dedicated backend/TLS/gateway and oldworkerhost were preserved; no reset/clear/restore and no route-job drain.

Private working evidence remains under the relocated `qa-evidence-20261206/captures/IOSP-*` and `backend-private/ios-priority/`. Auth credentials, database copies, raw console logs and discovery logs stay private; discovery logs may contain a VMauthURI. The clean report/code checkout is `/private/tmp/aetron-ios-priority-20261206`; original dirty checkouts are preserved. Read this file and cases.json before resuming. Source/regression status is in IOS_PRIORITY_EXECUTION.md; reviewed native evidence is curated in evidence/manifest.json.
