|ID|Severity / priority|Disposition|Platform/build|
|---|---|---|---|
|QA-001|High / P1|OPEN; owner acceptance absent|Selected native pipeline, baseline0098f942|
|QA-002|Medium / P2|FIXED; code reviewed; iOS runtime retest PASS|iOS6120601 →6120602/04|
|QA-003|High / P1|FIXED; both native runtimes retested|Android/iOS6120601 →6120603/04|
|QA-004|High / P1|FIXED; both native recovery retests|6120604 →6120605|
|QA-005|Medium / P2|FIXED; lifecycle regression and cold launches|6120604 →6120605|
|QA-006|Low / P3|FIXED; both native History retests|6120605 →6120606|
|QA-007|Low / P3|CODE FIXED; iOS native PASS; Android negative-path retest pending|6120607 Analytics|
|QA-008|High / P1|CODE FIXED; source review/real canonical controls PASS; genuine native-channel proof pending|Native distance event ordering|
|QA-009|High / P1|CODE FIXED; source review/real canonical controls PASS; genuine native-channel proof pending|Resume duration/epoch ordering|
|QA-010|Medium / P2|FIXED; direct keyboard and persistence nativePASS both platforms|6120610|
|QA-011|Medium / P2|FIXED; scoped nativePASS both platforms; local-store thrown error host-only|56656bb2 →6120610|
|QA-012|Medium / P2|FIXED; independent source review and Android6120613 native 3-button dock retest PASS; gesture variant pending|6120609→6120613|
|QA-013|Medium / P2|FIXED; iOS6120612 native retest PASS and Android6120613 Week/Month/Year footer retest PASS; Android numeric oracle pending|iOS6120610→6120612; Android6120611→6120613|
|QA-014|Medium / P2|FIXED within iOS scope; independent native retest PASS; cosmetic limits retained|iOS6120610→6120612|
|QA-015|Medium / P2|FIXED, source independently APPROVED and iOS6120614 native Home retest PASS; SET-03 broader scope still pending|iOS6120612→6120614 Home fallback distance goal|
|QA-016|High / P1|FIXED within Android 3-button native scope: source independently APPROVED, Start tap and Dark/Light rebuilt retest PASS; gesture variant pending|Android6120611→6120613|
|QA-017|Medium / P2|OPEN; native Android false Program Master earned; achievement domain-rule fix and retest pending|Android6120613, Profile badges|

Total17 defects: Critical0, Blocking0, High6, Medium9, Low2. Some corrected defects still require platform-specific retests, gesture-navigation variations and positive native-sensor controls; QA-001 and QA-017 remain OPEN. Source review and host tests do not conclude the release gate.

## QA-011: repeated delete confirmation races navigation

Medium/P2; source FIXED at56656bb2, independent host verification34PASS, standard1161PASS/6SKIP, analyzer0. See QA011_INDEPENDENT_VERIFICATION.md. Two queued confirmation callbacks could invoke deletion twice; the correction consumes dialog actions once and holds one flow through completion, protecting navigation after late responses and retaining failure retry. The historical capture named FIN-QA011-IOS-double-delete-black-screen actually shows usable History; it does not prove a black screen. Native rebuilt6120610 retests now scopedPASS on both platforms; see IOS_PRIORITY_EXECUTION.md and QA011_ANDROID_NATIVE_REVIEW.md.

## QA-012: Android app dock overlaps system navigation

Medium/P2; source FIXED, independently reviewed; native baseline6120609. UI-01/UI-02 Android FAIL: actual1080x2400 three-button navigation covers bottom tab labels on Home/History/Record/Analytics/Profile. Evidence: UI01/02-AND screenshot/XML sets; independently reviewed in EVIDENCE_RECONCILIATION_REVIEW.md. Root cause: the common dock reduces the complete bottom inset using an iOS home-indicator formula on Android. Minimal correction keeps Android dock above its full system inset. Reproducing widget test fails before correction; source review and rebuilt native verification continue. No data corruption is claimed.


## QA-007: short saved workouts described as no workouts

