# Field RC build 4 — architecture verification and iPhone handoff

Date: 2026-12-08. Canonical product branch:
`integration/final-system-rc`. Signed **app source revision**
`2d83dc9fe9f7c4edec232835218849c521192b10`.
The documentation-only handoff commit follows the signed revision;
it does not change the executable. Existing `main`, research and thesis
branches and all private recovery references are preserved.

## Flutter regression identity reconciliation

See [FLUTTER_TEST_RECONCILIATION.md](FLUTTER_TEST_RECONCILIATION.md) for
the exact named identities and commands. The prior `f46b4b10` full run
reported 1,480 pass / two fail / 25 skip = **1,507**. A full, equivalent
`flutter test --no-pub --reporter json` on `b6ce2860` returned
**1,490 pass / two fail / 25 skip = 1,517**. No test was removed or renamed;
ten were added. Adding `--exclude-tags external-data` omitted **48**
identities (27 pass, 19 skip, two failed due missing original database):
**1,463 pass / zero fail / six skip = 1,469**. The 38-test difference
is `+10 - 48`, not a drop in test coverage.

The two unresolved unfiltered failures are
`test/inspect_backups_test.dart` and
`test/inspect_live_iphone_test.dart`, requiring specific original device
backups that are not committed to Git. The isolated baseline archive
produced additional missing-private-fixture failures and was reported
separately; no synthetic backup was substituted.

## Verified architecture and scientific invariance

The prior source-level audit and diagrams remain authoritative:
[CLEAN_CODE_ARCHITECTURE_AUDIT.md](CLEAN_CODE_ARCHITECTURE_AUDIT.md) and
[ARCHITECTURE_SOURCE_MAP.md](ARCHITECTURE_SOURCE_MAP.md). The original
**3 import cycles → 1** and **8 checkable boundary violations → 0**
improvements remain unchanged. The surviving presentation navigation
cycle is pinned to its exact observed edges; further large refactors to
`WorkoutSessionFinalizer`, `parseMeasurementCoverage` and
`RecordScreen.build` are not justified by a newly reproducible defect.

The RC4 native changes do not alter Dart workout metrics, AEKF, GNSS
preprocessing, ledger authority, route display or backend eligibility
equations. **86 focused Flutter tests passed** across native-step adapter,
pause/resume, canonical distance, route V2, raw acknowledgement,
scientific result and eligibility/credit. The complete filtered suite
had 1,463 pass, six skip. An unfiltered equivalent suite retains the
two original database evidence failures. Do not interpret tests as
physical measurement accuracy.

## Native changes and test evidence

An explicit `AetronPedometerDriver` wrapper in
`ios/Runner/AetronPedometerDriver.swift` lets native tests isolate
Core Motion availability, permission and historical readings. The
existing `AetronStepSensorPlugin.swift` now validates query chronology
and uses a stream generation to reject late events/errors after cancel
or restart, so delayed hardware callbacks cannot write to a later
recording stream. Method/Event Channel payload keys and units remain
unchanged.

`xcodebuild test` on an iOS 26.5 simulator passed **six XCTest** covering
permission denial and first authorization callback, historical
timestamps/captured interval, event custody/restart/late callback,
a simulated background notification not stopping the stream, and
unknown Live Activity method handling. This replaces the former sample
`RunnerTests.swift` test. Actual physical Core Motion delivery,
OS-suspended tracking, kill/relaunch recovery, Live Activity
start/update/end and true permission UX **remain NOT VERIFIED**.

## Profile-mode iOS artifact and source provenance

The field app was configured using `flutter build ios --profile
--config-only --no-codesign --no-pub --build-name=1.0.1 --build-number=4`
with local-only `--dart-define` values and built with
`xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner
-configuration Profile` using device-targeted automatic provisioning.
No production signing identity, bundle or backend was substituted.

