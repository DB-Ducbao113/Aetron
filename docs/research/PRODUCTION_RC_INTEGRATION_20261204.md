# Aetron production release candidate integration

**4 December 2026 · Draft release candidate · Release blocked.** The runtime and artifacts are pinned to `5dd94c251ccb0d0ae776239f980250e49a78a407` on `release/production-rc`. The regression and CI pin is `0ac483c4c2ab4e37bb2e244e0556c56c2f83eac1`, with test fixture changes only after the integration commit. Its first parent is `origin/main` at `48a2738f82010c608e07fe0eb579d5a50b8fd002`. Its second parent is `origin/ekf` at `514005a2c732962bc6fb7afd82b3ea5242005996`. [Draft pull request #16](https://github.com/DB-Ducbao113/Aetron/pull/16) · [Test receipts](production_rc_integration_20261204.json) · [Deployment runbook](PRODUCTION_DEPLOYMENT_RUNBOOK.md)

## Conflict dispositions

| Conflict | Integrated resolution |
| --- | --- |
| `compendium_met.ts` and `user_profile.dart` | Kept the shared monotonic bands from `1e0f8d0` and the selected low-speed Running entry `12026` on both sides. Do not change the Dart table and worker table independently. |
| `oxford_step_detector.dart` | Kept the same scalar variance threshold and retained the exported gap used by component tests. Kept the wording that distinguishes scalar variance from the foot-mounted reference's three-axis statistic. |
| `xu_running_step_detector.dart` | Kept the selected noise-contrast behavior and the historical replay constructor. The main-only Xu MV gate substitutes a different step detector and would change the selected configuration. Kept the existing stationary regression expectations and failure record. |
| `iod_sensor_acquisition_service.dart` and `iod_sensor_snapshot.dart` | Retained main's available native sensor channels and the selected pressure capture/receipt timestamps, timestamp validation, out-of-order position guard, and idempotent teardown. |
| `iod_ground_truth_sheet.dart`, `record_screen.dart`, and `iod_ui_and_lifecycle_test.dart` | Kept the responsive production environment badge, terminal distance authority and metrics availability. Main's detailed observational IOD pill remains available in the opted-in field build. Release badge controls cannot open the ground-truth sheet. The lifecycle tests exercise the supported widget. |
| `step_motion_gate.dart` | Kept native and GPS evidence handling in the historical comparator. The main-only older gate lacks those inputs. |
| `workout_data_consistency_test.dart` | Combined the published fixture table with the monotonic sweep and the main calorie expectation. |

The auto-merge also appended a duplicate stationary tap fixture expecting zero steps from main's alternate Xu implementation. It failed on the selected runtime. The retained test uses the same input and preserves the observed Oxford, historical Xu and selected Xu counts. The separate missing-GNSS integrity gate remains FAIL.

The review covered all four main-only commits. Compatible IOD paths, CAP-ALSTM tags and the tracked model directory from `1345c53` and `5e50a43` are retained. The shared portion of the Compendium table and provenance corrections from `1e0f8d0` are retained. `48a2738`'s main-only deployment controls remain in force. Candidate CI also builds the restored Web distribution. macOS, Linux and Windows platform trees match `main` byte for byte.

## Web and recovery

The original Web tree lacked Vercel rewrites for `/app` and `/terms`. It also failed the JS release compiler on six Isar schema/index constants outside JavaScript's exact integer range. The tracked Vercel and Netlify mappings now serve the Flutter shell at `/app` and the standalone legal page at `/terms`, including trailing-slash variants. Password reset and linked Google identity use a fixed same-origin Web callback and retain the native callback scheme. Browser-only placeholder IDs allow compilation of the unused Web Isar schema. Native IDs are expressed from exact 32-bit parts and remain unchanged. If regenerating Isar bindings, retain this compatibility adjustment and run the Web build in CI.

A localhost preview read the Vercel mappings directly and served the clean Release JS bundle. Chrome obtained HTTP 200 and initialized Flutter at `/app`, retained the query, and served distinct legal HTML at `/terms`. Disposable GoTrue delivered a PKCE recovery email to local Mailpit. The browser exchanged the code and opened the password reset screen. The harness supplied the initiating browser's test-only PKCE verifier and used fresh synthetic identities. A separate generated recovery link also reached the reset UI through the installed Supabase client. The hosted Vercel target and Google provider callback still require the authorized environment and console allowlists. [Vercel rewrites](https://vercel.com/docs/project-configuration/vercel-json#rewrites) · [Supabase recovery and PKCE](https://supabase.com/docs/reference/javascript/auth-resetpasswordforemail)

Production linked-recovery source uses `RESEND_API_KEY` and `RESEND_FROM_EMAIL`. The read-only inventory found the former and no latter. The fallback is Resend's restricted test sender. Before hosted acceptance, the owner needs a verified sending domain with Resend DNS records confirmed, an authorized Send API key covering that domain, and `RESEND_FROM_EMAIL` set to the approved sender address on that domain. Verify receipt for a designated external mailbox. Supabase Auth password recovery additionally needs the hosted Auth SMTP sender/provider settings, correct Site URL and allowlisted `https://aetrongps.vercel.app/app` and native callback. Keep live provider keys in the existing secret manager. Local Mailpit does not establish hosted delivery. [Resend test sender limits](https://resend.com/docs/knowledge-base/403-error-resend-dev-domain)

## Verification on the integrated tree

| Area | Evidence |
| --- | --- |
| Selected configuration and parity | Walking `ex-w-15552`, Running `ex-r-00108`, Cycling `ex-c-00162`. Replayed the existing 1,752-record mixed application corpus without fitting or factorial search. All 1,044 Walking, 680 Running and 28 Cycling records matched the frozen application endpoints and worker results after excluding host save time. The mode-specific estimates were `accepted_gnss`, `aekf_4state`, and `cartesian_cv`. The pre-worker capture also differed in synthetic workout IDs and preprocessing host latency. Input and output digests and exact difference counts are in the receipt. |
| Flutter and Release guards | Analyze returned zero issues. Full Flutter returned **1,036 pass, 25 skip, 2 fail** with the previously registered fixture links. Both failing assertions require absent real iPhone exports. The standard subset passed with **1,010 pass, 6 skip, 0 fail**. The Release-constant override probe passed for mock/location/Auth bypass, field storage, ground-truth controls, shadow flags and the selected GPS algorithms. An exploratory widget-harness invocation with production VM constants failed. The dedicated constants probe and actual Web AOT build provide the Release evidence. |
| Backend and ownership | Deno lint and ten entrypoint checks passed, **153/153 Deno tests**, 35 local migrations, schema lint, **6/6 SQL suites**, and the local HTTP fixtures covering Auth, cross-account denial, raw upload and signed finalization passed. The deployed compatibility rehearsal remains applicable by byte identity of the full `backend/supabase` tree, including migration `202612020001` and both workers. [Baseline-to-selected worker rehearsal](DISPOSABLE_SUPABASE_ROLLOUT.md) |
| Native Isar and SQLite | Main seeded the native Isar file and the candidate reopened it. Prior workouts and routes, tenant separation, pending session, pending GPS and step input survived. The separate native SQLite probe reopened a version 6 profile and two owners' pending delete operations and verified the retained retry count. A derived version 5 fixture migrated to 6, preserved the profile and recreated a usable queue. Both used on-disk synthetic data. |
| Backup and restore | Dumped synthetic Auth and app data from one disposable GoTrue/PostgreSQL stack and restored into a second independently migrated local stack. Compared all selected public rows and matched counts. Auth and PostgREST verified two restored identities and cross-owner denial. The initial restore with the database `postgres` role was denied trigger-management privileges and rolled back. The explicitly isolated restore succeeded with the local `supabase_admin` role in one transaction. This rehearsal covers the app data tables and migration ledger. Authorized hosted restore, provider configuration and Storage object recovery still need separately scoped evidence. |
| Release packaging | iOS Release for `com.aetron.app` and Live Activity extension share `1.0.1+2`. Both were exported and verified with the available Apple Development identity, for one provisioned device through **4 December 23:22 ICT**. macOS Release compiled with an ad hoc signature. Android production intentionally failed closed because release key properties were absent. The explicit staging task graph passed. Web JS compiled. Linux and Windows source was preserved, with native build/installation checks outstanding. |
| Store signing and upgrade | Apple Distribution identity and production profiles for both iOS bundles, the Play upload key and approved fingerprint, and the distribution ledger for the installed app are unavailable in this environment. No signed App Store/Play artifact is claimed. A real in-place store upgrade still needs accounts, local history, and pending synchronization verification. |

## Reproduction and evidence boundaries

```bash
git show -s --format='%H %P' 5dd94c251ccb0d0ae776239f980250e49a78a407
git diff --exit-code 514005a2c732962bc6fb7afd82b3ea5242005996 \
  5dd94c251ccb0d0ae776239f980250e49a78a407 -- backend/supabase
flutter pub get --offline
flutter analyze --no-pub
flutter test --no-pub --exclude-tags external-data --concurrency=1 --reporter json
flutter test --no-pub --concurrency=1 --reporter json
flutter build web --release --no-pub --base-href / --dart-define-from-file="$LOCAL_CLIENT_DEFINES"
flutter build ipa --release --no-pub --no-codesign --dart-define-from-file="$PRODUCTION_CLIENT_DEFINES"
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$ARCHIVE" archive
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$EXPORT_DIR" \
  -exportOptionsPlist "$DEVELOPMENT_EXPORT_OPTIONS"
codesign --verify --deep --strict "$EXTRACTED_IPA/Payload/Runner.app"
```

The hosted CI integration run initially failed two Ubuntu Isar setup blocks because they used a macOS-only library lookup. The fix loads the matching bundled ABI for macOS ARM64/x64 and Linux x64. Supported runners fail if the required runtime cannot load. Both affected suites passed 16 focused tests locally after the fix. The retest completed successfully in all five hosted jobs, including the Ubuntu Flutter suite and Web release build, macOS Isar, Deno, Supabase migrations and RLS, and the dependency/security scan. [Original CI run](https://github.com/DB-Ducbao113/Aetron/actions/runs/47253450536) · [Retest on the fixture fix](https://github.com/DB-Ducbao113/Aetron/actions/runs/47254377958)

The recovery test used the disposable setups `aetron-e2e-rc` (loopback `56321`), `aetron-e2e-rc-restore` (loopback `57321`), preview port `3000`, and Mailpit on loopback `58324`. The direct backup command is below. `SOURCE_DB` and `RESTORE_DB` are the separately named local Docker containers. Never use this local superuser procedure to restore a live project.

```bash
docker exec "$SOURCE_DB" pg_dump -U postgres -Fc --data-only \
  -t auth.users -t auth.identities -t public.user_profiles -t public.workout_sessions \
  -t public.raw_gps_points -t public.raw_step_intervals -t public.workout_processing_jobs \
  -t public.workout_processing_logs -t public.raw_gps_future_observations \
  -d postgres > "$PRIVATE_BACKUP"
docker exec -i "$RESTORE_DB" pg_restore -U supabase_admin --data-only --no-owner \
  --disable-triggers --exit-on-error --single-transaction -d postgres < "$PRIVATE_BACKUP"
```

Use the [Isar probe](../../tooling/verification/release/isar_upgrade_probe.dart) and [SQLite probe](../../tooling/verification/release/sqlite_upgrade_probe.dart) in disposable checkouts. SQLite uses the test-only `sqflite_common_ffi:2.3.7+1` package. Seed on `48a2738` with `AETRON_SQLITE_PROBE=seed`, copy its file in a separate directory and use `sqlite3` to drop the pending-operation table and set `PRAGMA user_version=5` for the derived fixture. On `5dd94c2` verify the unmodified and derived files with `AETRON_SQLITE_PROBE=verify` and `verify-v5`. Supply each actual directory through `AETRON_SQLITE_DB` and run `flutter test --no-pub --dart-define=AETRON_SQLITE_PROBE=<phase> test/sqlite_upgrade_probe_test.dart`. Only the disposable checkouts add the FFI dependency.

The development-signed IPA is `dist/production-rc/5dd94c2/Aetron-5dd94c2-development-signed.ipa` in the shared workspace. The SHA-256 is `0a8b7ca6be24993160629d43076285ad6616974833deaaf9b018129fcd8252fa`. Raw inputs, matching synthetic backup data, logs and signing profiles stay local. The branch contains reproducible checks and aggregate receipts.

## Gate status

**G08 FAIL.** Missing-GNSS Walking nuisance observations remain unresolved. **G06/Z3 BLOCKED.** Independent protected custody and scientific acceptance remain open. **Hosted BLOCKED.** Managed deployment, signed worker canaries in hosted staging, account delivery, prior-store upgrade, and recovery-project approval remain outstanding. **P8 NOT TESTED.** The owner retains physical measurement, sensor behavior and the two physical Isar exports. Production release and merging `main` require mandatory gate evidence and explicit owner approval. [Current production gates](PRODUCTION_RELEASE_VALIDATION.md) · [Scientific limits](CLOSURE_INDEPENDENT_VALIDATION_20261203.md)
