# Aetron — final full-system field-readiness audit

Date: **2026-12-08**. This is an evidence-scoped defect and field-readiness
audit, **not** a blanket certificate that every user journey, device mode
or scientific claim passed. The canonical product worktree began clean on
`integration/final-system-rc` at
`871a04a4b4781b80c380e7b40fd51724fa991fa1`.
The installed reference at intake was Aetron Field RC `1.0.1 (4)`,
runtime source `2d83dc9fe9f7c4edec232835218849c521192b10`.
After the narrow connectivity fix and platform-compatibility correction,
the final runtime source is
`ffb6c13a2258e169688c99b0d0f374220ac1e3db`, now installed as
Field RC `1.0.1 (6)`. Documentation-only commits may follow this
runtime SHA; they do not change the executable.

## 1. Operating framework, registry and gate control

Agent Company OS was obtained from the actual repository
`DB-Ducbao113/agent-company-os`, revision
`5241f586ac091b2e3e9a8c8160cb2bb674c7a525`,
in the ignored local audit workspace. Read
`AGENTS.md`, `workflow/UNIFIED-SKILLS.md`,
`workflow/MASTER-WORKFLOW.md`, `workflow/ROUTING-MATRIX.md`,
`workflow/WORKER-GUARDS.md`, `workflow/DEEP-WORK-PROTOCOL.md`,
registered skills and selected playbooks. The actual
`scripts/validate-skill-registry.py` reported:
**10 core, 21 specialists, nine Spec Kit tools, 10 retired, zero errors**.

`FINAL_ROLE_COVERAGE.json` accounts for **all 40 active IDs** by exact
registered path, owner, gate, SHA-256 and applicable/excluded reason.
All 10 core owners were routed to evaluate the full product; the
registered Flutter, backend, mobile QA, performance, accessibility,
automation and scientific specialists have explicit evidence destinations.
Web-only, 3D and video skills are excluded because the test surface is
native Flutter mobile; Spec Kit tools are excluded because this repo
has no initialized `.specify` workspace. Mobile incident response is
conditionally excluded until a real incident is established.

**Independent checker unavailable:** a real attempt to spawn three
separate code-review/security/mobile-checker workers returned
`WORKTREE_STORAGE_UNAVAILABLE` and was rolled back by the connector.
Sequential role-specific scans and independent test tools were executed
but **must not be described as separate reviewer agents**. Code-review
gate 5b is BLOCKED. Source review performed in a single agent cannot
approve its own modifications.

The task's Agent OS materials are under
`tasks/2026-12-08-aetron-full-system-audit/`. Mechanical
`verify-spec.py` passed the draft's format and 22-section-level inventory.
Gate 0 is still BLOCKED on the verbatim original request/playback checkpoint;
the 22 high-level input sections do not prove atomic sentence-level capture.
Gate 7 is BLOCKED by two required original-device database tests.
No downstream role is reported as an unconditional gate PASS.

## 2. Complete source inventory and scope

The reproducible
`tooling/verification/full_system_source_inventory.py` enumerated
**313 handwritten production Dart files**, including **37 screen source
files**, **68 widget files**, **14 provider-named files**, **11
service-named files**, **five repository-named files** and **51
scientific service files**. Other surfaces: **14 native iOS Swift files**,
**three Android Kotlin/Java files**, **40 Supabase migrations**,
**36 SQL `CREATE FUNCTION` definition occurrences** (some repeat the
same name across migrations), **10 Edge Function entrypoints**,
**204 Flutter test source files** and **two Flutter integration-test files**.

The full path list is
`FULL_SYSTEM_SOURCE_INVENTORY.json`. The earlier AST import/dependency
inventory covers 324 Dart files including generated and excluded source.
The file census is **static discovery, not proof that all files were
manually inspected or every source path executed**. Dynamic native
channel calls, services created by plugins, SQL trigger invocations and
generated code need runtime tracing.

`FULL_SYSTEM_COVERAGE_MATRIX.json` maps **19 REQ IDs** to discovered
modules, responsible registered role, named tests/commands, evidence
and verdict. All mandatory areas are present; six requirement-level
areas remain BLOCKED. No uncovered area was silently marked PASS.

### Source-derived runtime ownership

