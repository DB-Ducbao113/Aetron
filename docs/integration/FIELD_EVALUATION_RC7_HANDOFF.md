# Field Evaluation — RC7 handoff

Date: 2026-12-08. Product branch: `integration/final-system-rc`.
Runtime implementation `9352b9af`; signed candidate source
`3952bdba5908c9011dcc5da01fd81111820bef0d`.

## Functionality and evidence

The Field-only Record preflight captures observer-entered trial ID, scenario,
route ID, reference metres, optional steps, and notes. Diagnostic-only
recording leaves references absent. One-touch indoor/outdoor markers write
the original UTC event into a workout-specific append-only journal.
The Record notifier records canonical environment, recording source and
lifecycle changes independently of the IOD observations; IOD rows retain
both snapshot time and actual prediction timestamp. Ground truth and reference
metadata are never inputs to the measurement or eligibility algorithms.

The exporter is accessible from Summary and Workout Details after finalization.
It packages the journal, IOD files, immutable original client result, cached
workout, raw GPS and step rows with acknowledgement flags, and an owner-scoped
remote workout snapshot when available. An incomplete journal/sample stream
is flagged, a mismatched owner is rejected, and offline remote status is
explicit. The original backend row and local measurements are kept separate.
Remote counts and exact identity checks still use the existing isolated QA
diagnostics. Cycling does not run IOD, by existing design.

The reporting script
`tooling/verification/integrated_benchmark/system_benchmark/field_trial_report.py`
computes descriptive distance/step error and environment transition latency
with explicit missing/missed/early-target states. It rejects duplicate workout
exports, excludes zero denominators from MAPE and separates simulated and
incomplete evidence from observer-reported cases. No physical accuracy claim.
Workflow: `FIELD_DATA_COLLECTION_PROTOCOL.md`.

## Verification

- Full unfiltered Flutter regression: 1,496 PASS, 2 FAIL, 25 SKIP
  (1,523 total). The same two pre-existing original-device Isar inspection
  cases require the authentic historical backup/live inputs:
  `inspect_backups_test.dart` and `inspect_live_iphone_test.dart`.
  No new failed identity; the full QA gate remains blocked.
- Flutter analyzer: no issues; 91 focused tests passed (journal, permission
  scope, IOD UI, WP12 causal replay and recording durability).
- Architecture controls: 14/14 passed, no new rule violations.
- Python report tests: 3/3 passed (zero denominator, matched and missed
  transitions, already-target state before marker).
- Actual iOS simulator: `integration_test/field_evaluation_device_test.dart`
  passed on iPhone SE (3rd generation). Real widgets, local Isar, IOD files
  and field export service; synthetic inputs and isolated owner, no app auth
  or real backend assertions. Both offline export and synthetic remote
  snapshot, raw identity presence, exact markers and wrong-owner rejection
  checked. The Flutter integration runner removed its ephemeral app container,
  so host report processing of that exact exported file was not performed.
- Full application simulator test compiled and launched, but stopped at the
  synthetic account's mandatory password upgrade screen. No real authenticated
  end-to-end field-export or backend sync PASS claimed from that test.

## Installed Field RC7

| Property | Verified |
| --- | --- |
| App | Aetron Field RC 1.0.1 (7), iOS Profile |
| Bundle | `com.aetron.app.fieldrc` |
| Source | `3952bdba5908c9011dcc5da01fd81111820bef0d` |
| Source fingerprint | `49bc58efead6eb0abf97ea6cb1e67ea08f11716ac84be50ecce5514dfc33b933` |
| IPA | `build/field-rc7/aetron-field-rc7-ios.ipa` (private ignored path) |
| IPA SHA-256 | `63470d6099183883df25f159edaca3a90d2f414dce62fed840a3185fc4ffa032` |
| Signing | Main app and extension valid, paired device included; expires 2026-12-15 |
| Physical install | In-place update from RC6; launch command PASS |
| Data | 4 workouts / 0 checkpoint rows on read-only pre-update backup; two stable snapshots; all 9 Documents files unchanged immediately after update |
| Production app | `com.aetron.app` remains 1.0.1 (2) |
| Isolated backend | `http://192.168.1.10:57321`; Mac LAN health 200 |

The Mac's former address `192.168.1.185` stopped responding and the current
private address was verified before compilation. The isolated backend remains
the same stack, not a production service. A changed origin may require
signing in again using the existing Field account. On-phone authentication,
actual LAN access, physical marker timing, raw sensor accuracy and the
signed-worker chain after RC7 installation are not yet verified. No device
database was erased and no application was uninstalled.

**Installation GO. Controlled diagnostic collection conditional GO after
an operator smoke workout and export. Scientific acceptance and production
release NO-GO; public Git publication HOLD.** Existing research/thesis
branches and private archives are preserved.