| Property | Verified value |
| --- | --- |
| Source revision embedded in AOT | `2d83dc9fe9f7c4edec232835218849c521192b10` |
| Git archive SHA-256 source fingerprint | `862f37103c25c4d0878f75dba427e67df6ee0789492e20ddbbe4d38d230bf32f` |
| Field bundle | `com.aetron.app.fieldrc` |
| Extension bundle | `com.aetron.app.fieldrc.WorkoutLiveActivity` |
| Version / build | `1.0.1 (4)` |
| Mode | iOS Profile, Field benchmark, real sensors/auth, mock and bypass flags false |
| Backend origin compiled into app | `http://192.168.1.185:57321` |
| Signed IPA | `build/field-rc4/aetron-field-rc4-ios.ipa` |
| IPA size | 19,327,320 bytes |
| IPA SHA-256 | `6a2a8ee816fa72c1f67363e248d2733d41014af6743f19d76ebfdaf561d0f828` |

Both main app and Live Activity extension passed deep strict
`codesign --verify`; both development provisioning profiles were
unexpired and included the paired physical iPhone 15 Pro Max. The
revision and source fingerprint strings were verified in the AOT
`App.framework` executable. Complete local receipts, build logs and
source defines are private and ignored in `build/field-rc4/private/`.

## Physical device installation and data safety

On the paired iPhone 15 Pro Max, the previous installed apps were
production `com.aetron.app` **1.0.1 (2)** and Field RC
`com.aetron.app.fieldrc` **1.0.1 (3)**. Before installation,
`devicectl device copy from` copied Field Documents to an ignored,
private, mode-restricted directory. Three files were recorded with
SHA-256 in a private manifest.

The new `Runner.app` was installed with `devicectl device install app`,
exit 0, **in place** using the existing Field bundle ID. The installed
inventory now shows Field RC **1.0.1 (4)** and production **1.0.1 (2)**.
No application was uninstalled, no data container was cleared, and no
database migration file or Isar schema model changed relative to
`f46b4b10`. The same three Field Documents files were copied
after the update and **all three paths and SHA-256 hashes matched**.
`devicectl device process launch` for Field RC4 succeeded. The device
also reported `passcodeRequired=true` at inspection time, so
launch success alone does not prove foreground manual authentication
or physical recording lifecycle.

## Isolated backend and automatic processing

The dedicated local Supabase project remains
`aetron-e2e-final-rc-20261208`, API `127.0.0.1:57321` on the Mac,
database `57322`, and device LAN origin
`192.168.1.185:57321`. Health responded HTTP 200; original
credentials and secrets were not printed. The existing worker source
copies differed from the verified branch; with zero running/queued
jobs, their exact pre-update trees were backed up privately and
verified by SHA-256, then only the changed/additional source files
were copied into the isolated QA runtime. `start_field_workers.py
--check-only` passed afterward. No hosted Supabase deployment,
database reset, or production migration was performed.

The synthetic local HTTP dispatcher verification **PASSED**, recording
successful authenticated workout persistence, real cron-driven
deterministic finalization and revision fencing, automatic reprocessing
after late raw GPS evidence, and automatic route fallback without
fabricated matched distance. All three phases were recorded in
`build/field-rc4/private/field4-dispatch.log` with a separate
receipt. All synthetic workout observations remain local and have
no authority as physical GPS field data. The physical phone's
post-update username/password interaction, live GPS custody,
pause/resume while suspended, and real on-device processing status
are separate acceptance gates.

## Safe publication and handoff decisions

See [SAFE_PUBLICATION_REVIEW.md](SAFE_PUBLICATION_REVIEW.md).
The last source scan enumerated all reachable Git objects on the
unpublished product branch, with potentially private tokens,
location evidence and private path objects. **Public push HOLD**.
No force push, main merge, production deployment or private archive
upload occurred. Full original history and private recovery snapshots
must remain outside the public repository; any publication must be a
separately reviewed sanitized snapshot in a fresh Git history.

**Field installation: PASS. Controlled diagnostic field acquisition:
CONDITIONAL GO** only with unlocked device, correct account/profile,
permissions, reachable isolated backend and explicit user-controlled
physical workout. **Scientific accuracy acceptance: NO-GO** until
independently measured ground truth, actual motion/step and outage
trials. **Production: NO-GO / RELEASE HOLD ACTIVE.**
