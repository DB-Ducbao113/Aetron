# iOS priority QA execution — 6 December 2026

**IN PROGRESS / PRE-FIELD NOT READY.** The owner authorized execution of the continuation assignment with iOS first. QA is performed on the actual installed Debug simulator application; no physical claim, release, production write or Anti-Shake acceptance is made.

## Environment and custody

The original `ekf` checkout and the relocated QA worktree's uncommitted motion candidate are preserved. A clean execution/report checkout was created at `/private/tmp/aetron-ios-priority-20261206` from published `9eb8161b` on `origin/research/adaptive-tracking`. Publication of QA evidence stays on that branch; coordination receipts can be recorded on `ekf` without merging the QA implementation.

Actual Pro simulator UDID `EE14940A-27AF-432E-92BA-4B3A0DB5BF9C`, iOS26.5, Debug1.0.1(6120610), source56656bb2. Installed executable SHA256 `d31ff8e58e55188207444d3419acab290655631373ef4f4a1a4b2766193a121b` matches the preserved simulator artifact. Runtime source fingerprint `30fea284b8b86dc5eaf3d98220c52f45ef5fe3c0efc995deffc399c90b333f3f`. Original app databases were copied privately before mutation. The isolated QA backend label is checked before database operations; credentials, dumps and raw driver logs stay private. Motion candidate changes have not been installed.

## Independently reconciled existing native captures

These are newly reconciled results from the existing capture set, not claims that the current executor repeated their interactions. The reviewer inspected original images and full trees, rather than accepting helper PASS strings. Curated images, compressed full trees/receipts and original hashes are in `evidence/manifest.json`.

| Case | Result | Evidence and bounded conclusion |
|---|---|---|
| HIST-04/iOS | PASS | `REV-IOS-dated-all-sports-{all,week,month,year}` and `REV-IOS-dated-all-control-empty-month-cycling`:120 seeded fixtures; implemented rolling History periods show120/340km,40/60km,40/60km,80/180km; Month+Cycling empty. History uses rolling whole-day ranges, distinct from Analytics periods. |
| ONB-02/iOS | PASS | `REV-SE3-fresh-welcome-settled`, `REV-SE3-welcome-next-page2`, `REV-SE3-welcome-back-page1`, `REV-SE3-welcome-skip-setup-settled`:375×667 fresh simulator shows01→02→01→initial setup. |
| PERF-04/iOS | PASS, limited | `REV-IOS-volume-verified-all120-before-scroll`, `REV-IOS-volume-scroll-{4,8,12}`, Analytics captures and timing receipt:120 fixtures,12 actual swipes and usable chart/list navigation.19.8101s includes XCTest/IPC; it is not application/frame/physical performance. |
| STATS-02/iOS | FAIL, QA-013 | Date-controlled fixture Week total60km is correct but chart puts Mon40km+Sun20km on uploadSunday60km. Prior single-day PASS retained in `cases.json` result_history. |
| STATS-04/iOS | FAIL, QA-013 | Year180km/80sessions still labels the footer7-DayTotal. Prior single-day PASS retained. |
| UI-05/iOS | FAIL, QA-014 | Actual accessibility-extra-large screenshots contain Home89px and Details14px Flutter overflow markers and Analytics clipping. The unpublished helper PASS was rejected. The current executor separately read OS preference `large`, confirming restoration. |

`SET-03` remains partial/NOT_TESTED: saved Cycling conversion is correct but live/Summary evidence is missing. `HIST-05` remains partial/NOT_TESTED: three of seven owner records were opened. `UI-04` remains partial: small-screen live controls exist but full save/Summary/populated Details is absent. Opening the map-style sheet alone does not close `MAP-02`.

## Active execution and defects

QA-011/iOS is being executed against the installed6120610 with explicit disposable deletion-only fixtures and copied Isar/SQLite/full remote custody. These fixtures are synthetic UI/data-lifecycle test inputs, not sensor recordings. Completion requires rapid confirmation/cancel, late-navigation, real503 queue/retry, relaunch and survivor evidence before HIST-08 can PASS.

QA-013 and QA-014 are recorded immediately in `DEFECT_DETAILS.md`. Bounded fixes are being developed in a separate checkout with reproducing widget tests, independent review and subsequent rebuilt-native retests; source changes alone will not close the cases. QA-001 remains OPEN and physical16pairs NOT_TESTED.

## Checkpoint validation

