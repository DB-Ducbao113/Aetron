# Final iOS field RC handoff — 2026-12-08

## Build and installation receipt

Starting RC `c749d9660ede5210424890bc751b4a789fdc7e22`. The Android APK from `170fb6a0c5c1c650c7ab043749f444518cbaa75b` remains valid: the pre-iOS diff contained only ten verification, test and documentation files. The subsequent iOS-only project/plist settings and platform-gated iOS auth callback do not change Android behavior. The scientific implementation, raw sync, eligibility, credit and backend sources are unchanged. No Android rebuild.

- iOS Profile source revision `cef10eba772eeb6f6fa83400c47562eca3ff83fe`; Git archive SHA-256 `a068829668f0fb5b30c100332e5a188f26fd7afa6ae9fffbb8ebb9ca4369912f`.
- Development-signed IPA `build/field-rc/aetron-field-rc-cef10eba-ios.ipa`, 19,381,860 bytes, SHA-256 `33ec328eda78f997385e9c61628910600da86f9e061c3980cfd1088e8d143fab`.
- Signed app `build/field-rc/ios-derived/Build/Products/Profile-iphoneos/Runner.app`; main executable SHA-256 `3bc05a40934df4bc4f17a37e3cb27b5f8a94c78411db91d9b1e1afcf620758e6`; App.framework executable SHA-256 `55c6e57e85b604e2fa8dc72e01ecaecb67f1d24cce3503bd7ca4eacb53da9d3a`.
- Bundle `com.aetron.app.fieldrc`, extension `com.aetron.app.fieldrc.WorkoutLiveActivity`, display name Aetron Field RC, version 1.0.1 build 2. Both signatures verified with codesign; both embedded development profiles contain the paired physical iPhone, and expire 2026-12-15. Xcode automatic provisioning succeeded. Flutter 3.47.1 / Xcode 27.2; CocoaPods installation succeeded with existing custom configuration warning.
- Build flags: `FLOWFIT_FIELD_BENCHMARK=true`, `FLOWFIT_DEBUG_LOCATION=false`, `FLOWFIT_DEBUG_MOCK_PLAYBACK=false`, `FLOWFIT_DEBUG_BYPASS_AUTH=false`, `AETRON_IOS_FIELD_IDENTITY=true`, exact revision and source fingerprint above, `GIT_BRANCH=integration/final-system-rc`, `SUPABASE_URL=http://192.168.1.185:57321`, local anonymous key only. `flutter build ios --profile --config-only --no-codesign --no-pub` with these defines, `pod install --deployment` in ios, then `xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Profile -destination id=DEVICE_ID -derivedDataPath build/field-rc/ios-derived -allowProvisioningUpdates AETRON_APP_BUNDLE_ID=com.aetron.app.fieldrc AETRON_APP_INFO_PLIST=Runner/FieldInfo.plist build`. Profile mode permits standalone launch and retains field mode. Do not substitute production identity. Backend URL is compiled in; rebuild if LAN IP changes.
- Field plist retains motion, precise location authorization strings and location/processing background modes, isolates callback scheme, allows local networking and field-only document sharing. Isar under `Documents/field-benchmark/`, separate SQLite name and auth session key. Original iOS settings remain default for normal builds. Use username/password, not production Google OAuth.
- `xcrun devicectl device install app --device DEVICE_ID build/field-rc/ios-derived/Build/Products/Profile-iphoneos/Runner.app` succeeded on the paired physical iPhone 15 Pro Max. Installed app inventory confirmed original `com.aetron.app` and field `com.aetron.app.fieldrc` coexist. No original data accessed, uninstalled or changed. Both launch attempts `xcrun devicectl device process launch --device DEVICE_ID com.aetron.app.fieldrc` failed CoreDeviceError 10002, FBSOpenApplicationErrorDomain 7, `Locked` (device was not or could not be unlocked). No startup, permission prompt, physical network or device auth/sync result claimed. Unlock iPhone and tap Aetron Field RC. If reinstall required, use only the field bundle above and a valid development profile. Do not use a production packaging script.
- Android `build/field-rc/aetron-field-rc-170fb6a0-arm64.apk` SHA-256 `e1ff72d220be7b469bf2fdf34abb8dfdf5283ecea2196ce3de718977c9c4d5a8` reverified.

