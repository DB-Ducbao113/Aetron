# Canonical QA backlog — independent read-only evidence sweep

**Review base:** `/aetron/.agent-qa-lead-20261206` HEAD `7e4ded170b2a10f5946979e440cfdf7563bcfd15`, `docs/qa/pre_field_20261206/cases.json`. Actual 277 applicable pairs: **244 PASS / 29 NOT_TESTED / 3 FAIL / 1 BLOCKED**. The 29 not-tested pairs are **13 iOS and 16 Android**; the other four are host `ANTI-01` FAIL, `ANTI-02` FAIL, `ANTI-04` BLOCKED, and Android `STATS-07` FAIL. The 16 physical-device pairs are tracked separately, **not included** in these 277. Absent `results[platform]` entries were treated as unexecuted, not as PASS.

**STRICT uncredited complete-PASS shortlist: NONE.** Existing private captures provide useful partial native evidence but no remaining pair has both all of its canonical steps and a complete independently matched owner/date/UUID or fault-condition oracle. The closest candidate to reconcile first is Android `REC-W04`, **conditional only, NOT promoted**. In particular, a screenshot caption, a test-runner script, a green host test, or a repaired source commit is not a native PASS receipt. Do not modify canonical `cases.json` on the basis of this report.

This review read the full step/expected text for all 29 not-tested and four nonpassing pairs; inspected previously saved screenshots, native Android XML/iOS trees, source-provenance receipts, QA-owner numeric snapshots, and SHA-256. **No simulator, emulator, network authentication, backend, GPS replay, queue or source code was operated/mutated.** Private evidence root throughout: `qa-evidence-20261206/captures/`.

## Strongest evidence — conditional reconciliation, not PASS

| Pair | Existing grounded native proof | Missing condition preventing full PASS | Exact safe follow-up |
|---|---|---|---|
| **Android REC-W04** | `RECW04-AND-walking-summary.png/.android.xml`: native Walking / **Saved**, elapsed **1m28s (88s)**, Unverified GPS. Isolated owner-ten remote oracle contains a Walking 88s record; `ANDW2-20261206-HIST05-6120613-all10-native-oracle-receipt.json` matches all ten Details with preserved Isar SHA. Earlier captured runner performs Finish & save, but code is not an execution log. | Summary does **not** expose UUID, and owner-ten *sanitized* snapshot omits workout IDs. No before→after count/one unique workout ID bound to the 88s Summary, so **“one durable saved workout” cannot be individually proven**, and GPS/route quality remains Unverified. The summary capture predates build6120613 and cannot inherit its exact APK provenance. | Under Android worker-4 custody, read-only match capture timestamp, original native-source SHA and actual 88s UUID against pre/post Isar+owner-filtered backend, verify single saved row/no duplicate. Only if full provenance exists can QA Lead decide PASS without a new save; otherwise one disposable QA-owner native save with pre/post exact IDs. |
| **iOS REC-W05** | `RECW05-IOS-after-rapid-controls.tree/.png`, `IOSP-small-walking-saved-history.tree`; prior synthetic Walking 193s, 0.183248787km recorded and separately worker-finalized with exact source. `IOSW1-worker-summary.json` explicitly marks PARTIAL. | A single later saved session and intermediate native Pause/Resume do not establish **rapid repeated Start, Pause, Resume and Finish** with one UUID and no corruption; no complete atomic before/after control log. | Reconcile original timed control actions with UUID-level Isar/remote before/after and duplicates on disposable QA session. |
| **iOS REC-C05** | `IOSW1-cycling-rapid-pause.tree`, `IOSW1-cycling-saved-summary.tree`, `IOSW1-cycling-postsave-isar.private.json`; one new 186s Cycling, 0km, 143 local records after save. | Resume driver matched a stale UI locator and failed; it did not conclusively prove rapid repeated Resume/Finish, no session corruption, or atomic duplicate protection. | Dedicated retained QA session with timestamped action sequence and before/after exact UUID/Isar/remote receipts; no blanket worker dispatch. |

## All 13 unexecuted iOS pairs

