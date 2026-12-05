> **Current corrected execution (v1.2.0):** the Unified Workout Engine uses the
> shared default temporal rules, source arbiter and exclusive ledger. Existing
> adapters recover actual ADVIO GPS quality/fix age from the already-held raw
> archives. Normalized one-second magnetic means become available only at the
> epoch end, not its beginning. Raw SHL magnetic vectors are aggregated causally.
> CIOD has no physical time and HAR-PMD lacks GPS quality, so unavailable joint
> evidence remains Uncertain. No missing sensor channel is fabricated.
>
> The registered `full-thesis-74b190e` baseline compiles the exact archived host
> bridge at checkpoint74b190e with its original domain services. Both baseline
> and correction use identical v1.2.0 source adapters, labels, eligibility,
> grouping and scorer. The older PRE proxy comparison stays sealed historical
> context. These are scoped exposed/development domain evaluations, not a full
> mobile OS replay or independent whole-application validation.
>
> Co-timed gains are observational diagnostics. Duplicate credit requires
> interval/credit-ID evidence; unknown initial distance custody stays unknown.
> The corrected bridge verifies exclusive intervals using the actual ledger.
> Field Evaluation remains the primary physical application assessment.

> **Superseded scope/planning — 2026-12-05:** [AETRON_FINAL_RESEARCH_REPORT.md](AETRON_FINAL_RESEARCH_REPORT.md) is the current authoritative record under the owner’s final DSRM/FEDS directive. The approved activity-specific methods are locked; justified development parameter refinement is authorized. Android and iOS Field Evaluation is primary and remains unperformed. Compatible supporting System Benchmark endpoints proceed independently; missing inputs/references are `NOT_SUPPORTED`. Publish research checkpoints to `research/adaptive-tracking`; preserve `ekf`/`main`. Earlier conflicting directions, selection searches, blanket tuning restrictions and holdout/readiness prerequisites below are historical. Original evidence is retained, not deleted.

> **Governing owner update, 2026-12-05:** [Final core execution policy](FINAL_CORE_IMPLEMENTATION_20261205.md) authorizes the nine verified dataset groups for scoped execution after configuration freeze. No superiority, complete coverage, public holdout or physical calibration prerequisite. Assess only FitRec raw and Nantes/ULISS, then stop screening. Unsupported metrics are `NOT_SUPPORTED`; unperformed physical trials are `NOT_TESTED`. Earlier conflicting blockers below are historical.

# AETRON System Benchmark v1.0

**Status:** implemented reusable host-based development diagnostics. **Not** a frozen Full Thesis acceptance evaluation. The independently observed mobile Field Evaluation is the primary assessment of the complete phone application.

## Architecture and scientific boundary

```text
SYSTEM_DATASET_PREPARATION.json + existing audited, ignored archives
    -> dataset registry + lazy source adapters
    -> label-free sensor events and explicit sensor availability
    -> Flutter/Dart replay of the actual Aetron domain tracking services
       [historical PRE source pin | current upgraded source revision]
    -> standardized per-event and terminal outputs
    -> independent Python ground-truth scorer
    -> immutable JSON/JSONL/CSV/Markdown/SVG artifacts
```

The production Dart source is imported, compiled, and executed by the Flutter test runtime. Python implements source adapters and scoring **only**; it does not implement Aetron's GNSS filter or classification algorithms. A deterministic capture-relative clock supplies real recorded time differences. The common observed-input and scorer contracts survive algorithm changes. Engine revisions are identified by Git SHA and configuration hash. Host replay bypasses iOS/Android hardware acquisition, OS permissions, lifecycle UI, persistence, and cloud sync; those are reserved for the physical Field Evaluation.

