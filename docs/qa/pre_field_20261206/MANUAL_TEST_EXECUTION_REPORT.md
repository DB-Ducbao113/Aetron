# Application execution report

Status: **IN_PROGRESS; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120604), base d5ad2ecf plus source fingerprint88ddaa56. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Per-case build identities distinguish executions.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

Lab execution: **63/272 applicable environment-case pairs**; **61/63 passed/executed**; failures2; blocked0; unexecuted209. NOT_SUPPORTED0. Physical cases are reported separately.

Only ios/android UI entries with action/tree/screenshot evidence are manual-style application tests. Host replay, SQL, HTTP and automated widget checks retain their separate layers. Native system-prompt acceptance may be performed by XCTest’s default interruption handler; the actual chosen button must be recorded.

|Case|Environment|Result|Evidence|Observation|
|---|---|---|---|---|
|AUTH-01|ios|PASS|AUTH-01-login-initial|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-01|android|PASS|AND-AUTH01-login|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|AUTH-02|ios|PASS|AUTH-02-empty-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-02|android|PASS|AND-AUTH02-empty|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|AUTH-04|ios|PASS|AUTH-03-invalid-login|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-05|ios|PASS|ONB-01-welcome|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-05|android|PASS|AND-AUTH03-signed-in|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|ONB-01|ios|PASS|ONB-01-welcome; ONB-02-welcome; ONB-03-welcome; ONB-04-welcome|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-03|ios|PASS|ONB-07-empty-name-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-04|ios|PASS|ONB-08-profile-setup|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-05|ios|PASS|ONB-09-profile-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-08|ios|PASS|HOME-01-empty; service.jsonl|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|NAV-01|ios|PASS|HOME-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|NAV-02|ios|PASS|HOME-01-empty; HIST-01-empty; REC-01-activity; STATS-01-empty; PROF-01-overview|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|NAV-02|android|PASS|AND-HIST01-synced; AND-STATS01-week; AND-PROF01-overview; AND-REC01-activity; AND-PERM02-location-denied|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|HIST-01|ios|PASS|HIST-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|STATS-01|ios|PASS|STATS-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|MAP-01|ios|PASS|REC-W07-paused.png|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PROF-01|ios|PASS|PROF-01-overview|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PROF-01|android|PASS|AND-PROF01-overview|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|SET-01|ios|PASS|SET-01-light; SET-08-footer|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|SET-01|android|PASS|AND-SET01-light|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|SET-03|ios|PASS|SET-05-imperial; SET-06-language-options|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|SET-03|android|PASS|AND-SET04-imperial; AND-SET05-vietnamese|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|SET-04|ios|PASS|SET-07-vietnamese; NOTIF-01-settings|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|SET-04|android|PASS|AND-SET05-vietnamese; AND-REC01-activity|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|PERM-01|ios|PASS|PERM-01-location-dialog; PERM-02-denied-recovered; PERM-03-settings-opened; PERM-04-return-from-settings|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PERM-02|ios|PASS|REC-W02-gps-ready; REC-W06-active|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PERM-03|ios|PASS|REC-W05-live.png; PERM-05-motion-allowed; logs/driver-run.log|Actual Motion system prompt accepted by XCTest default interruption handler; TCC grant verified. Hardware step accuracy unmeasured.|
|PERM-04|android|PASS|AND-PERM07-motion-denied; AND-PERM09-cancel|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|PERM-04|ios|PASS|QA004-IOS07-walk-denied; qa004-ios-permissions.json|Motion revoked via simulator control; actual denied pedestrian guidance. Recovery grant tested separately.|
|DATA-01|ios|PASS|isar-ios-offline-results.json; isar-ios-restored-results.json; isar-reconnection-comparison.json|Real copied simulator Isar opened with host engine:3UUIDs retained;GPS431/10/117 unchanged;offlineCycling5pending→0;distance delta≤2.3e-13m.|
|DATA-04|ios|PASS|REC-C09-offline-summary; isar-reconnection-comparison.json; worker-dispatch-1796537053468810000.json|Controlled HTTP503, local save, process relaunch, reconnect, raw drain and real worker completion. This is backend outage, not cellular outage.|
|LIFE-04|ios|PASS|LIFE-02-home-restored; HIST-04-three-activities|Actual XCUI interaction; no physical accuracy claim.|
|UI-06|ios|PASS|QA002-03-live-accessibility.tree; QA002-04-large-accessibility.tree; QA002-05-paused-accessibility.tree|QA-002 corrected native live metric values/units and secondary notes; audible VoiceOver traversal remains unverified. Saved metrics separate scope.|
|PERF-03|ios|PASS|REC-W12-summary|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|SEC-01|host|PASS|security-http-results.json|{'anonymous_read_http': 200, 'returned_rows': 0}|
|SEC-02|host|PASS|security-http-results.json|{'workout_http': 200, 'workout_rows': 0, 'profile_rows': 0}|
|SEC-03|host|PASS|security-http-results.json|{'cross_owner_patch_http': 200, 'target_unchanged': True}|
|SEC-04|host|PASS|security-http-results.json|{'tampered_and_expired_http': [401, 401]}|
|SEC-05|host|PASS|security-http-results.json|{'unsigned_worker_http': 401}|
|SEC-06|host|PASS|worker-dispatch-1796536067467211000.json|Real isolated HTTP worker completed then returned noop for consumed signed nonce.|
|SEC-07|host|PASS|security-http-results.json|{'invalid_numeric_profile_http': 400, 'sqlstate': '22P02'}|
|SEC-08|host|PASS|security-http-results.json|{'forged_delete_owner_argument_http': 404, 'other_owner_workout_retained': True, 'scope': 'unexpected owner argument rejected; own-account UI deletion separate'}|
|REC-W01|ios|PASS|REC-W06-active|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W03|ios|PASS|REC-W10-stop-confirm; REC-W11-interruption-return|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W04|ios|PASS|REC-W12-summary|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W06|ios|PASS|REC-W11-interruption-return|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-R01|ios|PASS|REC-R02-live|Actual XCUI interaction; no physical accuracy claim.|
|REC-R03|ios|PASS|REC-R04-continued|Actual XCUI interaction; no physical accuracy claim.|
|REC-R04|ios|PASS|REC-R05-summary|Actual XCUI interaction; no physical accuracy claim.|
|REC-C01|android|PASS|QA003-AND03-cycling-live; QA003-AND04-cycling-paused; QA003-AND06-summary; qa003-android-permission-identity.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C01|ios|PASS|QA004-IOS03-cycle-live; QA004-IOS04-cycle-pause; QA004-IOS06-cycle-summary; qa004-ios-permissions.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C02|android|PASS|QA003-AND03-cycling-live; QA003-AND04-cycling-paused; QA003-AND06-summary; qa003-android-permission-identity.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C02|ios|PASS|QA004-IOS03-cycle-live; QA004-IOS04-cycle-pause; QA004-IOS06-cycle-summary; qa004-ios-permissions.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C03|ios|PASS|REC-C08-gps-recovered; REC-C09-offline-summary|Actual XCUI interaction; no physical accuracy claim.|
|REC-C03|android|PASS|QA003-AND05-finish-confirm; QA003-AND06-summary|Continue workout then finish/save on same session.|
|REC-C04|ios|PASS|QA004-IOS03-cycle-live; QA004-IOS04-cycle-pause; QA004-IOS06-cycle-summary; qa004-ios-permissions.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C04|android|PASS|QA003-AND03-cycling-live; QA003-AND04-cycling-paused; QA003-AND06-summary; qa003-android-permission-identity.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|TRK-09|host|PASS|native-motion-pipeline-final.json; native-worker-results.json; logs/native-worker-final-retest.log|Record in-memory persistence versus real canonical worker; full adaptive snapshot and coverage compared. Actual simulator Isar readback tracked separately in DATA-01.|
|ANTI-01|host|FAIL|native-motion-pipeline.json; native-worker-results.json|Conditional false counter reports credited under synthetic stationary ground truth. Hardware false event frequency unmeasured; QA-001.|
|ANTI-02|host|FAIL|native-motion-pipeline-final.json|Established stationary GPS holds distance at zero but injected native counts/cadence still receive credit. No physical sensor false-trigger rate claim.|
|ANTI-03|host|PASS|native-motion-pipeline.json|Only synthetic valid-counter retention, not real gait/treadmill accuracy.|
