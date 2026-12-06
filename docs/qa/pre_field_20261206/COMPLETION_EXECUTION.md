# Continued native application execution

The owner requested continued execution through the remaining executable application cases. This is a progress checkpoint, not a completed QA gate. Work continues after publication. The dirty original checkout remains preserved; publication targets research/adaptive-tracking only.

## Registration, onboarding and password controls

Twenty-two previously unexecuted platform–case pairs passed on Debug6120606. Actual native registration created separate disposable iOS and Android owners through GoTrue, followed by the normal onboarding screens. Invalid/duplicate registration did not replace user1. Android traversed all four welcome pages, Back and Skip, required fields, valid athlete setup, empty Home/History/Analytics and the Security sheet. Both platforms rejected verified biometric inputs29kg/99cm/9years and301kg/251cm/121years;70kg/170cm/30years persisted. Android rejected weak/mismatched password updates, accepted a strong update and, after logout/process restart, rejected the old password and accepted the new password. Original user1 credentials and its12 workouts were preserved. These observations do not establish the still-pending A→B→A data-isolation case.

FIN-result-updates.json identifies all22 entries; screenshots and complete accessibility trees/XML establish the actual values and outcomes. Earlier iOS field-index/scroll-focus attempts and an Android incomplete username were harness input errors, not counted successes. Final inputs were verified before submission.

## Trusted TLS avatar fixture

The HTTP fixture blocker is resolved without changing application code or its HTTPS-only storage-path policy. A private CA is trusted only by the dedicated simulator/emulator. The host TLS gateway forwards to the same labeled isolated backend. Strict host TLS checks reject the untrusted CA and accept the trusted CA. The first leaf lacked an authority-key identifier and failed strict validation; its certificate extensions were corrected without weakening validation. An attempted Docker port-mapped proxy was unreachable from the host and was removed; it supplied no application evidence.

Debug1.0.1(6120607) was built and installed on both platforms with the TLS backend URL. All403 frozen runtime source hashes still match fingerprintf71588f07d061c80c9165e1387c231197592423a7b8b9a2091d64ada67abcb6f. Auth bypass, relaxed GPS and mock playback remain false; field benchmark remains true. Build commands exited0. FIN-tls-build-provenance.json records binary/bundle hashes; private defines, keys and original build logs are excluded. This is a Debug laboratory fixture, not a physical release build.

Both native pickers uploaded a synthetic JPEG. The application persisted its own relative owner/object path; authenticated sign and image fetch returned200 and JPEG256×256. Cold relaunch screenshots show the same avatar. PROF-09 changes from BLOCKED to PASS on both platforms. Android's first process termination occurred before the profile PATCH; that attempt did not establish persistence. A later settled upload, backend readback and cold relaunch did. No database avatar PATCH was performed by the test harness.