The replay currently exercises the genuine `WorkoutTrackingEngine.evaluateGpsUpdate`, `GpsSmoothingService.smoothAcceptedPoint`, and, where compatible, `RuleBasedEnvironmentClassifier.classify`. It is a **domain-service replay**, with explicit coverage and unsupported metrics, **not** a claim that the full mobile `WorkoutRecordingCoordinator` was exercised. The existing integrated `record_replay.dart.in` remains available for separate complete Record path integration tests. Native step-derived indoor distance and mixed-route source switching are unsupported until a data-compatible complete Record replay and independently measured references exist. The baseline entry `pre-thesis` identifies the defensible historical PRE revision `52b774a877fb0898836e82a51ec6a774a5af9246`. The historical audit supports its confidence-based fixed-alpha tracking path, but does **not** prove it exactly matches the original thesis submission source. Reports record `HISTORICAL_PRE_PROXY`. The `full-thesis` identifier points to the checked-out research revision and is **unfrozen**; formal evaluation is deferred.

## Entry point and examples

Execute from the Aetron repository root. All benchmark modules use the Python standard library plus the project's existing Flutter/Dart development toolchain.

```bash
python3 aetron-benchmark --help
python3 aetron-benchmark inventory
python3 aetron-benchmark validate --json
python3 aetron-benchmark run --engine pre-thesis
python3 aetron-benchmark run --engine full-thesis --module outdoor
python3 aetron-benchmark run --engine full-thesis --dataset caramaschi
python3 aetron-benchmark run --engine pre-thesis --dataset tu-wien-walking --limit 1
python3 aetron-benchmark run --engine full-thesis --field /path/to/independent_field_v1.json
python3 aetron-benchmark compare --baseline RUN_ID --candidate RUN_ID
python3 aetron-benchmark report --run RUN_ID
python3 -m unittest discover -s tooling/verification/integrated_benchmark/system_benchmark -p 'test_*.py' -v
```

Global options `--data-root`, `--results-root`, and `--checkout` precede subcommands. By default `--data-root` checks the current checkout, the Git common-directory checkout and the sibling data directory, choosing the store containing the most of the nine pinned source paths. This matters when an isolated worktree already has an ignored `tooling/data` containing only local metadata: mere directory existence must **not** shadow the complete main checkout's data. The selected path is also the default ignored results destination; explicitly supply both paths to override it. The benchmark **does not download or duplicate the ~26 GiB historical store**. `--limit` runs an explicitly labeled diagnostic subset per selected dataset; it must not be represented as all-dataset coverage. The wrapper can be invoked as `python3 aetron-benchmark` without packaging a second app.

The runner exposes four common modules: `outdoor`, `indoor`, `environment`, and `switching`. Dataset/channel eligibility is checked before the engine is called. For the governing nine-group scope, a dataset that lacks a required channel or compatible reference is **`NOT_SUPPORTED` for that endpoint**, whereas a physical trial not yet collected is **`NOT_TESTED`**. An eligible reference with unavailable engine output is `UNAVAILABLE`; a runtime exception is `ENGINE_FAILURE`. Preserve original legacy `NOT_TESTED`/ `UNAVAILABLE` codes on sealed historical results and disclose any old runner behavior separately; no missing reference is a perfect zero error.

## Initial registry, coverage, and exposed split

| Dataset | Checked units | Scoped capability | Constraints |
|---|---:|---|---|
| Caramaschi | 203 walking tracks | Wheel-measured outdoor Walking GPS distance | 146 full-channel tracks; 57 partial streams, checked per event; 19 participants; no indoor session labels |
| TU Wien Walking | 10 paired phone/RTK windows | Outdoor Walking GPS distance | Correlated phone views, no native pedometer |
| TU Wien Cycling | 14 phase/reference-tier views | Outdoor Cycling GPS distance | 10 recordings from four physical rides; reference tiers are correlated |
| SHL Running | 88 labeled windows | Environment classification only where independent scene labels overlap the window | 54 source recording jobs, no measured running distance or native steps |
| CIOD | 85 recordings | Ordinal environment classification | Original rows have no physically valid timestamp; row indices can score classification **only**, never switching latency |
| HAR-PMD | 52 recordings | Environment classification diagnostics | Normalized features are not a full raw workout feed |
| ADVIO | 8 routes | Environment classification diagnostics | Scene labels do not timestamp physical doorway crossings |
| Oxford WPD | 12 walking placement traces, 2 participants | **Component only:** recorded Samsung S6 IMU and author-logged HW step-counter versus a separate author reference-device counter; six traces have changing hardware counts | Source elapsed-realtime nanoseconds are IMU-row timestamps, **not** Android native sensor-event capture times; reference-device steps are not manually counted footfalls; no GNSS, surveyed metres, indoor scene or platform distance |
| Hervanta S1 | 3 Android phone windows, first recorded 60 s each | **Component only:** genuine GNSSLogger `Fix,FLP` source samples and reported horizontal accuracy during author-documented static open-sky S1 | **Stationary**, not Walking/Running/Cycling; zero movement is a publisher static-condition reference, **not** an independently wheeled route. No hardware pedometer or observer-timed transitions; other corrupt ZIP members remain excluded |

