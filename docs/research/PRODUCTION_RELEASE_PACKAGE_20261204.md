# Aetron production release preparation

**4 December 2026 · Release BLOCKED.** This packet covers a mobile release of the selected application and Supabase backend. Web and desktop packaging changes need an explicit disposition before integration. The [deployment runbook](PRODUCTION_DEPLOYMENT_RUNBOOK.md) contains signing, backup, migration, worker deployment, smoke and rollback commands. Production access during preparation was limited to read-only Auth health/settings and management metadata. No merge into `main`, store submission, or production mutation occurred.

| Identity | Pin |
| --- | --- |
| Production branch source | `48a2738f82010c608e07fe0eb579d5a50b8fd002` |
| Common ancestor | `c715b66c29b5f88b19aa150b8992b9e7910eb594` |
| Initial `origin/ekf` audit | `629205d0c52375e3999c3521b4b2c2e77f49dc8c` |
| Release configuration fix | `5a36a9d45720f100069da0bf593b407c644c407c` |
| Verified preparation source and unsigned archive | `ac2c207052165306c151a4a62470d2b62b3eb7c7` |
| Selected local backend receipt | `ce54e9b31d12f3632b8d580108598a4ba907fd6c`. Its `backend/supabase` tree matches the verified preparation source. |
| Deployed backend | Deterministic worker v15 and route worker v13. PostgreSQL 17.6 has 34 applied versions through `202611200005`. |

## Complete branch comparison

The two audited tips contain 4 `main`-only and 402 candidate-only commits. The tip-to-tip comparison has 1,013 changed paths (833 added, 106 modified, 74 deleted), 766,808 inserted lines and 5,387 removed lines. The branch inventory covers documentation, fixtures, tooling, runtime, platform projects, assets, backend and CI. The commands below regenerate the complete file and commit inventories. Scope review focused on the files that can affect production behavior, persisted data or packaging.

```bash
base=48a2738f82010c608e07fe0eb579d5a50b8fd002
candidate=ac2c207052165306c151a4a62470d2b62b3eb7c7
git rev-list --left-right --count "$base...$candidate"
git log --left-right --oneline "$base...$candidate"
git diff --name-status --find-renames "$base" "$candidate"
git diff --stat "$base" "$candidate"
git diff --check "$base" "$candidate"
git merge-tree --write-tree --messages "$base" "$candidate"
```

The simulated merge returned exit 1 and listed 11 conflicts. The paths are `compendium_met.ts`, `oxford_step_detector.dart`, `xu_running_step_detector.dart`, `iod_sensor_acquisition_service.dart`, `iod_sensor_snapshot.dart`, `iod_ground_truth_sheet.dart`, `user_profile.dart`, `step_motion_gate.dart`, `record_screen.dart`, `iod_ui_and_lifecycle_test.dart` and `workout_data_consistency_test.dart`. Resolve in a release integration checkout and reverify the resolved tree. Review the four `main`-only commits individually: `48a2738` (main-only workflows), `1e0f8d0` (MET band and provenance changes), `5e50a43` (CAP-ALSTM test tagging and asset directory) and `1345c53` (IOD/MV-GLRT/CAP-ALSTM and overlay). Preserve the selected runtime configuration and production rate/energy behavior explicitly during that review. The branch-wide whitespace check reports 217 diagnostics, primarily evidence and documentation formatting. The two preparation commits passed their staged whitespace checks.

| Area | Impact and evidence |
| --- | --- |
| Record and Core Engine | Forest Oak Walking, bounded Running source authority, GPS and mode-specific estimator paths, captured-window Auto-Pause, terminal finalizer and route handling change. The frozen selections are Walking `ex-w-15552`, Running `ex-r-00108` and Cycling `ex-c-00162`. The preparation changes pin Release mode to the existing selected defaults. The previous 1,752-session parity evidence remains scoped to its recorded runtime. [Selection](ARCHITECTURE_FACTORIAL_FINAL_SUMMARY_20261203.md) · [Application parity](INTEGRATED_BENCHMARK_PARITY_20261204.md) |
| App and native UI | History, Details, Analytics and Settings now display source/availability and split metrics differently. iOS step bridge, permissions, Live Activity and liquid glass change. The project still carries the iOS Local Network purpose string and Flutter Bonjour entries in its plist. The archived Release AOT code lacks the isolated field storage/session markers and Oak capture marker checked below. App minimum iOS is 17.0 in the verified archive. Compare against the distributed build before changing OS eligibility. |
| Assets and dependencies | Main's tracked model directory remains. The candidate adds IOD weight assets, branding and `fftea` `1.5.0+1`. Flutter compiled the assets into the archive. Model/capture validation stays in the research gate evidence. |
| Web and desktop | The candidate removes all tracked web, macOS, Linux and Windows platform sources present on `main`, including the web headers, redirect and terms page. The configured web Auth callback origin returned 404 for `/app` and `/terms` in a read-only check. Confirm channel scope and resolve the callback/terms and project-file disposition independently of mobile signing. |
| CI and repository | The production deploy workflow remains main-only and manual. The candidate CI adjustment grants Deno access to read benchmark fixture inputs during unit tests. Tracked research and evidence dominate the diff. Establish the final integration pin before invoking the normal main-PR checks. |
| Backend | SQL adds a service-role-only observation sidecar and audit view. The worker reads the new view and validates v1 measurement coverage and archived client distance. The workout start, raw upload, workout end and route-worker entrypoints have no direct changes in the tip-to-tip diff. The shared security change names the existing calorie ceiling. Route HMM and D1 prototypes have no active entrypoint imports. |