| Path / owner | Actual source anchor | Field concern |
| --- | --- | --- |
| Flutter composition and auth | `lib/main.dart`, `lib/app/app.dart`, `auth_wrapper.dart` | Session and lifecycle |
| Sensor custody and recording | `record_providers.dart`, `workout_session_lifecycle.dart`, `step_tracking_service.dart` | Start, pause, interruption |
| GNSS and AEKF | `workout_tracking_engine.dart`, `gps_pipeline.dart` | Validity, admitted edges |
| Exclusive distance | `adaptive_distance_ledger.dart`, `workout_session_finalizer.dart` | No double counting |
| Local history | `local_db.dart`, `workout_repository_impl.dart` | Isar, owner, unsynced retention |
| Remote synchronization | `workout_remote_datasource.dart`, `workout_providers.dart` | Exact retry, ack, reconciliation |
| Cloud authority | `backend/supabase/migrations`, `deterministic-finalize-worker` | RLS, revision, signed dispatch |
| Visualization | `route_display_sanitizer.dart` and route widgets | Never overwrite distance |
| Native tracking | `ios/Runner/AetronStepSensorPlugin.swift`, Android plugins | Permission, steps, callbacks |
| Credit and analytics | `workout_eligibility.dart`, Home/Goals/History/Analytics providers | Recorded ≠ credited |

The existing
`ARCHITECTURE_SOURCE_MAP.md` and
`CLEAN_CODE_ARCHITECTURE_AUDIT.md` provide full static graph edges.
Current architecture checker: **14/14 controls PASS; one bounded,
documented presentation navigation import cycle; zero violations against
the current rules**. The previously identified large finalizer,
coverage parser and record screen remain debt; no second redesign was
attempted.

## 3. Confirmed defect P1 — Field backend availability vs Internet

**Reproduction / root cause:** at baseline
`lib/core/providers/connectivity_providers.dart`,
`appConnectionProvider` consumed generic
`InternetConnectionChecker.hasConnection/onStatusChange`. In Field RC the
configured Supabase origin is the Mac's private LAN address
`192.168.1.185:57321`. On cellular or another Wi-Fi, general Internet
can be available while that private origin cannot be reached. The
offline indicator in History/Home/Analytics can therefore remain
misleading, and the reconnect handler in
`lib/features/workout/presentation/providers/workout_providers.dart`
is not necessarily triggered when only the local QA origin comes back.

**Minimal correction:** for `kFieldBenchmarkMode` only,
`appConnectionProvider` now uses
`backendReachabilityStream`, which directly checks the pinned origin's
`/auth/v1/health` status with a bounded `HttpClient` timeout and
15-second sequential polling. It emits only real changes in observed
reachability; a success on public Internet alone cannot signal backend
sync readiness. The standard app's Internet checker, server API,
recording algorithms and local database are unchanged. A subsequent
conditional import isolates the native `HttpClient` from Flutter Web,
which uses a non-operational Field-only stub. The Flutter Web release
build passed; Field mode itself remains unsupported on Web.

**RED/GREEN:** `test/field_backend_reachability_test.dart` initially
failed because the backend-specific checks did not exist; four new
test cases subsequently passed: field-compiled provider against QA,
exact health endpoint, missing/5xx service and deduplicated transitions.
The 86 focused recording, raw sync, eligibility, account switching
and route tests passed. This is a verified **host-side correction of
connection status semantics**. Physical mobile-network transitions
and deferred-upload timings have not yet been measured on the iPhone.

**Residual risk:** periodic LAN health probes cost network/battery
resources (not physically measured). A cached authenticated session
is still required to access user-scoped screens while offline; fresh
login and expired token refresh require a reachable Auth service.
Reaching the QA service over public cellular outside LAN is
**unsupported**; no public exposure, VPN or auth weakening was added.

## 4. Full regression and scientific/data tests

| Suite / environment | Observed result | Scope limit |
| --- | --- | --- |
| Flutter unfiltered (`flutter test --no-pub --reporter json`) | **1,494 pass, 2 fail, 25 skip; 1,521 total** | Two original Isar evidence failures; QA gate NOT PASS |
| Flutter filtered (`--exclude-tags external-data`) | **1,467 pass, 0 fail, 6 skip; 1,473 total** | Does not execute original-data cases |
| Targeted connectivity/custody/eligibility/route | **86/86 PASS** | Flutter host; simulated sensor/network faults |
| Analyzer | PASS, zero diagnostics after correction | Static Dart only |
| Architecture checks | **14/14 PASS** | Defined rule set only |
| Deno tests | **233/233 PASS** | Includes Edge/unit contracts; not hosted provider |
| Isolated PostgreSQL SQL scripts | **8/8 PASS** | QA stack, rollback transactions |
| Authenticated backend HTTP E2E | PASS | Local Auth/PostgREST/worker, synthetic accounts |
| Automatic dispatcher | **PASS** | Isolated real cron/pg_net, signed worker, late GPS and route fallback |
| iOS native regression | **6/6 simulator XCTest PASS** | No physical background guarantee |
| Android debug build | **PASS** | Android instrumentation not run |
| Flutter Web release build | **PASS** | Browser interaction journeys not audited |

