# Caramaschi integrated Walking replay

The [frozen protocol and audit](../../../docs/research/INTEGRATED_SYSTEM_BENCHMARK_PROTOCOL_20261203.md) define the cohort, channels and endpoints. The two Git pins are immutable inputs. The scripts use Python 3.11 or later, Flutter, Deno and the host Isar native library. The recorded execution used macOS, Flutter 3.47.1 (Dart 3.13.1), Deno 2.9.7 and Python 3.15.0. Run from the repository root.

```sh
out=$(mktemp -d)
data=tooling/data/caramaschi_dryad_2024
mkdir -p "$data"
curl -fL https://datadryad.org/api/v2/versions/325529/download -o "$out/dryad-full.zip"
unzip -n "$out/dryad-full.zip" Data.zip README.md -d "$data"
python3 tooling/verification/integrated_benchmark/dataset.py \
  "$data/Data.zip" "$data/README.md" docs/research/integrated_system_coverage_20261203.json \
  --replay-input "$out/input.jsonl"
git worktree add --detach "$out/pre" 52b774a877fb0898836e82a51ec6a774a5af9246
git worktree add --detach "$out/post" e595ff1e5e73261fb936e01d85b53a6487e49dea
python3 tooling/verification/integrated_benchmark/replay.py \
  "$out/input.jsonl" "$out/results" --pre "$out/pre" --post "$out/post"
python3 tooling/verification/integrated_benchmark/score.py \
  docs/research/integrated_system_coverage_20261203.json "$out/results" \
  "$out/summary.json" "$out/sessions.csv"
```

Specify `--flutter`, `--deno` or `--isar-library` when the SDKs or native library live outside the default locations. The first Deno run can need network access to fetch the pinned worker's imports. Keep `input.jsonl`, client receipts, raw rows, archives and the temporary database outside Git. The released CSV and summary have no coordinates or sensor traces.

Record starts without a pre-run GPS lock or injected user profile. The same virtual clock advances real runtime timers, then deliveries at each timestamp in stable order. At each virtual second the host event loop can settle stream cancellation and platform futures while the recording clock is fixed. For every track with native step reports and no raw acceleration, POST asserts that samples reach the OS fallback. Instrumentation in detached worktrees resolves wall time and monotonic time to that clock. It substitutes location and pedometer plugin callbacks and supplies real recorded raw acceleration to the POST Walking adapter. Companion linear acceleration and rotation reach the POST IOD collector. The archive pedometer is represented by generic plugin events and lacks a native Aetron/Core Motion integration receipt. Unavailable sensors remain absent. The runner explicitly disables relaxed debug location and mock playback in each arm. The selected estimator, preprocessing, IOD, Auto-Pause, source arbitration and finalizer remain the versions' built-ins.

The Record terminal write captures its session DTO. POST also batch-writes the real coordinator's raw rows to isolated native Isar, writes via the pinned repository and checks the actual Isar readback of terminal distance, time, steps and energy before passing the read-back rows and client envelope to the POST worker. The PRE host attempt reproduced `IllegalArg: Collection id is invalid` in its historical schema, so that pin's Record DTO and raw write payloads are captured at the repository boundary. Native PRE persistence coverage remains zero. This host runner does not simulate cloud job dispatch, exact PostgREST inserts, live phone timing or the final worker database write. Each worker's `computeCanonicalMetrics` runs on its corresponding local payload. Flutter process exit releases the temporary Isar handle, after which the Python runner removes the isolated directory.

Verified execution delivered 203 terminal records and 203 worker results per pin, with 203/203 POST Isar readbacks. The initial host harness exposed a zero-delay Walking flush that needed the virtual timer drained at the same timestamp, a Flutter debug-location default that needed explicit disabling, an Isar close wait under Flutter teardown, and an undrained host cancellation that had suppressed OS fallback on empty IMU streams. The final run used frozen timestamps, production GPS policy and process-scoped Isar cleanup. The full data input SHA-256 was `30f2ce493b6f613d5a6e21112cbda5b69fec102a9c9f5f974c48ffe69e558e4b` in each arm. Dataset/score tests passed 4/4 and the Deno backend suite passed 148/148.

```sh
python3 -m unittest discover -s tooling/verification/integrated_benchmark -p 'test_*.py'
```

## Running and Cycling

