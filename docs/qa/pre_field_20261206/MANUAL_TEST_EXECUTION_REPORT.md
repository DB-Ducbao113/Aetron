# Application execution report

Status: **IN PROGRESS; QA INCOMPLETE; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120606), base8175aeaa plus source fingerprintf71588f0. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Trusted TLS Debug build1.0.1(6120607) at5736aefa preserves403 runtime source hashes and the same fingerprint; backend transport changes to trusted TLS18867. Per-case build identities distinguish executions.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. See [resumption evidence](RESUMPTION_VERIFICATION.md) and [completion execution](COMPLETION_EXECUTION.md) for the executed scope. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

Lab execution: **159/273 applicable environment-case pairs**; **157/159 passed/executed**; failures2; blocked1; unexecuted114. NOT_SUPPORTED1. Physical cases are reported separately.

Only ios/android UI entries with action/tree/screenshot evidence are manual-style application tests. Host replay, SQL, HTTP and automated widget checks retain their separate layers. Native system-prompt acceptance may be performed by XCTest’s default interruption handler; the actual chosen button must be recorded.

|Case|Environment|Result|Evidence|Observation|
|---|---|---|---|---|
|AUTH-01|ios|PASS|AUTH-01-login-initial|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-01|android|PASS|AND-AUTH01-login|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|AUTH-02|ios|PASS|AUTH-02-empty-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-02|android|PASS|AND-AUTH02-empty|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|AUTH-03|android|PASS|AND-AUTHBOUND0..2|Actual native UI interaction; invalid usernames rejected and wrong-password error settled before retry.|
|AUTH-03|ios|PASS|FIN-IOS06..08|Actual short/email-shaped/invalid-character usernames rejected before authentication.|
|AUTH-04|ios|PASS|AUTH-03-invalid-login|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-04|android|PASS|AND-AUTHWRONG02-settled|Actual native UI interaction; invalid usernames rejected and wrong-password error settled before retry.|
|AUTH-05|ios|PASS|ONB-01-welcome|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-05|android|PASS|AND-AUTH03-signed-in|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|AUTH-06|ios|PASS|FIN-IOS10..12|Empty,weak and mismatched registration inputs rejected; no signup for invalid input.|
|AUTH-06|android|PASS|FIN-AND07..09|Empty,weak and mismatched registration inputs rejected; no signup for invalid input.|
|AUTH-07|ios|PASS|FIN-IOS10..12|Existing user1 registration rejected as already registered; original account/profile/workouts preserved.|
|AUTH-07|android|PASS|FIN-AND07..09|Existing user1 registration rejected as already registered; original account/profile/workouts preserved.|
|AUTH-08|ios|PASS|FIN-IOS19-current; FIN-new-registration-receipt.json|Real Supabase signup of disposable account reached onboarding; local QA autoconfirm is fixture-only.|
|AUTH-08|android|PASS|FIN-AND11-registered-settled; FIN-new-registration-receipt.json|Real Supabase signup of disposable account reached onboarding; local QA autoconfirm is fixture-only.|
|AUTH-12|ios|PASS|AUTH-UPDATE02..07; password-restore-verification.json||
|AUTH-12|android|PASS|FIN-AND31..37|Disposable account: weak/mismatched inputs rejected, valid password update succeeded; after logout/process restart old password rejected and new password signed in. Original user1 password untouched.|
|AUTH-13|ios|PASS|AUTH-LOGOUT05..06||
|AUTH-13|android|PASS|FIN-AND02..04|Cancel retained the authenticated session before explicit logout.|
|AUTH-14|ios|PASS|AUTH-LOGOUT07; AUTH-UPDATE07-relogin||
|AUTH-14|android|PASS|FIN-AND34..37; FIN-profile-and-isolation-receipt.json|Disposable account logout, force-stop/relaunch remained signed out; fresh login returned its own saved profile and empty-workout Home. A→B→A saved-workout isolation remains DATA-06 scope.|
|AUTH-15|ios|PASS|RESUME-IOS43..44; RESUME-IOS51..52; RESUME-backend-after.json|Actual Delete Account dialog opened and Cancel selected; own account and workouts retained after restart. Confirmed deletion of a disposable account remains a separate unexecuted case.|
|AUTH-15|android|PASS|RESUME-AND45..48; RESUME-backend-after.json|Actual Delete Account dialog opened and Cancel selected; own account and workouts retained after restart. Confirmed deletion of a disposable account remains a separate unexecuted case.|
|ONB-01|ios|PASS|ONB-01-welcome; ONB-02-welcome; ONB-03-welcome; ONB-04-welcome|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-01|android|PASS|FIN-AND11..15|All four distinct welcome pages observed, including Get started.|
|ONB-02|android|PASS|FIN-AND12..16|Back restored page1, then later Back/Next and Skip reached athlete setup once.|
|ONB-03|ios|PASS|ONB-07-empty-name-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-03|android|PASS|FIN-AND17-name-empty|Empty name rejected with at-least2-character error.|
|ONB-04|ios|PASS|ONB-08-profile-setup|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-04|android|PASS|FIN-AND18-profile-empty; FIN-AND20-profile-ready|Aetron QA Android accepted; biometric setup contains the entered name.|
|ONB-05|ios|PASS|ONB-09-profile-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-05|android|PASS|FIN-AND21-profile-required|Blank weight/height/age each reported as required.|
|ONB-06|ios|PASS|FIN-IOS27..29; FIN-profile-and-isolation-receipt.json|Verified actual input29kg/99cm/9years and301kg/251cm/121years; all outside-bound values rejected. Valid70kg/170cm/30years then persisted.|
|ONB-06|android|PASS|FIN-AND23..25; FIN-profile-and-isolation-receipt.json|Verified actual input29kg/99cm/9years and301kg/251cm/121years; all outside-bound values rejected. Valid70kg/170cm/30years then persisted.|
|ONB-08|ios|PASS|HOME-01-empty; service.jsonl|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-08|android|PASS|FIN-AND25..29; FIN-profile-and-isolation-receipt.json|Male70kg/170cm/age30 saved; Home displays Aetron QA Android and backend matches.|
|NAV-01|ios|PASS|HOME-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|NAV-01|android|PASS|FIN-AND26-new-home|Fresh disposable account: weekly0.0km,0% and no recent activities; no original-owner records.|
|NAV-02|ios|PASS|HOME-01-empty; HIST-01-empty; REC-01-activity; STATS-01-empty; PROF-01-overview|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|NAV-02|android|PASS|AND-HIST01-synced; AND-STATS01-week; AND-PROF01-overview; AND-REC01-activity; AND-PERM02-location-denied|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|NAV-04|ios|PASS|GOAL-01-open||
|NAV-05|ios|PASS|ACH-01..03||
|NAV-06|ios|PASS|NOTIF-20-current||
|HIST-01|ios|PASS|HIST-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|HIST-01|android|PASS|FIN-AND27-new-empty-history|Fresh disposable account History empty while original owner retains12workouts.|
|HIST-02|ios|PASS|HIST-21-list; AND-HIST20..22|All implemented activity types observed; no claim every backend row immediately refreshes retained tabs.|
|HIST-02|android|PASS|HIST-21-list; AND-HIST20..22|All implemented activity types observed; no claim every backend row immediately refreshes retained tabs.|
|HIST-03|ios|PASS|HIST-21..24; LIGHT-05-history|All source implementation plus actual sport selections; screenshot and full merged accessibility labels inspected.|
|HIST-03|android|PASS|AND-HIST20..22|Walking/Running/Cycling filters show3/2/5 workouts respectively; retained tab cache refresh scope.|
|HIST-07|ios|PASS|HIST-DELETE01..02|Cancel retains same Running details.|
|STATS-01|ios|PASS|STATS-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|STATS-01|android|PASS|FIN-AND28-new-empty-stats|Fresh disposable account shows no workouts in this period.|
|STATS-02|ios|PASS|RESUME-IOS25-stats-week; RESUME-IOS28-stats-telemetry; RESUME-stats-oracle.json|Single-day synthetic cohort:11 finalized sessions,1.752099232km→1.8km; exact elapsed1311753ms→21m51s;11workouts/ unavailable calories and Sunday chart agree. Multi-date period boundaries are not covered by this execution.|
|STATS-03|ios|PASS|RESUME-IOS26-stats-month; RESUME-IOS28-stats-telemetry; RESUME-stats-oracle.json|Single-day synthetic cohort:11 finalized sessions,1.752099232km→1.8km; exact elapsed1311753ms→21m51s;11workouts/ unavailable calories and Sunday chart agree. Multi-date period boundaries are not covered by this execution.|
|STATS-04|ios|PASS|RESUME-IOS27-stats-year; RESUME-IOS28-stats-telemetry; RESUME-stats-oracle.json|Single-day synthetic cohort:11 finalized sessions,1.752099232km→1.8km; exact elapsed1311753ms→21m51s;11workouts/ unavailable calories and Sunday chart agree. Multi-date period boundaries are not covered by this execution.|
|MAP-01|ios|PASS|REC-W07-paused.png|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|MAP-02|android|PASS|RESUME-AND29..31|Actual Satellite→Clean street map and3D/2D toggle; recording remained live. Tile availability and physical rendering performance are separate.|
|MAP-03|android|PASS|RESUME-AND32-recenter; RESUMPTION_VERIFICATION.md|Actual map drag(500,800)→(850,1050), then Center on my location; synthetic position centered again while recording continued.|
|PROF-01|ios|PASS|PROF-01-overview|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PROF-01|android|PASS|AND-PROF01-overview|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|PROF-02|ios|PASS|RESUME-IOS05..11; RESUME-pause-profile-verification.json|Actual native edit70→72kg, save, cold relaunch, reopen72; restore70kg. No biometric algorithm change.|
|PROF-02|android|PASS|RESUME-AND07..11; RESUME-pause-profile-verification.json|Actual native edit70→71kg, save, force-stop/relaunch, reopen71; restore70kg.|
|PROF-03|ios|PASS|GOAL-01..03||
|PROF-05|ios|PASS|GOAL-05..06||
|PROF-06|ios|PASS|ACH-01..03||
|PROF-07|ios|PASS|SEC-UI01-security||
|PROF-07|android|PASS|FIN-AND30-security|Actual Security sheet exposes password, Google recovery and permanent deletion actions; external recovery success not inferred.|
|PROF-09|ios|PASS|FIN-IOS37..42; FIN-ios-avatar-storage-custody.json|Actual native picker selected synthetic JPEG; application stored relative owner path through trusted TLS, signed/fetched JPEG200; avatar remains after settled upload and cold relaunch. No DB patch, HTTP policy exception or certificate override.|
|PROF-09|android|PASS|FIN-AND47..49; FIN-android-avatar-storage-custody.json|Actual native picker selected synthetic JPEG; application stored relative owner path through trusted TLS, signed/fetched JPEG200; avatar remains after settled upload and cold relaunch. No DB patch, HTTP policy exception or certificate override.|
|SET-01|ios|PASS|SET-01-light; SET-08-footer|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|SET-01|android|PASS|AND-SET01-light|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|SET-02|ios|PASS|SET-20-theme-options; LIGHT-01..07||
|SET-03|ios|NOT_TESTED|SET-05-imperial; SET-06-language-options|Partial: preference selectors exercised. Full live/saved unit conversion or all core-screen localization still requires native UI verification.|
|SET-03|android|NOT_TESTED|AND-SET04-imperial; AND-SET05-vietnamese|Partial: preference selectors exercised. Full live/saved unit conversion or all core-screen localization still requires native UI verification.|
|SET-04|ios|NOT_TESTED|SET-07-vietnamese; NOTIF-01-settings|Partial: preference selectors exercised. Full live/saved unit conversion or all core-screen localization still requires native UI verification.|
|SET-04|android|NOT_TESTED|AND-SET05-vietnamese; AND-REC01-activity|Partial: preference selectors exercised. Full live/saved unit conversion or all core-screen localization still requires native UI verification.|
|SET-05|ios|PASS|NOTIF-23..26||
|SET-06|ios|PASS|NOTIF-27..28; NOTIF-35-time-readback.tree|Reminder17:30 reopened as Hour17/Minute30; quiet20:00–08:00 persisted after leaving/reopening. Notification delivery itself unverified.|
|SET-07|ios|PASS|NOTIF-30..34|Reminder17:30 reopened as Hour17/Minute30; quiet20:00–08:00 persisted after leaving/reopening. Notification delivery itself unverified.|
|SET-08|android|PASS|RESUME-AND43..48; RESUME-AND-cache-custody.json|During backend503, cache clear left all12workouts/905GPS exactly unchanged, including unsynced workout4dfefa41 and3 pending raw rows; restart and reconnect retained it.|
|SET-08|ios|NOT_TESTED|RESUME-IOS35-cache-confirm; RESUME-IOS51..52|Partial: actual immediate cache clearing and restart with saved records verified. Preservation of an unsynced iOS save during cache clearing was not exercised.|
|SET-09|ios|PASS|RESUME-IOS45..46; RESUME-IOS49..50|Actual Privacy policy opened, scrolled to body text, Back returned to Settings. This tests document UI, not legal correctness.|
|SET-09|android|PASS|RESUME-AND52..53|Actual Privacy policy opened, scrolled to body text, Back returned to Settings. This tests document UI, not legal correctness.|
|SET-10|ios|PASS|RESUME-IOS47..48|Actual Terms opened, body content scrolled, Back returned to Settings. This tests document UI, not legal correctness.|
|SET-10|android|PASS|RESUME-AND54..55|Actual Terms opened, body content scrolled, Back returned to Settings. This tests document UI, not legal correctness.|
|PERM-01|ios|PASS|PERM-01-location-dialog; PERM-02-denied-recovered; PERM-03-settings-opened; PERM-04-return-from-settings|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PERM-02|ios|PASS|REC-W02-gps-ready; REC-W06-active|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PERM-02|android|PASS|AND-PERM04..05; AND-RUN04-moving|Actual Location prompt allowed while using; usable live GPS.|
|PERM-03|ios|PASS|REC-W05-live.png; PERM-05-motion-allowed; logs/driver-run.log|Actual Motion system prompt accepted by XCTest default interruption handler; TCC grant verified. Hardware step accuracy unmeasured.|
|PERM-03|android|PASS|AND-RUN01-motion-system; AND-RUN02-start|Actual physical-activity prompt ALLOW selected; no physical step accuracy claim.|
|PERM-04|android|PASS|AND-PERM07-motion-denied; AND-PERM09-cancel|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|PERM-04|ios|PASS|QA004-IOS07-walk-denied; qa004-ios-permissions.json|Motion revoked via simulator control; actual denied pedestrian guidance. Recovery grant tested separately.|
|PERM-06|ios|PASS|NOTIF-21-enable-result; AVATAR-IOS03-after-prompt; permission-handler log||
|PERM-08|ios|NOT_TESTED|AVATAR-IOS13-system.tree; AVATAR-IOS14-allow-receipt.json; HANDOFF-IOS-current|Partial: native Deny observed earlier, explicit Full Access tapped in SpringBoard and picker reached. Limited-access path not executed.|
|DATA-01|ios|PASS|isar-ios-offline-results.json; isar-ios-restored-results.json; isar-reconnection-comparison.json|Real copied simulator Isar opened with host engine:3UUIDs retained;GPS431/10/117 unchanged;offlineCycling5pending→0;distance delta≤2.3e-13m.|
|DATA-01|android|PASS|RESUME-AND-baseline-workouts.json; RESUME-AND-isar-canonical.json; RESUME-AND-baseline.log|Copied stopped emulator DB read with real Isar:11 unique workouts,614 raw GPS rows; all11 saved scalar records match isolated backend within1e-9.|
|DATA-02|ios|PASS|canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json|UI saves/recovered checkpoints have unique UUIDs and canonical client/server scalar comparisons within1e-9.|
|DATA-02|android|PASS|canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json|UI saves/recovered checkpoints have unique UUIDs and canonical client/server scalar comparisons within1e-9.|
|DATA-03|ios|PASS|canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json|Actual signed HTTP worker completion and repeated noop; no physical accuracy claim.|
|DATA-03|android|PASS|canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json|Actual signed HTTP worker completion and repeated noop; no physical accuracy claim.|
|DATA-04|ios|PASS|REC-C09-offline-summary; isar-reconnection-comparison.json; worker-dispatch-1796537053468810000.json|Controlled HTTP503, local save, process relaunch, reconnect, raw drain and real worker completion. This is backend outage, not cellular outage.|
|DATA-04|android|PASS|RESUME-AND39..50; RESUME-AND-offline-reconnect-custody.json; RESUME-worker-completed-dispatch.json|Controlled backend503; local save survived process restart and cache clearing; reconnect drained3pending GPS rows, same UUID finalized once, repeated signed dispatch noop.|
|DATA-05|android|PASS|RESUME-AND-backend-offline.json; RESUME-AND-offline-reconnect-custody.json; RESUME-network-custody.json|Controlled outage interrupted last3of291 raw rows: server288/client291, client finalization absent and0queued deterministic jobs. Reconnect delivered291unique rows, local pending0, then canonical job completed. One partial-upload scenario only.|
|LIFE-01|ios|PASS|QA005-IOS03; QA004-FIX05..06||
|LIFE-01|android|PASS|QA004-before-fix-checkpoint; QA004-FIX04-result; qa004-recovered-custody.json|QA-004 fixed;76 GPS rows retained; original archive metadata preserved; worker completed.|
|LIFE-02|ios|PASS|RESUME-IOS19..23; RESUME-IOS-discard-custody.json; RESUME-IOS-killed-raw.json; RESUME-IOS-discarded-raw.json|Cancel retains recovery; confirm discard removes checkpoint and43 raw GPS rows;11 existing workouts/655 GPS unchanged, no orphan session, no target backend rows; relaunch banner absent.|
|LIFE-02|android|PASS|RESUME-AND21..25; RESUME-AND-discard-custody.json; RESUME-AND-killed-raw.json; RESUME-AND-discarded-raw.json|Cancel retains recovery; confirm discard removes checkpoint and22 raw GPS rows; exact baseline11workouts/614GPS restored, no orphan session/backend target rows; relaunch banner absent.|
|LIFE-03|android|PASS|AND-RUN06..08|Background/foreground while paused freezes elapsed51s and distance0.09km; resumed same session.|
|LIFE-03|ios|PASS|RESUME-IOS15..18; RESUME-pause-profile-verification.json|Actual pause→Home→activate retains distance/time; same session resumes. Physical background reliability remains unverified.|
|LIFE-04|ios|PASS|LIFE-02-home-restored; HIST-04-three-activities|Actual XCUI interaction; no physical accuracy claim.|
|LIFE-04|android|PASS|RESUME-AND40..50; RESUME-AND-cache-custody.json; RESUME-final-android-workouts.json|Saved12-workout History, Aetron QA identity and Dark/Metric Settings retained through force-stop/relaunch and cache clear; copied actual Isar confirms unique persisted records.|
|UI-06|ios|PASS|QA002-03-live-accessibility.tree; QA002-04-large-accessibility.tree; QA002-05-paused-accessibility.tree|QA-002 corrected native live metric values/units and secondary notes; audible VoiceOver traversal remains unverified. Saved metrics separate scope.|
|UI-06|android|PASS|AND-RUN04..06; AND-RAPID02|Compact/expanded/paused semantic values, units and notes visible; audible TalkBack unexecuted.|
|PERF-03|ios|PASS|REC-W12-summary|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PERF-03|android|PASS|RESUME-AND-cycle-clock.json; RESUME-AND39-offline-summary; RESUME-AND-offline-reconnect-custody.json|Observed Debug emulator session7m3s;0.165042277km partial coverage, durable offline save and canonical completion. No physical speed, battery or production-performance claim.|
|SEC-01|host|PASS|security-http-results.json|{'anonymous_read_http': 200, 'returned_rows': 0}|
|SEC-02|host|PASS|security-http-results.json|{'workout_http': 200, 'workout_rows': 0, 'profile_rows': 0}|
|SEC-03|host|PASS|security-http-results.json|{'cross_owner_patch_http': 200, 'target_unchanged': True}|
|SEC-04|host|PASS|security-http-results.json|{'tampered_and_expired_http': [401, 401]}|
|SEC-05|host|PASS|security-http-results.json|{'unsigned_worker_http': 401}|
|SEC-06|host|PASS|worker-dispatch-1796536067467211000.json|Real isolated HTTP worker completed then returned noop for consumed signed nonce.|
|SEC-07|host|PASS|security-http-results.json|{'invalid_numeric_profile_http': 400, 'sqlstate': '22P02'}|
|SEC-08|host|PASS|security-http-results.json|{'forged_delete_owner_argument_http': 404, 'other_owner_workout_retained': True, 'scope': 'unexpected owner argument rejected; own-account UI deletion separate'}|
|REC-W01|ios|PASS|REC-W06-active|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W01|android|PASS|AND-WALK01..05|Walking active; synthetic GPS changed from out-of-domain3.2 to1.4m/s.|
|REC-W02|ios|PASS|RESUME-IOS14..18; RESUME-pause-profile-verification.json|Distance0.02KM/time00:17 freeze through pause/background; resume continues same live session. Software lifecycle only.|
|REC-W02|android|PASS|RESUME-AND17..20; RESUME-pause-profile-verification.json|Paused time00:08/distance0.00KM remain fixed through background; resume time00:12. No hardware counter accuracy claim.|
|REC-W03|ios|PASS|REC-W10-stop-confirm; REC-W11-interruption-return|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W04|ios|PASS|REC-W12-summary|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W06|ios|PASS|REC-W11-interruption-return|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-R01|ios|PASS|REC-R02-live|Actual XCUI interaction; no physical accuracy claim.|
|REC-R01|android|PASS|AND-RUN04..10|Actual Running native UI with OS-injected3.2m/s GPS; save0.11km.|
|REC-R02|android|PASS|AND-RUN04..10|Actual Running native UI with OS-injected3.2m/s GPS; save0.11km.|
|REC-R03|ios|PASS|REC-R04-continued|Actual XCUI interaction; no physical accuracy claim.|
|REC-R03|android|PASS|AND-RUN04..10|Actual Running native UI with OS-injected3.2m/s GPS; save0.11km.|
|REC-R04|ios|PASS|REC-R05-summary|Actual XCUI interaction; no physical accuracy claim.|
|REC-R04|android|PASS|AND-RUN04..10|Actual Running native UI with OS-injected3.2m/s GPS; save0.11km.|
|REC-C01|android|PASS|QA003-AND03-cycling-live; QA003-AND04-cycling-paused; QA003-AND06-summary; qa003-android-permission-identity.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C01|ios|PASS|QA004-IOS03-cycle-live; QA004-IOS04-cycle-pause; QA004-IOS06-cycle-summary; qa004-ios-permissions.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C02|android|PASS|QA003-AND03-cycling-live; QA003-AND04-cycling-paused; QA003-AND06-summary; qa003-android-permission-identity.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C02|ios|PASS|QA004-IOS03-cycle-live; QA004-IOS04-cycle-pause; QA004-IOS06-cycle-summary; qa004-ios-permissions.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C03|ios|PASS|REC-C08-gps-recovered; REC-C09-offline-summary|Actual XCUI interaction; no physical accuracy claim.|
|REC-C03|android|PASS|QA003-AND05-finish-confirm; QA003-AND06-summary|Continue workout then finish/save on same session.|
|REC-C04|ios|PASS|QA004-IOS03-cycle-live; QA004-IOS04-cycle-pause; QA004-IOS06-cycle-summary; qa004-ios-permissions.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C04|android|PASS|QA003-AND03-cycling-live; QA003-AND04-cycling-paused; QA003-AND06-summary; qa003-android-permission-identity.json|QA-003 denied Motion regression. Synthetic GPS; no hardware accuracy claim.|
|REC-C05|android|PASS|AND-RAPID01..06; android-actions.jsonl; canonical-ui-worker-comparison.json|Three repeated Start/Pause/Resume/Save taps; resulting paused state verified then single Resume; one saved UUID929b239b. Rapid Resume parity is not assumed.|
|REC-C06|android|PASS|RESUME-AND27..28; RESUME-AND-offline-reconnect-custody.json|Active Cycling→OS Home→foreground continued one session, observed elapsed00:03→00:17; exactly one saved UUID afterward. Emulator lifecycle only.|
|REC-C07|android|PASS|RESUME-AND35..39; RESUME-AND-offline-reconnect-custody.json|OS Location disabled: Weak GPS/No distance,0.14KM frozen from04:33 through06:20; reenable recovered GPS Good at06:38 without immediate gap credit. Replay pause alone was not treated as guaranteed OS GPS loss.|
|TRK-01|host|PASS|logs/native-boundary-regression.log|Activity-specific native selection plus actual Record C04 Cycling source traces.|
|TRK-02|host|PASS|logs/native-boundary-regression.log|Walking/Running repeatedly classify/switch with default rules.|
|TRK-03|host|PASS|logs/native-boundary-regression.log|Missing native metres remain unavailable; missing GNSS speed uses available native fallback.|
|TRK-04|host|PASS|logs/native-boundary-regression.log|Ordered counter restart and sentinel collision regression.|
|TRK-05|host|PASS|logs/native-boundary-regression.log|Native cumulative batches do not infer gait from delivery spacing.|
|TRK-06|host|PASS|logs/native-boundary-regression.log|Paused/delayed captures cannot reanchor resumed native distance.|
|TRK-07|host|PASS|logs/native-boundary-regression.log|C05 GPS recovery and ticker boundary preserve exclusive credit.|
|TRK-08|host|PASS|logs/native-boundary-regression.log|C04 Cycling traces preserve pedestrian source isolation.|
|TRK-09|host|PASS|native-motion-pipeline-final.json; native-worker-results.json; logs/native-worker-final-retest.log|Record in-memory persistence versus real canonical worker; full adaptive snapshot and coverage compared. Actual simulator Isar readback tracked separately in DATA-01.|
|TRK-10|host|PASS|logs/native-boundary-regression.log|Stale/conflicting native captures cannot poison distance baseline; corrupt startup recovers.|
|TRK-11|host|PASS|logs/native-boundary-regression.log|Native distance absence/regression/recovery preserves missingness.|
|TRK-12|host|NOT_SUPPORTED|PLATFORM_TEST_COVERAGE_MATRIX.md|Physical source transition latency requires physical devices.|
|ANTI-01|host|FAIL|native-motion-pipeline.json; native-worker-results.json|Conditional false counter reports credited under synthetic stationary ground truth. Hardware false event frequency unmeasured; QA-001.|
|ANTI-02|host|FAIL|native-motion-pipeline-final.json|Established stationary GPS holds distance at zero but injected native counts/cadence still receive credit. No physical sensor false-trigger rate claim.|
|ANTI-03|host|PASS|native-motion-pipeline.json|Only synthetic valid-counter retention, not real gait/treadmill accuracy.|
|ANTI-04|host|BLOCKED|ANTI_SHAKE_EVIDENCE_SCOPE.md|QA-001 has no supported false-motion rejection discriminator; no rejection/recovery PASS inferred.|
|HIST-09|ios|PASS|QA006-IOS02-history; QA006-IOS03-filter|QA-006 fixed: unavailable action omitted; title/count/list/sport filter remain usable.|
|HIST-09|android|PASS|QA006-AND02-history; QA006-AND03-filter|QA-006 fixed: unavailable action omitted; title/count/list/sport filter remain usable.|
