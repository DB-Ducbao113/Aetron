# Resumed application QA — 6 December 2026

Owner request: read QA_CONTINUE.md and continue its “Bắt đầu lại” instructions. The clean detached QA worktree matched fetched origin/research/adaptive-tracking at2f429b07. The dirty original ekf checkout and other worktrees were preserved. Four labeled backend containers, loopback gateway, dedicated iOS simulator and Android emulator remained alive; only the UI driver, applications and synthetic GPS playback were restarted. No database reset or production access occurred.

## First resumed checkpoint

The installed isolated Debug build remains1.0.1(6120606), runtime fingerprint f71588f0. No application source, measurement behavior, permissions policy or selected algorithm changed. The snapshot test gains an optional AETRON_QA_ISAR_RAW_OUTPUT file listing raw rows by session, including sessions without a workout. Without that variable its original output remains unchanged. It opens copied databases only.

Eight previously unexecuted environment–case pairs now have native/runtime evidence: PROF-02 on both platforms; DATA-01 Android; REC-W02 on both platforms; LIFE-03 iOS; LIFE-02 on both platforms. Detailed results and evidence are in cases.json and the generated execution report.

- Profile: Android70→71kg and iOS70→72kg persisted after cold relaunch/reopening the edit form. Both were restored to70kg. No bounds, imperial conversion or complete localization PASS is inferred.
- Android real Isar:11 unique saved workouts,614 raw GPS rows; all11 records match backend distance/steps/duration/moving time/calories within1e-9. This is persistence/consistency evidence, not physical accuracy.
- Walking pause/interruption: iOS0.02KM/00:17 and Android0.00KM/00:08 stayed fixed through pause/background/return, followed by resume. Physical background reliability and native step accuracy remain unverified.
- Kill/discard: Android checkpoint7174860b-3885-4afc-809e-c2d345934628 held22 GPS rows; iOS checkpoint7cb96066-2a18-4fd6-b3cc-2b18de376510 held43. Cancel retained recovery. Confirmed discard removed each checkpoint and all its raw rows. Existing11 workouts and655 iOS/614 Android GPS rows remained; no raw-only session or target backend workout/GPS/step rows remained. Relaunch confirmed the banner absent. Captures immediately after a tap can show stale transitional banners; the settled relaunch and actual Isar readbacks establish the outcome.

Verification: avatar storage security tests3 PASS; snapshot helper analyzer0 issues; real snapshot reads PASS before/after interruption. The earlier standard Flutter1147 PASS/6 SKIP is retained as prior evidence; the full suite was not repeated for this instrumentation/documentation checkpoint. Earlier fixture-dependent failures and QA-001 remain unchanged.

## Avatar fixture disposition

PROF-09 remains BLOCKED. The locked storage_client2.6.0 createSignedUrl concatenates its configured storage base URL and the returned signed path. The isolated builds use HTTP loopback/emulator URLs, so successful upload/sign/fetch produces HTTP. UserProfileRemoteDataSource.avatarStoragePathFromValue deliberately accepts HTTPS URLs or validated relative tenant/object paths. The notifier currently hands the SDK URL to persistence. This combination explains the null reference in this fixture; it does not demonstrate a production HTTPS persistence failure.

No HTTP exception, trust bypass, fabricated stored path or manual database PATCH was introduced to make the UI test pass. A trusted TLS fixture and identifiable rebuilt QA binaries are needed for the HTTPS end-to-end path. Directly seeding a relative storage path would exercise a narrower readback contract and would not complete the picker/upload/persist/relaunch case.

QA remains IN PROGRESS and NOT READY. QA-001 lacks owner acceptance; critical application coverage, external-service provisioning, physical native sensor trials and distribution signing remain open. No physical release build, main/ekf integration or production deployment is authorized.