On6120607, register a disposable owner, save a short Running workout and open Analytics. Android0.06km/1session and iOS0km/1session both display “No workouts tracked yet”. FIN-AND94..97 and FIN-IOS95 establish the baseline. Root cause: the narrative tested total distance<0.1 rather than an empty workout list. The correction uses list emptiness and a session-only narrative when total distance is zero, avoiding a measured-zero claim when distance support is unavailable. Six EN/VI zero/short cases failed before the correction; two true-empty controls passed. All14 Analytics widget tests now pass. The rebuilt iOS native retest passed; Android still requires separately verified zero/short canonical saved cohorts, true-empty control, and EN/VI with Week/Month/Year proof.

## QA-008: native distance rejected after synchronous source controls

The realistic-clock native adapter→service→Record fixture offered valid packets and positive scale, but distance stayed0 while steps advanced. Record captured receipt before updating state; its synchronous listener advanced the ledger control time, then distance credit reused the earlier receipt and failed the strict causal ordering guard. A frozen fixture clock had hidden that interval. The correction samples distance admission time after state/source reconciliation and uses it consistently for native authority and ledger credit. Original observation time, interval ownership, capture bounds, late-packet rejection and selected native algorithms remain intact. FIN-qa008-native-clock-red.log and FIN-qa008-before-fix.json retain the reproduced failure. Positive pre/post-pause distances and real canonical readback now pass; see NATIVE_TIMING_CORRECTIONS.md. Native build verification remains pending.

## QA-009: resume stopwatch precedes active source epoch

Real-time exports independently exposed canonical rejection: Walking/Android5803ms active exceeded the paused-epoch bound5801ms; a Cycling denied-counter record exceeded its bound by1ms. This also affects records without native distance, establishing a separate lifecycle defect. FIN-qa009-canonical-before-fix.json and FIN-qa009-canonical-red.log retain the10PASS/3FAIL worker run. Resume started its active stopwatch before preparation and the synchronous active-epoch transition. The correction opens the active state/ledger epoch before stopping the pause clock and starting the active clock. It neither clamps metrics nor weakens worker validation. A clock-read latency control and the strict canonical epoch assertion reproduced the failure; the corrected12 exports pass all13 real canonical checks. Native rebuilt-artifact verification remains pending.

## QA-001: injected false native reports receive workout credit

Preconditions: selected NativeStepSensorAdapter→StepTrackingService→Record; synthetic170cm male profile; Walking120spm or Running168spm. Reproduce by injecting baseline then60seconds of native counter increases under assigned stationary ground truth, without GPS and with startup/warmed stationary GPS. Expected owner criterion: false motion must not inflate workout metrics. Actual: all12 stationary-labeled trials credit native steps/cadence. No-GPS distance: iOS Walking/Running90m each, Android Walking84.66m/Running176.511m. Established stationary GPS holds distance at zero but not steps. Startup transition residual is distinct from warmed behavior.

Evidence: evidence/native-motion-pipeline-final.json.gz;33-pass native pipeline log;17-pass real canonical computation log. Native events enter the actual selected adapter and service, then Record persistence and worker reconciliation. Native and Record fixture clocks have explicitly separate scopes. Duration/energy fields are unavailable in this matrix; their numeric placeholders are not measured zero false energy or moving time.

Root cause: the selected native counter is trusted as step authority. Historical Oak/StepMotionGate detector tests do not protect this path. Stationary and genuine-labeled counter streams can be identical; their labels alone cannot justify a rejection threshold. GPS no-displacement also cannot distinguish treadmill activity. Synthetic counter retention100% is not genuine gait retention or physical step-count accuracy. Hardware false-trigger frequency, physical false steps/min, genuine error/retention and physical recovery are NOT_TESTED.

Fix commit: none; no arbitrary threshold or algorithm reselection introduced. Retest: conditional-credit behavior reproduced; acceptance criterion FAIL. Regression: opt-in selected native pipeline characterization, frozen source/ledger tests and real worker comparison. No simulated evidence establishes actual iPhone/Android shake resistance. Release disposition: unaccepted high gap blocks the pre-field gate.

## QA-002: live metric values absent from accessibility tree

Preconditions: live/paused Walking on iOS6120601. Steps: start workout, inspect compact and expanded metrics, pause and inspect XCUI tree. Expected: metric labels expose values/units and secondary information. Actual baseline: screenshots contain values while native accessibility tree omits them. Evidence: REC-W06-active/REC-W07-paused; corrected QA002-03/04/05.

