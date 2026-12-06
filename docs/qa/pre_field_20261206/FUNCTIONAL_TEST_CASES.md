# Functional test cases

Status: **IN PROGRESS; QA INCOMPLETE; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120606), base8175aeaa plus source fingerprintf71588f0. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Per-case build identities distinguish executions.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. See [resumption evidence](RESUMPTION_VERIFICATION.md) for the latest executed scope. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

Lab execution: **135/273 applicable environment-case pairs**; **133/135 passed/executed**; failures2; blocked3; unexecuted138. NOT_SUPPORTED1. Physical cases are reported separately.

|ID|Case; steps|Expected|iOS|Android/host|
|---|---|---|---|---|
|AUTH-01|Cold launch: Launch fresh install|Username/password form appears without crash|PASS (AUTH-01-login-initial)|android: PASS (AND-AUTH01-login)|
|AUTH-02|Empty credentials: Submit empty sign-in form|Username validation appears; no session created|PASS (AUTH-02-empty-validation)|android: PASS (AND-AUTH02-empty)|
|AUTH-03|Username boundary: Submit email, two-character and invalid-character usernames|Invalid usernames rejected|NOT_TESTED|android: PASS (AND-AUTHBOUND0..2)|
|AUTH-04|Wrong password: Submit user1 with incorrect password|Invalid credentials shown; signed out|PASS (AUTH-03-invalid-login)|android: PASS (AND-AUTHWRONG02-settled)|
|AUTH-05|Valid login: Submit dedicated isolated user credentials|Authenticated onboarding or Home appears|PASS (ONB-01-welcome)|android: PASS (AND-AUTH03-signed-in)|
|AUTH-06|Registration validation: Open Create account; submit empty, weak and mismatched fields|Field errors prevent registration|NOT_TESTED|android: NOT_TESTED|
|AUTH-07|Duplicate registration: Register the existing isolated username|Existing account is not replaced|NOT_TESTED|android: NOT_TESTED|
|AUTH-08|New registration: Register a new synthetic username with valid password|New isolated account reaches onboarding|NOT_TESTED|android: NOT_TESTED|
|AUTH-09|Recovery validation: Submit empty and malformed recovery email|Invalid email rejected|NOT_TESTED|android: NOT_TESTED|
|AUTH-10|Recovery error: Submit synthetic recovery address during controlled backend outage|Recoverable error; no false success|NOT_TESTED|android: NOT_TESTED|
|AUTH-11|Legacy password upgrade: Sign in seeded isolated account without upgrade flag; upgrade password|Strong policy enforced and new password works|NOT_TESTED|android: NOT_TESTED|
|AUTH-12|Password update: Profile > Security > update password; test invalid then valid input|Policy enforced and fresh sign-in uses updated password|PASS (AUTH-UPDATE02..07; password-restore-verification.json)|android: NOT_TESTED|
|AUTH-13|Logout cancel: Profile > Logout; cancel|Session retained|PASS (AUTH-LOGOUT05..06)|android: NOT_TESTED|
|AUTH-14|Logout and relogin: Confirm logout, relaunch, sign in again|No unauthorized account view; own data retained|PASS (AUTH-LOGOUT07; AUTH-UPDATE07-relogin)|android: NOT_TESTED|
|AUTH-15|Delete account cancel: Settings > Delete Account; cancel|Account and workouts remain|PASS (RESUME-IOS43..44; RESUME-IOS51..52; RESUME-backend-after.json)|android: PASS (RESUME-AND45..48; RESUME-backend-after.json)|
|AUTH-16|Delete synthetic account: Delete a disposable secondary account and attempt relogin|Only that account is deleted|NOT_TESTED|android: NOT_TESTED|
|AUTH-17|Google cancellation: Open Google sign-in then cancel|Returns to usable signed-out form|NOT_TESTED|android: NOT_TESTED|
|ONB-01|Welcome sequence: Advance through all four welcome pages|Four distinct pages and Get started appear|PASS (ONB-01-welcome; ONB-02-welcome; ONB-03-welcome; ONB-04-welcome)|android: NOT_TESTED|
|ONB-02|Welcome back/skip: Use Back then Skip during fresh onboarding|Navigation reaches intended setup once|NOT_TESTED|android: NOT_TESTED|
|ONB-03|Empty athlete name: Continue with no name|At least two characters required|PASS (ONB-07-empty-name-validation)|android: NOT_TESTED|
|ONB-04|Valid athlete name: Enter Aetron QA and continue|Biometric setup displays the name|PASS (ONB-08-profile-setup)|android: NOT_TESTED|
|ONB-05|Required profile: Submit blank weight, height and age|All required fields identified|PASS (ONB-09-profile-validation)|android: NOT_TESTED|
|ONB-06|Profile bounds: Try weight/height/age just below and above implemented bounds|Invalid values rejected|NOT_TESTED|android: NOT_TESTED|
|ONB-07|Metric/imperial profile: Switch units, fill supported biometric values and save|Conversions preserve supported profile|NOT_TESTED|android: NOT_TESTED|
|ONB-08|Profile save: Save male, 170cm, 70kg, age30 profile|Home shows Aetron QA; backend profile matches|PASS (HOME-01-empty; service.jsonl)|android: NOT_TESTED|
|NAV-01|Empty Home: Open Home on fresh account|Empty recent activities and zero weekly distance|PASS (HOME-01-empty)|android: NOT_TESTED|
|NAV-02|Five tabs: Visit Home, History, Record, Analytics and Profile|Each intended screen appears|PASS (HOME-01-empty; HIST-01-empty; REC-01-activity; STATS-01-empty; PROF-01-overview)|android: PASS (AND-HIST01-synced; AND-STATS01-week; AND-PROF01-overview; AND-REC01-activity; AND-PERM02-location-denied)|
|NAV-03|Training programs: Open Guided training programs; select a program/target|Implemented program content and Record target appear|NOT_TESTED|android: NOT_TESTED|
|NAV-04|Goal navigation: Open Home weekly-goal Adjust|Goal screen appears|PASS (GOAL-01-open)|android: NOT_TESTED|
|NAV-05|Achievement navigation: Open Profile > Achievements and filters|Achievement screen and filters respond|PASS (ACH-01..03)|android: NOT_TESTED|
|NAV-06|Notification shortcut: Open Home notifications|Notification settings appears|PASS (NOTIF-20-current)|android: NOT_TESTED|
|HIST-01|Empty History: Open History before saving workouts|No workouts recorded yet|PASS (HIST-01-empty)|android: NOT_TESTED|
|HIST-02|Saved list: Open History after saving all three activities|Own saved workouts appear once|PASS (HIST-21-list; AND-HIST20..22)|android: PASS (HIST-21-list; AND-HIST20..22)|
|HIST-03|Activity filters: Select Walking, Running, Cycling and All filters|Only matching workouts appear|PASS (HIST-21..24; LIGHT-05-history)|android: PASS (AND-HIST20..22)|
|HIST-04|Calendar range: Navigate calendar/range controls and empty dates|Correct selection and empty state|NOT_TESTED|android: NOT_TESTED|
|HIST-05|Details readback: Open each saved workout from History|Distance, activity and duration match saved record|NOT_TESTED|android: NOT_TESTED|
|HIST-06|Details charts/splits: Scroll Details and interact with telemetry/splits|Supported values render; missing values remain unavailable|NOT_TESTED|android: NOT_TESTED|
|HIST-07|Delete cancel: Choose delete workout then cancel|Workout remains|PASS (HIST-DELETE01..02)|android: NOT_TESTED|
|HIST-08|Delete saved workout: Delete a disposable saved workout; relaunch|That workout disappears locally and remotely|NOT_TESTED|android: NOT_TESTED|
|STATS-01|Empty statistics: Open Analytics on fresh account|No workouts in this period|PASS (STATS-01-empty)|android: NOT_TESTED|
|STATS-02|Week statistics: Open This Week after saves|Total agrees with canonical eligible saved workouts|PASS (RESUME-IOS25-stats-week; RESUME-IOS28-stats-telemetry; RESUME-stats-oracle.json)|android: NOT_TESTED|
|STATS-03|Month statistics: Open This Month after saves|Correct period total and chart|PASS (RESUME-IOS26-stats-month; RESUME-IOS28-stats-telemetry; RESUME-stats-oracle.json)|android: NOT_TESTED|
|STATS-04|Year statistics: Open This Year after saves|Correct period total and chart|PASS (RESUME-IOS27-stats-year; RESUME-IOS28-stats-telemetry; RESUME-stats-oracle.json)|android: NOT_TESTED|
|STATS-05|Chart exploration: Tap supported chart positions and change period|Chart/tooltip responds without crash|NOT_TESTED|android: NOT_TESTED|
|STATS-06|Personal records: Open records/trophy content after saves|Records use saved activity metrics|NOT_TESTED|android: NOT_TESTED|
|MAP-01|Live route: Record moving synthetic GPS route|Admitted route renders without duplicate chord|PASS (REC-W07-paused.png)|android: NOT_TESTED|
|MAP-02|Map styles: Select supported map styles and 3D toggle|Map responds and recording continues|NOT_TESTED|android: PASS (RESUME-AND29..31)|
|MAP-03|Recenter: Pan away, press recenter|Current synthetic position returns to view|NOT_TESTED|android: PASS (RESUME-AND32-recenter; RESUMPTION_VERIFICATION.md)|
|MAP-04|Saved full map: Open Details route and full-screen map|Saved route renders; Back returns|NOT_TESTED|android: NOT_TESTED|
|MAP-05|Route gaps: Interrupt GPS and recover during recording|Unsupported gap is not connected as credited distance|NOT_TESTED|android: NOT_TESTED|
|MAP-06|Offline map: Exercise map with unavailable tiles|App remains usable; missing tiles do not block save|NOT_TESTED|android: NOT_TESTED|
|PROF-01|Account overview: Open Profile with saved profile|Own name/biometric and account actions appear|PASS (PROF-01-overview)|android: PASS (AND-PROF01-overview)|
|PROF-02|Edit profile: Edit a valid biometric field, save and reopen|Persisted profile changes correctly|PASS (RESUME-IOS05..11; RESUME-pause-profile-verification.json)|android: PASS (RESUME-AND07..11; RESUME-pause-profile-verification.json)|
|PROF-03|Goal create: Create a valid weekly target|Goal appears on Home|PASS (GOAL-01..03)|android: NOT_TESTED|
|PROF-04|Goal edit: Change existing goal with valid then invalid values|Valid changes persist; invalid values rejected|NOT_TESTED|android: NOT_TESTED|
|PROF-05|Goal delete: Delete a synthetic goal|Default/empty goal state is coherent|PASS (GOAL-05..06)|android: NOT_TESTED|
|PROF-06|Achievements: Open achievement filters with and without earned records|Correct empty/earned content|PASS (ACH-01..03)|android: NOT_TESTED|
|PROF-07|Security sheet: Open Security and recovery-link options|Implemented account actions appear|PASS (SEC-UI01-security)|android: NOT_TESTED|
|PROF-08|Avatar denied: Open avatar picker with denied photos/camera access|Permission recovery is usable|NOT_TESTED|android: NOT_TESTED|
|PROF-09|Avatar upload: Choose bundled synthetic image and upload to isolated storage|Avatar persists after relaunch|BLOCKED (ENVIRONMENT_NOTES.md; AVATAR-AND65-storage-retry; HANDOFF-IOS-current)|android: BLOCKED (ENVIRONMENT_NOTES.md; AVATAR-AND65-storage-retry; HANDOFF-IOS-current)|
|SET-01|Build identity: Open Settings|Version/build matches installed artifact|PASS (SET-01-light; SET-08-footer)|android: PASS (AND-SET01-light)|
|SET-02|Light and dark: Choose Dark then Light|Palette changes on Settings and main screens|PASS (SET-20-theme-options; LIGHT-01..07)|android: NOT_TESTED|
|SET-03|Metric and imperial: Choose both measurement systems|Labels and displayed values convert consistently|NOT_TESTED (SET-05-imperial; SET-06-language-options)|android: NOT_TESTED (AND-SET04-imperial; AND-SET05-vietnamese)|
|SET-04|English and Vietnamese: Choose both supported languages|Core screens and selectors update|NOT_TESTED (SET-07-vietnamese; NOTIF-01-settings)|android: NOT_TESTED (AND-SET05-vietnamese; AND-REC01-activity)|
|SET-05|Notification master: Toggle master reminder preference|Dependents enable/disable consistently|PASS (NOTIF-23..26)|android: NOT_TESTED|
|SET-06|Reminder schedule: Enable workout reminders and set time|Schedule persists and matches selected time|PASS (NOTIF-27..28; NOTIF-35-time-readback.tree)|android: NOT_TESTED|
|SET-07|Quiet hours: Enable quiet mode and change start/end|Quiet-window settings persist|PASS (NOTIF-30..34)|android: NOT_TESTED|
|SET-08|Clear cache: Tap Clear cache; relaunch and inspect retained workouts, including an unsynced save|Usable app; unsynced workouts preserved|NOT_TESTED (RESUME-IOS35-cache-confirm; RESUME-IOS51..52)|android: PASS (RESUME-AND43..48; RESUME-AND-cache-custody.json)|
|SET-09|Privacy: Open and scroll Privacy policy|Legal content and Back work|PASS (RESUME-IOS45..46; RESUME-IOS49..50)|android: PASS (RESUME-AND52..53)|
|SET-10|Terms: Open and scroll Terms of service|Legal content and Back work|PASS (RESUME-IOS47..48)|android: PASS (RESUME-AND54..55)|
|PERM-01|Denied GPS recovery: Attempt Start with Location denied; Cancel then Open Settings; return|No recording starts silently; guidance and retry available|PASS (PERM-01-location-dialog; PERM-02-denied-recovered; PERM-03-settings-opened; PERM-04-return-from-settings)|android: NOT_TESTED|
|PERM-02|Allowed GPS: Grant Location on dedicated simulator and start|GPS ready and live workout reachable|PASS (REC-W02-gps-ready; REC-W06-active)|android: PASS (AND-PERM04..05; AND-RUN04-moving)|
|PERM-03|Native motion prompt: Accept actual Motion & Fitness system prompt|Authorization is granted and startup continues|PASS (REC-W05-live.png; PERM-05-motion-allowed; logs/driver-run.log)|android: PASS (AND-RUN01-motion-system; AND-RUN02-start)|
|PERM-04|Denied motion: Deny Motion, attempt pedestrian startup, then recover|Honest guidance and usable recovery|PASS (QA004-IOS07-walk-denied; qa004-ios-permissions.json)|android: PASS (AND-PERM07-motion-denied; AND-PERM09-cancel)|
|PERM-05|Unavailable pedometer: Start with simulator-native counter unavailable|No fabricated steps; GPS remains usable where supported|NOT_TESTED|android: NOT_TESTED|
|PERM-06|Notifications permission: Request/deny/grant notifications and return|Settings reflect observed permission|PASS (NOTIF-21-enable-result; AVATAR-IOS03-after-prompt; permission-handler log)|android: NOT_TESTED|
|PERM-07|Camera permission: Request/deny camera; return to app|Honest unavailable/denied state without crash|NOT_TESTED|android: NOT_TESTED|
|PERM-08|Photo permission: Request photos; select limited/full/denied where supported|Only authorized photos accessible|NOT_TESTED (AVATAR-IOS13-system.tree; AVATAR-IOS14-allow-receipt.json; HANDOFF-IOS-current)|android: NOT_TESTED|
|DATA-01|Isar save/read: Snapshot dedicated simulator DB; open with real host Isar|Same UUID and canonical metrics preserved|PASS (isar-ios-offline-results.json; isar-ios-restored-results.json; isar-reconnection-comparison.json)|android: PASS (RESUME-AND-baseline-workouts.json; RESUME-AND-isar-canonical.json; RESUME-AND-baseline.log)|
|DATA-02|Backend sync: Save UI workout and inspect isolated PostgREST|Exactly one matching session and expected raw rows|PASS (canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json)|android: PASS (canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json)|
|DATA-03|Worker reconciliation: Sign-dispatch real queued worker job; inspect result|Canonical distance/coverage preserved; repeated dispatch is noop|PASS (canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json)|android: PASS (canonical-ui-worker-comparison.json; worker-dispatch-1796539220587738000.json; worker-dispatch-1796539317474888000.json)|
|DATA-04|Offline save/reconnect: Return backend503 during finish; restore and relaunch|Local save survives and syncs exactly once|PASS (REC-C09-offline-summary; isar-reconnection-comparison.json; worker-dispatch-1796537053468810000.json)|android: PASS (RESUME-AND39..50; RESUME-AND-offline-reconnect-custody.json; RESUME-worker-completed-dispatch.json)|
|DATA-05|Partial upload retry: Interrupt raw upload then restore service|Drain before finalize; no duplicate rows|NOT_TESTED|android: PASS (RESUME-AND-backend-offline.json; RESUME-AND-offline-reconnect-custody.json; RESUME-network-custody.json)|
|DATA-06|Account isolation: Switch between two synthetic users and inspect UI/API|Each sees own data; no cross-account upload|NOT_TESTED|android: NOT_TESTED|
|DATA-07|Token refresh: Refresh isolated Auth session then navigate/save|Session and ownership remain valid|NOT_TESTED|android: NOT_TESTED|
|DATA-08|Raw retry custody: Replay duplicate/conflicting raw sensor IDs|Idempotency preserves raw custody without double credit|NOT_TESTED|android: NOT_TESTED|
|LIFE-01|Kill/recover: Terminate during active workout; relaunch; Recover & Save|Checkpoint saved once with same UUID|PASS (QA005-IOS03; QA004-FIX05..06)|android: PASS (QA004-before-fix-checkpoint; QA004-FIX04-result; qa004-recovered-custody.json)|
|LIFE-02|Kill/discard: Terminate active workout; relaunch; discard checkpoint|Checkpoint and its pending raw data removed|PASS (RESUME-IOS19..23; RESUME-IOS-discard-custody.json; RESUME-IOS-killed-raw.json; RESUME-IOS-discarded-raw.json)|android: PASS (RESUME-AND21..25; RESUME-AND-discard-custody.json; RESUME-AND-killed-raw.json; RESUME-AND-discarded-raw.json)|
|LIFE-03|Paused interruption: Pause, background/foreground and resume|Paused time/distance excluded|PASS (RESUME-IOS15..18; RESUME-pause-profile-verification.json)|android: PASS (AND-RUN06..08)|
|LIFE-04|Relaunch persistence: Terminate after saves then relaunch|History, settings and profile persist|PASS (LIFE-02-home-restored; HIST-04-three-activities)|android: PASS (RESUME-AND40..50; RESUME-AND-cache-custody.json; RESUME-final-android-workouts.json)|
|LIFE-05|Interruption while saving: Interrupt during finish where controllable; relaunch|No corrupted or duplicate workout|NOT_TESTED|android: NOT_TESTED|
|UI-01|Dark core screens: Inspect actual dark Home/Record/History/Details/Stats/Profile screenshots|Readable content, controls and layout|NOT_TESTED|android: NOT_TESTED|
|UI-02|Light core screens: Inspect actual light counterparts|Readable content, controls and layout|NOT_TESTED|android: NOT_TESTED|
|UI-03|Loading/error/empty: Apply backend delay/outage on main data screens|Loading, error, empty and retry are coherent|NOT_TESTED|android: NOT_TESTED|
|UI-04|Small display: Run core flows on small supported simulator/emulator|No clipped core controls or horizontal overflow|NOT_TESTED|android: NOT_TESTED|
|UI-05|Large text: Enable OS large text and inspect core screens|Essential actions remain usable|NOT_TESTED|android: NOT_TESTED|
|UI-06|Live accessibility values: Inspect runtime accessibility tree for compact/expanded/paused live metrics|Metric labels include values/units; controls named|PASS (QA002-03-live-accessibility.tree; QA002-04-large-accessibility.tree; QA002-05-paused-accessibility.tree)|android: PASS (AND-RUN04..06; AND-RAPID02)|
|UI-07|Unavailable metrics: Record native-only spans without moving-duration support|Unavailable pace/energy shown as unavailable, not confirmed zero|NOT_TESTED|android: NOT_TESTED|
|PERF-01|Cold start measurement: Measure launch to usable app in identified build|Measured result retained; debug scope declared|NOT_TESTED|android: NOT_TESTED|
|PERF-02|Repeated navigation: Rapidly switch supported tabs twenty times|No unexplained crash or duplicate navigation|NOT_TESTED|android: NOT_TESTED|
|PERF-03|Sustained recording: Record for at least five minutes in simulator|Metrics/save remain usable; duration documented|PASS (REC-W12-summary)|android: PASS (RESUME-AND-cycle-clock.json; RESUME-AND39-offline-summary; RESUME-AND-offline-reconnect-custody.json)|
|PERF-04|Large history: Seed isolated account with synthetic volume and explore list/charts|Loading and scrolling remain usable; volume documented|NOT_TESTED|android: NOT_TESTED|
|SEC-01|Anonymous API: Read/write protected workout/profile endpoints without session|No protected data returned or mutated|—|host: PASS (security-http-results.json)|
|SEC-02|Cross-user read: UserB requests userA workout/profile IDs|No data disclosure|—|host: PASS (security-http-results.json)|
|SEC-03|Cross-user write: UserB mutates userA workout/profile/raw IDs|No unauthorized mutation|—|host: PASS (security-http-results.json)|
|SEC-04|Tampered/expired token: Use tampered and expired tokens on protected endpoints|Requests rejected|—|host: PASS (security-http-results.json)|
|SEC-05|Forged worker call: POST unsigned/bad-HMAC request to real local worker|401; no job processed|—|host: PASS (security-http-results.json)|
|SEC-06|Repeated worker dispatch: Repeat consumed signed dispatch|Noop; metrics unchanged|—|host: PASS (worker-dispatch-1796536067467211000.json)|
|SEC-07|Input validation: Submit malformed numeric profile value to isolated REST API|Invalid numeric input rejected without mutation|—|host: PASS (security-http-results.json)|
|SEC-08|Account deletion ownership: Attempt account-delete RPC with a forged owner argument|Unsupported owner argument rejected; other account retained|—|host: PASS (security-http-results.json)|
|REC-W01|Walking: Start: Select Walking, complete preflight and start|Exactly one active session; correct activity|PASS (REC-W06-active)|android: PASS (AND-WALK01..05)|
|REC-W02|Walking: Pause/resume: Pause; observe frozen metrics; resume|Only active interval credited; no recovery chord|PASS (RESUME-IOS14..18; RESUME-pause-profile-verification.json)|android: PASS (RESUME-AND17..20; RESUME-pause-profile-verification.json)|
|REC-W03|Walking: Stop cancel: Finish workout > Continue workout|Same session continues|PASS (REC-W10-stop-confirm; REC-W11-interruption-return)|android: NOT_TESTED|
|REC-W04|Walking: Save: Finish & save session; inspect Summary|One durable saved workout and correct activity|PASS (REC-W12-summary)|android: NOT_TESTED|
|REC-W05|Walking: Rapid controls: Rapid repeated Start/Pause/Resume/Finish taps|No duplicate session, save or corrupt state|NOT_TESTED|android: NOT_TESTED|
|REC-W06|Walking: Background: Home/foreground during active recording|Same session continues with honest missingness|PASS (REC-W11-interruption-return)|android: NOT_TESTED|
|REC-W07|Walking: GPS loss/recovery: Stop synthetic GPS then restart|No invented metres across gap; fresh source recovery|NOT_TESTED|android: NOT_TESTED|
|REC-R01|Running: Start: Select Running, complete preflight and start|Exactly one active session; correct activity|PASS (REC-R02-live)|android: PASS (AND-RUN04..10)|
|REC-R02|Running: Pause/resume: Pause; observe frozen metrics; resume|Only active interval credited; no recovery chord|NOT_TESTED|android: PASS (AND-RUN04..10)|
|REC-R03|Running: Stop cancel: Finish workout > Continue workout|Same session continues|PASS (REC-R04-continued)|android: PASS (AND-RUN04..10)|
|REC-R04|Running: Save: Finish & save session; inspect Summary|One durable saved workout and correct activity|PASS (REC-R05-summary)|android: PASS (AND-RUN04..10)|
|REC-R05|Running: Rapid controls: Rapid repeated Start/Pause/Resume/Finish taps|No duplicate session, save or corrupt state|NOT_TESTED|android: NOT_TESTED|
|REC-R06|Running: Background: Home/foreground during active recording|Same session continues with honest missingness|NOT_TESTED|android: NOT_TESTED|
|REC-R07|Running: GPS loss/recovery: Stop synthetic GPS then restart|No invented metres across gap; fresh source recovery|NOT_TESTED|android: NOT_TESTED|
|REC-C01|Cycling: Start: Select Cycling, complete preflight and start|Exactly one active session; correct activity|PASS (QA004-IOS03-cycle-live; QA004-IOS04-cycle-pause; QA004-IOS06-cycle-summary; qa004-ios-permissions.json)|android: PASS (QA003-AND03-cycling-live; QA003-AND04-cycling-paused; QA003-AND06-summary; qa003-android-permission-identity.json)|
|REC-C02|Cycling: Pause/resume: Pause; observe frozen metrics; resume|Only active interval credited; no recovery chord|PASS (QA004-IOS03-cycle-live; QA004-IOS04-cycle-pause; QA004-IOS06-cycle-summary; qa004-ios-permissions.json)|android: PASS (QA003-AND03-cycling-live; QA003-AND04-cycling-paused; QA003-AND06-summary; qa003-android-permission-identity.json)|
|REC-C03|Cycling: Stop cancel: Finish workout > Continue workout|Same session continues|PASS (REC-C08-gps-recovered; REC-C09-offline-summary)|android: PASS (QA003-AND05-finish-confirm; QA003-AND06-summary)|
|REC-C04|Cycling: Save: Finish & save session; inspect Summary|One durable saved workout and correct activity|PASS (QA004-IOS03-cycle-live; QA004-IOS04-cycle-pause; QA004-IOS06-cycle-summary; qa004-ios-permissions.json)|android: PASS (QA003-AND03-cycling-live; QA003-AND04-cycling-paused; QA003-AND06-summary; qa003-android-permission-identity.json)|
|REC-C05|Cycling: Rapid controls: Rapid repeated Start/Pause/Resume/Finish taps|No duplicate session, save or corrupt state|NOT_TESTED|android: PASS (AND-RAPID01..06; android-actions.jsonl; canonical-ui-worker-comparison.json)|
|REC-C06|Cycling: Background: Home/foreground during active recording|Same session continues with honest missingness|NOT_TESTED|android: PASS (RESUME-AND27..28; RESUME-AND-offline-reconnect-custody.json)|
|REC-C07|Cycling: GPS loss/recovery: Stop synthetic GPS then restart|No invented metres across gap; fresh source recovery|NOT_TESTED|android: PASS (RESUME-AND35..39; RESUME-AND-offline-reconnect-custody.json)|
|TRK-01|Activity-specific source ownership: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (logs/native-boundary-regression.log)|
|TRK-02|Repeated source switching: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (logs/native-boundary-regression.log)|
|TRK-03|Missing observations: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (logs/native-boundary-regression.log)|
|TRK-04|Counter reset: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (logs/native-boundary-regression.log)|
|TRK-05|Delayed native batch: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (logs/native-boundary-regression.log)|
|TRK-06|Pause/resume capture boundary: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (logs/native-boundary-regression.log)|
|TRK-07|GPS recovery without backfill: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (logs/native-boundary-regression.log)|
|TRK-08|Cycling pedestrian isolation: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (logs/native-boundary-regression.log)|
|TRK-09|Canonical Record/saved/worker distance: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (native-motion-pipeline-final.json; native-worker-results.json; logs/native-worker-final-retest.log)|
|TRK-10|Rejected packet cannot poison later baseline: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (logs/native-boundary-regression.log)|
|TRK-11|Native distance missing/recovery: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: PASS (logs/native-boundary-regression.log)|
|TRK-12|Physical source transition latency: Run named controlled replay with captured/received clocks and inspect persisted/worker output|Activity/source, monotone exclusive credit and missingness satisfy the frozen contract|—|host: NOT_SUPPORTED (PLATFORM_TEST_COVERAGE_MATRIX.md)|
|ANTI-01|Stationary no-GPS native counter injection: Inject controlled native packets through selected adapter/service/Record; compare live/saved/canonical fields|No false step/distance credit for supported rejection evidence; controls preserved; no retrocredit|—|host: FAIL (native-motion-pipeline.json; native-worker-results.json)|
|ANTI-02|Stationary established-GPS injection: Inject controlled native packets through selected adapter/service/Record; compare live/saved/canonical fields|No false step/distance credit for supported rejection evidence; controls preserved; no retrocredit|—|host: FAIL (native-motion-pipeline-final.json)|
|ANTI-03|Native valid-counter controls: Inject controlled native packets through selected adapter/service/Record; compare live/saved/canonical fields|No false step/distance credit for supported rejection evidence; controls preserved; no retrocredit|—|host: PASS (native-motion-pipeline.json)|
|ANTI-04|False movement to genuine counter recovery: Inject controlled native packets through selected adapter/service/Record; compare live/saved/canonical fields|No false step/distance credit for supported rejection evidence; controls preserved; no retrocredit|—|host: BLOCKED (ANTI_SHAKE_EVIDENCE_SCOPE.md)|
|ANTI-05|Native pause/resume and denied intervals: Inject controlled native packets through selected adapter/service/Record; compare live/saved/canonical fields|No false step/distance credit for supported rejection evidence; controls preserved; no retrocredit|—|host: NOT_TESTED|
|ANTI-06|Cycling isolation from native counts: Inject controlled native packets through selected adapter/service/Record; compare live/saved/canonical fields|No false step/distance credit for supported rejection evidence; controls preserved; no retrocredit|—|host: NOT_TESTED|
|ANTI-07|Actual sitting: Collect independently counted physical trials; retain placement, duration, native streams and footfalls|False steps/min, false metres, trial failure percentage, genuine error/retention and recovery measured independently|—|physical_ios: NOT_TESTED; physical_android: NOT_TESTED|
|ANTI-08|Actual standing: Collect independently counted physical trials; retain placement, duration, native streams and footfalls|False steps/min, false metres, trial failure percentage, genuine error/retention and recovery measured independently|—|physical_ios: NOT_TESTED; physical_android: NOT_TESTED|
|ANTI-09|Actual rhythmic shaking: Collect independently counted physical trials; retain placement, duration, native streams and footfalls|False steps/min, false metres, trial failure percentage, genuine error/retention and recovery measured independently|—|physical_ios: NOT_TESTED; physical_android: NOT_TESTED|
|ANTI-10|Actual random shaking: Collect independently counted physical trials; retain placement, duration, native streams and footfalls|False steps/min, false metres, trial failure percentage, genuine error/retention and recovery measured independently|—|physical_ios: NOT_TESTED; physical_android: NOT_TESTED|
|ANTI-11|Actual screen tapping/repositioning: Collect independently counted physical trials; retain placement, duration, native streams and footfalls|False steps/min, false metres, trial failure percentage, genuine error/retention and recovery measured independently|—|physical_ios: NOT_TESTED; physical_android: NOT_TESTED|
|ANTI-12|Actual indoor GPS loss/stationary outdoor GPS: Collect independently counted physical trials; retain placement, duration, native streams and footfalls|False steps/min, false metres, trial failure percentage, genuine error/retention and recovery measured independently|—|physical_ios: NOT_TESTED; physical_android: NOT_TESTED|
|ANTI-13|Actual Walking/Running/treadmill controls: Collect independently counted physical trials; retain placement, duration, native streams and footfalls|False steps/min, false metres, trial failure percentage, genuine error/retention and recovery measured independently|—|physical_ios: NOT_TESTED; physical_android: NOT_TESTED|
|ANTI-14|Actual native counter accuracy and recovery: Collect independently counted physical trials; retain placement, duration, native streams and footfalls|False steps/min, false metres, trial failure percentage, genuine error/retention and recovery measured independently|—|physical_ios: NOT_TESTED; physical_android: NOT_TESTED|
|HIST-09|Calendar action: Tap the exposed top-right Calendar action in History|Exposed action operates or is omitted when unavailable|PASS (QA006-IOS02-history; QA006-IOS03-filter)|android: PASS (QA006-AND02-history; QA006-AND03-filter)|