| Case | Native evidence currently usable | Objective blocker / safe next test |
|---|---|---|
| `AUTH-16` | Some synthetic account isolation and account-delete **cancel** flows for unrelated QA-011; **not account deletion**. | Case requires **delete a disposable secondary account and attempt re-login, while only that owner disappears**. Need isolated owner, explicit deletion, auth.users and workout-owner before/after and retained primary-account login; no action on shared account. |
| `MAP-05` | `IOSW1-walking-gap-readonly-audit.json`: 139 GPS points, 57.426s unsupported gap, 264.95m endpoints; session 183.248787m, naive adjacent length 458.549m. | Not a segment-by-segment **credited-distance** + route-worker provenance proof; need original timestamped raw/filtered source, worker route policy and final route credit before/after, not just map endpoints. |
| `MAP-06` | Normal saved satellite/street maps and gray live tiles, `IOSW1-map02-*`, `IOSW1-ext-main-6120614-map06-nonrecord-selector.tree`. | A blank/gray map or backend 503 is not a **controlled unavailable-tiles** fault with independently confirmed app-usable save. Need isolated tile-network failure and preserved workout save with exact fault timing. |
| `SET-03` | `IOSW1-qa015-native-retest-receipt.json` build6120614: Home weekly target 50km/31mi invariant, Live labels Metric/Imperial, positive *saved Details* conversion. | Both separate zero-GPS Summary sessions show `--`/Unverified. Need same-session **nonzero supported, independently measured Summary distance and speed conversion**, Metric↔Imperial. **QA-015 scoped FIXED does not close this case.** |
| `DATA-06` | `IOSW1-data06-readonly-reconciliation.json` and distinct A/B native History counts; private source owner snapshots. | Missing strict owner-authenticated **UI/API** isolation and cross-owner upload denial. Do not retry previously preflight-blocked GoTrue credential replay; use an explicitly authorized disposable native owner fixture and independent token-isolated readback only. |
| `DATA-07` | Retained iOS sessions, no native refresh+save receipt. | Explicit isolated token expiry/refresh, same ownership and durable post-refresh save with timestamps; avoid blocked credential replay. |
| `UI-03` | `IOSW1-ext-small-6120614-ui03-analytics-goal-empty.tree`; permission denied + Cancel observation in FE4. | Canonical asks **backend delay/outage on main data screens**, loading/error/empty/retry coherence. Need serialized QA-only outage/time control, native error/retry screens and restored state; permission denial is a different fault. |
| `UI-04` | `IOSW1-ext-sha256-manifest.json` 98 verified captures, FE4 375x667 five tabs, saved Details and new 26s/24s Summary/Details sequences. | Summary bottom `View full telemetry` was **initially partly clipped at y633–667** and never natively scrolled fully visible and tapped/back. QA Lead already ruled case NOT_TESTED; complete that exact path without inventing evidence. |
| `REC-W05` | See conditional table above. | No complete rapid-control sequence/unique UUID atomically proven. |
| `REC-W07` | Weak/recovered GPS screenshots, walking session with 57.426s measured raw gap. | No segment-level source recovery and **non-credit** audit across the gap (route job not completed with accepted oracle). |
| `REC-R05` | `RECR05-IOS-running-rapid-controls.tree/.png` is one Running live state. | No complete sequence with repeated Start/Pause/Resume/Finish and exact saved-session/duplicate proof. |
| `REC-C05` | See conditional table above. | Resume-driver uncertainty and incomplete repeated Finish/one-UUID evidence. |
| `REC-C07` | `RECC07-IOS-cycling-weak-gps.tree`, `...gps-recovered.tree`, `...cycling-summary.tree`. | Native states alone do not establish timestamped gap non-credit nor fresh source recovery in canonical workout/route calculation. |

## All 16 unexecuted Android pairs

