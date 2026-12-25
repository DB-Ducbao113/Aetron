# Final verification — 2026-12-07

Work stayed on `research/final-refinement`, fetched before changes. Application
runtime, native sensors, pedometer, IOD, switching, ledger, UI and backend code
were preserved. No algorithm additions, tuning, public dataset downloads,
production migration, deployment or branch merge.

## Walking deficit

Reproduced **113.088331 m versus 126.810449 m** in the existing Walking noise
case, including with `FLOWFIT_DEBUG_LOCATION=false`. All 91 raw observations
were retained. This is synthetic verification, not physical accuracy evidence.

| Stage | Observed result |
| --- | --- |
| Admission | Five hard rejections: acceleration at 11.1, 71.1 and 84.1 s; speed/acceleration at 66.1 s; legacy bearing at 45.1 s. One tiny chord at 27.1 s. |
| P02 | No measurement rejected in this case. All offered filter updates were applied. |
| Stationary suppression | No stationary metric suppression: reported speed remains 1.4 m/s. The tiny chord does not close GPS ownership; the next contribution spans both seconds. |
| Arbitration/recovery | Each hard rejection costs three 1 s distance intervals: rejected capture, recovery wait and fresh anchor. No step fallback distance was available. |
| Ledger support | Six disjoint GPS intervals cover 75 of the 90 s path. Ideal distance inside those intervals: 105.675375 m; outside: 21.135075 m. |
| Filtered geometry | Credited geometry is 113.088331 m, or +7.412957 m relative to ideal geometry inside owned intervals. |
| Accounting/persistence | Sum of credited geometry equals ledger distance and persisted kilometres within numerical roundoff. No duplicated or lost ledger contribution demonstrated. |

The deficit reconciles as **21.135075 − 7.412957 = 13.722118 m**. Existing
admission/recovery policy explains the omitted support. Its physical impact
requires phone trials; this case does not justify changing gates or parameters.
The enriched Record test asserts conservation without requiring a truth-distance
score. Opt-in trace: `AETRON_PREFIELD_TRACE=true AETRON_PREFIELD_OUTPUT=...`.

## Defect corrected and diagnostic coverage

Private replay truncated capture timestamps to milliseconds, potentially
collapsing distinct observations into duplicates. A failing reproduction showed
two distinct captures becoming the same time. Replay now preserves microsecond
capture keys through raw positions, P01 samples and metadata maps. Existing
millisecond fixtures retain their contract; no runtime filtering changed.

Read complete stored GPS sequences from 12 authorized Supabase workouts using
pagination and exact server counts: **14,636 observations**, **73 gaps over 5 s**.
Eight cycling-labelled sequences span 18.2–39.0 minutes; the available outdoor
pedestrian sequences are three Walking and one Running workout. No excerpts,
resampling, inferred fixes or filled gaps. Stored count does not prove that an
old phone uploaded every originally acquired observation.

All 14,636 legacy rows lack device receipt time. Actual activity is unverified;
motorcycle-derived data remain diagnostic. No independent distances exist for
these recordings. The six existing methods produced 72 diagnostic comparisons;
90 synthetic controls brought the total to 162. Repeated results agree. All
existing millisecond-input results are unchanged by the precision correction.
See [sanitized results](diagnostic_replay_20261207.tsv). Original observations,
IDs, source hashes and detailed outputs stay in the private evidence directory.

## Executed checks