Root cause: rich metric child text was not exposed reliably as a value on the semantic container. Correction: explicit value/unit on distance, metric tiles and mini columns; average/moving/cadence notes remain in value, independent of spoken-hint preferences. Visual metrics and arithmetic unchanged. Fix commit:2f1d6282 (published and remote-verified; see PUBLICATION.md). Retest: compact, expanded and paused native iOS trees PASS;20 related widget tests PASS. Regression includes distance, time, energy, pace, moving time, average pace and cadence. Independent reviewer approved the correction; audible screen-reader traversal remains unexecuted.

## QA-003: denied Motion prevents GPS-only Cycling

Preconditions: GPS allowed, Motion denied on Android6120601. Steps: select Cycling, Start Cycling, decline motion sheet. Expected: GPS-only Cycling starts without pedestrian permission. Actual: ENABLE MOTION DATA and Motion Permission Needed block startup. Evidence: AND-BUG003-cycling-motion-blocked; AND-BUG003-denied-cycling-result.

Root cause: Record startup applied pedestrian motion preflight to all activity types. Correction: skip that preflight only for Cycling; GPS preflight and Walking/Running checks remain. Fix commit:2f1d6282 (published and remote-verified; see PUBLICATION.md). Red reproduction:4 pedestrian cases PASS and2 Cycling cases FAIL. Green:6 platform/activity cases PASS, then20 combined focused tests PASS. Independent reviewer approved source ownership and permission scope.

Native retest: Android6120603 starts, pauses/resumes, cancels finish and saves with ACTIVITY_RECOGNITION denied (QA003-AND03..06 and permission identity); iOS6120604 with TCC Motion revoked starts, pauses/resumes and saves0.22km simulated GPS (QA004-IOS03..06). Denied Walking still shows guidance on both6120604 runtimes (QA004-IOS07 and QA004-AND03). Android test used stationary emulator GPS; moving replay delivery is a separate environment investigation. Cycling sensor/distance algorithms unchanged.

Environment/dependency limitations are separate from defects:27 missing historical fixture/model/private-snapshot failures; external identity/email/AI/storage provisioning; physical sensors; distribution signing. They remain visible in regression and coverage reports.

## QA-004: interrupted workout cannot be recovered in field QA build

Severity High/P1. Android6120604; same shared code on iOS. Preconditions: active Walking with persisted checkpoint, field archive enabled, isolated authenticated user. Steps: force-stop; relaunch; select Recover & Save; repeat. Expected: finalize the partial checkpoint once without changing recorded metrics. Actual: “Workout could not be saved. Recovery data is retained.” reproduced twice; Isar retained UUID21edd30f-27d0-43a3-8db1-d95a3817d12e. Evidence: AND-LIFE01..06, QA004-before-fix-checkpoint, isar-android-recovery-results.json.

Root cause: checkpoint finalizer omits the terminal scientific_result_version marker while active. Recovery removed recording_checkpoint but did not add the client serialization version, so the mandatory pre-sync field archive rejected it. This marker is an unverified client serialization claim, not scientific acceptance. Correction: explicit user recovery adds version1 and recovered marker; every other session field and audit field is retained. No distance, duration, source policy or reconstruction invented.

Retest on6120605: actual Android original checkpoint and new iOS checkpoint both recovered successfully (QA004-FIX04/06). Original client archive metadata matches checkpoint metadata exactly except the three lifecycle markers;76 raw GPS rows retained; numeric readback delta2.26e-14m. Real signed canonical worker completed both recovered UUIDs; repeated dispatch is noop. Regression:2 actual Home callback tests verify complete field preservation and retained checkpoint on storage failure. Initial red1 PASS/3 FAIL across recovery/lifecycle; initial green4 PASS; expanded final106 PASS. Independent source/test review APPROVE. Fix commit:8175aeaa, published and remote-verified; see PUBLICATION.md.

## QA-005: delayed goal response writes after notifier disposal

