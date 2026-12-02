# P8 simulator functional verification

**2026-12-01 · One synthetic Walking session on the frozen iOS Simulator app.** The simulator displayed the Start, manual Pause/Resume, Finish, Summary and History flows after simulator-only permissions were granted. The workout persisted through failed mock requests, process termination and relaunch. The ordinary first Start hit a permission blocker before those grants. All physical F01–F14 remain **NOT TESTED**. [P8 authorization](RESEARCH_EXECUTION_STATUS.md#526-scientific-supervisor-verdict--p7-closure-and-restricted-p8-authorization-2026-12-01) · [Physical protocol](P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md)

## Build and controls

- Runtime commit `6579d87ca5a98b16307905926d09b44c44c75d19`, tree `5c89e142beefa98ffd8fa5913cb2d58f50b3bf43`. The build checkout was clean. Bundle `com.aetron.app` 1.0.1 build 2 was confirmed with `simctl appinfo`. The staged Simulator Debug ZIP SHA-256 was `b4730a62bff27c566b1c0f6bf0747f38b6c64b17cb8fa258259aaaf8f79a9190`. The installed app came from the staged `Runner.app` whose strict deep signature verified. Its Flutter `kernel_blob.bin` SHA-256 was `001aaa53b6c0da8446c36bab866b7724f41dcefc5160e43a27f5053e253039a4`.
- Fresh arm64 iPhone 17 Pro Simulator, iOS 26.5 (23F77), Xcode 27.2 (27B52), local display UTC+07:00. The app was built with `flutter build ios --simulator --debug --no-pub` and the simulator configuration. Both provenance defines equal the full runtime SHA, as verified again in the saved row. Debug location, mock playback, and auth bypass were explicitly false. Scientific flags used their frozen defaults, including heading EKF; Oak capture was off.
- The normal username/password screen used a synthetic account and a loopback-only HTTP fixture at `127.0.0.1:8765`. It served a synthetic session and profile (70 kg), empty remote workout reads, and controlled HTTP 503 errors. The app used no hosted account or hosted backend for authentication or writes. Public map-tile retrieval was outside verification and emulator egress was unmonitored.
- Swift XCUITest in a separate temporary project drove the actual installed app with native taps, keyboard input, and accessibility trees. Its driver run succeeded. Observations below were checked against the displayed UI and copied Isar as applicable. `simctl location set` supplied a stationary synthetic location and `simctl location start --speed=1.7 --interval=1` supplied an authored moving route after manual Resume. No physical location or IMU signal, speed reference, or labeled step count was collected.

## Simulator observations

Times are UTC. The local test session alias is `SIM-W01`.

| Control | Outcome | Observed evidence |
|---|---|---|
| Normal sign-in and navigation | Observed | The ordinary app reached the shell after the loopback sign-in. Bottom navigation exposed `Record` and `History`. Record exposed `Running`, `Cycling`, and `Walking`, defaulting to `Start Running`. Selecting Walking showed `Start Walking`. Only Walking was recorded. |
| Fresh ordinary Walking Start | Blocked on simulator | At 15:54:13 the app showed `Permission Blocked` and “Location is permanently blocked. Open App Settings > Permissions > Location.” No iOS permission alert was observed before that app dialog. The simulator screenshot and accessibility tree record the dialog. The underlying ordinary permission and the native motion-permission dispatch remain unresolved on a phone. |
| Downstream Start with simulator setup | Observed | After the blocker was retained, `simctl privacy <sim> grant location com.aetron.app` and `simctl privacy <sim> grant motion com.aetron.app` set emulator-only test permissions. These commands terminated the app, which was relaunched with the same build. `Start Walking` reached the live HUD with `Pause`, time advancing, 0.00 km and unavailable energy. These grants apply only to the synthetic emulator control. |
| Manual Pause and Resume | Observed | `Pause` switched the dock to `Resume` and `Finish`. Two screenshots 3.46 s apart displayed 00:08 elapsed. After `Resume` and synthetic location movement at 15:55:01, the active dock returned. The resumed sample showed 00:16 elapsed, 0.01 km, 9:47/km and unavailable energy. |
| Finish and local Summary | Observed under mock unavailability | The flag was labeled `Finish workout`. The sheet asked `Finish this workout?` and presented `Finish & save session` and `Continue workout`. Mock workout requests switched to 503 at 15:55:15. Confirming Finish opened `Workout summary` with `Saved`, `Unverified`, 0.02 km, 12 s moving, 24 s elapsed and 16:45/km average pace. Both total steps and gross estimated energy displayed `--`. `Done` was below the fold. |
| History without backend success | Observed | After `Done`, History showed one Walking card with 0.02 km, 24 s, 16:45/km while reads and writes returned 503. The app was terminated after viewing History, and the Isar file was copied. |
| Restored mock reads and relaunch | Observed for local durability | At 15:56:09 mock GET was restored. On relaunch the app retried the workout POST, which continued returning the fixture's intentional 503. History again showed one identical Walking card. Opening it showed 0.02 km, 24 s, 16:45/km and 12 s moving, with `--` for moving pace, calories and stationary time. The stopped-process post-relaunch Isar copy was byte-identical to the first copy. |
| Successful backend upload, canonical worker and hosted custody | NOT TESTED | The simulator fixture only accepted auth and read requests. It exercised local save, retry requests, and persistence without an acknowledgment. Neither the UI run nor a local `Saved` label proves backend or canonical success. |

During the synthetic server outage, the simulator made four workout POSTs and eight workout GETs that received 503. After mock reads resumed, five POST retries received 503 and five GETs returned 200. The network remained usable between the app and loopback. These are application-level endpoint errors and restoration, distinct from radio disconnection and reconnect.

## Copied Isar readback

The app was terminated before each file copy. The P8 collection tool pinned at `81a82133e6314dc36e4a38157caf24676b0b989b` read a disposable copy of each snapshot. Both one-test reads passed. SHA-256 for each `default.isar` was `2c3752f120cd58f50797b826b058bd198837e79731725e3f6290db3bb71a23f5`. The selected aggregate from both copies was identical.

| Field | SIM-W01 persisted observation |
|---|---|
| Local state | Final row present, checkpoint false, synced false |
| Time | 24,063 ms elapsed active, 10,951 ms manually paused, 12,994 ms GPS-supported moving, 11,069 ms unknown active. Compatibility fields stored 24 and 12 seconds. Confirmed stationary ledger value was 0 with evidence basis `none`, consistent with the History detail unavailable display. |
| Clocks and distance alignment | Elapsed clock `monotonic_stopwatch`, capture clock mapping `compatible_utc_wall`, no clock reversal flagged. Partial coverage and `unaligned_partial_or_aggregate` distance/time alignment. |
| Distance and rate | 0.023933390339 km total, with 23.933390339 m GPS and 0 m step distance. Average speed 3.580609451 km/h. Distance, average speed and average pace marked available. Moving speed, moving pace, cadence and max speed marked unavailable. |
| Raw source rows | 17 GPS rows, all pending sync, with 14 `geolocator_position_stream` and 3 `geolocator_position_stream_recovery` source labels. Zero step interval rows. These are source labels in a simulator recording. |
| Energy and steps | Stored energy 0.0, availability `unavailable`, energy basis `unavailable`, no MET code or value. Synthetic 70 kg profile weight recorded with `user_profile` provenance. The displayed `--` distinguishes unavailable energy from measured zero. Stored steps 0 and no raw step rows establish no count evidence for this control. |
| Artifact provenance | Both persisted provenance fields match the exact frozen runtime commit. |

## Existing mock tests

Two targeted tests from `test/wp16_g04_persistence_sync_test.dart` passed at the same runtime pin in macOS Flutter. The first covers an injected partial raw chunk failure, drain-before-enqueue, and successful mocked retry. The second covers the existing idempotent job-conflict handling, checkpoint and mismatched acknowledgment guards, and no duplicate enqueue on the mock path. Both are host controls with injected remotes and real host Isar. The simulator workflow did not exercise a successful mock write. No historical suite or scientific benchmark was rerun. [Existing test sources at the runtime pin](https://github.com/DB-Ducbao113/Aetron/blob/6579d87ca5a98b16307905926d09b44c44c75d19/test/wp16_g04_persistence_sync_test.dart#L603)

```sh
xcrun simctl install <dedicated-sim-udid> <staged-simulator>/Runner.app
xcrun simctl launch <dedicated-sim-udid> com.aetron.app
xcodebuild -project P8LocalDriver.xcodeproj -scheme P8LocalDriver \
  -destination "platform=iOS Simulator,id=<dedicated-sim-udid>" \
  -derivedDataPath <driver-build> build-for-testing
xcodebuild test-without-building -xctestrun <driver-build>/Build/Products/P8LocalDriver_iphonesimulator27.2-arm64.xctestrun \
  -destination "platform=iOS Simulator,id=<dedicated-sim-udid>" \
  -parallel-testing-enabled NO -resultBundlePath <driver-result>
flutter test --no-pub --reporter json --concurrency=1 test/wp16_g04_persistence_sync_test.dart \
  --plain-name 'Arm 4 partial chunk upload failure & reconnect retry preserves drain-before-enqueue invariant'
flutter test --no-pub --reporter json --concurrency=1 test/wp16_g04_persistence_sync_test.dart \
  --plain-name 'Arm 4 S4/S5 baseline: 23505 job conflict handled idempotently and snapshot guard blocks checkpoint/mismatched ack'
AETRON_P8_PRIVATE_DIR=<private-snapshot-directory> flutter test --no-pub --reporter json \
  tooling/verification/p8/inspect_copied_isar_test.dart
```

## Evidence custody and remaining limits

The local allowlist under `~/Documents/Aetron-P8/6579d87/simulator-evidence/` contains the Record mode and workflow screenshots, the two host test receipts, both Isar inspector receipts, redacted event timings, the simulator-only harness sources, and the selected scalar aggregate. The `SHA256SUMS` file verified and its SHA-256 is `42c23060b9d33b8d341b7a3913ff298029ee0c15bbce55d060c04722bc24bb9c`. The stopped-process Isar copies and private selection mapping remain under `/tmp/aetron-p8-b/snapshots/`. Auth captures, session keys, and raw route/database data are excluded from Git. [Machine-readable aggregate receipt](p8_simulator_functional_20261201.json)

Simulator Debug results are specific to the observed build, synthetic route, granted simulator state, and mock endpoint. All physical scenarios, native first-use and IMU delivery, physical step/distance and pace accuracy, screen lock/background continuity, real offline/reconnect, deployed processing, and release readiness remain outside this evidence. Running and Cycling were visible as mode selections only. P8 physical validation and scientific review remain open.