All nine remain `EXPOSED_DEVELOPMENT`. The number of reference views/windows is not the number of independent physical sessions. The adapter carries physical `group_id` and original participant, device, recording, and reference-tier IDs; Oxford placements are conservatively grouped by participant and Hervanta S1 windows by original collection date. Baseline/candidate comparisons match exact dataset/session/module/tier keys and aggregate physical group means before dataset-balanced macro means. No confidence intervals, accuracy gate, universal overall score, or independent validation claims are inferred from repeated correlated windows.

**Nine-group source admission does not mean nine supported scores.** Oxford WPD has no independently observed indoor scene, so the current host indoor metric and native metre authority are `NOT_SUPPORTED`; its original reference-device versus hardware-counter comparison is scoped component evidence only. The loader supplies real co-logged count changes where present but leaves native sensor-event capture time unknown and excludes the author's algorithm-generated steps. Hervanta S1 preserves `activity=stationary`, recorded FLP timestamps, and publisher-declared zero displacement. The existing outdoor moving-workout scoring contract cannot report static false-positive distance as Walking/Cycling MAPE, so its source is available for a separate stationary component diagnostic, **not** a fictitious moving-workout evaluation. Neither source supplies independent physical transition latency or cross-source ownership.

The source integrity gate reuses `audit_system_datasets.py`, the original Dryad and TU Wien adapter and archive receipts, original SHL shard manifest/hashes, the Oxford publisher-pinned source-file SHA-256 roster, and the CRC-verified three selected Hervanta S1 Android phone members, and checks the source's manifest status and counts. Hervanta's separate corrupt watch/Xiaomi members are not promoted or replayed. Every historical dataset run stores the checked-in `SYSTEM_DATASET_PREPARATION.json` SHA-256 and the audit receipt. Existing data remain under ignored `tooling/data`; this directory, raw GPS, native sensor logs and physical Field Evaluation recordings are excluded from Git.

## Input contract and ground-truth firewall

Each normalized source session contains:

```json
{
  "dataset_id": "tu-wien-walking",
  "session_id": "tu-walk/<recording>",
  "activity": "walking",
  "participant_id": null,
  "device_id": "<original device>",
  "recording_id": "<original recording>",
  "group_id": "<physical track grouping>",
  "reference_tier": "phase",
  "evaluation_domain": "system_benchmark",
  "designation": "EXPOSED_DEVELOPMENT",
  "channels": {"gps": true, "native_steps": false},
  "sensor_provenance": "<audited publisher source>",
  "events": [
    {
      "timestamp_ms": 0,
      "type": "gps",
      "latitude": 48.0,
      "longitude": 16.0,
      "horizontal_accuracy_m": 4.0,
      "speed_mps": null,
      "heading_deg": null
    }
  ],
  "truth": {
    "distance_m": 100.0,
    "steps": null,
    "environment_labels": [],
    "transitions": []
  },
  "reference_provenance": "<verified source>"
}
```

This JSON illustrates the **schema only**; its numerical values are illustrative and are never included in scientific results. Actual recorded streams may include native cumulative steps, native distance, IMU, magnetic, pressure, light, GPS horizontal accuracy, signal quality, and explicit pause/resume. Missing observations remain `null`/unavailable and are not filled with invented platform measurements. Timestamp fields are milliseconds since each recording's captured origin; source-specific untimed CIOD records carry `timestamp_ms: null` and source row `sample_index`.