Severity Medium/P2. Android6120601/04 cold relaunch logs, shared Dart code. Preconditions: goal fetch pending during provider invalidation at authenticated startup. Steps: relaunch; allow initialization/auth providers to replace the goal notifier before request resolves. Expected: disposed notifier ignores completion; no unhandled error. Actual: unhandled Bad state: Tried to use UserGoalNotifier after dispose; stack points to goal_providers.dart:85. Evidence: logs/qa005-native-exceptions.log and deterministic delayed-response red tests.

Root cause: asynchronous goal load success/error paths write state without checking lifecycle. Correction: guard late load/save/delete state writes with mounted while preserving mutation error propagation. Regression:6 controlled delayed success/error cases for refresh/save/delete; final106 related tests PASS; analyzer0; full standard1145 PASS/6 SKIP/0 FAIL. Native6120605 cold launches no longer show this exception in the observed log segment. Scope is the observed launches, not a universal lifecycle reliability claim. Independent review APPROVE. Fix commit:8175aeaa, published and remote-verified; see PUBLICATION.md.

## QA-006: Calendar icon has no action

Severity Low/P3, FIXED and retested. iOS/Android6120604/05 →6120606. Steps: open History; tap the top-right Calendar icon. Expected: an exposed action works or is absent. Actual: no change. Source: CalendarScreen constructs KineticHistoryTopBar without onCalendarTap; its default callback is empty. Actual History supports All/Week/Month/Year and sport filters; no day-picker route is implemented. Evidence: HIST-25-calendar-open and AND-CAL01-calendar plus source. Root cause confirmed; smallest correction is to omit the unavailable action, without inventing a calendar feature. Correction omits the control when no callback exists. Native6120606 History screenshots/trees on both platforms confirm absence, retained count/list and working sport filters. Red10 PASS/1 FAIL; green11 PASS; related21 PASS; full standard1147 PASS/6 SKIP; analyzer0. Independent scoped review APPROVE. Fix commit:6781d51b, published and remote-verified; see PUBLICATION.md.


## QA-010: keyboard opening detaches the time input client

Severity Medium/P2. Actual Android reminder/quiet-time sheets focus the hour but ignore keyboard entry. OS dumpsys confirms inputShown=false and no served input connection while native accessibility reports the field focused. KineticGlassBottomSheet switched its root from the glass container to Padding only when keyboard insets became positive, unmounting the editable subtree while owner-held FocusNodes survived. The correction always retains the Padding element, including zero insets; dimensions and respectViewInsets behavior remain the same.

The real-modal widget reproduction fails RED when the existing IME client disappears after an inset change. It types through tester.testTextInput without reopening the client, then confirms09:30. Targeted16PASS; standard1157PASS/6SKIP/0FAIL; analyzer0. Independent scoped review APPROVE. Native rebuilt6120609 retest remains pending. No tracking algorithm or policy changed.


## Rebuilt6120610 verification update

QA-010 native retest PASS on both platforms: actual keyboard hours/minutes entered08:45 then09:30; saved/reopened values match. Android live first-minute-digit3 confirms served InputConnectionAdaptor/softIME while the inset is present; second digit intentionally unfocuses. Original emulator soft-keyboard preference restored. iOS numeric keyboard screenshot and complete trees retained. No notification delivery claim.

QA-011 Android native repeated confirmation/cancel, delayed navigation,503queued failure and retry, exact local+remote target UUIDs, relaunch and unrelated fullrecord preservation PASS. See QA011_ANDROID_NATIVE_REVIEW.md. The real repository queues remote503 rather than throwing a Details error; local-store error/retry remains host-injected coverage only. iOS counterparts now scopedPASS: rapidcancel/repeatedconfirm,8s late navigation, real503queue, process restart and native scheduled retry. Exactly3fixtureUUIDs removed,142local exported14-field metrics/audit projections and152remote fullrow survivors unchanged; originaluser1 twelve rows/rawcounts unchanged. Complete localIsar serialization and native local-store thrown errors are not claimed. Independent evidence review scopedAPPROVE. QA is still IN PROGRESS and NOT READY.


## QA-013: Analytics chart uses upload weekday and wrong period footer