Use the same detached checkouts and SDK as above. The [frozen extension protocol](../../../docs/research/INTEGRATED_RUNNING_CYCLING_PROTOCOL_20261203.md) records replay and scoring assumptions. `multisport.py` accepts the original TU Wien full publisher ZIP or the 14 verified Cycling log and reference members in a ZIP with their original paths. The latter uses the checked-in ZIP directory receipt. For Running, extract `Oxford Inertial Odometry Dataset/running/data1/{raw,syn}` from the published OxIOD 2.0 archive to an ignored data directory, retaining the archive root name. The OxIOD receipt verifies the original CRC and size for all 28 IMU and reference members. Phone event rows, archive contents and reference paths belong in local data, outside Git.

```sh
# Supply the full TU Wien archive or the verified local subset used in the run.
cycle_archive=tooling/data/tu_wien_scenarios_20261117/bike_fix_reference_source.zip
run_root=tooling/data/oxiod_running_2_0
benchmark=tooling/verification/integrated_benchmark
reference_docs=docs/research

python3 "$benchmark/multisport.py" cycling "$cycle_archive" \
  "$reference_docs/integrated_cycling_coverage_20261203.json" \
  --catalog "$reference_docs/integrated_cycling_archive_members_20261203.json" \
  --replay-dir "$out/cycling"
python3 "$benchmark/multisport.py" running "$run_root" \
  "$reference_docs/integrated_running_coverage_20261203.json" \
  --catalog "$reference_docs/integrated_running_archive_members_20261203.json" \
  --replay-dir "$out/running"
for mode in running cycling; do
  python3 "$benchmark/replay.py" "$out/$mode/input.jsonl" "$out/$mode" \
    --pre "$out/pre" --post "$out/post"
  python3 "$benchmark/score_multisport.py" "$mode" \
    "$reference_docs/integrated_${mode}_coverage_20261203.json" \
    "$out/$mode" "$out/$mode/summary.json" "$out/$mode/sessions.csv"
done
```

