# Application execution report

Status: **IN PROGRESS; QA INCOMPLETE; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120606), base8175aeaa plus source fingerprintf71588f0. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Trusted TLS Debug build1.0.1(6120607) at5736aefa preserves403 runtime source hashes and the same fingerprint; backend transport changes to trusted TLS18867. Per-case build identities distinguish executions. Relocated QA environment verified;6120609 captures reconciled independently. Source56656bb2 rebuilt as6120610 on both platforms with data retained; per-case provenance in CONT-build-6120610-provenance.json.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. See [resumption evidence](RESUMPTION_VERIFICATION.md) and [completion execution](COMPLETION_EXECUTION.md) for the executed scope. Evidence working directory: `/Users/baobungbu/.gemini/antigravity-cli/brain/cb8bb1ef-7ce9-4066-b023-9f4c571d6100/scratch/qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

Lab execution: **232/277 applicable environment-case pairs**; **224/232 passed/executed**; failures8; blocked2; unexecuted45. NOT_SUPPORTED1. Execution rate 83.75%; pass rate among executed 96.55%. Physical cases are reported separately. See EVIDENCE_RECONCILIATION_REVIEW.md for reviewed captures and non-promotions.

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
|AUTH-09|ios|PASS|FIN-IOS97..98|Empty and malformed recovery emails rejected in native form.|
|AUTH-09|android|PASS|FIN-AND106..107|Empty and malformed recovery emails rejected in native form.|
|AUTH-10|ios|PASS|FIN-IOS99-recovery-outage|Valid synthetic .invalid recovery address during controlled503 produced error and enabled retry; no false success. Outage removed afterward; real delivery is not claimed.|
|AUTH-10|android|PASS|FIN-AND108-recovery-outage|Valid synthetic .invalid recovery address during controlled503 produced error and enabled retry; no false success. Outage removed afterward; real delivery is not claimed.|
|AUTH-11|ios|PASS|FIN-IOS90..94; FIN-legacy-fixture-seed.json|Only disposable owner metadata seeded to require upgrade. Native mandatory screen blocked Home; weak/mismatched inputs rejected; strong update signed out; fresh new-password login returned own profile/workout. Original user1 untouched.|
|AUTH-11|android|PASS|FIN-AND101..104; FIN-legacy-fixture-seed.json|Only disposable owner metadata seeded to require upgrade. Native mandatory screen blocked Home; weak/mismatched inputs rejected; strong update signed out; fresh new-password login returned own profile/workout. Original user1 untouched.|
|AUTH-12|ios|PASS|AUTH-UPDATE02..07; password-restore-verification.json||
|AUTH-12|android|PASS|FIN-AND31..37|Disposable account: weak/mismatched inputs rejected, valid password update succeeded; after logout/process restart old password rejected and new password signed in. Original user1 password untouched.|
|AUTH-13|ios|PASS|AUTH-LOGOUT05..06||
|AUTH-13|android|PASS|FIN-AND02..04|Cancel retained the authenticated session before explicit logout.|
|AUTH-14|ios|PASS|AUTH-LOGOUT07; AUTH-UPDATE07-relogin||
|AUTH-14|android|PASS|FIN-AND34..37; FIN-profile-and-isolation-receipt.json|Disposable account logout, force-stop/relaunch remained signed out; fresh login returned its own saved profile and empty-workout Home. A→B→A saved-workout isolation remains DATA-06 scope.|
|AUTH-15|ios|PASS|RESUME-IOS43..44; RESUME-IOS51..52; RESUME-backend-after.json|Actual Delete Account dialog opened and Cancel selected; own account and workouts retained after restart. Confirmed deletion of a disposable account remains a separate unexecuted case.|
|AUTH-15|android|PASS|RESUME-AND45..48; RESUME-backend-after.json|Actual Delete Account dialog opened and Cancel selected; own account and workouts retained after restart. Confirmed deletion of a disposable account remains a separate unexecuted case.|
|AUTH-17|ios|PASS|FIN-IOS100..103; FIN-IOS102-google-system.tree|Real iOS Google web authentication consent alert observed; explicit native Hủy/Cancel returned to enabled signed-out form without account creation.|
|AUTH-17|android|BLOCKED|FIN-AND109-google-open; FIN-android-google-capability.json|Google button returns recoverable error on this AOSP image without Google Play Services. No native chooser opened, so cancellation is blocked by fixture capability.|
|ONB-01|ios|PASS|ONB-01-welcome; ONB-02-welcome; ONB-03-welcome; ONB-04-welcome|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-01|android|PASS|FIN-AND11..15|All four distinct welcome pages observed, including Get started.|
|ONB-02|android|PASS|FIN-AND12..16|Back restored page1, then later Back/Next and Skip reached athlete setup once.|
|ONB-02|ios|PASS|IOSP-ONB-provenance.json; IOSP-ONB-welcome-page1; IOSP-ONB-next-page2; IOSP-ONB-back-page1; IOSP-ONB-skip-setup-settled|Fresh dedicated375x667sim28358169; explicit screenshotUDID and sameappPID/hash for every capture. Actual01→02→01→Skip→loading→Initialbiometriccalibration form once. Prior ambiguousREV-SE3capturebinding superseded; prematureloading/Continueassertions excluded.|
|ONB-03|ios|PASS|ONB-07-empty-name-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-03|android|PASS|FIN-AND17-name-empty|Empty name rejected with at-least2-character error.|
|ONB-04|ios|PASS|ONB-08-profile-setup|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-04|android|PASS|FIN-AND18-profile-empty; FIN-AND20-profile-ready|Aetron QA Android accepted; biometric setup contains the entered name.|
|ONB-05|ios|PASS|ONB-09-profile-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-05|android|PASS|FIN-AND21-profile-required|Blank weight/height/age each reported as required.|
|ONB-06|ios|PASS|FIN-IOS27..29; FIN-profile-and-isolation-receipt.json|Verified actual input29kg/99cm/9years and301kg/251cm/121years; all outside-bound values rejected. Valid70kg/170cm/30years then persisted.|
|ONB-06|android|PASS|FIN-AND23..25; FIN-profile-and-isolation-receipt.json|Verified actual input29kg/99cm/9years and301kg/251cm/121years; all outside-bound values rejected. Valid70kg/170cm/30years then persisted.|
|ONB-07|ios|PASS|FIN-IOS58..62|Shared profile setup component exercised through edit: actual saved154.3lb and7ft7in persisted on reopen and converted to70.0kg/231.1cm. Harness targeted the first height column twice; actual7ft7in, not intended5ft7in, is the verified valid input. Restored70kg/170cm afterward. No initial-onboarding Back/Skip coverage inferred.|
|ONB-07|android|PASS|FIN-AND70..75|Shared profile setup component exercised through edit: actual saved154.3lb and7ft7in persisted on reopen and converted to70.0kg/231.1cm. Harness targeted the first height column twice; actual7ft7in, not intended5ft7in, is the verified valid input. Restored70kg/170cm afterward. No initial-onboarding Back/Skip coverage inferred.|
|ONB-08|ios|PASS|HOME-01-empty; service.jsonl|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-08|android|PASS|FIN-AND25..29; FIN-profile-and-isolation-receipt.json|Male70kg/170cm/age30 saved; Home displays Aetron QA Android and backend matches.|
|NAV-01|ios|PASS|HOME-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|NAV-01|android|PASS|FIN-AND26-new-home|Fresh disposable account: weekly0.0km,0% and no recent activities; no original-owner records.|
|NAV-02|ios|PASS|HOME-01-empty; HIST-01-empty; REC-01-activity; STATS-01-empty; PROF-01-overview|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|NAV-02|android|PASS|AND-HIST01-synced; AND-STATS01-week; AND-PROF01-overview; AND-REC01-activity; AND-PERM02-location-denied|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|NAV-03|ios|PASS|FIN-IOS63..66|Native Running plans/Guide displayed Couch to5K18-step timeline, target pace/cadence/duration; Start program now opened Running Record with Warm up walk STEP1/18 and target10:00–12:00/km. Program starts recording directly.|
|NAV-03|android|PASS|FIN-AND76..78|Native Running plans/Guide displayed Couch to5K18-step timeline, target pace/cadence/duration; Start program now opened Running Record with Warm up walk STEP1/18 and target10:00–12:00/km. Program starts recording directly.|
|NAV-04|ios|PASS|GOAL-01-open||
|NAV-04|android|PASS|FIN-AND52..53|Home Adjust opened the existing Fitness Goals editor.|
|NAV-05|ios|PASS|ACH-01..03||
|NAV-06|ios|PASS|NOTIF-20-current||
|NAV-06|android|PASS|FIN-AND117-notifications-settings|Home Notifications opened actual Notifications screen, reporting missing system permission with Enable recovery; grant/deny and scheduling tracked separately.|
|HIST-01|ios|PASS|HIST-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|HIST-01|android|PASS|FIN-AND27-new-empty-history|Fresh disposable account History empty while original owner retains12workouts.|
|HIST-02|ios|PASS|HIST-21-list; AND-HIST20..22|All implemented activity types observed; no claim every backend row immediately refreshes retained tabs.|
|HIST-02|android|PASS|HIST-21-list; AND-HIST20..22|All implemented activity types observed; no claim every backend row immediately refreshes retained tabs.|
|HIST-03|ios|PASS|HIST-21..24; LIGHT-05-history|All source implementation plus actual sport selections; screenshot and full merged accessibility labels inspected.|
|HIST-03|android|PASS|AND-HIST20..22|Walking/Running/Cycling filters show3/2/5 workouts respectively; retained tab cache refresh scope.|
|HIST-04|ios|PASS|REV-IOS-volume-dated-fixture.json;REV-IOS-dated-all-sports-all/week/month/year;REV-IOS-dated-all-control-empty-month-cycling|120datedsyntheticfixtures explicitlynotrecordings. Historyimplementsrollingwhole-daydiff<=7/30/365:All120/340km,Week40/60km,Month40/60km,Year80/180km. MonthCyclingempty;actualselectedperiodscreensverified. Calendar-onlyinitialtestoraclecorrectedandretained;Analyticsperiodsseparate. Independently reviewed screenshots and complete trees; evidence reconciliation, not a fresh execution.|
|HIST-06|ios|PASS|HIST05-IOS-details-top; HIST06-IOS-details-charts-splits; HIST08-IOS-before-isar.json|Cycling telemetry/single split render0.04km/36s/3.6kmh, agreeing with saved0.036212586626434km/36s/3.59331069060536kmh. Unsupported calories/stationary remain --. Scope one supported split, not a many-split chart.|
|HIST-07|ios|PASS|HIST-DELETE01..02|Cancel retains same Running details.|
|HIST-07|android|PASS|IV-AND-QA011-{cancel-dialog,rapid-cancel-after,rapid-cancel-receipt}|Native Cancel→staleConfirm→Cancel burst retains Details and every local/remote workout UUID. No deletion occurred.|
|HIST-08|android|PASS|IV-AND-QA011-{repeat-confirm-receipt,navigation-receipt,offline-failure-receipt,retry-receipt,survivor-receipt}|Three disposable deletion-only synthetic targets removed exactly locally/remotely; process restart retained deletions; all surviving fullrecords/rows unchanged, originaluser1 twelve preserved. Selected data are setup fixtures, not recorded accuracy trials.|
|HIST-08|ios|PASS|IOSP-qa011-{cancel,repeat,delay,offline,relaunch,final}-check.json; matching screenshots/fulltrees; Isar/SQLite receipts|Native6120610 rapid Cancel/staleConfirm/repeatedConfirm,8s late navigation,real503queue/relaunch/retry. Exactly3fixtureUUIDs removed;142local exported metrics/audit projections and152remote fullrow survivors and originaluser1 twelve rows unchanged; raw GPS/step counts unchanged. No physical or local-corruption claim.|
|STATS-01|ios|PASS|STATS-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|STATS-01|android|PASS|FIN-AND28-new-empty-stats|Fresh disposable account shows no workouts in this period.|
|STATS-02|ios|FAIL|REV-IOS-volume-dates-vs-created.json;REV-IOS-volume-analytics-initial|Datedfixtureextension exposes incorrectchartweekday:60kmtotalcorrectbutMon40/Sun20 displayedasSun60becausecreatedAt used. Earlierone-dayPASSretainedhistorically;sourcefix/rebuiltretetrequired. Independently reviewed screenshots and complete trees; evidence reconciliation, not a fresh execution.|
|STATS-03|ios|PASS|RESUME-IOS26-stats-month; RESUME-IOS28-stats-telemetry; RESUME-stats-oracle.json|Single-day synthetic cohort:11 finalized sessions,1.752099232km→1.8km; exact elapsed1311753ms→21m51s;11workouts/ unavailable calories and Sunday chart agree. Multi-date period boundaries are not covered by this execution.|
|STATS-04|ios|FAIL|REV-IOS-volume-dates-vs-created.json;REV-IOS-volume-analytics-year|Yearselected180km/80sessionsbutchartgroupsbycreatedSundayandfooterstill7-DayTotal. Presentationdefect; dataretained. Sourcefix/rebuiltretetrequired. Independently reviewed screenshots and complete trees; evidence reconciliation, not a fresh execution.|
|STATS-05|ios|PASS|STATS05-IOS-{week,month,year}-chart-tap|Supported chart positions tapped and Week/Month/Year controls switch content without crash. Existing Sunday peak annotation renders. No distinct tooltip behavior was evidenced and no unsupported tooltip feature is claimed.|
|STATS-06|ios|PASS|STATS06-IOS-personal-bests; HIST08-IOS-before-isar.json|Visible records match saved cohort: max distance0.248972km rounds0.2km; best average speed12.345209kmh yields4:52/km; longest duration190s→3m10s. Locked unsupported1K/5K/10K/half-marathon/calorie awards remain locked.|
|MAP-01|ios|PASS|REC-W07-paused.png|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|MAP-01|android|PASS|FIN-AND78..82; FIN-android-offline-running-*|Synthetic3.2m/s native GPS admitted positive Running distance and local rawroute. Functional route only, no hardware accuracy.|
|MAP-02|android|PASS|RESUME-AND29..31|Actual Satellite→Clean street map and3D/2D toggle; recording remained live. Tile availability and physical rendering performance are separate.|
|MAP-03|android|PASS|RESUME-AND32-recenter; RESUMPTION_VERIFICATION.md|Actual map drag(500,800)→(850,1050), then Center on my location; synthetic position centered again while recording continued.|
|MAP-03|ios|PASS|MAP03-IOS-panned-away; MAP03-IOS-recentered|Actual panned map moves synthetic marker away; Recenter brings current marker back into view on prestart Record. Both screenshot and full tree inspected.|
|MAP-04|ios|PASS|MAP04-IOS-full-map; HIST06-IOS-details-charts-splits|Saved Cycling full-route map with separated endpoints opens; later Details capture demonstrates return via Back. No claim that unsupported gaps are credited.|
|MAP-06|android|PASS|MAP06-AND-offline-tiles-live; MAP06-AND-offline-save-summary|Network-unreachable live capture confirms unavailable service/tiles; Cycling remains usable and saves21s/0.01km afterward. Network was restored before finish; this case is map unavailability, not a claim that this save occurred offline.|
|PROF-01|ios|PASS|PROF-01-overview|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PROF-01|android|PASS|AND-PROF01-overview|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|PROF-02|ios|PASS|RESUME-IOS05..11; RESUME-pause-profile-verification.json|Actual native edit70→72kg, save, cold relaunch, reopen72; restore70kg. No biometric algorithm change.|
|PROF-02|android|PASS|RESUME-AND07..11; RESUME-pause-profile-verification.json|Actual native edit70→71kg, save, force-stop/relaunch, reopen71; restore70kg.|
|PROF-03|ios|PASS|GOAL-01..03||
|PROF-03|android|PASS|FIN-AND50..52|35km weekly goal created through native UI; Home showed35km.|
|PROF-04|ios|PASS|FIN-IOS44..52|Zero remains unapplied; positive out-of-range9999 clamps to the supported150km maximum before saving.45km then saved and reopened45; invalid value was not persisted.|
|PROF-04|android|PASS|FIN-AND54..60|Zero remains unapplied; positive out-of-range9999 clamps to the supported150km maximum before saving.45km then saved and reopened45; invalid value was not persisted.|
|PROF-05|ios|PASS|GOAL-05..06||
|PROF-05|android|PASS|FIN-AND60..61|Delete Cancel retained goal; confirmed deletion returned Home to50km fallback.|
|PROF-06|ios|PASS|ACH-01..03||
|PROF-07|ios|PASS|SEC-UI01-security||
|PROF-07|android|PASS|FIN-AND30-security|Actual Security sheet exposes password, Google recovery and permanent deletion actions; external recovery success not inferred.|
|PROF-08|ios|PASS|FIN-IOS104..108; FIN-IOS104-camera-system.tree|Actual camera permission denied through native prompt; retry produced blocked/Settings guidance without opening camera or altering saved avatar. iOS Photos revoke separately produced Full Access recovery guidance. Gallery success/limited authorization tracked separately.|
|PROF-08|android|PASS|FIN-AND111..114|Actual camera permission denied through native prompt; retry produced blocked/Settings guidance without opening camera or altering saved avatar. iOS Photos revoke separately produced Full Access recovery guidance. Gallery success/limited authorization tracked separately.|
|PROF-09|ios|PASS|FIN-IOS37..42; FIN-ios-avatar-storage-custody.json|Actual native picker selected synthetic JPEG; application stored relative owner path through trusted TLS, signed/fetched JPEG200; avatar remains after settled upload and cold relaunch. No DB patch, HTTP policy exception or certificate override.|
|PROF-09|android|PASS|FIN-AND47..49; FIN-android-avatar-storage-custody.json|Actual native picker selected synthetic JPEG; application stored relative owner path through trusted TLS, signed/fetched JPEG200; avatar remains after settled upload and cold relaunch. No DB patch, HTTP policy exception or certificate override.|
|SET-01|ios|PASS|SET-01-light; SET-08-footer|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|SET-01|android|PASS|AND-SET01-light|Actual ADB UI interaction on Android35 arm64 emulator; screenshots/XML retained.|
|SET-02|ios|PASS|SET-20-theme-options; LIGHT-01..07||
|SET-02|android|PASS|UI01-AND-{home,record,history,details,analytics,profile,settings}; UI02-AND-{home,record,history,details,analytics,profile,settings}|Actual Dark→Light changes palettes on all seven captured screens. Existing Android OS navigation overlap is separately a UI-01/UI-02 failure, not a failure to change theme.|
|SET-03|ios|NOT_TESTED|SET-05-imperial; SET-06-language-options|Partial: preference selectors exercised. Full live/saved unit conversion or all core-screen localization still requires native UI verification.|
|SET-03|android|PASS|UI01-AND-details; SET03-AND-imperial-details; SET03-AND-imperial-live; SET03-AND-imperial-summary; SET03-AND-metric-restored|Same Running18:44 record:74:38/km→120:07/mi (1.609344 factor), duration1m1s unchanged; live and summary useMI, settings restoreMetric. Rounded distance labels alone are not treated as precise conversion proof.|
|SET-04|ios|PASS|SET04-IOS-en-settings; SET04-IOS-vi-{settings,profile,home,history,analytics,analytics-month}; FIN-IOS138-record-selector-vi; SET04-IOS-en-restored|Core Home/History/Analytics/Profile/Settings translate EN→VI; previously retained6120608 VI Record selector supplies missing selector evidence;6120609 restoresEN. Scope combines identified builds6120608/09 without claiming a new VI Record execution.|
|SET-04|android|NOT_TESTED|AND-SET05-vietnamese; AND-REC01-activity|Partial: preference selectors exercised. Full live/saved unit conversion or all core-screen localization still requires native UI verification.|
|SET-05|ios|PASS|NOTIF-23..26||
|SET-05|android|PASS|FIN-AND123..124|Native XML confirms masterOff plus3dependent switches disabled/unchecked; masterOn restores enabled/checked dependents and scheduling rows.|
|SET-06|ios|PASS|NOTIF-27..28; NOTIF-35-time-readback.tree|Reminder17:30 reopened as Hour17/Minute30; quiet20:00–08:00 persisted after leaving/reopening. Notification delivery itself unverified.|
|SET-06|android|PASS|FIN-AND-SET11-reminders-0930; FIN-AND-SET11-reopened-0930; FIN-AND-SET06-reminders|Enabled reminders show09:30, reopening modal retains hour09/minute30. Delivery unmeasured; direct minute keyboard entry remains separate SET-11 incomplete evidence.|
|SET-07|ios|PASS|NOTIF-30..34|Reminder17:30 reopened as Hour17/Minute30; quiet20:00–08:00 persisted after leaving/reopening. Notification delivery itself unverified.|
|SET-07|android|PASS|FIN-AND-SET07-quiet-hours; IV-AND-SET07-{before-1800-0800,reopened-2000-0800,persistence-receipt}|Earlier native22:00–07:00→18:00–08:00 change followed by rebuilt6120610 native start20:00; leave/reopen retains20:00–08:00. Delivery remains unmeasured.|
|SET-08|android|PASS|RESUME-AND43..48; RESUME-AND-cache-custody.json|During backend503, cache clear left all12workouts/905GPS exactly unchanged, including unsynced workout4dfefa41 and3 pending raw rows; restart and reconnect retained it.|
|SET-08|ios|PASS|FIN-IOS83..85; FIN-ios-offline-cache-custody.json; FIN-ios-cache-verified-*|Actual Clear cache after scrolling offscreen zero-size semantic into viewport. All13workouts and727GPSrows exactly unchanged; new disposable owner Running UUID retained with4pendingGPSrows during503.|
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
|PERM-05|ios|PASS|PERM05-IOS-walking-live-no-pedometer; PERM05-IOS-walking-summary|Actual simulator Walking starts without native hardware steps; GPSGood/0.01km live and saved0.01km, steps unavailable--, calories unavailable. No hardware accuracy conclusion.|
|PERM-05|android|PASS|PERM05-AND-walking-live-no-pedometer; RECW04-AND-walking-summary|AOSP emulator Walking starts with hardware counter unavailable, GPSGood and no fabricated steps; summary preserves unavailable native metrics. GPS distance stayed unsupported/zero in this trial; positive Android GPS activity exists in other cases.|
|PERM-06|ios|PASS|NOTIF-21-enable-result; AVATAR-IOS03-after-prompt; permission-handler log||
|PERM-06|android|PASS|FIN-AND117..122; FIN-android-notification-grant.json|Real native notification request denied; OS Settings confirmed not allowed. Enabling All Aetron notifications granted POST_NOTIFICATIONS; Back returned to Aetron with permission warning absent and reminder/quiet-window dependents available.|
|PERM-07|ios|PASS|FIN-IOS104..108; FIN-IOS104-camera-system.tree|Actual camera permission denied through native prompt; retry produced blocked/Settings guidance without opening camera or altering saved avatar. iOS Photos revoke separately produced Full Access recovery guidance. Gallery success/limited authorization tracked separately.|
|PERM-07|android|PASS|FIN-AND111..114|Actual camera permission denied through native prompt; retry produced blocked/Settings guidance without opening camera or altering saved avatar. iOS Photos revoke separately produced Full Access recovery guidance. Gallery success/limited authorization tracked separately.|
|PERM-08|ios|PASS|FIN-IOS108..113; FIN-ios-limited-camera-authorization.json; FIN-ios-full-camera-authorization.json; FIN-IOS37..42|Native Photos denied→blocked Full Access guidance; actual Limited selection committed with TCC3→Full photo access needed guidance and no upload; Full restoredTCC2 and earlier same-build native full-access JPEG upload/persistence proven. App intentionally requires full access, not limited-library upload.|
|PERM-08|android|PASS|FIN-AND43..49; FIN-AND115..116; FIN-android-avatar-storage-custody.json|Scoped system PhotoPicker explicitly limits access to selected photos; selected synthetic image uploaded/persisted, Cancel returned without mutation. App does not request broad library access on Android; full/limited/denied library grants are not supported branches of this implementation.|
|DATA-01|ios|PASS|isar-ios-offline-results.json; isar-ios-restored-results.json; isar-reconnection-comparison.json|Real copied simulator Isar opened with host engine:3UUIDs retained;GPS431/10/117 unchanged;offlineCycling5pending→0;distance delta≤2.3e-13m.|
|DATA-01|android|PASS|RESUME-AND-baseline-workouts.json; RESUME-AND-isar-canonical.json; RESUME-AND-baseline.log|Copied stopped emulator DB read with real Isar:11 unique workouts,614 raw GPS rows; all11 saved scalar records match isolated backend within1e-9.|
|DATA-02|ios|PASS|canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json|UI saves/recovered checkpoints have unique UUIDs and canonical client/server scalar comparisons within1e-9.|
|DATA-02|android|PASS|canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json|UI saves/recovered checkpoints have unique UUIDs and canonical client/server scalar comparisons within1e-9.|
|DATA-03|ios|PASS|canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json|Actual signed HTTP worker completion and repeated noop; no physical accuracy claim.|
|DATA-03|android|PASS|canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json|Actual signed HTTP worker completion and repeated noop; no physical accuracy claim.|
|DATA-04|ios|PASS|REC-C09-offline-summary; isar-reconnection-comparison.json; worker-dispatch-1796537053468810000.json|Controlled HTTP503, local save, process relaunch, reconnect, raw drain and real worker completion. This is backend outage, not cellular outage.|
|DATA-04|android|PASS|RESUME-AND39..50; RESUME-AND-offline-reconnect-custody.json; RESUME-worker-completed-dispatch.json|Controlled backend503; local save survived process restart and cache clearing; reconnect drained3pending GPS rows, same UUID finalized once, repeated signed dispatch noop.|
|DATA-05|android|PASS|RESUME-AND-backend-offline.json; RESUME-AND-offline-reconnect-custody.json; RESUME-network-custody.json|Controlled outage interrupted last3of291 raw rows: server288/client291, client finalization absent and0queued deterministic jobs. Reconnect delivered291unique rows, local pending0, then canonical job completed. One partial-upload scenario only.|
|DATA-05|ios|PASS|FIN-ios-offline-cache-custody.json; FIN-ios-reconnected-*; FIN-worker-dispatch-completed-14.json; FIN-canonical-14-ui-worker-comparison.json|72rawGPS rows,4pending during503; sameUUID local save survived interruption/cache/relaunch; reconnect0pending, real signedworkercompleted and repeatnoop; canonical five scalars match within1e-9.|
|DATA-08|ios|PASS|FIN-raw-idempotency-custody.json|Host against real isolated PostgREST with two temporary authenticated owners and platform-tagged GPS/step payloads; exact/conflicting natural-key duplicates ignored, original rows unchanged (one each), foreign read0/insert403. Temporary owners/workouts cleaned; originaluser1 remains12. Verifies shared datasource backend contract, not OS replay; native upload retries separately DATA04/05.|
|DATA-08|android|PASS|FIN-raw-idempotency-custody.json|Host against real isolated PostgREST with two temporary authenticated owners and platform-tagged GPS/step payloads; exact/conflicting natural-key duplicates ignored, original rows unchanged (one each), foreign read0/insert403. Temporary owners/workouts cleaned; originaluser1 remains12. Verifies shared datasource backend contract, not OS replay; native upload retries separately DATA04/05.|
|LIFE-01|ios|PASS|QA005-IOS03; QA004-FIX05..06||
|LIFE-01|android|PASS|QA004-before-fix-checkpoint; QA004-FIX04-result; qa004-recovered-custody.json|QA-004 fixed;76 GPS rows retained; original archive metadata preserved; worker completed.|
|LIFE-02|ios|PASS|RESUME-IOS19..23; RESUME-IOS-discard-custody.json; RESUME-IOS-killed-raw.json; RESUME-IOS-discarded-raw.json|Cancel retains recovery; confirm discard removes checkpoint and43 raw GPS rows;11 existing workouts/655 GPS unchanged, no orphan session, no target backend rows; relaunch banner absent.|
|LIFE-02|android|PASS|RESUME-AND21..25; RESUME-AND-discard-custody.json; RESUME-AND-killed-raw.json; RESUME-AND-discarded-raw.json|Cancel retains recovery; confirm discard removes checkpoint and22 raw GPS rows; exact baseline11workouts/614GPS restored, no orphan session/backend target rows; relaunch banner absent.|
|LIFE-03|android|PASS|AND-RUN06..08|Background/foreground while paused freezes elapsed51s and distance0.09km; resumed same session.|
|LIFE-03|ios|PASS|RESUME-IOS15..18; RESUME-pause-profile-verification.json|Actual pause→Home→activate retains distance/time; same session resumes. Physical background reliability remains unverified.|
|LIFE-04|ios|PASS|LIFE-02-home-restored; HIST-04-three-activities|Actual XCUI interaction; no physical accuracy claim.|
|LIFE-04|android|PASS|RESUME-AND40..50; RESUME-AND-cache-custody.json; RESUME-final-android-workouts.json|Saved12-workout History, Aetron QA identity and Dark/Metric Settings retained through force-stop/relaunch and cache clear; copied actual Isar confirms unique persisted records.|
|LIFE-05|ios|PASS|FIN-IOS79..81; FIN-ios-offline-before-cache-*; FIN-ios-reconnected-*; FIN-worker-dispatch-completed-14.json|Terminated immediately after native Finish&save acknowledgement during503. Relaunch retained one savedUUID, no checkpoint; reconnect finalized sameUUID once. Does not claim interruption at every internal write instruction.|
|UI-01|ios|PASS|UI01-IOS-{home,record,history,details,analytics,profile,settings}|All seven native screenshot/tree pairs visually reviewed at default text scale. Core content/actions render; scrollable Details/Settings continue below viewport. Small-display/large-text/audible screen reader are separate, unverified cases.|
|UI-01|android|FAIL|UI01-AND-{home,history,record,analytics,profile}|Android three-button OS navigation strip overlaps bottom app-tab labels/actions at1080x2400. Native targets extend into system-navigation area; old runners capped taps at2245 as workaround. Independent screenshot/XML review confirms obscured essential labels. QA-012 confirmed; source correction/rebuilt native retest pending.|
|UI-02|ios|PASS|UI02-IOS-{home,record,history,details,analytics,profile,settings}|All seven native screenshot/tree pairs visually reviewed at default text scale. Core content/actions render; scrollable Details/Settings continue below viewport. Small-display/large-text/audible screen reader are separate, unverified cases.|
|UI-02|android|FAIL|UI02-AND-{home,history,record,analytics,profile}|Android three-button OS navigation strip overlaps bottom app-tab labels/actions at1080x2400. Native targets extend into system-navigation area; old runners capped taps at2245 as workaround. Independent screenshot/XML review confirms obscured essential labels. QA-012 confirmed; source correction/rebuilt native retest pending.|
|UI-05|ios|FAIL|REV-IOS-large-text-setting.json; REV-IOS-large-text-home; REV-IOS-large-text-details; REV-IOS-large-text-analytics|QA-014 confirmed by independent original-image review: Home overflow89px, DetailsAvgSpeed14px and chart text clipping at OS accessibility-extra-large. Essential semantics do not cure visible overflow. Replaces an unpublished helper PASS; fix/native retest pending.|
|UI-06|ios|PASS|QA002-03-live-accessibility.tree; QA002-04-large-accessibility.tree; QA002-05-paused-accessibility.tree|QA-002 corrected native live metric values/units and secondary notes; audible VoiceOver traversal remains unverified. Saved metrics separate scope.|
|UI-06|android|PASS|AND-RUN04..06; AND-RAPID02|Compact/expanded/paused semantic values, units and notes visible; audible TalkBack unexecuted.|
|UI-07|ios|PASS|UI07-IOS-running-unavailable-live; UI07-IOS-running-unavailable-summary|Native Running live/summary shows unavailable pace, moving time, calories and native steps as --/dash. No physical-native movement accuracy is inferred.|
|UI-07|android|PASS|RECR05-AND-running-rapid-controls; UI07-AND-running-unavailable-summary|Native Running live pace/calories unavailable; saved summary uses -- for unsupported moving time/pace/energy/steps rather than measured zero.|
|PERF-01|ios|PASS|FIN-ios-cold-launch.json; FIN-IOS87|Three measured native Debug launch-to-Home/History control samples retained; includes external driver/poll overhead and is an upper bound, not release benchmark/SLO acceptance.|
|PERF-01|android|PASS|FIN-android-cold-launch.json; FIN-AND98|Three measured native Debug launch-to-Home/History control samples retained; includes external driver/poll overhead and is an upper bound, not release benchmark/SLO acceptance.|
|PERF-02|ios|PASS|FIN-IOS137; FIN-ios-navigation20.json|Twenty native transitions across Home/History/Analytics/Profile completed; final Profile usable. Record selector is separately visited. Timings include external driver overhead.|
|PERF-03|ios|PASS|REC-W12-summary|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PERF-03|android|PASS|RESUME-AND-cycle-clock.json; RESUME-AND39-offline-summary; RESUME-AND-offline-reconnect-custody.json|Observed Debug emulator session7m3s;0.165042277km partial coverage, durable offline save and canonical completion. No physical speed, battery or production-performance claim.|
|PERF-04|ios|PASS|REV-IOS-volume-dated-fixture.json;REV-IOS-volume-verified-all120-before-scroll;REV-IOS-volume-scroll-4/8/12;REV-IOS-volume-analytics-initial/year/year-scrolled;REV-IOS-volume-navigation-timings.json|120 explicitlyseeded disposablefixtures loaded as120;12 actual native list swipes and AnalyticsWeek/Year/scrolledchart remained responsive. ScopeDebug simulator usability; actionwalltime includesXCTest/IPC, notphysical performance/accuracy. Volume/data retainedforaccountisolation/deletion tests. Independently reviewed screenshots and complete trees; evidence reconciliation, not a fresh execution.|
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
|REC-W03|android|PASS|RECW03-AND-stop-sheet; RECW03-AND-resumed-after-cancel|Finish sheet at00:36 followed by Continue/Resume returns same Walking session at00:42; no new countdown/session displayed.|
|REC-W04|ios|PASS|REC-W12-summary|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W06|ios|PASS|REC-W11-interruption-return|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W06|android|PASS|RECW05-AND-rapid-controls; RECW06-AND-walking-foreground|Walking active00:18 before OS Home; foreground remains Walking at00:28 with GPSGood. Simulator lifecycle scope; no hardware background-retention claim.|
|REC-R01|ios|PASS|REC-R02-live|Actual XCUI interaction; no physical accuracy claim.|
|REC-R01|android|PASS|AND-RUN04..10|Actual Running native UI with OS-injected3.2m/s GPS; save0.11km.|
|REC-R02|android|PASS|AND-RUN04..10|Actual Running native UI with OS-injected3.2m/s GPS; save0.11km.|
|REC-R02|ios|PASS|FIN-IOS67..69|Running Pause froze workout and guided phase across background8seconds; Resume restored active controls. See screenshots for values.|
|REC-R03|ios|PASS|REC-R04-continued|Actual XCUI interaction; no physical accuracy claim.|
|REC-R03|android|PASS|AND-RUN04..10|Actual Running native UI with OS-injected3.2m/s GPS; save0.11km.|
|REC-R04|ios|PASS|REC-R05-summary|Actual XCUI interaction; no physical accuracy claim.|
|REC-R04|android|PASS|AND-RUN04..10|Actual Running native UI with OS-injected3.2m/s GPS; save0.11km.|
|REC-R06|ios|PASS|FIN-IOS69-running-active-return|Active Running background8seconds then foreground retained same recording/program and active controls.|
|REC-R06|android|PASS|FIN-AND81..82|Active Running background8seconds/foreground preserved same guided session, elapsed recording and active controls.|
|REC-R07|ios|PASS|FIN-IOS74..78|Real simulatedGPSGood, simctlclear→WeakGPS/No distance after25seconds, newwaypointstream→GPSGood. iOS native speed remained0; not a positive speed/accuracy control.|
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
|REC-C06|ios|PASS|RECC05-IOS-cycling-rapid-controls; RECC06-IOS-cycling-foreground-resumed; RECC07-IOS-cycling-summary|OS Home/foreground returns same Cycling session; honest No distance status at00:14; subsequent one-session summary remains usable. No physical background sensor claim.|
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
|ANTI-05|host|PASS|FIN-native-custody-controls.json; FIN-native-custody-controls.log; FIN-native-controls-worker.log|Ambient native/Record clocks plus real stopwatch and1ms clock-read latency:7pre-pause steps,193paused reports excluded,9newpost-resume→16total. Pause and first resume anchor hold distance; later owned intervals positive. iOS14ownedstep-equivalents×.75m=10.5m. Captures<=receipt, live/saved/realcanonical fields and strict paused-epoch duration bound match. QA008/009 corrections; no physical anti-shake claim.|
|ANTI-06|host|PASS|FIN-native-custody-controls.json; FIN-native-custody-controls.log; FIN-native-controls-worker.log|Cycling with either native source and granted/denied permission never starts native counter and credits0steps/0step-onlydistance despite offered packets. Saved and real canonical computation agree.|
|HIST-09|ios|PASS|QA006-IOS02-history; QA006-IOS03-filter|QA-006 fixed: unavailable action omitted; title/count/list/sport filter remain usable.|
|HIST-09|android|PASS|QA006-AND02-history; QA006-AND03-filter|QA-006 fixed: unavailable action omitted; title/count/list/sport filter remain usable.|
|STATS-07|ios|PASS|FIN-IOS124..126; FIN-IOS131..133|Actual rebuilt6120608 zero-distance1session narrative confirmed visually in EN/VI Week/Month/Year: session count shown, no false empty message. Baseline failure FIN-IOS95 retained in defect record.|
|STATS-07|android|FAIL|FIN-AND94..97|QA-007 reproduced on installed baseline; code correction/green14 ready, native rebuild and retest pending.|
|SET-11|android|PASS|IV-AND-QA010-{soft-0845,soft-minute3-connected,soft-minute30-complete,soft-reopened-0930,soft-input-receipt}|Actual onscreen numeric key taps08:45→09:30; live minute3 shows IME/InputConnectionAdaptor active, second digit0 intentionally auto-unfocuses, confirm/leave/reopen09:30. Hardware softIME override1 restored to original0.|
|SET-11|ios|PASS|CONT-QA010-IOS-actions; CONT-QA010-IOS-{changed-0,changed-1,changed-reopened,restored-0,restored-1,restored-reopened}|Actual XCUI keyboard entry08:45 then09:30, live numeric keyboard/insets and both fields captured; confirm/reopen preserves each value. Initial helper omitted unquoted accessibility values; full trees retained and parser correction verified actual values.|