## Isolated backend and test account

Existing local project `aetron-e2e-final-rc-20261208`, API 57321, database 57322, Docker/Supabase CLI 2.121.0. 40 migrations and unchanged worker sources from the verified RC. Existing automatic cron -> pg_net -> signed worker test completed 3 jobs; previous authenticated exact raw identity, revision, RLS and credit tests passed. `python3 backend/tests/start_field_workers.py --check-only` verified the existing local setup. The stack is running; use `supabase status --workdir backend/.aetron-e2e-final-rc-20261208` locally to check status, and `python3 backend/tests/start_field_workers.py` to serve the workers if they have stopped. Never use a linked production project. The existing local Vault configuration and dispatch secret are private; do not publish them. For a fresh local stack use the existing `backend/tests/prepare_http_qa.py` and port-prefix 573 instructions from the previous RC report; do not overwrite the current QA directory or reset its database. Keep the Mac and Docker running during sync; same trusted private Wi-Fi (no port forwarding), allow Local Network access on iPhone; verify Safari can open `http://192.168.1.185:57321/auth/v1/health` on that actual phone. Mac localhost and LAN health returned HTTP 200. Phone-level reachability is still unverified because locked. If IP changes, rebuild with its new private address. Do not expose this test stack to untrusted networks.

Synthetic local test account prepared: username `fieldrc_6ddf9b3646`. Password stored in ignored mode-0600 `backend/.aetron-e2e-final-rc-20261208/field-rc-test-account.json`; open locally for the password. Mac-originated password login via LAN API, authenticated user readback and owner-scoped empty workout list passed. It is not a production account. On unlocked phone sign in with that username/password; grant Local Network, Location (Precise, appropriate background authorization), Motion & Fitness as requested. Confirm a controlled short operator-recorded session can be saved and synced, stop/save, reconnect if necessary and refresh History/Details after worker completion. No device-originated auth, raw upload, acknowledgement, local cache refresh, or physical acceptance claimed. Do not feed fabricated sensor measurements into the physical test. Existing backend synthetic test is separate. Record actual activities, phone placement, start/end, pauses, wheel distance, manual steps and scene labels separately. Do not tune algorithms to final trials.

## Diagnostic extraction (private, field app only)

1. Keep the field app data intact. Stop/save and let sync settle. Use Xcode Devices and Simulators or the CLI below only for the field app's container. Take copies after stopping its process; don't read a live-changing Isar file, never copy the original production container. Use a new private directory outside Git, `umask 077`.

```sh
xcrun devicectl device copy from --device DEVICE_ID --domain-type appDataContainer --domain-identifier com.aetron.app.fieldrc --source Documents/field-benchmark/default.isar --destination "$TRIAL_DIR/default.isar"
xcrun devicectl device copy from --device DEVICE_ID --domain-type appDataContainer --domain-identifier com.aetron.app.fieldrc --source "Documents/field-benchmark/client-results/$WORKOUT_ID.json" --destination "$TRIAL_DIR/original-client.json"
```

The original client archive contains workout/owner ID, source revision/fingerprint, coverage and motion audit. Obtain the ID from the field app Details/history if exposed or the owner-scoped backend row; use only actual IDs. Create `selection.json` e.g. `{"R01":"WORKOUT_UUID"}` (R01 walking, R02 running, R03 cycling). On the Mac from this worktree:

```sh
AETRON_P8_PRIVATE_DIR="$TRIAL_DIR" flutter test --no-pub tooling/verification/p8/inspect_copied_isar_test.dart -r expanded
AETRON_FIELD_PRIVATE_DIR="$TRIAL_DIR" flutter test --no-pub tooling/verification/p8/export_field_snapshot_test.dart -r expanded
python3 backend/tests/export_field_rc_diagnostics.py --workout-id "$WORKOUT_ID" --owner-id "$OWNER_ID" --output "$TRIAL_DIR/remote.json"
```