## Configuration, RLS and worker evidence

- **Read-only production checks.** Auth health and public-key Auth settings returned HTTP 200. Email and Google were enabled in the settings response. All 10 configured function slugs were active with gateway `verify_jwt=false`, consistent with their handler-level user or dispatch authentication. Core workout/raw/queue tables report RLS enabled. The dispatcher exists and production Vault passed the dispatch-secret presence/length and target-URL checks. The audit view is absent, as expected on the 34-migration baseline.
- **Credential inventory.** The client legacy key encoded the approved project reference and `anon` role. Managed secret-name checks found the Supabase URL, anon and service-role names, the worker dispatch secret and `RESEND_API_KEY`. `AETRON_ENVIRONMENT` and `ROUTE_MATCH_PROVIDER` were absent, selecting the non-local Auth behavior and the default route stub. `GEMINI_API_KEY` and `OPENAI_API_KEY` were absent, selecting the documented rule fallback. `RESEND_FROM_EMAIL` was absent and source defaults to the Resend test sender, which restricts recipient delivery. Configure a verified sender and verify end-to-end recovery before release. [Resend test sender limits](https://resend.com/docs/knowledge-base/403-error-resend-dev-domain)
- **Migration safety.** `202612020001` adds the sidecar, trigger and view. The raw table and conflict key remain. Unauthorized writes roll back with their parent transaction. The local catalog returned 35 applied versions, RLS enabled on the sidecar, and view access for `service_role` with access denied to `anon` and `authenticated`. The migration has no rewrite or backfill of prior finalized workouts. Deploy it before the deterministic worker. The existing 34-migration worker can run on the expanded schema. Its valid Cycling contract rejection still applies if it processes a new `recorded_gps_distance` claim. [Disposable rollout](DISPOSABLE_SUPABASE_ROLLOUT.md) · [Hosted v15 scope](HOSTED_SUPABASE_TARGETED_CLOSURE.md)
- **Worker pins.** Selected deterministic entrypoint SHA-256 `e076fdf721b1cae885bcaa9484627b353843653a2e21844391ab6bf91a4d7f14`. Selected route entrypoint `cdb3be36a4a46cf25c43faf942bf633b3bcd5b980a87da35f39048da3a921fd4`. Migration `3427595ce9abcaafb7a0ece0e2e289c5793f98ef4a3c9d99462f6595712e40f0`. Deployed deterministic v15 entrypoint `0f5f1ad9388d4c63d2dce5846826225fa6044d28bcbdd42f96b43d71c92f0f7e` is from the prior managed bundle download. Re-download the whole bundle for rollback and check it against a private manifest. [Backend receipt](system_verification_evidence/disposable-rollout.json)
- **Scanner results.** OSV parsed 225 locked Dart packages and returned an empty result set. Trivy secret scanning flagged the existing JWT in tracked `run.sh`. Its claims identify the legacy anon client role and match the production project. No private role/key finding was reported by that scan. Full main-PR quality and security workflow evidence must be recorded on the resolved integration pin.

## Build and upgrade evidence

| Check | Result |
| --- | --- |
| Release configuration | The test failed on the initial pin when a relaxed-location override was injected. On `5a36a9d` the same command passed with every tested research override rejected, the three selected estimators preserved, and normal production persistence paths selected. Oak capture already uses a release guard. Debug and Profile retain field/research switches. |
| iOS arm64 Release | Flutter 3.47.1/Dart 3.13.1, Xcode 27.2, CocoaPods. The initial archive exposed a stale extension version. The rebuilt archive from `ac2c207` reports `1.0.1+2` for both `com.aetron.app` and `com.aetron.app.WorkoutLiveActivity`. No isolated-storage or Oak capture marker was present in the AOT binary. Isar was linked through CocoaPods. Flutter warned about future Swift Package Manager support and the installed CocoaPods version. |
| iOS distribution signing | **BLOCKED.** This Mac has an Apple Development identity. Apple Distribution signing and both distribution profiles could not be verified. The build is an unsigned archive with no exported IPA. The existing Profile IPA belongs to the field protocol. |
| Android packaging and signing | **BLOCKED for distribution.** The missing-key `:app:bundleRelease` dry run failed and produced no AAB. With `AETRON_ALLOW_DEBUG_SIGNING=true`, the staging task graph dry run succeeded. An owner-approved upload key, Play certificate fingerprint and signed AAB remain required. |
| Native Isar upgrade | **PASS for synthetic source-pin transfer.** Opened the same on-disk Isar file across `48a2738` and `5a36a9d`, with unchanged generated schemas and native Isar `3.1.0+1`. Retained three rows (confirmed, pending and another owner), expected metrics and JSON routes, an unsynced GPS row, an unsynced step interval and the pending session ID. The test performed no network requests. |
| SQLite and secure session continuity | **Source compatibility.** Both tips use `fitness_app.db` schema version 6 outside field mode. The production session retains `supabasePersistSessionKey`, Keychain/Keystore custody and legacy preferences migration. Scope includes the SQLite delete/retry queue, raw upload flags and the newest native cache encoding. The installed store build's keychain and SQLite upgrade still require end-to-end evidence. |
| Store-version upgrade | **BLOCKED.** Both source tips declare `1.0.1+2`; no verified distribution ledger ties the current public binary, signer, build number and channel to either source pin. Run an in-place upgrade from each currently distributed store build with existing test accounts, prior workouts, a local unsynced workout and queued delete/retry state. Verify cached auth after restart, account ownership, profile/avatar, History, confirmed routes, pending raw and deletion resumption with one terminal outcome. Repeat after terminate/relaunch and network recovery. The candidate's `polyline6:` cache is forward-readable by the candidate; the old reader only understands JSON. Treat client rollback as a forward repair. |

The local archive is `dist/production-readiness-20261204/ac2c207/Aetron-iOS-ac2c207-unsigned.xcarchive.zip`. SHA-256 `507bfb15b552e0cf23c3efff2246b3dc765f90c1479566ee59cc10f1a9ffe6b3`. The AOT executable SHA-256 is `d9fc0997d07f2a4374e25933234d853b79d2b338488d6629c926d8becf45145e`. The complete comparison inventory `main-to-candidate-files.tsv` is alongside the archive and can be regenerated with the commands above. Build outputs and client define files stay outside Git.

## Reproduction commands for completed checks

These commands operate on the pinned source or a disposable localhost stack. Use Flutter 3.47.1, Deno 2.9.7 and Supabase CLI 2.121.0. On `ac2c207` the standard Flutter check returned **1,010 passed, 6 skipped, 0 failed** and static analysis returned **0 issues**. The prior full research suite recorded two absent owner iPhone Isar snapshot failures. This checkpoint reused that external-fixture evidence. [Full suite evidence and exclusions](FINAL_REGRESSION_REPORT.md)

```bash
flutter pub get --offline
flutter analyze --no-pub
flutter test --no-pub --exclude-tags external-data --concurrency=2 --reporter expanded
flutter test --no-pub --reporter expanded \
  --dart-define=dart.vm.product=true --dart-define=AETRON_TEST_RELEASE_CONFIG=true \
  --dart-define=FLOWFIT_DEBUG_LOCATION=true --dart-define=FLOWFIT_DEBUG_MOCK_PLAYBACK=true \
  --dart-define=FLOWFIT_DEBUG_BYPASS_AUTH=true --dart-define=FLOWFIT_FIELD_BENCHMARK=true \
  --dart-define=FLOWFIT_GPS_FILTER_ALGO=fixedAlpha --dart-define=AETRON_OAK_CAPTURE=true \
  --dart-define=FLOWFIT_ENABLE_TRAJECTORY_PREPROCESSING=false \
  --dart-define=FLOWFIT_ENABLE_GNSS_CORRECTION=false \
  --dart-define=FLOWFIT_ENABLE_TRAJECTORY_RECONSTRUCTION=false \
  --dart-define=FLOWFIT_TRAJECTORY_RECONSTRUCTION_METHOD=linearChord \
  --dart-define=FLOWFIT_ENABLE_GPS_QUALITY_GATE=true \
  --dart-define=FLOWFIT_TRAJECTORY_PREPROCESSING_SHADOW=true \
  --dart-define=FLOWFIT_GNSS_CORRECTION_SHADOW=true \
  --dart-define=FLOWFIT_TRAJECTORY_RECONSTRUCTION_SHADOW=true \
  --dart-define=FLOWFIT_GPS_QUALITY_GATE_SHADOW=true test/production_build_config_test.dart
flutter build ipa --release --no-pub --no-codesign --dart-define-from-file="$CLIENT_DEFINES"
(cd android && env -u AETRON_ALLOW_DEBUG_SIGNING ./gradlew :app:bundleRelease --dry-run --offline)
(cd android && AETRON_ALLOW_DEBUG_SIGNING=true ./gradlew :app:bundleRelease --dry-run --offline)
```

From `backend/`, Deno lint and type-check passed for 27 source files and all ten function entrypoints respectively. Deno tests passed **153/153**. Disposable database lint passed, all **6/6 SQL suites** passed and the local HTTP harness passed all eight reported flows. This covers test-account Auth, workout and raw ownership, processing, signed dispatch and deterministic replay, recovery logic and the AI fallback. A local logical archive was written with `pg_dump -Fc -n public -n auth -n storage`. `pg_restore --list` and `pg_restore --file=/dev/null` read the archive including Auth users, workouts, raw rows, jobs and Storage object metadata. This exercised the local export reader. The production recovery-project restore remains open.

```bash
export SUPABASE_TELEMETRY_DISABLED=1
deno lint supabase/functions
for entry in supabase/functions/*/index.ts; do deno check --cached-only "$entry"; done
deno test --cached-only --allow-env --allow-read=../test/helpers/benchmark supabase/functions
python3 tests/prepare_http_qa.py .aetron-e2e-release
supabase db lint --local --workdir .aetron-e2e-release --fail-on error
for spec in supabase/tests/*.sql; do
  docker exec -i supabase_db_aetron-e2e-release psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres < "$spec" || exit
done
python3 tests/backend_http_e2e.py .aetron-e2e-release
supabase stop --workdir .aetron-e2e-release --no-backup
```

For Isar, use detached checkouts at `48a2738` and `5a36a9d`. After `flutter pub get --offline` in each, copy [the same probe](../../tooling/verification/release/isar_upgrade_probe.dart) into `test/isar_upgrade_probe_test.dart` in both. Use a new private synthetic directory for `AETRON_UPGRADE_DB`, and preserve that directory between the two runs.

```bash
export AETRON_UPGRADE_DB="$(mktemp -d)"
(cd "$BASELINE_CHECKOUT" && flutter test --no-pub --dart-define=AETRON_UPGRADE_PROBE=seed test/isar_upgrade_probe_test.dart)
(cd "$CANDIDATE_CHECKOUT" && flutter test --no-pub --dart-define=AETRON_UPGRADE_PROBE=verify test/isar_upgrade_probe_test.dart)
```

## Gate and blocker register

| Class | Status and release decision |
| --- | --- |
| Software and integration | **BLOCKED.** Resolve 11 conflicts while retaining the selected methods and reconciling `main`-only behavior. Confirm the web/desktop channel disposition, live callback/terms, verified recovery sender and production recovery flow. Regression and package sign-off must apply to the resolved source. |
| Hosted Supabase | **BLOCKED.** Managed read-only checks and disposable rehearsal passed within their scopes. The actual deployed v15 mismatch (75 m versus archived 90.562254879 m) remains visible. The authorized account's Free slots were occupied during the staging preflight. Need a distinct authorized hosted target and approved custody scope, migration/worker compatibility, retry, hosted Auth/RLS/canonical readback and verified restore evidence. [Hosted target closure](HOSTED_SUPABASE_TARGETED_CLOSURE.md) |
| G08 runtime integrity | **FAIL.** Missing-GNSS Walking credited steps in 77/290 seated and 78/290 standing nuisance cases. The worker withheld the 108 positive nuisance distances while retaining their step counts. The local exact-key future-observation fix has a scoped receipt, with hosted activation still pending. The targeted Auto-Pause correction and disposable passes do not change G08. [Defect register](FINAL_DEFECT_REGISTER.md) |
| Physical iPhone and upgrade | **NOT TESTED / BLOCKED.** Owner F01–F14, the agreed wheel trials and real iPhone Isar snapshots remain pending. Native sensor delivery, permissions, background/lock, low-amplitude gait, offline queue behavior and device upgrade need observations. Store artifact identity, production signing and rollout verification remain pending. [Owner protocol](P8_OWNER_FIELD_CHECKLIST_20261201.md) |
| Scientific independent validation | **G06/Z3 BLOCKED.** Public component results establish bounded findings only. Protected custody and required independent approval remain open. Running lacks independent distance/cadence truth in the cited traces. The Running capability decision and deferred research candidates retain their current statuses. [Independent validation](CLOSURE_INDEPENDENT_VALIDATION_20261203.md) · [Research ledger](RESEARCH_EXECUTION_STATUS.md) |
| Owner authorization | **PENDING.** Approve only after reviewing the verified integration pin, all mandatory gate evidence, signed store artifacts, staging acceptance and restore procedure. |