Medium/P2 OPEN. Linked cases STATS-02/STATS-04 iOS. On Debug6120610/source56656bb2, independently reviewed120 synthetic dated fixtures:20km started Sunday Dec6,40km Monday Nov30, all uploaded Dec6. Open AnalyticsThisWeek thenThisYear. Expected Week Mon40/Sun20 and footer identifying the selected period. Actual WeekSun60km/PeakSun100%;Year180km/80sessions still says7-DayTotal. Evidence REV-IOS-volume-dates-vs-created.json and REV-IOS-volume-analytics-initial/year screenshot+fulltree. Stored scalars stay unchanged. Original one-day PASS evidence retained in cases.json result_history. Source correction, independent review, rebuilt-native retest and affected regression remain pending; no measurement-algorithm change authorized by this defect.

## QA-014: OS large text overflows core screen content

Medium/P2 OPEN. Linked case UI-05 iOS. On6120610 set simctl content_size accessibility-extra-large, open Home, savedDetails andAnalytics. Expected essential values/labels remain usable without clipped/overlapping rendering. Actual Home weekly-goal heading shows OVERFLOWED BY89PIXELS;DetailsAvgSpeed shows OVERFLOWED BY14PIXELS and label/value collision;Analytics fixed badge and weekdays clip/wrap. Evidence REV-IOS-large-text-setting.json plus original Home/Details/Analytics screenshots/fulltrees. Independent visual review rejected the unpublished helper PASS; semantic labels alone are insufficient. OS preference subsequently read by the current executor as large. Responsive correction and native retest pending; do not disable OS scaling to call this fixed.


## iOS UI correction source checkpoint

QA-013 source ee58f130 (reviewed original69297c0e) uses localstartedAt weekday and EN/VI selected-period footer. QA-014 source46e5b36e + formatting6140ec60 preserves scaling while allowing Home/Details content and Analytics chart labels to grow/wrap/scroll. Independent reviewsAPPROVE;22Analytics/63related widget tests PASS, analyzer0. Integrated standard1188PASS/6SKIP/0FAIL and analyzer0; DebugSimulator6120612 built at source6140ec60/fingerprint77c28430. Installed runtime for completed QA011 remains6120610; UI-05/STATS-02/STATS-04 retainFAIL until rebuilt-native retest. No motion, measurement or storage algorithms changed.


## Owner-stop native retest reconciliation

Execution was stopped at the owner's earlier request, before the newly authorized QA resumption. QA013 STATS02/STATS04 andQA014UI05 iOS6120612 now scopedPASS after independent original-image/tree/oracle/artifact review. Week/Month use existing trailing7/30days:42sessions60.642km,Mon40/Sun20.642;Year82sessions180.642km,Mon40/Sun140.642. EN/VI footers verified. ActualXLHome/Details overflow markers removed;7coreviews, Adjust, vertical/horizontal chart scrolling and fullpeakvalue usable. Supporting-label/footer ellipses and wrappedhero remain disclosed; notfullWCAG certification. OS restoredlarge/English/Metric/Light. Correctedad-hoc Simulator executableSHA2560dd9ab603269086f3d67a638748afa3db6f4012c75cb7e1acebd678fa133339f. No physical/release acceptance. See OWNER_STOP_REVIEW.md for exact uncompleted scope.

## QA-015: fallback weekly distance changes physical goal on unit switch

Medium/P2. Native iOS6120612/source6140ec60, linked to unfinished SET-03: when there is no explicit saved distance goal, Home displays 60.6/50 km and121% weekly progress in Metric. Switching the same account to Imperial displays37.7/30 mi and126% progress; workouts and physical goal have not changed. Native screenshots and full accessibility trees are retained privately as `IOSW1-home-baseline` and `IOSW1-home-imperial`. The fallback is hardcoded separately to50km and30mi, although50km equals31.0685596mi. The correction derives the displayed target from one canonical50km distance with `WorkoutFormatters.kmToMi`, while preserving existing user-configured goals. A focused red test demonstrated expected31.0685596 versus actual30.0; after the correction,14 related Flutter widget tests PASS, full standard1189PASS/6SKIP/0FAIL and targeted Dart analyzer reports0 issues. Independent code review APPROVED the scoped correction, including98 explicit-goal screen test passes. Rebuilt **native iOS1.0.1(6120614)** executable SHA256 `ef0b43190328a82d4c38c899e5f983e0c3db4151a139bcea6e2522d8bf7df5e9` preserved original Isar SHA256 `7270b27ae8831777780a3dee26c310b01be87177a9dde791b071b2177a9b929b`. Full native Home trees independently reviewed: Metric `50 km /121%` → Imperial `31 mi /121%` → restored Metric `50 km /121%`, tree SHA256 `af4da4feaa505ceeda816e0c123210b4d58d630b3ca13eb2a55a7e15da78f13c` / `e9f6e5dde6ece5074ed459fb49c503596a300b3c367e18313de3be0664db83ba` / `4e7220d21cb3a2def3087ffd0aa2d39b4177f122b6c0d826cfa47fb74f675774`. This closes the **QA-015 fallback goal defect within native iOS Home scope**. Full SET-03 Live/Summary and independent Android new-build custom-goal regression remain separate; do not promote SET-03 merely from this Home retest.