| Check | Result |
| --- | --- |
| `flutter test --no-pub --reporter json` | **1,292 passed; 26 external-input failures; 25 pre-existing skips. Exit 1 retained.** |
| Record, raw metadata/Isar, upload retries, durability, ledger, source arbitration, accounting and native permission tests | **105 passed** after corrections. |
| `tooling/benchmark/prefield_gps_replay_test.dart` with complete recordings | **28 passed**, including timestamp reproduction; 162 comparisons. |
| Walking noise reconciliation with normal and real-location flags | **2 + 2 passed**; identical totals. |
| Full iOS simulator app, Walking/Running/Cycling | **3 passed**: real OS background/foreground via simctl, pause/resume, offline save, reconnect, history and per-observation metadata equality. Sensor events were controlled. |
| Existing outdoor-trial Python checks | **9 passed**: owner/workout scope, independent reference metadata separation, activity grouping, legacy nulls, gaps and motorcycle diagnostic restriction. |
| Backend canonical, Haversine and finalizer checks | **89 passed**. |
| Fresh PostgreSQL metadata migration | **Passed**, including repeat application, legacy nulls, metadata/sentinels, retry deduplication, RLS isolation and existing audit flags/grants. Disposable container stopped. |
| Default configuration and exact field-build defines | **1 + 1 passed**. |
| Focused analysis of five changed Dart files | **No issues**. |

The 26 failures stop at absent-input guards or directory access, before algorithm
comparison assertions: nine GPS fixture cases, seven DeepIOD parity cases, four
CAP-ALSTM parity cases, three PedEval cases and three device-backup cases.
[Every failed test, source guard and absent path is listed separately](blocked_regressions_20261207.tsv).
Missing paths were verified on disk. Assertions and skip policy were preserved;
outcomes beyond those guards remain untested until original inputs are supplied.

Initial simulator attempts exposed missing host background/foreground driving
and descending order in the newly added metadata comparison. Host driving and
explicit ascending order corrected the test procedure; all three activities
were rerun successfully. Failed-attempt logs remain alongside passing evidence.

## Recording, export and collection readiness

New active-session GPS observations preserve original capture time, device
receipt time, altitude, speed, horizontal/heading/speed/altitude accuracy,
heading, platform mock flag and source. The app-level checks compare these
fields from Isar through real local HTTP upload and PostgreSQL readback,
including microsecond timestamps. Invalid platform sentinels remain raw.
Existing tests also cover local reopen, failed writes and upload retries.

The [existing-tool trial workflow](FIELD_TRIAL_WORKFLOW.md) packages byte-identical
CSV with its checksum, actual-activity declaration and independently supplied
wheel reference, then compares the six existing methods on identical input.
No measured owner trial has been imported or evaluated yet.

Both device binaries use `lib/main.dart`, profile mode, isolated field storage,
native sensor defaults, debug location off, mock playback off and auth bypass
off. Source SHA and branch were found in both compiled AOT binaries; build
defines and source-tree pins were checked. Backend: the existing disposable
LAN stack, currently `http://10.238.27.21:56321`; sign in while reachable, record
locally outside Wi-Fi coverage, reconnect before export. No test credentials
or service-role keys are included in the artifact manifests.

- **Android ARM64 APK ready; signature verified.**
  `Aetron-field-111fb74e-arm64.apk`
  SHA-256: `d7aa7e320128a1117a1e8e0ba9c60464b39378cc0440217ebe2bc189a4a1c8e0`.
- **iPhone device compilation passed; installation blocked by signing.**
  Xcode has no account/provisioning profiles for `com.aetron.app` and
  `com.aetron.app.WorkoutLiveActivity`. Preserved unsigned device archive:
  `Aetron-field-111fb74e-iphoneos-unsigned.zip`
  SHA-256: `07e8b696220f0c29a0022f4f0500b6e2198a66aea600c04852420de21ac50d96`.

Build source: `111fb74e937b49fdf2c4898ac57a8468f66f434a`;
tree: `c3bc7e73b1122aac71abfae34f02cb5368c9f470`.
Artifacts, manifests and raw logs:
`/private/tmp/aetron-final-verification-20261207/`.
Android build succeeded despite existing AGP/Kotlin/NDK notices. iOS signed
build failed on provisioning; its unsigned build succeeded. No device install
or physical trial was performed. Physical sensor/background behavior, measured
accuracy and production release remain owner-controlled stages.

Changes: `9659b251` replay precision; `4de244ce` Walking conservation;
`dc09026c` complete metadata integration check; `111fb74e` diagnostic evidence,
blocked-test inventory and reusable trial workflow. This report is a later
documentation-only commit; device binaries retain the exact build revision above.