The original archives are available through the [TU Wien publisher](https://researchdata.tuwien.ac.at/records/0g1we-dm372) and the [OxIOD 2.0 download](https://drive.google.com/file/d/1UCHY3ENCybcBNyiC2wx1gQEWSLqzJag0/view). The frozen manifests and release receipts distinguish full-file MD5, per-member CRC/size and measured SHA-256. The evaluator handles terminal records, rejects a mismatched roster or reference distance, and computes position/speed error from the common PRE/POST epoch mask. `—` in CSV and `null` in JSON indicate unavailable metrics. A nonzero Running metric step count on the IMU-only OxIOD replay fails scoring. The two host outputs can have different receipt hashes on reruns because session identifiers are assigned at runtime. Compare scored fields and support across reruns.

The extension verification completed 7 Running and 14 Cycling windows per pin and reproduced three earlier Walking outputs per pin. Analyzer reported zero issues. Standard Flutter passed 1,001 with six skips and zero failures (`--exclude-tags external-data --concurrency=2`). Deno passed 148/148 and Python passed 6/6. Native device, hosted persistence and external-tag sweeps were outside these runs.

## Running with SHL

See the [frozen SHL protocol](../../../docs/research/INTEGRATED_RUNNING_SHL_PROTOCOL_20261203.md).
Download the three Preview v1 ZIPs and the five Complete User 1 Hips v2 ZIP parts from the [official portal](http://www.shl-dataset.org/download/) into a private directory. The archive reader can fetch the necessary ZIP ranges when the local files are absent or a download is still in progress. Preserve the publisher filenames. Data, worktrees, label manifests and detailed replay JSONL stay in private storage.

From this directory:

```sh
python3 shl_prepare.py /local/shl/archives /local/shl/frozen.json
python3 shl_prepare.py /local/shl/archives /local/shl/frozen.json --prepare /local/shl/shards
cat /local/shl/shards/shl-*.jsonl > /local/shl/input.jsonl
TZ=UTC python3 replay.py /local/shl/input.jsonl /local/shl/replay \
  --pre /local/detached-pre --post /local/detached-post
python3 shl_score.py /local/shl/frozen.json /local/shl/shards /local/shl/scored /local/shl/replay
```

For sharded execution, pass all replay output directories to the scorer. Every shard must assign each window to one run per arm. Use an isolated pinned worktree for each concurrently executing run. The scorer pairs results by frozen window ID. Only the independently labelled times in the separate manifest reach the scorer. The dataset files and the normalized replay must retain their original restricted-use handling.

## System factorial replay

Use detached worktrees at `661f85e` and install dependencies with
`flutter pub get --offline --enforce-lockfile`. Prepare the prior studies' frozen
label-free Walking and Cycling inputs, Caramaschi manifest, Cycling RTK
reference file and SHL replay directory. The experiment input directory and
all raw data belong in ignored local storage.

```sh
python3 factorial_matrix.py <local-out> <walking-jsonl> <wheel-manifest> \
  <cycling-jsonl> <rtk-reference> <shl-directory>
python3 factorial_run.py cycling <local-out> <cycling-detached-checkout>
python3 factorial_run.py walking <local-out> <walking-detached-checkout>
python3 factorial_run.py running <local-out> <running-detached-checkout>
python3 factorial_score.py <local-out> <wheel-manifest> <rtk-reference> \
  <shl-directory>/replay-manifest.json <local-scored-out>
```

The runner can reuse a completed result only when its cell, input digest and
output digest match the registry. Use `--cell <name>` to isolate a registered
cell. Each mode requires its own worktree when executed concurrently.
The scorer uses the separate reference files and reports incomplete cells
without filling their scores. Compare input hashes with the
[frozen design](../../../docs/research/SYSTEM_FACTORIAL_EXECUTION_REGISTRY_20261203.md).

### Global development search

Work from the repository root with a detached worktree at
`661f85e33d2cb1dfb6f2cb720879072d46142a67` for each concurrent mode. The
Flutter and Deno prerequisites are the same as for the factorial runner.
The preparers accept the earlier normalized archives. They deliberately keep
sensor input and scoring references in separate files.

```sh
bench=tooling/verification/integrated_benchmark
research=docs/research
python3 "$bench/global_matrix.py" "$research/global_system_candidates.tsv" \
  "$research/system_factorial_matrix_20261203.json" \
  "$research/global_walking_closure_matrix.json" <generated-configuration-matrix>
python3 "$bench/global_inputs.py" <screen-directory> <prepared-data-directory> \
  <Caramaschi-input.jsonl> <Caramaschi-manifest.json> <factorial-cycling.jsonl> \
  <TU-Wien-Cycling-references.json> "$research/system_factorial_matrix_20261203.json" \
  <Hervanta-fixes.json>
python3 "$bench/global_run.py" <mode> <screen-directory> <detached-worktree> \
  "$research/global_system_compatibility_matrix.json" \
  --manifest "$research/global_system_screen_input_manifest.json"
python3 "$bench/global_score.py" <screen-directory> \
  "$research/global_system_compatibility_matrix.json" <scored-directory> \
  --manifest "$research/global_system_screen_input_manifest.json"
```

The recipe uses the measured Caramaschi input and manifest from the Walking
integrated benchmark, the Cycling inputs and references from the prior
factorial study, and the Hervanta fixture from the automated algorithm
validation. The remaining directory names come from `global_inputs.py`, with
access and prior exposure recorded in the [dataset ledger](../../../docs/research/global_system_dataset_coverage.tsv).
Do not substitute fixture records for recordings with missing inputs.

Use the following commands for the expanded finalist replay and the separate
walking detector × cadence projection. Run `global_run.py` once per
registered mode with its own worktree and the applicable registry.

```sh
python3 "$bench/global_confirm.py" <screen-directory> <screen-scored-json> \
  "$research/global_system_compatibility_matrix.json" <expanded-directory> \
  <prepared-data-directory> <Caramaschi-input.jsonl> <Caramaschi-manifest.json>
python3 "$bench/global_run.py" <mode> <expanded-directory> <detached-worktree> \
  "$research/global_system_confirmation_registry.json"
python3 "$bench/global_score.py" <expanded-directory> \
  "$research/global_system_confirmation_registry.json" <expanded-scored-directory>
python3 "$bench/global_aux.py" <aux-directory> --data <prepared-data-directory> \
  --archive <archived-Oak-author-jsonl> --registry "$research/global_system_compatibility_matrix.json"
python3 "$bench/global_run.py" walking <aux-directory> <detached-worktree> \
  "$research/global_system_aux_registration.json"
python3 "$bench/global_aux.py" <aux-directory> --score <aux-scored-directory>
```

Compare every generated manifest to the tracked one before running Record.
Worktree instrumentation is temporary. Keep raw inputs and intermediate
sensor outputs local. The published tables and CSVs contain derived outcomes.

### Final application defaults

The final replay uses one pinned checkout of the adopted application and one
sensor stream containing all three activities. The CLI supplies native sensor
and clock seams for the host, and reads the algorithm identity from the saved
Isar audit. It never passes selection flags for the individual workouts.

```sh
bench=tooling/verification/integrated_benchmark
research=docs/research
runtime=b2f2a972561ffb97a9bed2b18cd6db1f09c5a34a
git worktree add --detach <clean-runner-worktree> "$runtime"
python3 "$bench/final_replay.py" prepare <expanded-development-directory> \
  <auxiliary-Walking-directory> <unified-run-directory> --data <prepared-data-directory>
python3 "$bench/final_replay.py" run <unified-run-directory> <clean-runner-worktree> "$runtime" \
  --manifest "$research/final_integrated_system_input_manifest.json"
python3 "$bench/final_score.py" <unified-run-directory> <expanded-development-directory> \
  <auxiliary-Walking-directory> <scored-directory> "$runtime"
```

For the later incremental runtime with Cycling S2, add
`--cycling-reconstruction fritschCarlsonS2` to the scoring command. It checks
the method recorded in the Isar audit. The earlier profile remains the default
so its frozen result can be reproduced with the original command.

The scope contains the full expanded development inputs. Cambridge and
PedEval add their earlier normalized IMU samples. The HAPT cohort is the
frozen set of 19 author test experiments from the motion work package.
The five Xu flat-running files use their original timestamps and author
counts, with counts available only to scoring. Keep the development replay
receipts and intermediate raw data local. Exact SHA-256 matches are required
for both the prior phase artifacts and the new benchmark input. The report
uses reference support from the separate reference file.

### Exhaustive primary study

The active [architecture-aware factorial protocol](../../../docs/research/ARCHITECTURE_AWARE_FACTORIAL_PROTOCOL.md)
uses 648 Walking, 270 Running and the full 1,440 Cycling configurations. The
commands below still prepare the full historical registry and primary inputs.
After any existing coordinator drains, resume the revised scope with

```sh
python3 "$bench/exhaustive_parallel.py" "$primary" "$worktrees" \
  --architecture-factorial --exact-reuse --quantum-minutes 30 --poll-seconds 2
```

Use the `bench`, `primary` and `worktrees` values below. The revised coordinator
shares the existing verified raw receipts and writes live scope counts to
`parallel/architecture-factorial-status.json`. Cycling resumes in historical
ID order. Walking and Running start from the applicable control and registered
contrasts. The `--exact-reuse` option checks proven Walking length aliases
against their original physical receipts.

The factorial scheduler offers each available detached checkout a new batch
lease drawn from unfinished registered IDs. It can create additional detached
checkouts when admitted work exceeds the warm checkout pool. Its aggregate
budget is 30 GiB. It reserves the larger of recent process-group RSS and the
profile peak, checks effective available memory and accounts for measured host
CPU plus startup headroom before admitting work. The initial full-batch peaks
are 9 GiB for Walking, 14 GiB for Running and 8 GiB for Cycling. Smaller
full-cohort assignments can use available capacity with conservative peak
estimates derived from the existing replay probes.

The coordinator checks pressure again before each launch. When sampled RSS
exceeds 30 GiB or macOS reports critical pressure, the largest resident job
drains at its next batch boundary and retains its lease through process-group
exit. The coordinator's own RSS is included. Admission uses swap activity
from the most recent 20 seconds, and the drain guard uses the two-minute trend.
The scheduler offers unfinished work again as resources become available.
`--quantum-minutes` is the time an activity can wait before it gets first claim
on newly available capacity. The supervisor and per-activity file leases
exclude other campaign coordinators and standalone campaign workers. Use a
separate study root for the low-level engineering replay command during a live
campaign. [Peak memory and replay probes](../../../docs/research/EXHAUSTIVE_THROUGHPUT_VALIDATION.md)

Verify the results against the frozen activity roster and publish the progress
counts, observed interactions and blockers. Retain the per-session cache and
full score files locally.

```sh
python3 "$bench/architecture_factorial_score.py" "$primary" "$primary/scores" \
  "$primary/architecture_factorial_scores" --rtk-source <pinned-cycling-references.json>
```

`factorial-results.json` records development ranks only when a mode has full
support, a valid control and a closed expansion check. The cell score files
identify physical receipts and any proven exact aliases.

The [application control checkpoint](../../../docs/research/architecture_factorial_application_control_20261203.json)
compares all 319 primary workouts against their three registered controls.
The parity checker verifies the preserved mixed-activity input and the saved
Record/worker outputs. After selection, use the same mixed input in a new
output directory and run the implementation through `final_replay.py run`.
Then compare the selected application and experimental profiles with

```sh
python3 "$bench/architecture_factorial_application.py" "$primary" \
  <selected-application-run-directory> <application-parity-report.json> \
  --rtk-source <pinned-cycling-references.json> --runtime <application-commit-sha> \
  --selection "$primary/architecture_factorial_scores/factorial-results.json" \
  --baseline-app <archived-mixed-application-control-directory>
```

Omit `--selection` to recheck the archived application control. The comparison
records any differences in trajectory, time, distance, step authority, energy,
terminal availability and worker reconciliation.
The baseline option reports paired effects and cluster uncertainty on common
support. [Final benchmark and custody checks](../../../docs/research/CLOSURE_FINAL_BENCHMARK_20261203.md)

Prepare the registered primary selection cohorts from the exact confirmation
cache. The receipt and the scorer verify the tracked plan and source digests.
The historical registry preserves all 105,120 cells in stable order.

```sh
bench=tooling/verification/integrated_benchmark
primary=tooling/data/exhaustive_primary
pin=661f85e33d2cb1dfb6f2cb720879072d46142a67
python3 "$bench/exhaustive_primary.py" tooling/data/global_system_search/confirm "$primary"
worktrees=/private/tmp/aetron-exhaustive-partitions
mkdir -p "$worktrees"
for partition in walking-a walking-b walking-c running-a running-b cycling; do
  git worktree add --detach "$worktrees/$partition" "$pin"
done
python3 "$bench/exhaustive_parallel.py" "$primary" "$worktrees" --quantum-minutes 30
python3 "$bench/exhaustive_score.py" "$primary" "$primary/scores" --rtk-source <pinned-cycling-references.json>
python3 "$bench/exhaustive_effects.py" "$primary" "$primary/scores"
python3 "$bench/exhaustive_partition_audit.py" "$primary" --rtk-source <pinned-cycling-references.json>
```

Each of the six inclusive partitions has a separate detached worktree. The
coordinator admits processes within the measured host budget. Current batches
reuse one compile for four Walking, two Running or twelve Cycling
configurations. Workers share immutable inputs and the local dependency cache.
The mode lock is shared across partitions and remains exclusive for the
legacy mode-wide runner. Use the coordinator as the only launcher for a
live shared study root. Worker admission uses CPU load, available memory
and the larger of each worker's reservation and observed process-tree RSS.
The aggregate budget is at most 30 GiB with 2 GiB reserved on the 32 GiB
host. Memory pressure or paging can trigger a cooperative drain at a batch
boundary. See process-tree RSS, swap growth, swap-outs and recent throughput
under `parallel/scheduler-status.json` in the study root. A
`parallel/stop` file requests a drain and allows all in-flight batches to
publish before exit.

To keep only the full Cycling roster active, request the drain and wait for
the coordinator to exit before moving the stop marker aside. Restart the
same coordinator command with `--mode cycling`. It acquires the Cycling
lease, validates the detached Cycling worktree and resumes from existing
receipts. This was checked with the six scheduler unit tests.

When the oldest queued partition waits a full scheduling turn, the coordinator
can reserve its next admission. It selects the smallest set of active workers
that can release enough capacity to run that partition, lets those workers
finish their current batches and checks actual host measurements again before
starting it. Cycling leaves the queue as soon as its receipt roster is complete.

The campaign verifies finished receipts by exact configuration ID, including
legacy receipts containing IDs from multiple partitions. An interrupted
checkout that still contains probe files should be replaced with a clean
detached worktree. An isolated terminal failure can be retried with
`exhaustive_campaign.py ... --partition <name> --retry-failures` after the
coordinator drains. The earlier failure receipt remains archived. The
coordinator has a free-disk floor. Raw observations, Isar files and full
trajectory dumps remain outside Git.

The expected RTK input is the original Cycling replay's `references.json`
with SHA-256 `ed0dd938cabc670f6d9376d399eac9fdd357521d913a0e31d7909a8b9b74e54a`.
The speed scorer uses its independent reference timestamps and scores the
right endpoint on native and masked support. The research control results
reproduce the prior distance and position endpoints while keeping the old
nominal-speed results in the historical report. Pending rows in the ranking
ledger have no rank. The fixed mode ranking and Pareto calculation runs
after the mode's full ledger has terminal evidence. See the
[preregistered scope and guards](../../../docs/research/EXHAUSTIVE_CONFIGURATION_SEARCH_PROTOCOL.md).
