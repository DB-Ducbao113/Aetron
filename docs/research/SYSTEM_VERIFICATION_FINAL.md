# Aetron final system verification

**2026-12-03 · research branch `ekf` · release blocked.** The targeted follow-up to `b41d6d1` verified the native iOS permission and workout presentation changes, reproduced the hosted worker drift, and prepared FDA Walking evaluator inputs. The selected algorithm profiles remain Walking `ex-w-15552`, Running `ex-r-00108` and Cycling `ex-c-00162`. [Machine-readable results](SYSTEM_VERIFICATION_RESULTS.json) · [Defect register](FINAL_DEFECT_REGISTER.md)

## Final targeted defect closure

| Area | Verified result and boundary |
| --- | --- |
| SV-09 Auto-Pause | Live pause now uses fresh, contiguous capture windows from Oak's existing activity screen. Step publication retains its prior schedule. Continuous and slow Walking showed no false pauses on immediate and batched delivery. A synthetic stop and restart paused at 10 s and resumed at 16 s in both delivery arms. A confirmed pause survives capture loss, and the first accepted GPS fix clears the step-fallback pause. All 17 existing replay cases had identical saved measurements. [Capture-time verification](AUTO_PAUSE_CAPTURE_TIME_CLOSURE.md) |
| SV-04 false steps | **G08 FAIL.** The exposed missing-GNSS evidence still contains 77/290 seated and 78/290 standing positive trials. Timing-only activity observations carry no step, time or distance authority. The previously rejected classifier experiments retain their documented restrictions. [Missing-GNSS evidence](WALKING_MOTION_TARGETED_CLOSURE_20261203.md) |
| SV-05 Supabase | **Disposable rollout and rollback passed.** PostgreSQL, Auth, PostgREST and the actual Deno handlers reproduced the v15 **75 m** fallback and retained **90.562254879 m** using the selected worker after migration. Two-account access, exact float8 readback, second-attempt completion and a signed replay no-op passed. Hosted verification remains blocked. [Rollout package and rollback procedure](DISPOSABLE_SUPABASE_ROLLOUT.md) |
| Field benchmark | The opt-in field mode uses a private local endpoint and isolated app storage. The original client result is archived during local finalization. Raw observations and canonical readback have separate exports joined by the workout and owner IDs. A real Isar control retained **90.562254879 m** after the cache changed to a synthetic canonical **75 m**. A fresh simulator run exported the original Cycling result and six pending GPS rows after the synthetic gateway returned HTTP 503 at Finish. Physical reachability and wheeled measurements remain outstanding. [Field configuration and exports](app_validation/FIELD_BENCHMARK_ISOLATED_CUSTODY.md) · [Simulator receipt](system_verification_evidence/field-benchmark-export.json) |
| Independent evaluation | Separate metadata source plans for the observation and evaluator roles reproduced byte for byte for 182 FDA acquisition groups. Metadata supports 362 of 374 offered aligned files. Nine groups lack the Sensors file. CiTIUS and MotionSense reservation checks were retained and 31 application-validation tests passed. Approved membership, protected payload access, empirical masks and scores remain at zero pending custody and G04. [Independent evaluation](INDEPENDENT_EVALUATION_REPORT.md#sealed-metadata-handoff) |

## Prior targeted verification

| Targeted area | Observed outcome |
| --- | --- |
| Hosted compatibility | Production deterministic worker v15 reproduced **75 m** and `unsupported_client_contract` with the preserved inputs. The selected worker preserved **90.562254879 m** using the archived pre-finalization metrics and retained GPS rows. Pinned the exact deployed worker files and the missing audit-view migration. Hosted correction, six custody cases and two-account retry/readback await isolated Supabase capacity. The authorized organization is Free and its two active slots are occupied. [Hosted closure](HOSTED_SUPABASE_TARGETED_CLOSURE.md) |
| Walking integrity | **G08 FAIL.** Replayed 1,398 exposed records with zero changed scored fields against the frozen control. The paired evidence supports retaining the selected runtime. Six focused timing/control tests passed, with false Auto-Pause/Resume captured on continuous batched delivery. [Walking closure](WALKING_MOTION_TARGETED_CLOSURE_20261203.md) |
| Native permissions and accessibility | Actual iOS 26.5 accepted both system prompts and reached live Cycling. A separate denied run displayed the iOS recovery path, opened Settings and returned to a fresh Start. Finish and Continue were each exposed as one button, and both actions worked. Audible VoiceOver and physical permissions remain unverified. [Simulator follow-up](SIMULATOR_TARGETED_CLOSURE_20261203.md) |
| Workout presentation | Cycling Summary and Details showed split speed in km/h. A fresh Summary showed the Verified explanation. Tests covered all three explanations and Cycling imperial units, plus unavailable legacy split rate. [Simulator follow-up](SIMULATOR_TARGETED_CLOSURE_20261203.md) |
| Independent evaluation | FDA public metadata identified all six raw source file versions for 182 of 191 offered acquisition groups, covering 362 of 374 aligned offerings. Nine groups lack the walkway sensor support file. The 26 evaluator checks include seven synthetic reference-mask cases. Empirical membership still needs custody and signed G04. Protected payloads, masks and scores remain at zero. [Independent evaluation](INDEPENDENT_EVALUATION_REPORT.md) |
| Integrated regression and signing | Analyzer **0 issues**, Flutter **68/68**, independent widget review **2/2**, deployed-contract Deno checks **4/4**, and native permission XCTest **1/1**. Signed field IPA from published runtime `4adfec1`, verified after extraction. [Simulator receipt](system_verification_evidence/targeted-simulator.json) · [Field Profile receipt](system_verification_evidence/targeted-field-profile.json) |

## Baseline verification at `b41d6d1`

The broader campaign used `43f769a` as its simulator baseline and published the Settings version correction as `7a9b83a`. Its evidence is retained below. [Baseline evidence manifest](system_verification_evidence/manifest.json)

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

The earlier signed arm64 Profile IPA at `~/Documents/Aetron-P8/4adfec1/targeted-closure/Aetron-Targeted-Field-Profile.ipa` used the production client configuration for system verification. Its earlier profile expires **2026-12-04 23:22:40 ICT**. The measuring-wheel benchmark uses the new isolated field configuration and scores the separately archived client distance. Physical installation and reachability, two owner Isar files and all 14 physical outcomes remain outstanding. G08, hosted compatibility and G06/Z3 remain release gates. [Earlier signing receipt](system_verification_evidence/targeted-field-profile.json) · [Isolated field configuration](app_validation/FIELD_BENCHMARK_ISOLATED_CUSTODY.md) · [Wheel and collection protocol](app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md) · [Release gates](PRODUCTION_RELEASE_VALIDATION.md)
