# P8 local evidence collection

For the field benchmark’s separate original client, raw and disposable canonical exports, use the [field benchmark custody instructions](../../../docs/research/app_validation/FIELD_BENCHMARK_ISOLATED_CUSTODY.md).

For the one approved iPhone outing, use R01 Walking, R02 Running and R03 Cycling from the [functional protocol](../../../docs/research/P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md) and [supervisor §5.26](../../../docs/research/RESEARCH_EXECUTION_STATUS.md#526-scientific-supervisor-verdict--p7-closure-and-restricted-p8-authorization-2026-12-01). Choose the same installed build for all three. The tool records the operator's functional judgments and leaves all 14 scenarios **NOT TESTED** until observations are entered.

## 1. Create a private collection folder and identify the build

From the tooling checkout on the Mac:

```sh
umask 077
export PATH="$HOME/development/flutter/bin:$PATH"
P8_DIR="$HOME/Aetron-P8-private"
P8_TOOL=tooling/verification/p8/p8_evidence.py
python3 "$P8_TOOL" init "$P8_DIR"
python3 "$P8_TOOL" fingerprint "$P8_DIR" /absolute/path/to/Runner.app   --source-dir /absolute/path/to/clean-research-build-checkout
```

Use a new private directory outside Git and the actual clean build checkout. The source tree must match frozen runtime `6579d87` outside documentation. Use the exact signed bundle used for the install. Fingerprinting records bundle ID, version, build, full source commit/tree, source cleanliness and runtime equality. The bundle digest hashes a deterministic sorted inventory of file paths, contents and symlink targets. For an IPA the digest is the bytes SHA-256, with signature verification deferred to the actual installation evidence. Keep one private install receipt tying this digest to the installed build. Version equality alone is insufficient. An authorized operator may check Xcode's installed app information or run the following host CLI against their connected phone:

```sh
xcrun devicectl device info apps --device DEVICE_ID --bundle-id BUNDLE_ID   --json-output "$P8_DIR/installed-app.json"
```

Enter the build mode and effective non-secret defines in `evidence.json`. Use the recorded build invocation/defaults and installed evidence, never a flag guess. The expected flag set is `EXPECTED_DEFINES` in the tool, taken from the frozen runtime. JSON uses Boolean `true`/`false`. Also enter the actual `GIT_COMMIT_SHA` and `FLOWFIT_SOURCE_FINGERPRINT`; mark values that cannot be verified as null. Record device model/iOS, clock/time zone, placement, Location authorization and precision, Motion & Fitness, first-use prompt/channel/fallback when observed, and Running owner status. Use the ordinary permission prompts. An existing permission decision can leave first use **NOT TESTED**.

## 2. Keep logs and observations for normal Record actions

On the Mac, open Console, select the authorized attached iPhone under Devices, start streaming and filter to the process identified by the installed build, usually `Runner`. Existing Xcode device logs and ordinary screenshots are alternatives. Save relevant entries and screenshots in the private folder. Start monitoring before R01 without relaunching during an active workout. Record Start, manual Pause/Resume, Stop, Summary, History, local durability and authorized sync where available. Save separately labeled references, positive evidence and adverse evidence. Use normal workout actions and the fixed 14 scenarios only. Do not run the old automatic recording smoke diagnostic for this outing.

| Observation | Record the actual origin and timing |
|---|---|
| Operator action or reference | Scenario start/end, known-length reference method or F03 manual count, phone placement, operator wall clock and offset. |
| Fused GPS | Device capture timestamp and visible receipt/acceptance/recovery when available. Keep raw fix, admitted GPS edge and display route distinct. OS accuracy is a radius in metres. Do not infer capture clock or outage from line spacing. |
| Steps/cadence | Record the observed source, e.g. `forestOak`, `xuRunning`, `iosCoreMotion`, `pedometerPlugin` or unknown. Store measured publication timing separately from interval capture and receipt. Local raw rows are nonzero deltas, so their counts cannot establish effective sampling. |
| IOD and coverage | Record advisory IOD and metric source separately. Keep pressure age/capture and other unavailable inputs unknown. Use capture and publication/decision markers only if the actual build exposes them. |
| Clock domains | Wall/UTC times with an explicit zone. Monotonic time as integer milliseconds with its real epoch label. Do not subtract different domains or epochs without an evidenced mapping. Report device/host clock reversals and do not fill missing values. |

In the signed profile/release build, `kDebugMode`-only GPS acceptance lines and some provenance/status lines may be absent. Keep that measurement unavailable. Retain screenshots and timestamps for visible workflow behavior. Console receipt and rendering are not native sampling or algorithm decision times. Enter markers, for example `{"kind":"action","clock":"operator_wall","time":"2026-12-01T09:00:00+07:00","epoch":"R01-wall"}`. If nothing was exposed, omit the marker or use clock `unknown` and time `null`. Record measurement method and epoch for any supported latency/resource observation. Enter full elapsed/moving/paused/unknown distinctions when observed. Unvalidated Running fallback metrics remain diagnostic and cannot warrant physical accuracy PASS.

## 3. Inspect the authorized app-data export

After Stop/save, and once ongoing writes have settled, take an authorized snapshot through Xcode Devices and Simulators → app → Download Container, or use the native file-copy option on a development-signed app whose container is accessible. Copy only the app's `Documents/default.isar` to the private collection folder. Example using the installed Xcode's CLI:

```sh
xcrun devicectl device copy from --device DEVICE_ID --domain-type appDataContainer   --domain-identifier BUNDLE_ID --source Documents/default.isar   --destination "$P8_DIR/default.isar"
```

If Xcode reports the signed app's container unavailable, record the affected local checks **NOT TESTED**. There is no permission workaround in this workflow. If only a later snapshot is available, label its stage. Isar data can have refreshed from the server after synchronization, so the current local cache may differ from the original finalized client. Keep before/after exports and derived files distinguishable if already available.

Create `selection.json` in the private folder mapping only the collected aliases to the genuine local workout UUIDs, for example `{"R01":"<Walking workout UUID>"}`. After dependency setup for this tooling checkout:

```sh
AETRON_P8_PRIVATE_DIR="$P8_DIR" flutter test --no-pub   tooling/verification/p8/inspect_copied_isar_test.dart -r expanded
```

The macOS inspector uses the existing Isar schemas and native library from the installed package, like the historical snapshot inspector. Set `AETRON_P8_ISAR_LIBRARY` to the installed matching dylib if the package cache is in a different layout. The input is SHA-256 checked, copied to scratch and checked again after inspection. Isar opens only the scratch copy. The tool performs queries, removes scratch on completion and writes selected `R01-local.json` etc. It emits no workout UUID, user, coordinates or route JSON. It leaves existing outputs intact. A local ack or zero pending rows is separate from remote or canonical readback.

## 4. Compare and render

- Optional `R01-live.json` holds owner-transcribed observation scalars with provenance in the scenario entry. Use `distance_km`, `duration_sec`, `moving_time_sec`, `steps`, `avg_speed_kmh`, `calories_kcal`, optional `cadence_spm`, `pace_sec_per_km`, `gps_live_distance_m`, `step_distance_m`, and actual `coverage` if exposed. Empty/unknown fields can be omitted or null. Do not derive exact milliseconds from rounded display seconds.
- Optional `R01-remote.json` holds an already authorized, identity-checked readback for that same selected workout. It uses server field names and may include `processing_status`, `metrics_version`, `client_research_result_json`, and `route_match_metrics_json`. Record the backend alias and deployed worker/schema identity. Set the record's `worker_readback_evidence` to a registered artifact alias if it documents that identity and this workout's worker result; otherwise leave it null. A bare remote row can be compared without a worker claim. The script performs no network calls and supplies no credentials or backend commands.
- Optional `R01-custody.json` provides already verified aggregate `raw_gps_rows`, `raw_step_rows`, `local_only_gps_keys`, `remote_only_gps_keys`, `local_only_step_keys` and `remote_only_step_keys`. Record normalization and method in the evidence. Equal scalar values or equal row counts alone give no key or provenance equality. The existing [GPS key audit](../../../test/iphone_raw_sync_audit_test.dart) is optional for an already authorized private GPS-key export. Its timestamp/coordinate identity scope excludes exact-key contradictory provenance and step interval equality. Leave absent comparisons unavailable.
- Fill `evidence.json` with only observed facts. Set `environment` to `physical_iphone` only for a genuine observation. Register each private file as a simple alias mapped to a relative path. Reference those aliases in observed PASS/FAIL entries with a reason and in the install receipt field. Use `subchecks` for partial outcomes and explicit missing conditions. Record scenario setup/reference, actual versus expected observations, custody availability and any relevant defect/retest in the reason or subchecks. Leave absent observations **NOT TESTED**. The script checks required bookkeeping and does not independently authenticate operator judgments or the phone.
- Exact-ms evidence keeps manual pause, supported moving, confirmed stationary and unknown active separate. The tool shows numeric zero and metric availability separately, including `partial_estimate`. Gross estimated kcal remains distinct from physiological measurement. Weight provenance is summarized, while actual body weight stays private. No comparison is synthesized when either side is missing.

```sh
python3 "$P8_TOOL" compare "$P8_DIR" R01
python3 "$P8_TOOL" report "$P8_DIR" > "$P8_DIR/p8-report.md"
```

This report is **private** because operator notes and wall-clock markers can contain sensitive data. Only a reviewed, redacted summary belongs in a shared review. Replace identifiers with aliases and remove precise absolute time, routes, capture logs, screenshots and unresolved personal details. Share artifact aliases, hashes and scoped aggregates as authorized. One outing cannot clear Z3/G06, existing provenance and Xu failure, global G08 or release.

## Host verification

```sh
python3 -m unittest discover -s tooling/verification/p8 -p 'test_*.py' -v
flutter test --no-pub tooling/verification/p8/inspect_copied_isar_test.dart -r expanded
```

Run the Flutter verification with `AETRON_P8_PRIVATE_DIR` unset to exercise the disposable synthetic fixture. These checks cover the receipt/report flow, exact millisecond and availability handling, provenance boundaries and scratch inspection. They supply no physical observations.

Host preparation receipt on 2026-12-01 at the `60e6380` tooling base: Python **3/3**, Flutter copied-Isar synthetic **1/1**, and scoped `flutter analyze tooling/verification/p8` reported no issues. A fresh CLI `init` followed by `report` yielded **14 NOT TESTED**, matching the 8/3/3 scenario split. Apple CLI arguments were checked against the installed Xcode help. This preparation used synthetic input and performed no device, container transfer or hosted operation.