| Case | Native evidence currently usable | Objective blocker / safe next test |
|---|---|---|
| `AUTH-16` | No owner-specific native disposable deletion/re-login receipt. `AUTH-17` GMS cancel is a different case. | Delete *only* isolated secondary QA owner; verify owner is gone, prior account unchanged, and re-login rejected; no shared-account deletion. |
| `HIST-04` | `ANDW2-20261206-HIST04-{all,week,month,year}.xml/.png`, build6120613, 10 owner rows all **Dec 6**. **All four XML files have identical SHA-256** despite different filenames: `6fd95d6d8b1916ecb150648175ce2e9d476590a024855badaf960e63bdc6fcdf`. | All periods legitimately return same ten rows; no dated **different-range**/empty-period oracle. Need isolated synthetic owner with dated rows inside/outside 7d,30d,year and one empty selected period; verify current implementation's whole-day boundaries/local time and each selected UI header + row set. |
| `STATS-05` | Earlier `ANDW2-20261206-STATS05-chart-{monday,sunday}.xml` on old static chart: no selected-day tooltip/change observed. `ANDW2-STATS05-6120615-build-provenance.json` pins reviewed source fix `6917a41e`. | Source/build *manifest alone* is not verified signed APK installed or native hitbox/semantics response. Need fresh matching APK hash+installed build, Mon/Sun selection, exact selected value, W/M/Y reset, imperial/EN-VI, accessibility. |
| `MAP-05` | `MAP05-AND-route-gap-recovered.android.xml/.png` after GPS weak→good. | No raw timestamped gap, exact canonical distance excluding unsupported endpoint jump and route-worker segment policy. |
| `PROF-06` | `ANDW2-20261206-PROF06-6120613-native-badges-receipt.json`: all 18 badge cards and 3 sport Records views captured. | **Old native build has known QA-017 false Program Master unlock.** Reviewed corrected source is not enough; require new APK with program-proof rule and native owner-specific locked/unlocked count + empty/earned filters. Do not credit old screenshot or STATS-06 scoped Records audit as full Achievements PASS. |
| `PERM-01` | `PERM01-AND-recovered-ready.android.xml` shows Record ready and Start Running. | Critical `PERM01-AND-denied-prompt.android.xml` is actually an **Android launcher/home UI** (`Search`, `Gallery`, `Phone`, `Camera`), **not the app's denied-location prompt**. No valid Cancel→Open Settings→return sequence. Capture both app-native denied guidance and settings recovery with no silent workout. |
| `DATA-06` | Ten-owner QA History/source numeric checks; account separation not executed. | A↔B UI and isolated authenticated API/ownership before/after, no cross-owner upload, without leaking tokens. |
| `DATA-07` | No accepted isolated native token-refresh/save receipt. | Genuine expiring-session native refresh, preserved owner, one save/UUID readback; do not retry blocked credential replay. |
| `LIFE-05` | `runners/run_life05_android.py` contains a **plan**, not executed screenshots/backup receipts. | Serialized interruption *during* saving, relaunch, same UUID exactly once and Isar/backend parity; controlled QA-only outage. |
| `UI-03` | Other negative-path tests show permission/fallback states; not full backend delay/outage. `runners/run_2b_resilience.py` is only a plan. | Capture loading → offline/error → retry → recovered main screen while QA backend fault is time-bounded and independently restored. |
| `PERF-04` | Private `REV-IOS-volume-dated-fixture.json` contains 120 **iOS** synthetic dated rows; `runners/run_2b_volume_ui.py` is an unexecuted Android plan. | No Android high-volume owner with independently proven row count, list/chart latency, native scrolling and unchanged original Isar. Seed *disposable* QA owner only with authorization, collect timings and verify 120-row backend/Isar custody. |
| `REC-W04` | See conditional table; Summary Walking 88s Saved/Unverified, matching single owner-ten 88s row. | Missing bound **exact UUID and before/after** evidence for one durable save; needs reconciliation. |
| `REC-W05` | `RECW05-AND-rapid-controls.android.xml/.png` shows **Walking active** with Pause after the repeated taps in runner; no duplicate receipts. | Need whole rapid Start/Pause/Resume/Finish sequence and one durable exact UUID/absence of duplicates, with app state preserved. |
| `REC-W07` | `RECW07-AND-{weak-gps,gps-recovered}.android.xml` show Weak GPS→GPS Good. | No independently timed GPS gap/recovery source epoch + excluded credited metres and route readback. |
| `REC-R05` | `RECR05-AND-running-rapid-controls.android.xml/.png` active Pause state. | No complete rapid buttons + one unique persisted Running session proof. |
| `REC-R07` | `RECR07-AND-{weak-gps,gps-recovered}.android.xml` Weak→Good. | No canonical timed gap/non-credit proof. |

## Historical 3 FAIL / 1 BLOCKED — not PASS candidates

