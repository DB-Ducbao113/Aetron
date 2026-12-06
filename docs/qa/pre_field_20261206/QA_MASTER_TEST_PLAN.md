# Application QA master plan

Status: **RESUMED BY OWNER 2026-12-06; QA INCOMPLETE; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120606), base8175aeaa plus source fingerprintf71588f0. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Trusted TLS Debug build1.0.1(6120607) at5736aefa preserves403 runtime source hashes and the same fingerprint; backend transport changes to trusted TLS18867. Per-case build identities distinguish executions. Relocated QA environment verified;6120609 captures reconciled independently. Source56656bb2 rebuilt as6120610 on both platforms with data retained; per-case provenance in CONT-build-6120610-provenance.json. iOS6120612 source6140ec60 was independently verified for scoped STATS-02, STATS-04 and UI-05 native retests; see OWNER_STOP_REVIEW.md.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. See [resumption evidence](RESUMPTION_VERIFICATION.md) and [completion execution](COMPLETION_EXECUTION.md) for the executed scope. Current remaining-case ownership and shared-environment scheduling are in [QA resumption dispatch](QA_RESUMPTION_DISPATCH_20261206.md); no new result is credited by assigning a worker. Evidence working directory: `/Users/baobungbu/.gemini/antigravity-cli/brain/cb8bb1ef-7ce9-4066-b023-9f4c571d6100/scratch/qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

## Authorized scope and acceptance

Owner brief sections1–11 are the acceptance contract: actual implemented inventory; isolated mobile/backend environments; actual manual-style UI interaction; smoke/functional/integration/E2E/exploratory/negative/boundary/UI/regression/performance; unified tracking custody; complete defect/retest records; no unresolved blocking/critical defects or unaccepted high defects; eight reports with honest denominators; explicit simulator limits; gated physical builds; selected-native anti-shake checks. Latest owner instruction publishes only to research/adaptive-tracking and preserves ekf/main. Consolidation prerequisite is recorded at docs/research/consolidation/FINAL_VERIFICATION_REPORT.md and PUBLICATION.md.

## Environments, data and instrumentation

Clean detached checkout; dedicated iOS simulator; separate Docker PostgreSQL17.11/GoTrue2.197/PostgREST16.4 stack, 35 migrations and6 SQL suites, internal Docker network, loopback gateway, real Deno worker. Android35 arm64 AVD is booted; baseline Debug APK installed. Auth bypass, relaxed location and mock playback are false; GPS is injected at OS level. XCUI taps/keyboard/swipes produce action logs, trees and screenshots. Sensor replay is a separately labeled host layer. Native counter injection never establishes hardware shake accuracy. Credentials, service keys, raw app containers and build configs stay private.

## Strategy and states

Run backbone flows first, then abnormal boundaries and data custody, then related regression. Equivalence partitions: authenticated/anonymous/other owner; available/missing/malformed observations; online/offline/reconnected. Boundary values: implemented profile/auth limits, pause and capture edges, resets and stale/future events. State transitions: signed out→onboarding→Home; ready→active→paused→active→saved/discarded/interrupted→recovered; pending→synced→canonical. Inspect default, loading, empty, error and success separately. PASS/FAIL require evidence; BLOCKED identifies dependency; NOT_SUPPORTED identifies an environment capability limit; NOT_TESTED remains unexecuted. Suite assertion totals are never substituted for UI case coverage.

## Actual screen/source inventory

- `lib/features/activity/presentation/screens/activity_screen.dart`
- `lib/features/analytics/presentation/screens/analytics_screen.dart`
- `lib/features/auth/presentation/screens/auth_wrapper.dart`
- `lib/features/auth/presentation/screens/force_password_upgrade_screen.dart`
- `lib/features/auth/presentation/screens/forgot_password_screen.dart`
- `lib/features/auth/presentation/screens/login_screen.dart`
- `lib/features/auth/presentation/screens/register_screen.dart`
- `lib/features/auth/presentation/screens/startup_globe_gate.dart`
- `lib/features/history/presentation/screens/calendar_screen.dart`
- `lib/features/home/presentation/screens/home_screen.dart`
- `lib/features/legal/presentation/screens/privacy_policy_screen.dart`
- `lib/features/legal/presentation/screens/terms_of_service_screen.dart`
- `lib/features/onboarding/presentation/screens/welcome_screen.dart`
- `lib/features/profile/presentation/screens/achievements_screen.dart`
- `lib/features/profile/presentation/screens/athlete_setup_flow.dart`
- `lib/features/profile/presentation/screens/goal_screen.dart`
- `lib/features/profile/presentation/screens/profile_screen.dart`
- `lib/features/profile/presentation/screens/profile_setup_screen.dart`
- `lib/features/settings/presentation/screens/notification_settings_screen.dart`
- `lib/features/settings/presentation/screens/settings_screen.dart`
- `lib/features/shell/presentation/screens/main_shell.dart`
- `lib/features/workout/presentation/screens/details/workout_ai_insight_detail_screen.dart`
- `lib/features/workout/presentation/screens/details/workout_details_screen.dart`
- `lib/features/workout/presentation/screens/details/workout_route_full_map_screen.dart`
- `lib/features/workout/presentation/screens/record/record_providers.dart`
- `lib/features/workout/presentation/screens/record/record_screen.dart`
- `lib/features/workout/presentation/screens/record/workout_environment_controller.dart`
- `lib/features/workout/presentation/screens/record/workout_motion_accounting.dart`
- `lib/features/workout/presentation/screens/record/workout_recording_coordinator.dart`
- `lib/features/workout/presentation/screens/record/workout_sensor_bootstrapper.dart`
- `lib/features/workout/presentation/screens/record/workout_sensor_controller.dart`
- `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart`
- `lib/features/workout/presentation/screens/record/workout_session_lifecycle.dart`
- `lib/features/workout/presentation/screens/record/workout_session_starter.dart`
- `lib/features/workout/presentation/screens/record/workout_session_state.dart`
- `lib/features/workout/presentation/screens/running_programs_screen.dart`
- `lib/features/workout/presentation/screens/summary/workout_summary_screen.dart`

Navigation uses AuthWrapper and imperative Navigator routes, with MainShell indices Home/Activity/History/Analytics/Profile. Additional states include security/recovery/password sheets, goal editing, notification times/quiet hours, avatar picker, activity/program targets, live countdown/touch lock/stop sheet, recovery banner, saved telemetry/map/share and AI-insight errors. Platform dependencies: location and motion permissions, native CMPedometer/TYPE_STEP_COUNTER, sensors_plus, notifications/timezone, photo/camera, secure storage, Isar, wakelock, native Liquid Glass/Live Activities, external map tiles, Google identity, Supabase Auth/REST/storage/jobs/functions. External identity/email/AI success requires those services to be provisioned; an unavailable provider is not a pass.

Lab execution: **251/277 applicable environment-case pairs**; **247/251 passed/executed**; failures4; blocked1; unexecuted26. NOT_SUPPORTED1. Execution rate 90.61%; pass rate among executed 98.41%. Physical cases are reported separately. See EVIDENCE_RECONCILIATION_REVIEW.md for reviewed captures and non-promotions.