Baseline227/277 becomes **231/277 executed;223 PASS,8 FAIL,2 BLOCKED,44 NOT_TESTED**. Four previously unexecuted pairs gained results:three PASS and one FAIL; two earlier single-day PASS results became FAIL after stronger dated-fixture coverage. iOS is110/126 executed:107 PASS,3 FAIL,16 NOT_TESTED. No new denominator or physical result was introduced.

The report generator completed exit0. All1,780 curated manifest entries passed path/SHA256 checks, including43 evidence entries curated for this checkpoint. The independent reviewer accepted the three scoped PASS results, confirmed the three FAIL results and rejected the incomplete/incorrect helper claims. No Flutter application suite was rerun for this evidence-only checkpoint. Code corrections and remaining native execution continue; this checkpoint does not conclude QA.


## QA-011 iOS native completion and source corrections

Fresh6120610 native execution and independent evidence review scopedAPPROVE: rapidCancel/staleConfirm/repeatedConfirm,8second gatewaydelay with Back→Profile preserved, real503queued deletion, process restart and native scheduled retry after networkrestoration. Three exact fixtureUUIDs removed; two deletioncontrols retained. Final142local exported records (14selected fields including metrics/audit/sync/rawcounts) equal surviving baseline exports;152complete remote rows equal surviving baseline fullrows. Originaluser1 twelve complete rows retain SHA256a251f74668a1965d54e00ceea1a7f0b598281d3ec0aaeebdb452116bd41c292e. RawGPS/step count dictionaries unchanged. Complete localIsarserialization and native local-store exception handling are not claimed.

Evidence: IOSP-qa011-{cancel,repeat,delay,offline,relaunch,final}-check.json; screenshot/fulltree sets, copiedIsar exports/SQLite tombstones and privately retained remote fullrows. Initial145local/155remote become142/152. Remote503 records one attempt1/PostgrestException deletiontombstone with30second backoff, survives relaunch, then drains automatically; no hostdispatch or manualrefresh is credited.

Harness failures are retained and excluded from productPASS: stalecompiled driver lackedrapid_tap; freshdriver recompiled. A375×667 input attempt used a helper fallback402×874 and failedkeyboardfocus; actualMainWindow parsing fixed and checked against both dimensions. Earlyglobal comparisons found an unrelated preexisting liveCycling writer onA7CBDD3D (historical helper usedFE4 screenshotconstant); both isolatedsmallapp databases were preserved, actualA7writer stopped withcheckpointretained and stablebaseline/retests repeated. No reset/clear/restore or routejob drain occurred.

Sourcecorrections6140ec60 contain reviewedQA013/QA014 only plus the previously publishedAndroiddock layout. StandardFlutter1188PASS/6SKIP/0FAIL exit0; analyzer0issues exit0; SimulatorDebug6120612 buildexit0 (CocoaPods/SPMversionwarnings retained privately). Both independent source reviewsAPPROVE (22Analytics/63relatedPASS). Rawlogs are curated in evidence/IOSP-*.log.gz; source/artifact hashes in IOSP-build-6120612-provenance.json.gz. UIcases stayFAIL until nativeverification.

Currentlab232/277 executed:224PASS,8FAIL,2BLOCKED,43NOT_TESTED; iOS111/126executed:108PASS/3FAIL/15NOT_TESTED. QA001OPEN; physical16NOT_TESTED.


### Fresh onboarding provenance correction

The earlier REV-SE3 images and trees lacked an explicit per-capture device binding; the historical helper usedFE4 while its daemon destination wasA7. Its visual evidence was therefore superseded rather than assumed. The executor created a new isolated375×667simulator28358169-E72C-4403-9DE4-6CB78C3DDB89, installed the preserved6120610 artifact (same executableSHA256d31ff8e5), trusted the localQA rootCA and used a newdisposableowner. Every IOSP-ONB capture passes that exactUDID to simctl, records matching375×667tree/750×1334PNG dimensions and the sameappPID. Native sequence01→02→01→Skip→loading→initialbiometriccalibration is now verified. Initial helper assertions ran during loading or expectedContinue rather than the implementedSaveprofile form; those attempts are retained and not product failures. No existing environment was reset.


## Owner requested stop

Execution stopped; no further tests authorized by this checkpoint. Reviewed native iOS corrections are now reconciled: final232/277executed,227PASS/5FAIL/2BLOCKED/43NOT_TESTED; iOS111PASS/15NOT_TESTED. See OWNER_STOP_REVIEW.md for preserved partial Walking/data work, correct Simulatorartifactidentity, untouchedworkerqueues, remaining15iOSpairs and actual stopped environment.
