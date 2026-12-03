# Aetron final system verification

**2026-12-03 · research branch `ekf` · release blocked.** The round verified real iOS simulator workflows in Walking, Running and Cycling, actual Isar stores, one hosted test-account workout and a disposable Supabase pipeline. The simulator baseline was `43f769a`. The Settings version correction is published as `7a9b83a`. The selected algorithm profiles remain Walking `ex-w-15552`, Running `ex-r-00108` and Cycling `ex-c-00162`. [Machine-readable results](SYSTEM_VERIFICATION_RESULTS.json) · [Evidence manifest](system_verification_evidence/manifest.json)

| Area | Evidence and outcome |
| --- | --- |
| Actual iOS Simulator | Ordinary login with the owner-supplied test account, complete four-screen onboarding and profile setup on a disposable account, Home, three recording modes, pause/resume/finish, confirmation cancellation, interrupted discard and recovery, Summary, History/details, Analytics, Profile and both themes observed. First-use native Location denial was observed. Permission acceptance was inconclusive in that dedicated automation attempt. [Functional report](SIMULATOR_FUNCTIONAL_TEST_REPORT.md) |
| Synthetic sensors and empirical replay | 53 targeted host checks passed. The fresh 1,398-session exposed replay reproduced missing-GNSS Walking false credit. The 1,752-session benchmark receipt was audited and reproduced at the scoring stage. The registered Cycling speed endpoint is now shown in the primary table. [Sensor and motion report](SIMULATOR_SENSOR_REPLAY_REPORT.md) · [Regression report](FINAL_REGRESSION_REPORT.md) |
| Isar and offline behavior | Three fixture terminal rows, actual GPS rows and pending queues verified, with separate interrupted checkpoint snapshots and relaunch checks. A separate disposable Supabase run verified successful application upload and canonical readback after first forcing 503 through recording and Finish. [Persistence verification](ISAR_PERSISTENCE_VERIFICATION.md) |
| Local Supabase | 153 Deno tests, 35 migrations, six SQL suites, six real stock HTTP custody paths and 12 PostgREST case/precision combinations passed. Real disposable GoTrue accounts and RLS were exercised. [Backend report](SUPABASE_E2E_VERIFICATION.md) |
| Hosted Supabase | Ordinary auth and one synthetic Cycling workout passed the account-scoped UUID and GPS checks. Canonical parity failed at 75 m hosted versus 90.562 m accepted in the local worker control. Exact deployed identity, isolated hosted archive custody and two-account hosted checks remain unverified. [Hosted readback](SUPABASE_E2E_VERIFICATION.md) |
| Independent scientific validation | FDA Walking, CiTIUS and MotionSense publisher metadata verified. Approved protected cohort remained empty, with zero payloads accessed and zero scores. [Independent evaluation](INDEPENDENT_EVALUATION_REPORT.md) |
| UX and MARS | AI-assisted assessment under the registered B02 rubric. Rating and actionable issues are linked to real simulator observations. [MARS-assisted evaluation](MARS_ASSISTED_EVALUATION_REPORT.md) |
| Final code regression | Analyzer 0 issues. Standard Flutter **1,004 passed, 6 skipped, 0 failed**. Full Flutter **1,030 passed, 25 skipped, 2 failed** on missing physical Isar files. Python **63 + 19 + 3 passed**. AV-05 passed after the test-tool correction and the rebuilt Settings version label passed on actual simulator UI. [Regression report](FINAL_REGRESSION_REPORT.md) |

## F01–F14 applied to software

For each scenario, the physical column applies to the original phone protocol. Software outcomes describe only the named observations.

