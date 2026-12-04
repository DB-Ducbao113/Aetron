# Field benchmark client and server custody

Use the field benchmark build for the owner’s measuring-wheel pilot. The primary measurement is the original finalized client distance in `client.json`. A worker result may be attached separately after synchronization to a disposable Supabase stack. The selected algorithm profiles and the registered physical protocol provide the comparison scope. [Physical protocol](CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md)

## Build and preflight

1. Create a private copy of [field-benchmark.example.json](../../../tooling/verification/p8/field-benchmark.example.json). Set `SUPABASE_URL` to the disposable stack's gateway and use its publishable/anon test key. Use a simulator loopback address for simulation. For iPhone, use a trusted HTTPS gateway on the isolated host’s private IPv4 address and test reachability with the actual device and OS policy. The runtime validates the origin before initializing Supabase. A public address, DNS name or API path fails this check. [Apple local networking and ATS](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsallowslocalnetworking)
2. Build from a clean source checkout. The field build requires the actual source pins and real sensor and authentication settings. All algorithm parameters inherit their existing selected defaults. Use the existing signing path and record the Profile IPA and both provisioning expirations for the physical device.

   ```sh
   field_ref="$(git rev-parse HEAD)"
   flutter build ios --profile --config-only --no-codesign --no-pub \
     --dart-define-from-file="$field_config" \
     --dart-define=GIT_COMMIT_SHA="$field_ref" \
     --dart-define=FLOWFIT_SOURCE_FINGERPRINT="$field_ref"
   ```

3. At the isolated gateway, sign in with the disposable account and verify that Record opens with the expected permissions and source revision. The field build has its own auth storage, SQLite queue/profile storage and `Documents/field-benchmark/default.isar`. The existing app bundle ID can use the existing registered-device development provisioning. Verify reachability, native permission behavior and app-container export on the intended phone before the pilot. Signing and simulator checks establish different conditions from physical installation.
4. Keep the same disposable account and build for offline acquisition and any later synchronization. During offline collection, watch for loss of the cached sign-in and preserve any missing or guest-origin trial with its actual status. A guest-to-account reassignment cannot satisfy the automatic owner join. Keep the exported device container private since it can contain coordinates, timestamps, and account and workout IDs.

## Freeze and export each workout

Finish through the ordinary Record and Summary workflow. The field Isar save writes the original v1 client research envelope to `Documents/field-benchmark/client-results/<workout UUID>.json` before the final local row becomes available for sync. Checkpoints and canonical readbacks are excluded. A newly finalized client record requires a valid v1 envelope before save can succeed. Identical save retries reuse the existing original. After a terminal row commits, a different result under the same UUID leaves the original intact and fails the write. If a process stops after the archive write and before the Isar commit, the checkpoint can be finalized again. A differing archived result with the same owner, workout and origin is moved to the `.orphaned` directory before the retry writes its archive. Keep those abandoned artifacts for audit, with the terminal row and its matching archive as the scoring input. The app may later show reconciled metrics in History.

Collect the closed app’s Isar file and the matching `client-results` file from the authorized app data container. Use Xcode Devices and Simulators or the P8 `devicectl device copy from` method with the revised field paths. Use one private folder per trial. Write the database copy as `default.isar` and the chosen client result file as `original-client.json`. If the device does not permit container export, record the trial’s archive as unavailable. The field benchmark results are private artifacts and do not belong in Git.

```sh
umask 077
AETRON_FIELD_PRIVATE_DIR="$trial" flutter test --no-pub \
  tooling/verification/p8/export_field_snapshot_test.dart -r expanded
```

The output `export/client.json` preserves the exact archived bytes and v1 client claim. `export/raw.json` identifies the same workout and owner and contains the original Isar GPS and step rows with capture timestamps, source, confidence where stored, sync flags and input hashes. Raw rows describe what the app stored. Nonfinite GPS values use the strings `NaN`, `Infinity` or `-Infinity` when Isar exposes them. Stored missing values remain null. The export reads a disposable copy of Isar and leaves both inputs unchanged.

