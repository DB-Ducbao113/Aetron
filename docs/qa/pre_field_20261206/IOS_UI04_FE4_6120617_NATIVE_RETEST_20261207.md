# UI-04 — native iOS FE4 375pt Summary bottom-action retest (2026-12-07 ICT)

**Disposition: scoped PASS proposed to QA Lead for the previously missing UI-04 Summary scroll → `View full telemetry` tap → Details → Back sequence.** The canonical `UI-04` case must be adjudicated by QA Lead; no `cases.json`, source code, git commit or published report was changed. **SET-03 remains NOT_TESTED** for an independently measurable nonzero Summary conversion.

## Simulator/build and original custody

- Exclusive iPhone SE 3rd-generation simulator **`FE4FB369-78A6-4BC7-BAD4-A02EF2EEB455`**, native screen **375 × 667 pt**, iOS 26.5. No personal physical device or other simulator was accessed.
- Existing installed QA-only `com.aetron.app` **1.0.1 (6120617)**, source **`1a86a3519aa374e50235ef1ac2f77062587e663f`**, `Runner` SHA-256 **`2cb0d890c60044b7051d502c283ad063a85d313ee340bf29e569b2e6a1ccb274`**. Installed executable matches `IOSW2-20261206-build6120617-provenance.json` and existing source manifest; `codesign --verify --deep --strict` exit 0. This review did not rebuild or reinstall.
- Before any new recording, FE4 private Isar had **9 workouts**, **one synthetic QA owner**, exactly one 1,048,576-byte `default.isar`. Native copy and independently backed-up bytes were identical SHA-256 **`4ad4b3c671182751f9812570b0e4c8878a9ed5378f882fb16357ee52ea0c9eff`**; even after initial XCUI Home screenshot the byte hash remained unchanged. Backup: `backend-private/ios-priority/IOSW1-fe4-ui04-20261207-pre-native-6120617.isar`. No device wipe, logout, login or permissions change.

## Native steps and oracle (all times ICT / UTC+07)

| Time, 2026-12-07 | Actual action | Native observed result |
|---|---|---|
| 00:46:43 | Capture FE4 Home | Metric, Light, all five tabs accessible; 375 × 667 pt |
| 00:47–00:47:59 | Record → Cycling → Start → Pause → Finish → Finish & save | One new disposable QA Cycling workout, **26s**, **0km**, **0 raw GPS**, Summary **Saved / Unverified**; no fake GPS playback |
| **00:47:59** | Initial Summary screen | Third button `View full telemetry` exists in **raw complete accessibility tree** at **`{{20,633},{335,34}}`**: only **34 of nominal 44pt** exposed at bottom edge |
| **00:48:14** | Native vertical swipe inside Summary | Third button fully revealed at **`{{20,599},{335,44}}`**; complete 44pt button inside 375 × 667 viewport; original screenshot visibly shows uncut label and tap target |
| **00:48:39–00:48:41** | Native XCTest tap third button center **`(187.5,621)`** | Opens real **`Workout details`** for just-saved Cycling workout; full tree/screenshot, not inferred from code or History |
| 00:48:51–00:48:53 | Details native vertical swipe → tap **Back** | Returns to **the same `Workout summary`** and Saved state, not History or a different workout |
| 00:49:18–00:50:32 | Summary **Done** → Home; History → new 26s Cycling Details → Back; Analytics, Profile, Settings, Home | History shows **10 workouts**; same 26s Cycling at 00:47 opens saved Details. Current build five tabs reachable; Settings still **Metric / Light**, final Home with no active recording |
| 00:52:23 | XCUI worker terminated and final FE4 screenshot without driver | FE4 returned Home, no running test driver |