Android uses the scoped system photo picker; its screen explicitly limits access to selected photos. iOS full Photos authorization was used for the successful upload. Denied/limited permission cases remain separately unexecuted here. The Android CA was added ephemerally alongside preserved stock roots on this debuggable emulator; application TLS validation and platform security policies were not disabled. The installed Dart3.13.1 Android root path is documented in the [pinned SDK implementation](https://github.com/dart-lang/sdk/blob/3.13.1/runtime/bin/security_context_linux.cc).

## Checkpoint outcome and limits

This checkpoint adds24 PASS pairs, reaching159/273 executed:157 PASS,2 FAIL,1 BLOCKED,113 NOT_TESTED and1 NOT_SUPPORTED. All16 physical pairs remain unexecuted. The two failures still refer to the single open High QA-001; scientific/physical acceptance and production release remain blocked. The former HTTP-avatar blocker is historical evidence, superseded by the TLS results above.

No application or measurement source changed. The previous standard Flutter1147 PASS/6 SKIP/0 FAIL and disclosed external-data1130 PASS/25 SKIP/27 FAIL retain their original scope. Report regeneration, evidence integrity, secret screening and whitespace checks are run for this documentation/evidence checkpoint; the full suite is not represented as rerun.

The evidence audit also normalized391 legacy manifest byte-length fields to the actual stored file length, including previously omitted screenshot lengths and pre-compression sizes. Existing SHA256 identities were verified and preserved. All889 curated artifacts now pass stored-size/hash checks; gzip entries also pass their uncompressed hash checks.

## Native timing and application follow-up checkpoint

Work continued after publishedf04be50. A further35previously unexecuted pairs pass, bringing laboratory execution to196/275:192PASS/4FAIL/2BLOCKED/77NOT_TESTED/1NOT_SUPPORTED. The denominator increases by2because STATS-07 explicitly reproduces the newly discovered short-workout Analytics defect on both platforms. Its native baseline results remain FAIL until the rebuilt artifact is retested. Two failures still belong to QA-001. All16physical pairs remain unexecuted. QA is still in progress.

New coverage includes valid goal create/edit/delete and zero/out-of-range handling; shared profile metric/imperial persistence; guided training plan selection/timeline/Record targets; Running pause/background/GPS loss; Android live route; iOS save interruption/offline/raw retry/cache preservation; three measured Debug cold starts per platform; legacy password upgrade and recovery validation/outage on both platforms; iOS Google consent cancellation; denied camera/recovery and platform-specific photo authorization on both; Android notification shortcut; and native counter lifecycle/Cycling controls. FIN-result-updates-2/3/4/5.json and per-case receipts give the exact scope. Profile imperial attempts actually entered154.3lb/7ft7in, verified on reopening and converting to70.0kg/231.1cm, then restored70kg/170cm. They do not claim the initially intended5ft7in input.

Both disposable owners now have one real native Running save; original user1 still has12records. Backend total14records were completed by the real signed deterministic worker with repeat dispatch noop; all5client/server scalar fields match within1e-9. During503, the iOS save survived process termination, relaunch and actual Clear cache: all13local records/727GPS rows were exactly unchanged, with4of72new raw rows pending. Reconnection drained pending rows to0. Android's13local records/961GPS rows include56rows for its new Running save; reconnect drained pending rows to0. Original owners' data and password remain untouched. A→B→A UI isolation/deletion still awaits separate cases.

QA-007/008/009 were discovered and corrected test-first. See NATIVE_TIMING_CORRECTIONS.md and DEFECT_DETAILS.md. Final source checks:1156standardFlutterPASS/6SKIP/0FAIL, analyzer0, Analytics14PASS,12real-clock native controls with13real canonical checksPASS. Independent scoped review APPROVE; it also independently established unchanged baseline failures for all three strict historical WP14 variants. Those failures remain disclosed. The accepted native method family and all physical accuracy limitations remain unchanged; source fingerprints and impacted contract verification are recorded separately from prior scientific results.

Installed apps remain6120607 with the olderf71588f0fingerprint. The candidate changes two of403runtime source files; its full fingerprint is in FIN-qa009-source-manifest.json. Rebuilt6120608native smoke/retest is the next step. QA-007native results are not prematurely markedPASS. The strict historical WP14 overlays are not reported green.

Google cancellation on Android is BLOCKED by this AOSP image's missing Google Play Services: the real button reports a recoverable failure before opening a chooser. iOS cancellation used the actual native Google consent alert. iOS Photos denial and Limited(TCC3) produce Full Access guidance; native full upload was proven earlier on this same build, and Full(TCC2) was restored. Android uses a scoped picker, with successful selection/upload and cancellation; it does not request broad library grants. Native camera denial/permanent denial produced Settings guidance on both platforms.


## Continuing checkpoint: keyboard inset correction

Debug6120608 was installed on both dedicated runtimes and the SE3 simulator. QA-007 iOS EN/VI Week/Month/Year native retest passes. Android EN periods also show the existing short workout; VI retest remains pending. Additional native notification permission/master and navigation checks and explicit shared-backend raw idempotency/isolation checks are recorded in FIN-result-updates-6.json.

QA-010 blocks direct time entry on the installed baseline. Its minimal stable-wrapper correction passes targeted16, full standard1157 with6 declared skips and analyzer0; independent scoped review APPROVE. Native rebuild and retest are next, followed by all executable remaining lab cases. This checkpoint is not task completion or release acceptance.