| Pair | Why still open | Safe next test |
|---|---|---|
| **Android STATS-07 FAIL** | Historical `FIN-AND94..97` reproduced false empty narrative in old build6120607. Fix and 22/22 current host Analytics tests exist, but no independently verified **zero-only owner** (mixed owner10 has 2 zero and 8 positive), no new Android native EN/VI × W/M/Y negative-path matrix. | Separate disposable true-empty, **one-zero** and **one-supported-short** owner; 18 native states with date/owner/full source oracle, installed corrected APK SHA; see `STATS07_NEGATIVE_PATH_HANDOFF.md`. |
| **Host ANTI-01 FAIL** | Injected stationary no-GPS native counter events produced false step/distance credit; hardware false-event frequency unknown. | Independent stationary truth-labeled hardware/synthetic negative and normal-motion controls, scientifically justified discriminator, complete source→Record→worker readback. |
| **Host ANTI-02 FAIL** | Established stationary GPS kept distance at zero but native cadence/steps falsely credited. | Same controls with warm stable GPS, no-credit acceptance and legitimate recovery proof. |
| **Host ANTI-04 BLOCKED** | No supported false-motion rejection discriminator; recovery cannot be safely asserted. | First establish rejection model and independently labeled conditions, then prove false→true transition without retro-credit; do not make up thresholds. |

## Verifiable SHA / provenance anchors

These are original **private local** files; names are relative to `qa-evidence-20261206/captures/`. All were rehashed during this audit. The 6120613 Android build provenance holds source `39cff1aaa3708b2226ae4eb842f22bd905a82773`, QA signed/debug APK SHA `5294a5d570a0ae572e21d13b6571bcda462fd704a1ea899927c6436e3e2645fb`; do not apply that binary hash to older captures unless they have matching build metadata.

| File | SHA-256 |
|---|---|
| `ANDW2-20261206-build-6120613-provenance.json` | `316b58382d9f39eb1ae3395adbf024ff4d96b00bf7b957d28088dda69ec167b5` |
| `ANDW2-20261206-native-verification-receipt.json` | `014972fbe751a5483e4c83d518a7d2807d117c4cb632d09a92bc91891711c116` |
| `ANDW2-20261206-HIST04-all.xml` (same bytes as Week, Month and Year XML) | `6fd95d6d8b1916ecb150648175ce2e9d476590a024855badaf960e63bdc6fcdf` |
| `PERM01-AND-denied-prompt.android.xml` (Android launcher) | `5f30a8f5d394e59a19c719d5c463a1c5ce262a26ea8536a196c70145870848c9` |
| `PERM01-AND-recovered-ready.android.xml` | `1ab34d341ee70349dfb740406428b8f7669c2fb7f4c4287b7c2ca689ba97984c` |
| `RECW04-AND-walking-summary.android.xml` | `b1d1083a846a88e5ea7303c25280eb1b228a738f448039b2080cc1fa3110a250` |
| `RECW04-AND-walking-summary.png` | `38e9bfa14e5e6af7a923be2dd7fd797904b3cf690fa86a9ce7050a133afd35d0` |
| `ANDW2-20261206-owner10-remote-numeric-oracle.json` | `ae5cfe17333b83411084d0d02cfb7f1fc844cd4296cfe017b532411990bb0235` |
| `ANDW2-20261206-HIST05-6120613-all10-native-oracle-receipt.json` | `2a0a4251c98e5e9fbf7b665b8c8dcb2692839cac9ffe65b1641a51f2d297bb9f` |
| `ANDW2-STATS05-6120615-build-provenance.json` (new **source manifest**, not proof installed/operated) | `b273576a4be6cb0a7874d916720d47fa9c531f4b7bdb065d8ba520e6efcd5a37` |
| `ANDW2-20261206-PROF06-6120613-native-badges-receipt.json` | `cafe1e21141c49c7a7d491c27c5f5f26c7588e4f925dc39c5ed9561e1cf43e0a` |
| `IOSW1-worker-summary.json` | `363620cccd9a1f3c3614f3ccba162f0384a0cc8ae466ef71a08b4109f1e57bc1` |
| `IOSW1-walking-gap-readonly-audit.json` | `fe5ac8d96cd6a76debbc5974aa83e6e695a61fa5d00c5cae9d071344a78f9d26` |
| `IOSW1-ext-sha256-manifest.json` (98 private captures independently checked by QA Lead) | `9072e05ecd1cd842d01f521e36c0d7b298046d170bd8ac3110e6e6eceab572ac` |
| `REV-IOS-volume-dated-fixture.json` (iOS only; not Android PERF-04 proof) | `f133a9358c08663c3d1b916e33e6b21909c29296a50c9cc461eb9e61aa3f09bc` |

**Conclusion:** **0** unconditional uncredited PASS candidates; **1 high-priority evidence reconciliation** (Android REC-W04), **2 rapid-control partials** (iOS REC-W05/C05), and **29 remaining native pairs with specific missing proof**. All historical FAIL/BLOCKED outcomes remain open. No device/credential/backend/GPS operations and no ledger edits, commits or publication.