The native Dart engine receives only an allowlisted projection of event observations, activity and channel availability plus an **opaque recording identifier**. No `truth`, reference trajectory, measured distance, evaluator label, or label-bearing recording name reaches the engine. This is verified by automated tests. The independent evaluator is the only component that reads the truth object.

The native return contract provides original input sample index or timestamp, GPS acceptance/rejection where available, estimated cumulative `distance_m`, native `step_count` where available, `environment` (Indoor/Outdoor/Uncertain), `active_source`, source-switch records, workout duration, coverage and diagnostics. A zero classified result is distinguished from a classifier that was **not exercised**. The real mobile OS/native counter source cannot be authenticated from a public IMU file; no IMU-derived count is labeled as native platform accuracy.

## Evaluation methods

**Outdoor:** Walking, Running, Cycling measured-reference distance MAE, MAPE, RMSE and signed error (estimate minus reference), plus candidate GPS admission/rejection and coverage. MAPE excludes zero reference distances but retains them in MAE/RMSE. Running outdoor distance is unsupported in the nine source groups. Hervanta supplies an author-labeled stationary ground condition but the present domain-host moving-workout runner **does not** exercise the corresponding static false-distance metric; the existence of three static GNSS traces must not be reported as a completed stationary workout experiment.

**Indoor:** native step-count absolute/percentage errors and independently measured indoor Walking/Running distance, with recorded channel coverage. An outdoor wheel distance, even when native steps were logged in the same recording, **cannot** serve as an indoor reference. Oxford WPD provides recorded author-labeled hardware counts in six traces and an author reference-device step count in all 12, but no independently verified indoor physical scene and no manual-footfall ground truth; its component count comparison must be distinguished from a phone-native API validation. None of the nine groups supports an independently verified native-pedometer + indoor-distance session; physical Field Evaluation can later populate the same contracts.

**Environment:** indoor/outdoor/uncertain predictions, exact time-aligned scene labels or explicitly ordinal CIOD row-index labels, accuracy, per-class precision/recall/F1, macro F1, full confusion matrix, uncertain rate, classification coverage and per-recording support. Uncertain/missing predictions stay in the ground-truth denominator and are scored as abstentions, **not** silently removed. PRE environment metrics are `UNAVAILABLE` where the host harness does not exercise the legacy environment subsystem.

**Switching:** independently observed physical Indoor→Outdoor and Outdoor→Indoor timestamps, corresponding classifier/source-switch latency, wrong source, missing coverage, suspected double distance and mixed-route distance error. It is invalid to infer a physical crossing timestamp from the classifier's prediction, input row index or labelled scenario name. All initial public dataset transition-latency cells remain `NOT_TESTED`. An output source with no input signal can be diagnosed; suspected duplicate additions are distinguished from independently proven double counting.

## Results, methodology and comparison

Each run gets a new immutable `run-<UTC>-<UUID>` directory under ignored `tooling/data/system_benchmark/results`. The process will not overwrite an occupied directory. Files:

- `run.json`: Git SHA, engine ID, algorithm version, configuration hash, manifest hash, benchmark version, methodology hash, scoring source SHA-256, dataset audit receipts and exact per-unit metrics/eligibility.
- `sessions.jsonl`, `sessions.csv`, `metrics.csv`, `dataset_metrics.csv`, `activity_metrics.csv`, `coverage.csv`: audit-friendly machine exports.
- `report.md`: 11 standardized metric rows, attempted/supported counts, missing data, worst recordings and errors.
- `charts/*.svg`: distance distribution, confusion matrix, and dataset coverage.
- `artifacts_sha256.json`: SHA-256 receipts for the exact report output files; reading a sealed run detects changed result bytes.

**Coverage denominator invariant (v1.0.1):** every attempted module unit is
partitioned exactly once into `EVALUATED`, `NOT_TESTED`,
`NOT_SUPPORTED`, `UNAVAILABLE`, or `ENGINE_FAILURE`. The `coverage.csv`
and Markdown per-dataset table show `NOT_SUPPORTED` separately; they do
not disguise the Oxford/Hervanta component-only exclusions as unperformed
independent trials. Unknown statuses fail report generation instead of being
dropped from the denominator. Legacy sealed v1.0.0 reports remain unchanged.