One concurrent-host full-suite run additionally failed a timing benchmark
(`trajectory_preprocessing_dataset_benchmark_test.dart`) at 2,030 ms
against its unchanged 500 ms threshold while Xcode compilation ran.
The identical benchmark PASSED in isolation once Xcode was idle.
No tolerance or assertion was weakened. The complete isolated
full-suite rerun is saved separately; the contention failure remains
in `full-system-last-default.jsonl`.

The two full-suite failures remain
`test/inspect_backups_test.dart` and
`test/inspect_live_iphone_test.dart`. They require exact authentic
original iPhone Isar files, absent from the active private test paths.
The official `FAILURE-REPORT-01.md` records the blocker. The 25
skips remain explicitly reported; they are not silently transformed to
PASS or removed. `FLUTTER_TEST_RECONCILIATION.md` documents the prior
1,507/1,517/1,469 identities and filtering provenance; the four
new test identities account for the current 1,521 unfiltered total.

Targeted tests cover step counter boundaries, interval custody,
recording recovery, reprocessing, canonical metrics, outlier/fault
behavior, raw retry acknowledgement, account switching, eligibility,
route rendering independence and backend revision guards. **No scientific
accuracy percentage or physical GPS drift reduction is asserted**.

## 5. Isar, synchronization, backend and credit authority

Observed implementation contracts:

- A finished session is cached locally before any optional remote
  completion; pending rows and raw evidence retain account ownership.
- Raw GPS and step identities must survive timeout/duplicate retry,
  exact readback and partial upload failure. Client display
  reconciliation must not erase unacknowledged pending evidence.
- Backend RLS and signed deterministic worker enforce server-side
  credit policy; route correction cannot assign matched confidence
  when no verified matcher is present.
- Home, History, Goals, Analytics and statistics use eligibility
  helpers to distinguish recorded workouts and credited contributions.

Focused Flutter, authenticated HTTP and isolated SQL tests verify
selected positive/negative paths. The new isolated QA automatic dispatcher
test exercised Auth upload → database queue → cron → pg_net →
Edge Runtime → signed worker → revision-fenced finalization, including
late GPS evidence and route fallback. The current source change does
not modify migrations or worker contracts. The current synthetic
dispatcher run PASSED and saved a receipt at
`build/architecture-audit/full-system-dispatch-receipt.json`.
Physical phone raw-count comparison remains pending.

## 6. Security threat model and privacy review

**Trust boundaries:** sensor OS → Flutter process → Isar/secure store;
Flutter user JWT → Supabase Auth/PostgREST/RLS; database queue →
signed Edge worker; private development Git history → potential public
origin. GPS path and workout evidence are sensitive personal data.

| STRIDE class | Threat and controls tested | Remaining gap |
| --- | --- | --- |
| Spoofing | Token login, missing/replayed worker signature, owner JWT checks | Real stolen-device/auth lifecycle not penetration tested |
| Tampering | Raw owner/identity, malformed batch rejection, revision/nonce fences | Original phone archive absent |
| Repudiation | Immutable raw counts, capture vs receipt timestamps, worker jobs | Physical capture-to-export audit pending |
| Information disclosure | Account RLS, secure token storage, GPS only in private QA | **48 flagged historical Git objects** require private manual review |
| Denial of service | Network timeouts, retry and optional offline mode | Long-run resource/worker saturation not measured |
| Elevation of privilege | Cross-account REST, service-role worker boundaries | Hosted production permissions untouched and not audited live |

The pre-existing
`SAFE_PUBLICATION_REVIEW.md` enumerated **15,806 reachable objects**
at commit `871a04a4`, flagging 48 objects by marker categories.
Flags may include false positives; **an unflagged object is not
certified safe**. No object contents, credentials, private GPS
trace or device database is included in this report.
**Public Git publication remains HOLD**. User data is not uploaded to
the reporting repo.

AI features and privacy require provider disclosure, output controls,
token confidentiality and retention checks; local E2E exercised
AI fallback/cache/auth, but end-user disclosure and live provider
behavior were not verified.

## 7. UX, accessibility, Android/iOS and performance limitations

Source discovery identified 37 screen source files. Existing tests
exercise selected authentication, profile, Home, History, workout,
settings, Goals, Analytics and notification paths. **Every screen's
five normal/loading/empty/error/success states has not been manually
observed** on the physical phone. VoiceOver/TalkBack, Dynamic Type,
contrast and touch targets require dedicated device coverage;
no WCAG accessibility compliance claim is made.

The iOS 6-case simulator suite checks channels, permission callback,
historical pedometer query, canceled stream isolation, a simulated
background notification and a Live Activity unknown-method path.
It does **not** prove physical background location while locked,
application suspension/killed-process survival or Live Activity
start/update/end. Android source and debug build were verified in the
earlier RC cycle, not a fresh Android instrumentation run of this candidate.