## Add a separate canonical result

If an authorized disposable readback is available, use the same workout UUID and owner. Save one terminal `workout_sessions` object with `client_research_result_json`, `metrics_version`, `processing_status`, and the canonical columns/audit before calling the attachment tool. Use a scoped query on the disposable stack. Build a receipt from the execution evidence with `environment` set to `disposable_local`, the same `supabase_origin`, the applied `migration_version`, and the deployed worker entry point’s `worker_source_sha256`. Record the actual checkout, worker dependencies and migration hashes in the collection notes. The attachment command reads only the supplied private files.

```sh
python3 tooling/verification/p8/attach_field_canonical.py \
  "$trial/export" "$trial/terminal-row.json" "$trial/backend-receipt.json" \
  backend/supabase/functions/deterministic-finalize-worker/index.ts
```

The tool verifies the original and readback identity, v1 envelope equality, terminal status and local worker pin before writing `export/canonical.json` once. A discrepant canonical distance remains in this separate stream. Score the wheel reference against `client.json.client_research_result_json.distance_km`. Treat a missing client archive as missing primary output. An app screen, a post-sync cache distance or a worker distance cannot fill the primary value. Record canonical availability separately.

## Scope of verification

The field-mode Flutter test wrote an original **90.562254879 m** client result on real Isar and then refreshed the cache to a synthetic canonical **75 m**. It exercised identical retries, a preserved orphan sidecar followed by a valid finalize, rejection of a changed committed client, and export of an infinite raw altitude. The exporter kept the detached Isar input byte-identical. The Python attachment test preserved both input streams when writing the discrepant canonical distance, and rejected a different owner, incomplete metrics version, changed original claim and mismatched backend origin.

On an iPhone 17 Pro simulator with iOS 26.5, a cold field login contacted the authenticated loopback fixture and received HTTP 200. The rebuilt pinned candidate recorded one synthetic Cycling route using simulator location input and existing simulator permissions. Four writes to the loopback workout endpoint returned HTTP 503. Finish still showed a saved Summary, and the stopped app container exported **72.665411 m**, six GPS observations and zero step intervals. The archive and copied Isar hashes matched the export, and the simulator’s previous default Isar file existed separately. The simulator fixture did not exercise native physical Motion delivery, LAN/ATS or physical Profile installation. The synthetic canonical attachment and the disposable worker verification are separate evidence. [Sanitized field export receipt](../system_verification_evidence/field-benchmark-export.json)

The three field-mode Flutter checks, 27 default-mode ownership/scientific/retry tests and four P8 Python checks passed. Static analysis reported zero issues on the changed field scope. The field build’s phone availability, physical wheel trials and hosted isolated Supabase remain separate gates.

## Isolated Profile handoff, 4 December 2026

The arm64 Profile IPA built from `e8eb18d469ffb484a0cfee693d06d176070f05cb` passed ZIP integrity and strict recursive signature verification after extraction. The app and Live Activity extension provisioning cover one common registered device. The earlier expiry is **4 December 2026 at 23:22:40 ICT**. The private build directory contains the IPA, local gateway and CA certificate, and a disposable account. A TLS-verified host probe returned HTTP 200 for Auth health, password sign-in and owner-scoped PostgREST readback. The fresh field account had zero workout rows. The handset installation, LAN reachability and native sensor delivery still require the owner's device. [Sanitized signing and gateway receipt](../system_verification_evidence/isolated-field-profile-20261204.json)

The current exporter independently reprocessed the earlier synthetic simulator trial. The two copied inputs and both published streams matched the previous export byte for byte. The latest runtime also passed the three compile-time field checks and four canonical attachment tests. The original, raw and canonical uses remain governed by their respective capture and attachment records.