The copied-Isar inspector opens only scratch copies and reports local recorded scalars, sync flag, raw count, unique GPS identities, observed step total/source counts, pending GPS/step rows, coverage and available cached authority/reasons/credit contract. The original-client export validates matching owner and workout and writes original client/raw separately. The owner/workout-scoped read-only remote exporter reports exact distinct (timestamp, latitude, longitude) identities, metadata completeness, step custody by source, coverage, source pins, job/processing status, eligibility/reason codes/revisions, original and recorded metrics, authorized credit bindings. Noneligible credit is zero; legacy is out of scope for the new field trial exporter. A wrong owner returns no file. For exact acknowledgement, use the existing authenticated `verify_raw_gps_identities` RPC with `p_workout_id` and up to 250 `p_identities` objects containing timestamp, latitude and longitude per call, using actual local raw identities and the same owner's token. Compare returned 1-based ordinals to the sent input. No token or coordinates in shared reports. Equal counts alone do not prove exact custody; compare local/remote and pending statuses and current revision. The existing `tooling/verification/app_validation/FIELD_TRIAL_WORKFLOW.md` describes full metadata CSV export and independently measured outdoor trial packaging. The local inspector synthetic test passed, source hash unchanged; remote exporter tested on the previous synthetic dispatcher session (13 raw rows/13 exact unique identities, finalized matching revision, Unverified, zero credit) and rejected wrong owner. These are synthetic/host tests, not phone evidence. Keep private GPS and all backups out of Git.

## Repository consolidation

Initial 13 local branches, 13 remote branches (excluding origin/HEAD), 15 worktrees, 7 stashes. Now 8 local branches, 13 remote branches, 6 worktrees, 7 stashes. Removed nine clean worktrees without force. Exact commit refs archived under `refs/archive/final-rc-20261208/consolidation/`; three worker branches and raw remediation were patch-equivalent/integrated, route branch's second commit differed in patch ID only because reviewed Details/Summary eligibility additions superseded it. All changed files compared. Four detached thesis worktrees were clean with no ignored files, and exact thesis/evidence tips archived. No active thesis checkout removed. Old route APK/reports and ignored Supabase link metadata preserved byte-for-byte in private ignored `build/field-rc/consolidation-archive-20261208/` (10 files; do not publish metadata). No unique data or original private GPS recovery archive removed. Retained primary research, dev worktree, thesis worktree, RC and two dirty workers (unique staged/unstaged changes). No new branch/worktree. Seven stashes individually inspected and retained; no force deletion or history rewrite.

### Removed worktrees
- `aetron-thesis-evidence-20261207` — `d1c7ea1ba14f7e50581bbd2b97fac6d5ea7e2d6b` at `refs/archive/final-rc-20261208/consolidation/worktrees/aetron-thesis-evidence-20261207`
- `aetron-thesis-frozen-20261207` — `3cbc33331e02c2c84625c2c75f2353250857e62f` at `refs/archive/final-rc-20261208/consolidation/worktrees/aetron-thesis-frozen-20261207`
- `aetron-thesis-pinned-evidence-20261207` — `6995939ec06e9c94e421622305ccdca07237733c` at `refs/archive/final-rc-20261208/consolidation/worktrees/aetron-thesis-pinned-evidence-20261207`
- `aetron-thesis-reference-20261207` — `8a22c0f75a9e3942f2ff40132816bae312803d37` at `refs/archive/final-rc-20261208/consolidation/worktrees/aetron-thesis-reference-20261207`
- `worker-6` — `89d0a6140a898b0a291396173d45ebfa1228c15a` at `refs/archive/final-rc-20261208/consolidation/worktrees/worker-6`
- `worker-8` — `de8eeea3ca651cd42b97ea5ea16328b77e7a4f7d` at `refs/archive/final-rc-20261208/consolidation/worktrees/worker-8`
- `worker-4` — `ecdfc44dc76de0a976c1781d15d884c6179ce1dc` at `refs/archive/final-rc-20261208/consolidation/worktrees/worker-4`
- `raw-gps-sync-remediation` — `1de8c07f610b2e85a6fd79d6369a029a78c0e799` at `refs/archive/final-rc-20261208/consolidation/worktrees/raw-gps-sync-remediation`
- `route-rendering-v2` — `fa1e4231d8ea9cdc491dd217d8a1ef25d1452ce9` at `refs/archive/final-rc-20261208/consolidation/worktrees/route-rendering-v2`

