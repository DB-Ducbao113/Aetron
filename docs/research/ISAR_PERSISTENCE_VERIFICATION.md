# Isar persistence verification

**2026-12-03 · actual simulator snapshots and isolated host integration · application runtime `43f769a`.** After controlled process termination, the test copied `Documents/default.isar` from the app's own container. A private selector queried current Isar schemas and kept UUIDs in an untracked mapping. The existing P8 inspector opened disposable copies, checked byte integrity and emitted scoped aggregate output. The existing physical-only assertions were untouched.

| Recorded session | Terminal ↔ checkpoint | Synced | Client saved distance | GPS / step rows | Active / manual pause / moving / stationary / unknown ms |
| --- | --- | --- | ---: | ---: | --- |
| Synthetic loopback Walking | Terminal | No | 62.217 m | 50 / 0 | 71491 / 6218 / 42121 / 0 / 29370 |
| Synthetic loopback Running | Terminal | No | 63.413 m | 20 / 0 | 18664 / 3201 / 15994 / 0 / 2670 |
| Synthetic loopback Cycling | Terminal | No | 146.859 m | 29 / 0 | 36358 / 2751 / 21019 / 0 / 15339 |
| Interrupted synthetic Cycling | Checkpoint | No | 161.235 m | 32 / 0 | 30003 / 0 / 27976 / 0 / 2027 |

**SIMULATOR PASS.** Four actual fixture database snapshots were inspected (Walking post-save, interrupted recording, after relaunch, and after discard). The Walking record's UUID and scalar values remained stable across relaunch. The pre-discard inspector counted three unique final rows and one separate checkpoint. Home displayed an unsaved workout with Discard and Recover & Save, and the post-discard inspector verified three distinct terminal UUIDs with no checkpoint. The Walking Summary, History and details agreed at display precision. The test fixture intentionally returned endpoint errors. Its failed writes left all 99 GPS events for the three terminal rows pending after the mock read service was restored. HTTP 503 appeared on Walking Finish and on later retries. Physical radio disconnection is untested. [Walk details](system_verification_evidence/17-walk-detail.jpg) · [Discard state](system_verification_evidence/46-discarded-home.jpg)

**SIMULATOR PASS (positive recovery).** The rebuilt Settings candidate used the same local workout schema. A second stopped-process checkpoint and the subsequent terminal snapshot returned the same UUID, 0.3421142283454035 km, 65 s and 70 GPS rows. The checked row changed from checkpoint to recovered terminal. The UI displayed a saved confirmation and History entry. [Recover prompt](system_verification_evidence/53-recover-prompt.jpg) · [Recovered confirmation](system_verification_evidence/54-recovered-home.jpg)

**HOST INTEGRATION PASS.** Eleven WP-16 cases in the 53-case run covered real host Isar, raw GPS acknowledgment, retry, partial upload, idempotent job conflict, checkpoint/mismatched acknowledgment guards and reconciliation precedence. The P8 synthetic fixture separately asserts preservation and source accounting for a raw Oak step interval. The simulator generated zero raw step intervals. Physical step custody requires the two specific missing owner snapshots which caused the recorded full-suite failures. [WP-16](../../test/wp16_g04_persistence_sync_test.dart) · [Full-suite receipt](FINAL_REGRESSION_REPORT.md)

**SIMULATOR PASS / HOST INTEGRATION PASS (successful retry).** A separate fixture forwarded the real running app's HTTP calls to disposable GoTrue and PostgREST. Recording and Finish occurred while the gateway returned deliberate 503. The first stopped-process snapshot had 16 pending GPS points under one UUID. On restore and relaunch, the second snapshot had the same UUID and zero pending GPS points. The real PostgREST side had one workout and 16 points. After worker completion, a third snapshot again had the same UUID and retained the 90.604 m canonical value. [Gateway and worker receipt](SUPABASE_E2E_VERIFICATION.md#simulator-to-disposable-offline-to-online)

**Hosted configured simulator.** A separate simulator signed in with the authorized test account and recorded one synthetic Cycling session. Its stopped-process Isar snapshot and authenticated API queries confirmed one matching UUID, one server row, 16 GPS rows on each side and no locally unsent GPS rows. The first hosted snapshot retained 90.562 m of client distance, while the server displayed 75 m at metrics version 2. After History refresh and relaunch, Isar held 75 m under the same UUID. The hosted archive preserved the reported 90.562 m value. [Hosted comparison](SUPABASE_E2E_VERIFICATION.md)

```sh
xcrun simctl terminate <sim> com.aetron.app
xcrun simctl get_app_container <sim> com.aetron.app data
AETRON_P8_PRIVATE_DIR=<private-snapshot> flutter test --no-pub \
  --reporter json tooling/verification/p8/inspect_copied_isar_test.dart
```

The private run directories `ui/*-snapshot`, `hosted-ui/*-snapshot` and `logs/isar-*.jsonl` contain hashes and inspector receipts. Raw databases, account context, UUID mappings, session tokens and routes are excluded from Git.