All nine saved preexisting UUIDs and decoded fields remained **exactly unchanged**. The only new UUID is **`ae9efe52-cb06-4fb2-a3ca-ecedd91758bb`** (Cycling, 26s, 0km, raw GPS rows 0); before count **9** → after **10**, no duplicate ID and no missing original. One synthetic QA owner throughout. Post-session Isar SHA-256 **`2404fff697af3c4699928f4b1dbeaee18eef0ee94cd8ec348cb8f914e5658b48`**; physical file changes are expected *only after* deliberate save. This is local native Isar custody, not an assertion of canonical GPS validation or manually dispatched backend jobs.

## Controls / exact evidence

- Previously missing Summary screenshot/tree **before scroll**: `captures/IOSW1-FE4-UI04-20261207-6120617-summary-initial.{png,tree}`; raw tree SHA-256 `8021d47d7a413ecbc338cead26dad6fc3e26f674ddb56f5b721e372a65743de1`.
- **After native scroll**: `...-summary-after-scroll.{png,tree}`; tree SHA-256 `09cd0833c9c40d2168609fa0a4f44c7bb99f89b60a267f516d477edf2fa21a05`, PNG SHA-256 `cba3814e82cbf660d2fe628d58cdb13a7581f2a048438fbafdaa3d36faa228bc`.
- **Native tap opens Details**: `...-full-telemetry-details.{png,tree}`; tree SHA-256 `97d81a62bc274f4bb927b83cae1659cca829e032bec78490206884d0309cfa2b`; saved session later also opened independently from History.
- **Back returns Summary**: `...-summary-return-after-back.{png,tree}`; tree SHA-256 `d7eacc63e328dfdbc2418a1ca85942e406249a030b945613ca654628d7e7e1d6`.
- On this same native build, inspected primary screen controls Home, Record, History, Analytics, Profile, Settings, Summary after scroll, and Details. Raw-tree horizontal-bounds check found **zero visible interactive elements extending outside x=0–375 pt**. This is a scoped accessibility-geometry check, not a universal accessibility certification.
- Native paired captures: **19 complete accessibility trees + 19 paired screenshots**, plus three release screenshots. Exact timestamps, file sizes and SHA-256 of **52 original artifacts** recorded and independently rehashed in `captures/IOSW1-FE4-UI04-20261207-evidence-sha256.json` (**manifest SHA-256 `fde018cc99bc645498c60f33661b60dcea882913108e7db8089059d87223f414`**). Complete machine receipt: `captures/IOSW1-FE4-UI04-20261207-native-retest-receipt.json`, SHA-256 `53252404586b0e62ac5894f82c84776a79206ad772dba1d0367916cff437156d`; exact before/after IDs: `captures/IOSW1-FE4-UI04-20261207-session-custody.json`.

**Result rationale:** The third Summary action is initially **partially below the viewport**, but native vertical scrolling makes it **fully visible and tappable**; tapping actually opens the correct saved Details and Back returns to Summary. No persistent horizontal overflow or unreachable primary control was observed at 375pt. This closes **the previously unproven Summary path**, not a claim every content card is visible without scrolling.

## SET-03 remains blocked, not silently promoted

Three preexisting locally cached positive workouts have `0.0039175088`, `0.0258684097`, and `0.2489720120 km`, but all have **zero native raw GPS records in this retained FE4 Isar copy** and no independent physical/wheel-measured ground truth in this fixture. The new Summary legitimately displays **Unverified / unavailable**, 0km; therefore **no independently supported positive-distance same-session Summary Metric↔Imperial oracle was available**, and no fake GPS or positive measurement was generated. Earlier native saved Details unit conversions and QA-015 Home fallback correction remain narrowly valid; **SET-03 final status stays NOT_TESTED** pending a verifiable nonzero Summary conversion on a suitable fixture.

**Safety:** Existing synthetic QA login retained; exactly one deliberate disposable QA workout saved; no GPS simulation, account mutation, backend outage, worker dispatch, code change, case edit, commit, push or physical-device access. Dedicated FE4 XCTest runner explicitly stopped; device released in Home / Metric / Light.