### Retired local branches

- `cos/worktrees/63e36d19b9a64381871b8c1fa29b4013/worker-6` — `89d0a6140a898b0a291396173d45ebfa1228c15a` at `refs/archive/final-rc-20261208/consolidation/branches/cos/worktrees/63e36d19b9a64381871b8c1fa29b4013/worker-6`
- `cos/worktrees/63e36d19b9a64381871b8c1fa29b4013/worker-8` — `de8eeea3ca651cd42b97ea5ea16328b77e7a4f7d` at `refs/archive/final-rc-20261208/consolidation/branches/cos/worktrees/63e36d19b9a64381871b8c1fa29b4013/worker-8`
- `cos/worktrees/6f07802637374a2ea815f0898af0fb9c/worker-4` — `ecdfc44dc76de0a976c1781d15d884c6179ce1dc` at `refs/archive/final-rc-20261208/consolidation/branches/cos/worktrees/6f07802637374a2ea815f0898af0fb9c/worker-4`
- `feat/raw-gps-sync-remediation` — `1de8c07f610b2e85a6fd79d6369a029a78c0e799` at `refs/archive/final-rc-20261208/consolidation/branches/feat/raw-gps-sync-remediation`
- `feat/route-rendering-v2` — `fa1e4231d8ea9cdc491dd217d8a1ef25d1452ce9` at `refs/archive/final-rc-20261208/consolidation/branches/feat/route-rendering-v2`

### Preserved stashes

- `stash@{0}` — 381 changed paths, `4acc63bb5c10fe69c6fd7d9c7cff4ee4211ad286` at `refs/archive/final-rc-20261208/stashes/0`. Unique or not proved redundant.
- `stash@{1}` — 1072 changed paths, `5f74c41409d259bddf005d9cbd6351c325ff2f6a` at `refs/archive/final-rc-20261208/stashes/1`. Unique or not proved redundant.
- `stash@{2}` — 33 changed paths, `81f4bdbbda1865da6b0e8a9014b5d50c9f2493f8` at `refs/archive/final-rc-20261208/stashes/2`. Unique or not proved redundant.
- `stash@{3}` — 1 changed paths, `7e362cbfc14719e1fc5c07a1c0ba76f6d39852f7` at `refs/archive/final-rc-20261208/stashes/3`. Unique or not proved redundant.
- `stash@{4}` — 73 changed paths, `08bb66e936e9886567e3bc850867458b0df054ed` at `refs/archive/final-rc-20261208/stashes/4`. Unique or not proved redundant.
- `stash@{5}` — 1 changed paths, `248cef85002d406f7c73b09b411185a0151c012d` at `refs/archive/final-rc-20261208/stashes/5`. Unique or not proved redundant.
- `stash@{6}` — 2 changed paths, `1889d8c0e3a819b590f125e931dcc8732dfeda2e` at `refs/archive/final-rc-20261208/stashes/6`. Unique or not proved redundant.

### Remaining local branches

- `cos/worktrees/cb213e4d610c4d138d0e1f12364453a2/worker-3`
- `dev`
- `integration/final-system-rc`
- `main`
- `report/thesis`
- `research/final-refinement`
- `wip/aetron-dev-20261207`
- `worker/eligibility-raw-gps-integration-20261207`

Research HEAD `370a4314` remains 25 ahead of origin; binary tracked and index diff checksums, 19 modified tracked files and all prior untracked file hashes match pre-cleanup. Archived commit refs and artifact checksums verified. Remote refs unchanged, release hold unchanged, main untouched. Flutter analyzer clean; prior 1458 passed/25 skipped/3 missing original iPhone database inputs not reclassified. Copied-Isar diagnostics test and scoped analyzer passed. No physical data invented or original backups inspected.

**Gate:** signed install GO; phone launch/connectivity and authenticated UI-to-worker smoke NOT VERIFIED (locked device), developer-operated collection may begin only after local sign-in/connectivity and saved/synced smoke confirmed; physical accuracy/acceptance NO-GO; production NO-GO. Production release hold remains active. This handoff and diagnostics commit does not change the pinned iOS or Android runtime builds.
