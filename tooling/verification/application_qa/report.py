"""Render QA reports from explicit per-environment results, never suite totals."""
import collections
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'docs/qa/pre_field_20261206'
STATUSES = {'PASS', 'FAIL', 'BLOCKED', 'NOT_SUPPORTED', 'NOT_TESTED'}

# Cases derive from implemented navigation/actions and the owner's QA brief.
# A listed case is not evidence that its steps have been executed.
GROUPS = {
 'AUTH': [
  ('Cold launch', 'Launch fresh install', 'Username/password form appears without crash'),
  ('Empty credentials', 'Submit empty sign-in form', 'Username validation appears; no session created'),
  ('Username boundary', 'Submit email, two-character and invalid-character usernames', 'Invalid usernames rejected'),
  ('Wrong password', 'Submit user1 with incorrect password', 'Invalid credentials shown; signed out'),
  ('Valid login', 'Submit dedicated isolated user credentials', 'Authenticated onboarding or Home appears'),
  ('Registration validation', 'Open Create account; submit empty, weak and mismatched fields', 'Field errors prevent registration'),
  ('Duplicate registration', 'Register the existing isolated username', 'Existing account is not replaced'),
  ('New registration', 'Register a new synthetic username with valid password', 'New isolated account reaches onboarding'),
  ('Recovery validation', 'Submit empty and malformed recovery email', 'Invalid email rejected'),
  ('Recovery error', 'Submit synthetic recovery address during controlled backend outage', 'Recoverable error; no false success'),
  ('Legacy password upgrade', 'Sign in seeded isolated account without upgrade flag; upgrade password', 'Strong policy enforced and new password works'),
  ('Password update', 'Profile > Security > update password; test invalid then valid input', 'Policy enforced and fresh sign-in uses updated password'),
  ('Logout cancel', 'Profile > Logout; cancel', 'Session retained'),
  ('Logout and relogin', 'Confirm logout, relaunch, sign in again', 'No unauthorized account view; own data retained'),
  ('Delete account cancel', 'Settings > Delete Account; cancel', 'Account and workouts remain'),
  ('Delete synthetic account', 'Delete a disposable secondary account and attempt relogin', 'Only that account is deleted'),
  ('Google cancellation', 'Open Google sign-in then cancel', 'Returns to usable signed-out form'),
 ],
 'ONB': [
  ('Welcome sequence', 'Advance through all four welcome pages', 'Four distinct pages and Get started appear'),
  ('Welcome back/skip', 'Use Back then Skip during fresh onboarding', 'Navigation reaches intended setup once'),
  ('Empty athlete name', 'Continue with no name', 'At least two characters required'),
  ('Valid athlete name', 'Enter Aetron QA and continue', 'Biometric setup displays the name'),
  ('Required profile', 'Submit blank weight, height and age', 'All required fields identified'),
  ('Profile bounds', 'Try weight/height/age just below and above implemented bounds', 'Invalid values rejected'),
  ('Metric/imperial profile', 'Switch units, fill supported biometric values and save', 'Conversions preserve supported profile'),
  ('Profile save', 'Save male, 170cm, 70kg, age30 profile', 'Home shows Aetron QA; backend profile matches'),
 ],
 'NAV': [
  ('Empty Home', 'Open Home on fresh account', 'Empty recent activities and zero weekly distance'),
  ('Five tabs', 'Visit Home, History, Record, Analytics and Profile', 'Each intended screen appears'),
  ('Training programs', 'Open Guided training programs; select a program/target', 'Implemented program content and Record target appear'),
  ('Goal navigation', 'Open Home weekly-goal Adjust', 'Goal screen appears'),
  ('Achievement navigation', 'Open Profile > Achievements and filters', 'Achievement screen and filters respond'),
  ('Notification shortcut', 'Open Home notifications', 'Notification settings appears'),
 ],
 'HIST': [
  ('Empty History', 'Open History before saving workouts', 'No workouts recorded yet'),
  ('Saved list', 'Open History after saving all three activities', 'Own saved workouts appear once'),
  ('Activity filters', 'Select Walking, Running, Cycling and All filters', 'Only matching workouts appear'),
  ('Calendar range', 'Navigate calendar/range controls and empty dates', 'Correct selection and empty state'),
  ('Details readback', 'Open each saved workout from History', 'Distance, activity and duration match saved record'),
  ('Details charts/splits', 'Scroll Details and interact with telemetry/splits', 'Supported values render; missing values remain unavailable'),
  ('Delete cancel', 'Choose delete workout then cancel', 'Workout remains'),
  ('Delete saved workout', 'Delete a disposable saved workout; relaunch', 'That workout disappears locally and remotely'),
 ],
 'STATS': [
  ('Empty statistics', 'Open Analytics on fresh account', 'No workouts in this period'),
  ('Week statistics', 'Open This Week after saves', 'Total agrees with canonical eligible saved workouts'),
  ('Month statistics', 'Open This Month after saves', 'Correct period total and chart'),
  ('Year statistics', 'Open This Year after saves', 'Correct period total and chart'),
  ('Chart exploration', 'Tap supported chart positions and change period', 'Chart/tooltip responds without crash'),
  ('Personal records', 'Open records/trophy content after saves', 'Records use saved activity metrics'),
 ],
 'MAP': [
  ('Live route', 'Record moving synthetic GPS route', 'Admitted route renders without duplicate chord'),
  ('Map styles', 'Select supported map styles and 3D toggle', 'Map responds and recording continues'),
  ('Recenter', 'Pan away, press recenter', 'Current synthetic position returns to view'),
  ('Saved full map', 'Open Details route and full-screen map', 'Saved route renders; Back returns'),
  ('Route gaps', 'Interrupt GPS and recover during recording', 'Unsupported gap is not connected as credited distance'),
  ('Offline map', 'Exercise map with unavailable tiles', 'App remains usable; missing tiles do not block save'),
 ],
 'PROF': [
  ('Account overview', 'Open Profile with saved profile', 'Own name/biometric and account actions appear'),
  ('Edit profile', 'Edit a valid biometric field, save and reopen', 'Persisted profile changes correctly'),
  ('Goal create', 'Create a valid weekly target', 'Goal appears on Home'),
  ('Goal edit', 'Change existing goal with valid then invalid values', 'Valid changes persist; invalid values rejected'),
  ('Goal delete', 'Delete a synthetic goal', 'Default/empty goal state is coherent'),
  ('Achievements', 'Open achievement filters with and without earned records', 'Correct empty/earned content'),
  ('Security sheet', 'Open Security and recovery-link options', 'Implemented account actions appear'),
  ('Avatar denied', 'Open avatar picker with denied photos/camera access', 'Permission recovery is usable'),
  ('Avatar upload', 'Choose bundled synthetic image and upload to isolated storage', 'Avatar persists after relaunch'),
 ],
 'SET': [
  ('Build identity', 'Open Settings', 'Version/build matches installed artifact'),
  ('Light and dark', 'Choose Dark then Light', 'Palette changes on Settings and main screens'),
  ('Metric and imperial', 'Choose both measurement systems', 'Labels and displayed values convert consistently'),
  ('English and Vietnamese', 'Choose both supported languages', 'Core screens and selectors update'),
  ('Notification master', 'Toggle master reminder preference', 'Dependents enable/disable consistently'),
  ('Reminder schedule', 'Enable workout reminders and set time', 'Schedule persists and matches selected time'),
  ('Quiet hours', 'Enable quiet mode and change start/end', 'Quiet-window settings persist'),
  ('Clear cache', 'Tap Clear cache; relaunch and inspect retained workouts, including an unsynced save', 'Usable app; unsynced workouts preserved'),
  ('Privacy', 'Open and scroll Privacy policy', 'Legal content and Back work'),
  ('Terms', 'Open and scroll Terms of service', 'Legal content and Back work'),
 ],
 'PERM': [
  ('Denied GPS recovery', 'Attempt Start with Location denied; Cancel then Open Settings; return', 'No recording starts silently; guidance and retry available'),
  ('Allowed GPS', 'Grant Location on dedicated simulator and start', 'GPS ready and live workout reachable'),
  ('Native motion prompt', 'Accept actual Motion & Fitness system prompt', 'Authorization is granted and startup continues'),
  ('Denied motion', 'Deny Motion, attempt pedestrian startup, then recover', 'Honest guidance and usable recovery'),
  ('Unavailable pedometer', 'Start with simulator-native counter unavailable', 'No fabricated steps; GPS remains usable where supported'),
  ('Notifications permission', 'Request/deny/grant notifications and return', 'Settings reflect observed permission'),
  ('Camera permission', 'Request/deny camera; return to app', 'Honest unavailable/denied state without crash'),
  ('Photo permission', 'Request photos; select limited/full/denied where supported', 'Only authorized photos accessible'),
 ],
 'DATA': [
  ('Isar save/read', 'Snapshot dedicated simulator DB; open with real host Isar', 'Same UUID and canonical metrics preserved'),
  ('Backend sync', 'Save UI workout and inspect isolated PostgREST', 'Exactly one matching session and expected raw rows'),
  ('Worker reconciliation', 'Sign-dispatch real queued worker job; inspect result', 'Canonical distance/coverage preserved; repeated dispatch is noop'),
  ('Offline save/reconnect', 'Return backend503 during finish; restore and relaunch', 'Local save survives and syncs exactly once'),
  ('Partial upload retry', 'Interrupt raw upload then restore service', 'Drain before finalize; no duplicate rows'),
  ('Account isolation', 'Switch between two synthetic users and inspect UI/API', 'Each sees own data; no cross-account upload'),
  ('Token refresh', 'Refresh isolated Auth session then navigate/save', 'Session and ownership remain valid'),
  ('Raw retry custody', 'Replay duplicate/conflicting raw sensor IDs', 'Idempotency preserves raw custody without double credit'),
 ],
 'LIFE': [
  ('Kill/recover', 'Terminate during active workout; relaunch; Recover & Save', 'Checkpoint saved once with same UUID'),
  ('Kill/discard', 'Terminate active workout; relaunch; discard checkpoint', 'Checkpoint and its pending raw data removed'),
  ('Paused interruption', 'Pause, background/foreground and resume', 'Paused time/distance excluded'),
  ('Relaunch persistence', 'Terminate after saves then relaunch', 'History, settings and profile persist'),
  ('Interruption while saving', 'Interrupt during finish where controllable; relaunch', 'No corrupted or duplicate workout'),
 ],
 'UI': [
  ('Dark core screens', 'Inspect actual dark Home/Record/History/Details/Stats/Profile screenshots', 'Readable content, controls and layout'),
  ('Light core screens', 'Inspect actual light counterparts', 'Readable content, controls and layout'),
  ('Loading/error/empty', 'Apply backend delay/outage on main data screens', 'Loading, error, empty and retry are coherent'),
  ('Small display', 'Run core flows on small supported simulator/emulator', 'No clipped core controls or horizontal overflow'),
  ('Large text', 'Enable OS large text and inspect core screens', 'Essential actions remain usable'),
  ('Accessibility values', 'Inspect runtime accessibility tree for live/saved metrics', 'Metric labels include values/units; controls named'),
  ('Unavailable metrics', 'Record native-only spans without moving-duration support', 'Unavailable pace/energy shown as unavailable, not confirmed zero'),
 ],
 'PERF': [
  ('Cold start measurement', 'Measure launch to usable app in identified build', 'Measured result retained; debug scope declared'),
  ('Repeated navigation', 'Rapidly switch supported tabs twenty times', 'No unexplained crash or duplicate navigation'),
  ('Sustained recording', 'Record for at least five minutes in simulator', 'Metrics/save remain usable; duration documented'),
  ('Large history', 'Seed isolated account with synthetic volume and explore list/charts', 'Loading and scrolling remain usable; volume documented'),
 ],
 'SEC': [
  ('Anonymous API', 'Read/write protected workout/profile endpoints without session', 'No protected data returned or mutated'),
  ('Cross-user read', 'UserB requests userA workout/profile IDs', 'No data disclosure'),
  ('Cross-user write', 'UserB mutates userA workout/profile/raw IDs', 'No unauthorized mutation'),
  ('Tampered/expired token', 'Use tampered and expired tokens on protected endpoints', 'Requests rejected'),
  ('Forged worker call', 'POST unsigned/bad-HMAC request to real local worker', '401; no job processed'),
  ('Repeated worker dispatch', 'Repeat consumed signed dispatch', 'Noop; metrics unchanged'),
  ('Input validation', 'Submit negative/extreme fields and SQL-like strings on isolated API', 'Constraints/validation prevent corruption'),
  ('Account deletion ownership', 'Attempt deleting another synthetic account', 'Ownership enforced'),
 ],
}

