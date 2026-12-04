# P6 independent integration commands

The runtime is `0991a8cbbc7175ea598e04c773e14585e4874247` in a clean detached worktree. Its supervising verdict is §5.19 at `cf651ffdeb4216d568c899cc586958823477673f`. Import existing independent fixture files from `ecfe95259283c1ce796ca60cd3f111c8d8b27767` byte-for-byte. The evidence branch stores two additional test-only fixtures. Do not use that branch as the runtime checkout.

| Test-only input | SHA-256 | Frozen expectation |
|---|---|---|
| `raw_gps_ack_instant_seam_test.dart` | `65e9ab6af8731b64087a7baa7b7a56aadaba64ceed79d579096802762025d0ba` | Same tests, expected values and ordering as frozen S2. At the mock remote seam only, normalize keys to UTC epoch microseconds as `toJson`/PostgreSQL already do. Compare old `7185a35` and approved `0991a8c` separately. |
| `provenance_correction_test.ts` | `c6c059892182720a375acf03fbd2b833ad8773da921541a346ac0f2c76ce994f` | Four diagnostic assertions based on actual visible marker behavior and the frozen bridge. One prospective correction assertion requires both exact-key arrival orders to give the same conservative audit of two disjoint 2.22 m legs and exact 0.007 km saved. Two local model checks reuse repository worker on an audit-only projection and check preservation, stable identity retry, owner/workout isolation, distinct coordinates and missing raw rows. Model data are synthetic. |

The Deno fixture at `0c1855ae62f47283b84807985255b4c4f979ac6aeb660cde7f0406605be87b49` initially failed type-checking because precheck failure and complete output form a union. A precheck guard narrowed that union without changing the input or expectations before the substantive run.

The observed wire requests come from the actual Dart adapter. A test-only first-write conflict store stands at the database boundary, supported by earlier isolated real SQL evidence. The hypothetical companion records preserve separate observation identities and feed an audit-only projection to the actual worker. They provide no storage, RLS, network, retry-transaction, native clock, or current versioned-format verification.

## Commands

```sh
flutter pub get --offline
run="$(mktemp -d /tmp/aetron-p6-ad.XXXXXX)"
export P6_ISAR_NATIVE_LIB="$HOME/.pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib"
export AETRON_P6_TRANSPORT_TRACE="$run/pb-trace.json"
flutter test --no-pub --concurrency=1 --reporter expanded tooling/verification/p6/raw_gps_ack_test.dart
flutter test --no-pub --concurrency=1 --reporter expanded tooling/verification/p6_ad/raw_gps_ack_instant_seam_test.dart
flutter test --no-pub --concurrency=1 --reporter expanded tooling/verification/p6/terminal_energy_test.dart
deno test --cached-only tooling/verification/p6/worker_audit_test.ts
deno test --cached-only backend/supabase/functions/deterministic-finalize-worker/future_at_receipt_audit_test.ts backend/supabase/functions/deterministic-finalize-worker/equal_stamp_anchor_test.ts
flutter test --no-pub --concurrency=1 --reporter expanded tooling/verification/p6_transport/raw_upload_provenance_test.dart
deno test --cached-only --allow-env=AETRON_P6_TRANSPORT_TRACE --allow-read="$AETRON_P6_TRANSPORT_TRACE" tooling/verification/p6_transport/worker_transport_provenance_test.ts
deno test --cached-only --allow-env=AETRON_P6_TRANSPORT_TRACE --allow-read="$AETRON_P6_TRANSPORT_TRACE" tooling/verification/p6_ad/provenance_correction_test.ts
AETRON_WP14_CONTRACT=true AETRON_WP14_STRICT=true AETRON_WP12_RECORD_OUTPUT="$run/wp14-strict.json" \
  flutter test --no-pub --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false test/wp12_record_causal_replay_test.dart
deno run --cached-only --allow-read tooling/benchmark/wp14_record_worker_replay.ts "$run/wp14-strict.json" docs/research/wp14_contract_fixture_20261201.json
```

For the baseline adapter comparison, copy only `raw_gps_ack_instant_seam_test.dart` into a separate detached `7185a35` worktree and use the same dedicated Flutter command. Keep the historical raw fixture result and the unchanged fixture result at `0991a8c` as independent evidence.