**CPU, RAM, frame timing, battery consumption, sustained map load,
database growth, GPS processing overhead and long-duration background
energy are NOT MEASURED on this candidate.** Host test durations and
simulator build success cannot substitute for profile-mode device
traces. The required physical collection procedure in
`FIELD_DATA_COLLECTION_PROTOCOL.md` names the measurements to capture.

## 8. Final Field RC build 6 and device verification

The source-committed candidate
`ffb6c13a2258e169688c99b0d0f374220ac1e3db` was built in
**iOS Profile mode** with Field RC bundle
`com.aetron.app.fieldrc`, version **1.0.1 (6)**,
real-sensor and real-auth flags and a private QA backend origin
`http://192.168.1.185:57321`. No production identity or public
network exposure was substituted.

| Artifact property | Verified value |
| --- | --- |
| AOT source revision | `ffb6c13a2258e169688c99b0d0f374220ac1e3db` |
| Source fingerprint (SHA-256 of Git archive) | `882daa73ffe85ad6d02c57c3f674e1d3d53a9a0848608e80e7df66e4ceb77765` |
| IPA path (private local build) | `build/field-rc6/aetron-field-rc6-ios.ipa` |
| IPA bytes | **19,324,642** |
| IPA SHA-256 | `33ebade281dbf6eaec1be5c99fd704e45bbba7425275f34cd60e13aac15662f5` |
| Signing and profiles | Main and Live Activity strict codesign PASS; paired device included, valid until **2026-12-15 04:52 UTC** |
| Installation | **PASS**: in-place update to Field RC build 6 |
| Local persistence | **3/3 Documents paths and SHA-256 hashes preserved** before launch |
| Original Aetron production | Still independently installed as **1.0.1 (2)** |
| Device process launch | **PASS**: app launched via devicectl |

The final signed source and hash receipt is in the private ignored
`build/field-rc6/private/verified-build.json`. The installed app was
verified through the device's actual app inventory; a screenshot or
simulator-only installation is not substituted. No uninstall, Isar
reset, linked backend deployment, shared-branch rewrite or production
update occurred. The QA account's remote `client_recording` count
was checked before installation (zero); unrelated synthetic/stale
records in QA were left untouched.

**Still not proven:** manual UI sign-in after this update, workout
continuation while disconnected from LAN, GPS capture through an actual
field route, step count while iOS suspends the app, long-duration
resource behavior and a physical smoke workout. These must be performed
and retained as independent field evidence.

## 9. Final decisions and release controls

| Decision | Verdict | Required to clear |
| --- | --- | --- |
| Installation readiness | **GO for install/launch** | Signed Profile RC6 installed, source pinned, 3/3 existing file hashes preserved |
| Controlled diagnostic collection | CONDITIONAL GO | Actual unlocked-device smoke workout, permissions, local custody and LAN/back-online behavior |
| Scientific accuracy acceptance | **NO-GO** | Independently measured walking/running/cycling/indoor reference trials |
| Public Git publication | **HOLD** | Private reachable-object review and separately approved sanitized history |
| Production release | **NO-GO** | Required QA gates, independent reviewer and physical acceptance |

The live QA backend's private LAN hostname/IP is not a publicly
accessible service. Do not weaken its security or treat 4G Internet
as a valid upload connection. Keep the user's original production
application, Field data, research, thesis and recovery backups.
No main merge, production deployment or public push is authorized.

## 10. Source and evidence ledger

- Registry and role accounting:
  `FINAL_ROLE_COVERAGE.json`; operating framework pinned at
  `5241f586`, registry validator PASS.
- Complete static source paths:
  `FULL_SYSTEM_SOURCE_INVENTORY.json`.
- REQ-to-module-to-role-to-test matrix:
  `FULL_SYSTEM_COVERAGE_MATRIX.json`.
- Original audit and diagrams:
  `CLEAN_CODE_ARCHITECTURE_AUDIT.md`,
  `ARCHITECTURE_SOURCE_MAP.md`.
- Full Flutter and focused raw logs (private, ignored):
  `build/architecture-audit/full-system-final-serial-default.jsonl`,
  `full-system-last-filtered.jsonl`, `full-system-focused.log`.
- Backend and checker logs (private, ignored):
  `build/architecture-audit/full-system-deno.log`,
  `full-system-sql.log`, `full-system-backend-http.log`.
- Existing safe-publication evidence:
  `SAFE_PUBLICATION_REVIEW.md`; current reachable scan still
  requires publication clearance.
- Test failure, formal gate record and remaining blockers:
  `tasks/2026-12-08-aetron-full-system-audit/`.

**Integrity rule:** an output is a scoped observation, not proof that
everything in its surrounding subsystem was verified. All mandatory
gaps and failed cases remain blocking in the Agent Company OS ledger.