def initial_cases():
    cases = []
    for group, entries in GROUPS.items():
        for n, (title, steps, expected) in enumerate(entries, 1):
            platforms = ['host'] if group == 'SEC' else ['ios', 'android']
            cases.append(dict(id=f'{group}-{n:02}', area=group, title=title, steps=steps,
                              expected=expected, platforms=platforms, results={}))
    for mode in ['Walking', 'Running', 'Cycling']:
        for n, (title, steps, expected) in enumerate([
            ('Start', f'Select {mode}, complete preflight and start', 'Exactly one active session; correct activity'),
            ('Pause/resume', 'Pause; observe frozen metrics; resume', 'Only active interval credited; no recovery chord'),
            ('Stop cancel', 'Finish workout > Continue workout', 'Same session continues'),
            ('Save', 'Finish & save session; inspect Summary', 'One durable saved workout and correct activity'),
            ('Rapid controls', 'Rapid repeated Start/Pause/Resume/Finish taps', 'No duplicate session, save or corrupt state'),
            ('Background', 'Home/foreground during active recording', 'Same session continues with honest missingness'),
            ('GPS loss/recovery', 'Stop synthetic GPS then restart', 'No invented metres across gap; fresh source recovery'),
        ], 1):
            cases.append(dict(id=f'REC-{mode[0]}{n:02}', area='REC', title=f'{mode}: {title}',
                              steps=steps, expected=expected, platforms=['ios','android'], results={}))
    for n, title in enumerate([
        'Activity-specific source ownership', 'Repeated source switching', 'Missing observations',
        'Counter reset', 'Delayed native batch', 'Pause/resume capture boundary',
        'GPS recovery without backfill', 'Cycling pedestrian isolation',
        'Canonical Record/saved/worker distance', 'Rejected packet cannot poison later baseline',
        'Native distance missing/recovery', 'Physical source transition latency',
    ], 1):
        cases.append(dict(id=f'TRK-{n:02}',area='TRK',title=title,
                          steps='Run named controlled replay with captured/received clocks and inspect persisted/worker output',
                          expected='Activity/source, monotone exclusive credit and missingness satisfy the frozen contract',
                          platforms=['host'],results={}))
    for n, title in enumerate([
        'Stationary no-GPS native counter injection', 'Stationary established-GPS injection',
        'Native valid-counter controls', 'False movement to genuine counter recovery',
        'Native pause/resume and denied intervals', 'Cycling isolation from native counts',
        'Actual sitting', 'Actual standing', 'Actual rhythmic shaking', 'Actual random shaking',
        'Actual screen tapping/repositioning', 'Actual indoor GPS loss/stationary outdoor GPS',
        'Actual Walking/Running/treadmill controls', 'Actual native counter accuracy and recovery',
    ], 1):
        physical = n >= 7
        cases.append(dict(id=f'ANTI-{n:02}',area='ANTI',title=title,
                          steps=('Collect independently counted physical trials; retain placement, duration, native streams and footfalls'
                                 if physical else 'Inject controlled native packets through selected adapter/service/Record; compare live/saved/canonical fields'),
                          expected=('False steps/min, false metres, trial failure percentage, genuine error/retention and recovery measured independently'
                                    if physical else 'No false step/distance credit for supported rejection evidence; controls preserved; no retrocredit'),
                          platforms=['physical_ios','physical_android'] if physical else ['host'],results={}))
    return cases