The comparison command rejects missing scoring-source receipts and differing benchmark/methodology/source/manifest/split identities, uses **common support** for paired differences, and separately reports each engine's actual metric coverage. The `comparison.csv`, `comparison.json`, `comparison.md` and separate distance, step, environment, transition and mixed-route SVG charts live in an immutable `compare-...` directory. Differences are **candidate minus baseline**; signs must be interpreted according to each metric (smaller error or latency is better, larger F1 is better), never combined into one score. Legacy runs lacking the scoring-source SHA-256 cannot be compared to current runs without a new reproducible replay.

**Method receipt correction (v1.0.1):** the source hash now covers the CLI input allowlist, module eligibility and runtime-scope exclusions, the native Dart replay template/engine, raw-source adapters and their imported historical helpers, the field importer, evaluator, aggregation and reporter. The earlier v1.0.0 PRE baseline remains immutable and **readable with its original checksum seal** and narrower receipt. Its recorded numbers are historical exposed diagnostics; for a new **method-locked comparison**, replay both engines under the same v1.0.1 scorer and source roster. Direct v1.0.0/v1.0.1 comparison is explicitly rejected. Never rewrite old result hashes or re-label the old baseline as newly validated.

### Independent Field Evaluation import contract

`system_benchmark/field_evaluation.py` exposes `import_field(path: pathlib.Path) -> dict` and `validate_field(document) -> dict` with a documented `field-v1` JSON schema and automated synthetic tests. The importer requires separately measured/calibrated wheel readings, manual or video counted footfalls, independently observed whole-recording indoor/outdoor scene, or physically timestamped observer transitions, including independent evidence IDs, device IDs and clock alignment. A wheel reference is eligible for indoor or outdoor distance only when the same entire recording has a corresponding independently observed scene reference. It validates recorded iOS/Android native sensor APIs and availability without synthesizing missing channels. The returned evaluation domain is `field_evaluation` with separate `INDEPENDENT_FIELD` designation; historical data cannot claim that designation. The CLI's `run --field FILE` accepts this validated format for future sessions. Its source manifest hash is the individual field JSON SHA-256, and any results remain **host-domain diagnostics** until the mobile application and physical evidence are independently validated.

### Independent readiness gate

`tooling/verification/system_benchmark_readiness.py` is the separate fail-closed, read-only scientific gate. It audits 27 historical source groups and rejects any attempted promotion from exposed development to an independent official cohort. Its current official decision is `HOLD`: neither a frozen, reviewed mobile engine nor an independently custodied complete-system reference roster has been provided. It is neither the replay runner nor a way to waive eligibility. The authorized PRE run documents technical development diagnostics; it does **not** override this gate.

```bash
python3 tooling/verification/system_benchmark_readiness.py --output /tmp/aetron-system-readiness.json
# Expected to exit nonzero until future independently reviewed readiness:
python3 tooling/verification/system_benchmark_readiness.py --require-official-ready
```

The generated result directory is a diagnostic artifact, not a modified scientific dataset or raw trace. Tests use synthetic fixtures for software correctness only; none contributes to published accuracy metrics. Under the latest owner directive, versioned, committed Full Thesis **scoped exposed-development** diagnostics are authorized on the nine original groups; this does not approve an **official independent full-system claim** or a production release. Independent field accuracy and physical switching latency require measured wheel lengths, independent footfall counts, observer timestamps and native Android/iOS sensor provenance. The separate official readiness gate remains a hold until its own evidence exists.

See [SYSTEM_BENCHMARK_BASELINE.md](SYSTEM_BENCHMARK_BASELINE.md) for the recorded baseline run, actual support counts and restrictions, and [SYSTEM_DATASET_PREPARATION.md](SYSTEM_DATASET_PREPARATION.md) for data source rights, integrity and selection history.