## QA-016: Android Activity start button occluded by floating dock

High/P1. The Android6120611 native post-QA-012 retest proved the floating dock itself cleared the system three-button navigation across five tabs, yet essential `Start Running` remained partly under the floating dock. On emulator-5580, 1080×2400 pixels, density420dpi, OS navigation y=2274..2400, old CTA y=2027..2143 and dock y=2086..2239: **57px vertical overlap (about22dp)**. Original screenshot and full tree retained as `ANDW2-20261206-QA012-dark-record-crop.jpg` and paired captures. The outer Flutter `Scaffold` removes body bottom padding but preserves it for the sibling bottom navigation. The correction compensates the *missing* Android physical bottom inset only; red widget test reproduced button bottom816.29dp beyond dock top793.29dp, turning GREEN after correction with 25dp clearance; independent source review APPROVED (combined7/7 widgets, analyzer0). Rebuilt native **Android1.0.1(6120613)** APK SHA256 `5294a5d570a0ae572e21d13b6571bcda462fd704a1ea899927c6436e3e2645fb` provided six full Dark/EN and six Light/EN core screenshot/tree pairs, including Details. Both themes show CTA y=1901..2017, dock y=2086..2239, system-navigation begins y=2274: **69px CTA clearance and 35px system clearance**. A real native Start tap entered RUNNING preparation countdown, with no saved workout and the earlier unsaved Cycling checkpoint preserved. Android320dp also had positive58px clearance; font-scale1.4 checked separately. This closes **QA-016 and `UI-01`/`UI-02` on native Android three-button/default-scale scope**. Gesture-nav variant and complete accessibility remain untested; do not claim them from these screenshots.

## QA-017: Program Master awarded for ordinary GPS/lap sessions

Medium/P2 OPEN. Linked Android `PROF-06`, build6120613/source39cff1aa. The badge `Program Master` (`Chiến Binh Giáo Án`) promises **completion of a structured training program**. In `lib/features/profile/domain/services/achievement_evaluator.dart:61–63`, `hasAiSync` becomes true if *any* workout has ordinary `lapSplits` or positive `gpsAnalysis.validDistanceKm`. Lines382–398 use this flag directly for the `program_master` unlocked state. Ordinary outdoor GPS recording or split segments do **not** prove structured-plan enrollment/completion. The isolated QA owner has ten outdoor workouts, six with ordinary lap splits; the native badge list unlocks `Chiến Binh Giáo Án / Program Master` with no verified structured-program completion. Native evidence: `ANDW2-20261206-PROF06-6120613-native-badges-receipt.json` SHA256 `cafe1e21141c49c7a7d491c27c5f5f26c7588e4f925dc39c5ed9561e1cf43e0a`, 32/32 screenshots/full trees SHA-verified; visible earned badge in `...vi-all-scroll-2.png`. The UI correctly renders 18 distinct badges across All4/18, Milestones2/3, Streak0/4, Distance0/5 and Personal Records, but this domain-rule mismatch blocks complete `PROF-06` acceptance. An isolated code worker is auditing whether a persisted structured-program source exists and will implement a source-supported rule or keep the badge locked pending objective completion data, with red/green test evidence. No canonical PASS, user-data rewrite or artificial structured-program assertion is permitted until independently reviewed and verified in a rebuilt native app.
