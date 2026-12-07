# Physical iPhone QA — isolated non-installing build receipt, 2026-12-07

**Result:** A separate, **unsigned iOS Simulator build succeeded** in isolated worktree `/aetron/.agent-qa-physical-build-20261207`, based on source `2bcf58b89099449e1b5764446811a4cb99917e19`. This is preparation only, **not** a signed iPhone device build, authenticated backend test, physical sensor trial or installation. The existing personal `com.aetron.app` app and its data were not accessed or modified.

## Source identity and safe display

The disposable worktree changes all nine Runner/RunnerTests/Live Activity Debug/Profile/Release `PRODUCT_BUNDLE_IDENTIFIER` entries to:

- Runner: `com.aetron.qa.physical`
- RunnerTests: `com.aetron.qa.physical.RunnerTests`
- Live Activity: `com.aetron.qa.physical.WorkoutLiveActivity`

It also changes app display name to **AETRON Physical QA**, extension display name to **AETRON QA Live**, and regenerates every AppIcon size as a visually distinct QA icon. It replaces personal OAuth callback schemes with the unregistered dedicated placeholder `com.aetron.qa.physical.auth`. Real Google/Supabase OAuth callbacks are **not yet configured for that new scheme**; they must not be claimed working. The internal Dart/Swift method-channel names remain untouched; those are protocol identifiers, not app bundle IDs.

`plutil -lint` succeeds for the edited Xcode project and Info.plists; `git diff --check` succeeds. The reproducible physical-candidate source fingerprint is SHA-256 `0f1230c4c9b6068154da9e494f7c47314c0344df1888759f2a5e5c47d6e735d9` computed from the binary git diff plus the candidate icon-generator source. The helper is deliberately confined to the disposable worktree and is excluded from the published selected runtime.

## Successful simulator compile and compiled flags

Executed `flutter pub get`, then `flutter build ios --simulator --no-codesign --debug --no-pub` with these actual Dart environment keys: `FLOWFIT_FIELD_BENCHMARK=true`, `GIT_COMMIT_SHA=2bcf58b89099449e1b5764446811a4cb99917e19`, `FLOWFIT_SOURCE_FINGERPRINT=0f1230c4c9b6068154da9e494f7c47314c0344df1888759f2a5e5c47d6e735d9`, `FLOWFIT_DEBUG_LOCATION=false`, `FLOWFIT_DEBUG_MOCK_PLAYBACK=false`, `FLOWFIT_DEBUG_BYPASS_AUTH=false`. The build also used an **unreachable QA-only placeholder** `SUPABASE_URL=http://10.255.255.254:54321` and `SUPABASE_ANON_KEY=UNCONFIGURED_QA_BUILD_ONLY`; these are purposefully not a validated connection or credentials. The first exploratory build used incorrect debug key names and was superseded; its flags do not satisfy the recording-build guard. The corrected build was **successfully compiled** and its generated `DART_DEFINES` decoded to verify the exact required keys and values.

The compiled simulator `Runner.app/Info.plist` shows `com.aetron.qa.physical`, **AETRON Physical QA** and only the separate `com.aetron.qa.physical.auth` callback scheme. The actual nested extension path is `Runner.app/PlugIns/WorkoutLiveActivityExtension.appex`, which has `com.aetron.qa.physical.WorkoutLiveActivity` and **AETRON QA Live**. Built executable SHA-256: Runner `e3d1ae630baa79915b841ca958f7fcad59c94151198b053ba43d56c97c1d4e78`; extension `77121f0136fb5278e9c275c384c01287182a94c23165898275cf72d7efff4c17`. The simulator build was intentionally `--no-codesign`; `codesign --verify --deep --strict` reports **unsigned**, expected for this target. A local signing identity is not proof of a distinct QA provisioning profile.

## Remaining off-device acceptance gates

Produce and examine a separate **iPhoneOS** compile artifact with reviewed QA-only LAN backend and disposable credentials (not the placeholder), safe TLS and dedicated callback setup. Verify Runner, tests and extension identifiers in every resolved build configuration, separate keychain/Isar storage, enabled pedometer/accelerometer/gyro timestamp capture and source fingerprint. Inspect physical-device signing, entitlements, Apple Developer App ID/profile access and extension provisioning without modifying the portal. Before a real physical pilot, capture paired native pedometer packets and IMU timestamp epochs, independent footfall/wheel references and observer transition markers as specified in `QA001_PERSISTENT_MOTION_FORMATIVE_PLAN_20261207.md`. Neither successful simulator compilation nor a physical formative pilot is summative field readiness.

**Explicitly not performed:** developer portal registration, automatic profile provisioning, IPA signing, physical iPhone install/launch, personal app replacement, personal Keychain/Health/data access, native sensor measurements, or an authenticated isolated backend test. The 16 physical-device Anti-Shake case statuses remain NOT_TESTED.
