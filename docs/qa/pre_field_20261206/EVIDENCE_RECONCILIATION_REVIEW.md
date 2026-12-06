# Independent existing-evidence reconciliation

Reviewed existing relocated captures and original case requirements read-only. No device/backend execution, credential read, reset, clear, or repository modification. Scope: Debug6120609, with explicitly identified earlier6120608 Record localization/EN short-session evidence.

## Supported changes: 19 PASS promotions; 2 newly confirmed visual FAIL pairs

|Case|Platform|Evidence|Scope|
|---|---|---|---|
|UI-07|ios|UI07-IOS-running-unavailable-live; UI07-IOS-running-unavailable-summary|Native Running live/summary shows unavailable pace, moving time, calories and native steps as --/dash. No physical-native movement accuracy is inferred.|
|UI-07|android|RECR05-AND-running-rapid-controls; UI07-AND-running-unavailable-summary|Native Running live pace/calories unavailable; saved summary uses -- for unsupported moving time/pace/energy/steps rather than measured zero.|
|HIST-06|ios|HIST05-IOS-details-top; HIST06-IOS-details-charts-splits; HIST08-IOS-before-isar.json|Cycling telemetry/single split render0.04km/36s/3.6kmh, agreeing with saved0.036212586626434km/36s/3.59331069060536kmh. Unsupported calories/stationary remain --. Scope one supported split, not a many-split chart.|
|MAP-03|ios|MAP03-IOS-panned-away; MAP03-IOS-recentered|Actual panned map moves synthetic marker away; Recenter brings current marker back into view on prestart Record. Both screenshot and full tree inspected.|
|MAP-04|ios|MAP04-IOS-full-map; HIST06-IOS-details-charts-splits|Saved Cycling full-route map with separated endpoints opens; later Details capture demonstrates return via Back. No claim that unsupported gaps are credited.|
|REC-W03|android|RECW03-AND-stop-sheet; RECW03-AND-resumed-after-cancel|Finish sheet at00:36 followed by Continue/Resume returns same Walking session at00:42; no new countdown/session displayed.|
|REC-W06|android|RECW05-AND-rapid-controls; RECW06-AND-walking-foreground|Walking active00:18 before OS Home; foreground remains Walking at00:28 with GPSGood. Simulator lifecycle scope; no hardware background-retention claim.|
|REC-C06|ios|RECC05-IOS-cycling-rapid-controls; RECC06-IOS-cycling-foreground-resumed; RECC07-IOS-cycling-summary|OS Home/foreground returns same Cycling session; honest No distance status at00:14; subsequent one-session summary remains usable. No physical background sensor claim.|
|SET-03|android|UI01-AND-details; SET03-AND-imperial-details; SET03-AND-imperial-live; SET03-AND-imperial-summary; SET03-AND-metric-restored|Same Running18:44 record:74:38/km→120:07/mi (1.609344 factor), duration1m1s unchanged; live and summary useMI, settings restoreMetric. Rounded distance labels alone are not treated as precise conversion proof.|
|SET-02|android|UI01-AND-{home,record,history,details,analytics,profile,settings}; UI02-AND-{home,record,history,details,analytics,profile,settings}|Actual Dark→Light changes palettes on all seven captured screens. Existing Android OS navigation overlap is separately a UI-01/UI-02 failure, not a failure to change theme.|
|SET-04|ios|SET04-IOS-en-settings; SET04-IOS-vi-{settings,profile,home,history,analytics,analytics-month}; FIN-IOS138-record-selector-vi; SET04-IOS-en-restored|Core Home/History/Analytics/Profile/Settings translate EN→VI; previously retained6120608 VI Record selector supplies missing selector evidence;6120609 restoresEN. Scope combines identified builds6120608/09 without claiming a new VI Record execution.|
|SET-06|android|FIN-AND-SET11-reminders-0930; FIN-AND-SET11-reopened-0930; FIN-AND-SET06-reminders|Enabled reminders show09:30, reopening modal retains hour09/minute30. Delivery unmeasured; direct minute keyboard entry remains separate SET-11 incomplete evidence.|
|UI-01|ios|UI01-IOS-{home,record,history,details,analytics,profile,settings}|All seven native screenshot/tree pairs visually reviewed at default text scale. Core content/actions render; scrollable Details/Settings continue below viewport. Small-display/large-text/audible screen reader are separate, unverified cases.|
|UI-02|ios|UI02-IOS-{home,record,history,details,analytics,profile,settings}|All seven native screenshot/tree pairs visually reviewed at default text scale. Core content/actions render; scrollable Details/Settings continue below viewport. Small-display/large-text/audible screen reader are separate, unverified cases.|
|PERM-05|ios|PERM05-IOS-walking-live-no-pedometer; PERM05-IOS-walking-summary|Actual simulator Walking starts without native hardware steps; GPSGood/0.01km live and saved0.01km, steps unavailable--, calories unavailable. No hardware accuracy conclusion.|
|PERM-05|android|PERM05-AND-walking-live-no-pedometer; RECW04-AND-walking-summary|AOSP emulator Walking starts with hardware counter unavailable, GPSGood and no fabricated steps; summary preserves unavailable native metrics. GPS distance stayed unsupported/zero in this trial; positive Android GPS activity exists in other cases.|
|STATS-06|ios|STATS06-IOS-personal-bests; HIST08-IOS-before-isar.json|Visible records match saved cohort: max distance0.248972km rounds0.2km; best average speed12.345209kmh yields4:52/km; longest duration190s→3m10s. Locked unsupported1K/5K/10K/half-marathon/calorie awards remain locked.|
|STATS-05|ios|STATS05-IOS-{week,month,year}-chart-tap|Supported chart positions tapped and Week/Month/Year controls switch content without crash. Existing Sunday peak annotation renders. No distinct tooltip behavior was evidenced and no unsupported tooltip feature is claimed.|
|MAP-06|android|MAP06-AND-offline-tiles-live; MAP06-AND-offline-save-summary|Network-unreachable live capture confirms unavailable service/tiles; Cycling remains usable and saves21s/0.01km afterward. Network was restored before finish; this case is map unavailability, not a claim that this save occurred offline.|