| ID | Software checks and evidence | Physical |
| --- | --- | --- |
| F01 | **SIMULATOR PASS** for zero displayed meters in the initial static location window. **REPLAY PASS** for bracketed stationary Oak rejection and raw custody. | PHYSICAL DEVICE NOT TESTED |
| F02 | **FAIL** for exposed missing-GNSS Walking nuisance replays. **REPLAY PASS** for zero official Running nuisance steps. Native shake signal on simulator **BLOCKED**. | PHYSICAL DEVICE NOT TESTED |
| F03 | **REPLAY PASS** for slow-motion control and preservation after the stationary bracket. Simulator native counted steps **BLOCKED**. | PHYSICAL DEVICE NOT TESTED |
| F04 | **SIMULATOR PASS** for Walking live and saved distance, pace, route display and History. Known-length physical reference pending. | PHYSICAL DEVICE NOT TESTED |
| F05 | **REPLAY PASS** for supported cadence fixture and speed-change accounting. Native cadence measurement on simulator **BLOCKED**. | PHYSICAL DEVICE NOT TESTED |
| F06 | **SIMULATOR PASS** for manual pause freeze and resumed accumulation. **REPLAY PASS** for the controlled stop/resume contract. | PHYSICAL DEVICE NOT TESTED |
| F07 | **REPLAY PASS** for onset/recovery following bracketed stationarity. **FAIL** remains for the separate absent-GNSS nuisance cohort. | PHYSICAL DEVICE NOT TESTED |
| F08 | **SIMULATOR PASS** for Running route, time, pace, and saved outcome. Native Running detector truth pending. | PHYSICAL DEVICE NOT TESTED |
| F09 | **SIMULATOR PASS** for Cycling route, speed and zero step-derived distance. **FAIL** for hosted Cycling canonical parity on one synthetic case. | PHYSICAL DEVICE NOT TESTED |
| F10 | **REPLAY PASS** for the deterministic source transition and advisory-state UI controls. Actual iOS indoor/outdoor scan evidence **BLOCKED**. | PHYSICAL DEVICE NOT TESTED |
| F11 | **REPLAY PASS** for Running loss/recovery and fixture-native count boundary. Cycling injection also recovered from a simulator location gap. | PHYSICAL DEVICE NOT TESTED |
| F12 | **SIMULATOR PASS** for Walking and Cycling Home-button background/foreground with advanced elapsed/distance. Cycling in-app touch lock recorded continuously. Physical screen-lock coverage pending. | PHYSICAL DEVICE NOT TESTED |
| F13 | **SIMULATOR PASS** for local save/History/relaunch under an unavailable endpoint. **HOST INTEGRATION PASS** for real application upload after service restoration, 16 GPS rows, one deterministic job, and a matching canonical Isar readback. Radio reconnect and verified same-workout hosted convergence under a forced outage **BLOCKED**. | PHYSICAL DEVICE NOT TESTED |
| F14 | **SIMULATOR PASS** for 67-second Cycling run and same-UUID checkpoint recovery. Sustained phone battery and resource behavior pending. | PHYSICAL DEVICE NOT TESTED |

Sources for the matrix include the [simulator observations](SIMULATOR_FUNCTIONAL_TEST_REPORT.md), [sensor scenarios](SIMULATOR_SENSOR_REPLAY_REPORT.md), [storage checks](ISAR_PERSISTENCE_VERIFICATION.md) and [hosted comparison](SUPABASE_E2E_VERIFICATION.md). The [defect register](FINAL_DEFECT_REGISTER.md) records fixes, adverse evidence and open technical dispositions.

## Release and physical work

G08 remains failed on missing-GNSS Walking. The hosted worker contract discrepancy remains open, G06/Z3 requires custody and signed G04, and two physical Isar files and all 14 physical outcomes remain outstanding. The Settings-only candidate has a verified Debug simulator build and a signed arm64 Profile IPA at `~/Documents/Aetron-P8/853640c/system-verification/Aetron-System-Verification-Profile.ipa`. Xcode signed both app and Live Activity without provisioning changes. The IPA passed ZIP integrity and strict deep signature verification after extraction. The one registered device and the earlier profile expiration of **2026-12-04 23:22:40 UTC+07:00** limit installation. Physical install and field execution remain outstanding. [Signed Profile receipt](system_verification_evidence/field-profile-build.json) [Signed baseline receipt](p8_build_readiness_20261203.json) · [Physical protocol](P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md) · [Wheel and collection protocol](app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md) · [Release gates](PRODUCTION_RELEASE_VALIDATION.md)