def summary(cases, platforms):
    counts = collections.Counter()
    for c in cases:
        for p in c['platforms']:
            if p in platforms:
                counts[c['results'].get(p,{}).get('status','NOT_TESTED')] += 1
    applicable = sum(counts.values()) - counts['NOT_SUPPORTED']
    executed = counts['PASS'] + counts['FAIL']
    return dict(counts=counts, applicable=applicable, executed=executed,
                passed=counts['PASS'], failed=counts['FAIL'], blocked=counts['BLOCKED'],
                unexecuted=counts['BLOCKED']+counts['NOT_TESTED'])

def render():
    OUT.mkdir(parents=True,exist_ok=True)
    path = OUT/'cases.json'
    if not path.exists(): path.write_text(json.dumps(initial_cases(),indent=2)+'\n')
    cases = json.loads(path.read_text())
    for c in cases:
        for result in c['results'].values():
            assert result['status'] in STATUSES
            if result['status'] in {'PASS','FAIL'}: assert result.get('evidence')
    s = summary(cases, ['ios','android','host'])
    identity = 'Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120606), base8175aeaa plus source fingerprintf71588f0. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Trusted TLS Debug build1.0.1(6120607) at5736aefa preserves403 runtime source hashes and the same fingerprint; backend transport changes to trusted TLS18867. Per-case build identities distinguish executions.'
    identity += ' Relocated QA environment verified;6120609 captures reconciled independently. Source56656bb2 rebuilt as6120610 on both platforms with data retained; per-case provenance in CONT-build-6120610-provenance.json. iOS6120612 source6140ec60 was independently verified for scoped STATS-02, STATS-04 and UI-05 native retests; see OWNER_STOP_REVIEW.md.'
    scope = ('Status: **RESUMED BY OWNER 2026-12-06; QA INCOMPLETE; PRE-FIELD GATE NOT PASSED**. '+identity+'\n\n'
             'Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. '
             'Software QA is separate from the32 research requirements and measurement accuracy. See [resumption evidence](RESUMPTION_VERIFICATION.md) and [completion execution](COMPLETION_EXECUTION.md) for the executed scope. '
             'Current remaining-case ownership and shared-environment scheduling are in [QA resumption dispatch](QA_RESUMPTION_DISPATCH_20261206.md); no new result is credited by assigning a worker. '
             'Evidence working directory: `/Users/baobungbu/.gemini/antigravity-cli/brain/cb8bb1ef-7ce9-4066-b023-9f4c571d6100/scratch/qa-evidence-20261206/`. '
             'Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.\n\n')
    counts = (f"Lab execution: **{s['executed']}/{s['applicable']} applicable environment-case pairs**; "
              f"**{s['passed']}/{s['executed']} passed/executed**; failures{s['failed']}; blocked{s['blocked']}; "
              f"unexecuted{s['unexecuted']}. NOT_SUPPORTED{s['counts']['NOT_SUPPORTED']}. "
              f"Execution rate {100*s['executed']/s['applicable']:.2f}%; pass rate among executed {100*s['passed']/s['executed']:.2f}%. "
              'Physical cases are reported separately. See EVIDENCE_RECONCILIATION_REVIEW.md for reviewed captures and non-promotions.\n\n')
    screen_paths = sorted(p.relative_to(ROOT).as_posix() for p in (ROOT/'lib').rglob('*.dart')
                          if '/presentation/screens/' in p.as_posix() and
                          ('class ' in p.read_text()))
    inventory = '\n'.join(f'- `{p}`' for p in screen_paths)
    (OUT/'QA_MASTER_TEST_PLAN.md').write_text('# Application QA master plan\n\n'+scope+
      '## Authorized scope and acceptance\n\n'
      'Owner brief sections1–11 are the acceptance contract: actual implemented inventory; isolated mobile/backend environments; '
      'actual manual-style UI interaction; smoke/functional/integration/E2E/exploratory/negative/boundary/UI/regression/performance; '
      'unified tracking custody; complete defect/retest records; no unresolved blocking/critical defects or unaccepted high defects; '
      'eight reports with honest denominators; explicit simulator limits; gated physical builds; selected-native anti-shake checks. '
      'Latest owner instruction publishes only to research/adaptive-tracking and preserves ekf/main. '
      'Consolidation prerequisite is recorded at docs/research/consolidation/FINAL_VERIFICATION_REPORT.md and PUBLICATION.md.\n\n'
      '## Environments, data and instrumentation\n\n'
      'Clean detached checkout; dedicated iOS simulator; separate Docker PostgreSQL17.11/GoTrue2.197/PostgREST16.4 stack, '
      '35 migrations and6 SQL suites, internal Docker network, loopback gateway, real Deno worker. '
      'Android35 arm64 AVD is booted; baseline Debug APK installed. Auth bypass, relaxed location and mock playback are false; GPS is injected at OS level. '
      'XCUI taps/keyboard/swipes produce action logs, trees and screenshots. Sensor replay is a separately labeled host layer. '
      'Native counter injection never establishes hardware shake accuracy. Credentials, service keys, raw app containers and build configs stay private.\n\n'
      '## Strategy and states\n\n'
      'Run backbone flows first, then abnormal boundaries and data custody, then related regression. '
      'Equivalence partitions: authenticated/anonymous/other owner; available/missing/malformed observations; online/offline/reconnected. '
      'Boundary values: implemented profile/auth limits, pause and capture edges, resets and stale/future events. '
      'State transitions: signed out→onboarding→Home; ready→active→paused→active→saved/discarded/interrupted→recovered; pending→synced→canonical. '
      'Inspect default, loading, empty, error and success separately. PASS/FAIL require evidence; BLOCKED identifies dependency; '
      'NOT_SUPPORTED identifies an environment capability limit; NOT_TESTED remains unexecuted. '
      'Suite assertion totals are never substituted for UI case coverage.\n\n'
      '## Actual screen/source inventory\n\n'+inventory+'\n\n'
      'Navigation uses AuthWrapper and imperative Navigator routes, with MainShell indices Home/Activity/History/Analytics/Profile. '
      'Additional states include security/recovery/password sheets, goal editing, notification times/quiet hours, avatar picker, '
      'activity/program targets, live countdown/touch lock/stop sheet, recovery banner, saved telemetry/map/share and AI-insight errors. '
      'Platform dependencies: location and motion permissions, native CMPedometer/TYPE_STEP_COUNTER, sensors_plus, notifications/timezone, '
      'photo/camera, secure storage, Isar, wakelock, native Liquid Glass/Live Activities, external map tiles, Google identity, Supabase Auth/REST/storage/jobs/functions. '
      'External identity/email/AI success requires those services to be provisioned; an unavailable provider is not a pass.\n\n'+counts)
    table = ['|ID|Case; steps|Expected|iOS|Android/host|','|---|---|---|---|---|']
    for c in cases:
        def cell(p):
            if p not in c['platforms']: return '—'
            r=c['results'].get(p,{})
            return r.get('status','NOT_TESTED')+(f" ({r['evidence']})" if r.get('evidence') else '')
        other='; '.join(f'{p}: {cell(p)}' for p in c['platforms'] if p!='ios')
        table.append(f"|{c['id']}|{c['title']}: {c['steps']}|{c['expected']}|{cell('ios')}|{other}|")
    (OUT/'FUNCTIONAL_TEST_CASES.md').write_text('# Functional test cases\n\n'+scope+counts+'\n'.join(table)+'\n')
    executed=[]
    for c in cases:
        for p,r in c['results'].items():
            executed.append(f"|{c['id']}|{p}|{r['status']}|{r.get('evidence','—')}|{r.get('note','')}|")
    (OUT/'MANUAL_TEST_EXECUTION_REPORT.md').write_text('# Application execution report\n\n'+scope+counts+
      'Only ios/android UI entries with action/tree/screenshot evidence are manual-style application tests. '
      'Host replay, SQL, HTTP and automated widget checks retain their separate layers. '
      'Native system-prompt acceptance may be performed by XCTest’s default interruption handler; the actual chosen button must be recorded.\n\n'
      '|Case|Environment|Result|Evidence|Observation|\n|---|---|---|---|---|\n'+'\n'.join(executed)+'\n')
    (OUT/'UI_UX_TEST_REPORT.md').write_text('# UI and UX execution\n\n'+scope+
      'Observed baseline: English light login, invalid/empty validation, four welcome pages, profile validation, empty Home/History/Analytics, '
      'Profile, Settings light/dark, metric/imperial and English/Vietnamese selectors, notification denied state, Privacy/Terms, '
      'Walking ready/countdown/live/paused/stop/Summary. Runtime screenshots and accessibility trees retained. '
      'Resumed: profile persistence, Walking pause/background and kill/discard on both platforms; Android Cycling map style/recenter, GPS service loss/recovery and offline/cache/reconnect; iOS Week/Month/Year numeric/chart comparison on one synthetic day; Delete Account cancel and legal-document scrolling on both platforms. See RESUMPTION_VERIFICATION.md. '
      'Reviewed6120609: seven iOS light/dark screens pass; Android theme switching works but dock overlaps OS navigation (QA-012). The iOS6120612 scoped large-text fix is native verified (UI-05); iOS small-screen end-to-end, Android large-text/small-screen, incomplete five-state coverage and audible screen-reader traversal remain unverified. See OWNER_STOP_REVIEW.md and EVIDENCE_RECONCILIATION_REVIEW.md. '
      'QA-002 live metric semantics corrected and retested in compact/expanded/paused iOS runtime; values, units and secondary notes retained. No audible VoiceOver/TalkBack traversal claim. See CORRECTION_VERIFICATION.md.\n')
    (OUT/'BUG_REGISTER.md').write_text('# Bug register\n\n'+scope+(OUT/'DEFECT_DETAILS.md').read_text())
    (OUT/'REGRESSION_TEST_REPORT.md').write_text('# Regression execution\n\n'+scope+
      '|Check|Actual result|Evidence|\n|---|---|---|\n'
      '|2026-12-07 QA-018 denied-Location Start guard + chart accessibility geometry|RED pending-preflight overlay bypass corrected; permission8PASS, chart+Analytics32PASS, combined40PASS; standard Flutter **1205 PASS /6 SKIP /0 FAIL**, analyzer0, format/diff check clean; independent read-only source review APPROVE. Android PERM-01 native still FAIL, new chart native strict48dp still NOT RETESTED; no AntiShake acceptance.|QA018_ANDROID_PERMISSION_RECOVERY_20261207.md; QA018-20261207-full-standard-final.log private SHA256 e48e05bd...; IOS_UI04_FE4_6120617_NATIVE_RETEST_20261207.md|\n'
      '|2026-12-07 isolated native Android6120718 permissions and 320dp chart|Corrected separate appId com.aetron.qa018 (Debug bypass auth, loopback backend) showed actual Location denied→Settings grant→return with no automatic Start after70s and exact pre/post Isar byte equality (0 sessions,0GPS). At320dp and2.625px/dp, native Sunday after horizontal scroll was131px=49.905dp wide; native tap exercised. Full PERM-01 STILL FAIL/unaccepted because Motion permission ANR, system_server restart, no authenticated contiguous Save; separate explicit Start reached Running but debug-only Save rejected without active owner. Original field Isar preserved.|QA018_ISOLATED_ANDROID6120718_NATIVE_RETEST_20261207.md; private 72-file evidence manifest SHA256 4629aefb...; original field Isar SHA94312bb4...|\n'
      '|2026-12-07 QA-020 WorkoutList owner/generation/cache ordering|Initial unawaited background and overlapping explicit refresh responses could overwrite newer state; stale owner error path could merge previous-owner pending rows into current owner, and old cache replacements could resurrect deleted workouts. Monotonic owner/request guards and serialized cache replacement+delete/delete-all/save operations correct four RED source sequences. **9 new host tests, 22 related PASS, standard Flutter 1224 PASS /6 SKIP /0 FAIL, analyzer0**, format/diff clean. Real native authenticated owner A-to-B, Isar durable operation, backend queue and physical evidence NOT TESTED; no ledger PASS promotion; independent final-diff review pending.|QA020_WORKOUT_LIST_REFRESH_CAUSALITY_20261207.md; QA_NEXT_BATCH_20261206.md|\n'
      '|2026-12-07 QA-019 Analytics current-range and sensor-volume copy correction|RED prior-year current Week/Month/Year, future Year, 4xzero and skewed 4-session volume claims, -100% unsupported drop, historical PR+Goal disappearance, rolling calendar mislabels and numeric unavailable hero. Revised source correctly uses rolling Last7/Last30 EN/VI, retains lifetime PR+goals under current-period empty, with Vietnamese copy corrected, uses `—` for unknown distance hero; no native Z/S/E or sensor accuracy claim. Ten new widget tests, **39/39 focused PASS**, **1215 PASS/6 SKIP/0 FAIL** full standard Flutter, analyzer0, format/diff check clean. Android STATS-07 still FAIL and PRE-FIELD NOT READY.|QA019_ANALYTICS_TIME_AND_VOLUME_TRUTH_20261207.md; QA_NEXT_BATCH_20261206.md|\n'
      '|QA20261206 STATS-05/QA-017 reviewed source regression|Full standard Flutter **1202 PASS /6 SKIP /0 FAIL** excluding external-data, exit0; full Flutter analyzer **0 issues**, exit0. STATS-05 interactive chart + Imperial label and QA-017 false Program Master rule independently code-reviewed APPROVE; neither case gains native PASS from source tests alone.|Commits f215ae38 and 6917a41e; STATS05_CHART_INTERACTION_FIX.md; QA_ACHIEVEMENT_PROGRAM_MASTER_20261206.md; STATS07_NEGATIVE_PATH_HANDOFF.md|\n'
      '|iOS UI correction source6140ec60|1188 PASS /6 SKIP /0 FAIL; independent22Analytics/63relatedPASS; analyzer0; Simulator6120612built, scoped native STATS-02/STATS-04/UI-05 retests PASS with independent original-capture review|IOS_PRIORITY_EXECUTION.md; OWNER_STOP_REVIEW.md; evidence/IOSP-standard-1188.log.gz|\n'
      '|Prior QA-011 source regression|1161 PASS /6 SKIP /0 FAIL;34 relatedPASS; analyzer0; native6120610 now scopedPASS both platforms|QA011_INDEPENDENT_VERIFICATION.md|\n'
      '|Keyboard inset correction QA-010|1157 PASS /6 SKIP /0 FAIL; direct native hour/minute input and saved/reopened value verified PASS on both iOS and Android6120610, no notification-delivery claim|FIN-qa010-flutter-standard.log; DEFECT_DETAILS.md; QA011_ANDROID_NATIVE_REVIEW.md|\n'
      '|Real-clock selected native controls|12 synthetic combinations;1 Flutter test PASS;13 real canonical checks PASS; analyzer0|FIN-native-custody-controls.json; FIN-native-controls-worker.log; FIN-qa009-analyze.log|\n'
      '|Strict historical WP14 baseline/candidate|Contract32PASS/6FAIL; future19PASS/2FAIL; service15PASS/2FAIL; identical failures on cleanf04 and candidate|FIN-qa009-baseline-contract.log; FIN-qa009-wp14-contract-pinned.log; FIN-qa009-wp14-baseline-comparison.json|\n'
      '|Resumed targeted verification|11 copied-Isar reads PASS; avatar security3 PASS; helper analyzer0; legacy output unchanged|RESUME-*-workouts.json; RESUME-*-raw.json; RESUME-legacy-snapshot.log; RESUME-avatar-security.log; RESUMPTION_VERIFICATION.md|\n'
      '|All Flutter, including external-data|1130 PASS /25 SKIP /27 FAIL; exit1|logs/flutter-baseline.log; automated-baseline-failures.json|\n'
      '|Standard Flutter excluding declared external-data|1129 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-baseline.log|\n'
      '|Historical QA006 standard Flutter|1147 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-qa006.log|\n'
      '|Calendar related regression|21 PASS /0 FAIL; component/platform-layout layer|logs/qa006-related-regression.log|\n'
      '|Recovery/goal related regression|106 PASS /0 FAIL; exit0|logs/qa004-qa005-expanded-final.log|\n'
      '|Native boundary regression|46 PASS /0 FAIL; host layer|logs/native-boundary-regression.log|\n'
      '|Corrected standard Flutter|1137 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-corrections.log|\n'
      '|Corrected focused widget regression|20 PASS /0 FAIL; exit0|logs/qa002-qa003-final-focused.log|\n'
      '|Corrected analyzer|0 issues; exit0|logs/analyze-corrections-final.log|\n'
      '|Analyzer baseline|0 issues; exit0|logs/analyze-baseline.log|\n'
      '|Deno baseline|201 PASS /0 FAIL|logs/deno-baseline.log|\n'
      '|Adaptive Python baseline|33 PASS /0 FAIL|logs/adaptive-python-baseline.log|\n'
      '|Native pipeline characterization|33 PASS including1 opt-in matrix test;16 synthetic trials; assertions pass does not mean anti-shake criterion passes|logs/native-motion-pipeline-final.log|\n'
      '|Fresh native Record exports to real canonical computation|17 PASS;16 fixture comparisons|logs/native-worker-final-retest.log|\n'
      '|Isolated backend|35 migrations and6 SQL suites passed|logs/backend-startup.log|\n\n'
      'Initial harness runs and their failures remain in logs/native-motion-pipeline.log. '
      'Recovery lifecycle metadata now finalizes partial checkpoints; sensor/distance algorithms remain unchanged. QA-002 adds metric semantics; QA-003 removes the pedestrian permission prerequisite from GPS-only Cycling. Red/green tests, independent review and native retests are documented in CORRECTION_VERIFICATION.md. Earlier failed harness runs remain retained, including the corrected worker coverage-key assertion.\n')
    matrix=['|Environment|PASS|FAIL|BLOCKED|NOT_SUPPORTED|NOT_TESTED|Executed/applicable|','|---|---|---|---|---|---|---|']
    for p in ['ios','android','host','physical_ios','physical_android']:
        q=summary(cases,[p]);n=q['counts']
        matrix.append('|'+p+'|'+ '|'.join(str(n[x]) for x in ['PASS','FAIL','BLOCKED','NOT_SUPPORTED','NOT_TESTED'])+f"|{q['executed']}/{q['applicable']}|")
    (OUT/'PLATFORM_TEST_COVERAGE_MATRIX.md').write_text('# Platform coverage\n\n'+scope+'\n'.join(matrix)+'\n\n'
      'Actual GPS reception, native pedometer false-trigger/step accuracy, magnetometer behavior, battery use, real indoor/outdoor transitions, '
      'background reliability and signed installation require physical devices. Simulator-native counter injection is a software contract exercise. '
      'Physical trials are neither counted as lab passes nor substituted by the existing research32 requirements.\n')
    (OUT/'PRE_FIELD_RELEASE_READINESS.md').write_text('# Pre-field readiness\n\n'+scope+counts+
      '**Verdict: NOT READY; QA resumed from QA_CONTINUE.md.** No physical-device release artifacts are approved by this checkpoint.\n\n'
      'Open gates: QA-001 motion-validation acceptance gap; unexecuted critical platform/UI/E2E cases; '
      'all relevant regression checks and preserved actual evidence; isolated backend live/client/Isar/worker reconciliation; '
      'remaining Android runtime coverage; iOS signing/provisioning. No scientific accuracy, physical anti-shake protection or unexplained-crash absence is inferred '
      'from aggregate test counts. No main/ekf merge or production deployment.\n\n'
      'Physical pilot must independently measure sitting/standing/rhythmic/random shaking/tapping/repositioning, indoor loss and outdoor stationary GPS, '
      'Walking/Running/treadmill controls, pause/resume/recovery/Cycling isolation, false steps/min, false distance, failure-trial percentage, '
      'genuine count error, valid retention and canonical consistency on iPhone and Android. '
      'Record receipt/Resume timing corrections are separately documented with a candidate source fingerprint, affected endpoint reverification and pending rebuilt-native checks in NATIVE_TIMING_CORRECTIONS.md. Selected method families and historical scientific/physical limits remain preserved.\n')
    for p in OUT.glob('*.md'):
        p.write_text(p.read_text().rstrip()+'\n')
    print(json.dumps({'cases':len(cases),'lab':s},default=dict))

if __name__ == '__main__': render()