## Confirmed Android navigation overlap

Both dark and light native screenshots show the Android three-button navigation strip over app bottom-tab labels on Home, History, Record, Analytics and Profile. XML and the runner tap cap corroborate the actual overlap. Assign a defect ID and correct/retest native. Theme selection itself works (SET-02), but UI-01/UI-02 Android cannot be marked PASS.

## Capture anomalies and non-promotions

- **STATS-07 (android)**: VI captures show4sessions/0.1km, which no longer establishes reproduced total<0.1km condition. Earlier EN FIN-AND141..143 uses1short0.06km session and is valid. STATS07-AND-en-week filename actually showsYear; retain anomaly. Need VI zero/short cohort retest to close QA007.
- **SET-11 (both)**: Keyboard snapshots show typed09 hour and selected00 minute. Reopened modal has09/30, but no action log or screenshot of keyboard30 entry. Do a minimal direct-minute input/reopen retest; do not infer full direct-entry flow from copied filenames.
- **HIST-08 (ios)**: One local UUID removed and all23 survivors byte-equivalent; PG only counts11→10, exact remoteUUID absent, no post-delete relaunch capture. Full QA011 rebuilt tests still required.
- **PERM-01 (android)**: Denied-prompt capture is launcher; no guidance/cancel/OpenSettings/retry proof. recovered-ready only supports allowed readiness.
- **HIST-04 (both)**: iOS4range captures same-day11-session cohort; no empty range/date-boundary evidence. No day-picker exists afterQA006. Correct wording to implemented ranges, retain empty-range requirement until an actual dated fixture is verified.
- **HIST-05 (both)**: Only selected Running/Cycling Details sampled, not each saved workout per original case. Keep partial.
- **SET-03 (ios)**: Details comparison is0.00km vs0.00mi/unavailablepace; numeric conversion not established. Live/summarylabelMI works; need one nonzero saved metric conversion.
- **SET-04 (android)**: EN/VI Home/History/Analytics/Profile/Settings captured, but VI Record selector missing in relocated/curated files. Old referencedAND-REC01/SET05 artifacts not found.
- **SET-07 (android)**: Quiet22:00–07:00 changes18:00–08:00, but no leave-and-reopen receipt.
- **MAP-02 (ios)**: New style captures prestart only, not recording/3Dtoggle. PriorFINlive captures can support parts but still verify3Dtoggle.
- **MAP-05/REC-W07/REC-R07/REC-C07 (pending platforms)**: GPSWeak→Good transitions captured, but exact no-gap-credit interval/route custody not independently established by screenshots. Retain partial until snapshots/route ownership calculation.
- **REC-W05/REC-R05/REC-C05 (pending platforms)**: New scripts mostly sequential Pause/Resume at350–400ms, not repeated Start/Pause/Resume/Finish burst; no complete duplicate-save custody. Do not promote merely from filenames.
- **MAP-06 (ios)**: Unavailability live capture exists, but no controllednetwork/tileproof yet inspected. Keep partial.
- **AUTH-16/ONB-02/NAV-05/PROF-06/DATA-06/DATA-07/LIFE-05/UI-03/UI-04/UI-05/PERF-02/PERF-04 (pending platforms)**: Runner source exists but matching completed capture/receipt set is absent. Unexecuted runner code never counts.
- **QA-008/QA-009 (both)**: Simulator native hardware counter unavailable; existing6120609capture alone cannot retest positive native-distance acceptance. Preserve host positive-channel+canonical tests, build identity and real UI lifecycle separately. Native-device accuracy remains unverified.

## Deletion custody and misleading filename

`FIN-QA011-IOS-double-delete-black-screen.png` is normal History with7workouts and Workout deleted snackbar; its tree also shows History. It does not prove a black screen. The independent deterministic host duplicate-callback RED remains valid defect evidence.

HIST08 local snapshots remove only83664647-78e1-44af-8f3d-90892baf2632:24→23workouts,909→889GPSrows, all23surviving fullrecords exactly equal. Original owner12records survive. The PG receipt only records11→10owner sessions, so exact remoteUUID and relaunch persistence require native completion.

## Rates if all recommended changes are applied

Current baseline202/277 executed,198PASS/4FAIL/2BLOCKED/73NOT_TESTED. Applying19PASS promotions and2newFAIL pairs gives223/277executed (80.51%),217PASS/6FAIL/2BLOCKED/52NOT_TESTED,97.31%passed/executed. These provisional numbers must be generated from cases.json after actual patch integration; no QA001 resolution, research requirement inflation, physical result or release acceptance is inferred.

Artifact: `/tmp/aetron-evidence-review-patch.json`. Root must curate/hash referenced evidence before publication.

## Root integration verification

The recommended patch was applied to cases.json and all eight reports regenerated:223/277executed,217PASS/6FAIL/2BLOCKED/52NOT_TESTED and1NOT_SUPPORTED outside the applicable denominator. Execution80.51%; pass rate97.31%. Curated original captures retain their filenames, including disclosed misleading names. Source56656bb2 rebuilt Debug6120610 successfully on both platforms; installed without data clear. Source fingerprint and artifact hashes are in evidence/CONT-build-6120610-provenance.json.gz. Pre-continuation private backend/app backups retained. Original owner user1 still has12remote workouts. No physical or research acceptance follows.
