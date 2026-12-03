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
