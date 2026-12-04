"""Batch all registered configurations through the pinned experimental Record runtime."""

import argparse
from contextlib import contextmanager
import fcntl
import gzip
from hashlib import sha256
import itertools
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
from time import monotonic

from exhaustive_primary import EXPERIMENT_RUNTIME, RESEARCH, digest, load
from factorial_run import EKF, PIN, WITNESS, WORKOUT, record, use_witness
from global_run import GlobalExperiment
from replay import CORE, HERE, PEDOMETER, RECORD, TEST, edit, git, replace, run


def source_hash():
    names = ("exhaustive_run.py", "global_run.py", "factorial_run.py", "factorial_witness.dart.in",
             "replay.py", "record_replay.dart.in", "worker.ts.in", "sensors_post.dart.in")
    return sha256("".join(digest(HERE / key) for key in names).encode()).hexdigest()


def registry(primary, mode):
    index = load(primary / "matrix/index.json")
    for shard in index["modes"][mode]["shards"]:
        path = primary / "matrix" / shard["file"]
        if digest(path) != shard["sha256"]:
            raise ValueError(f"Unverified registry shard: {path}")
        rows = load(path)["modes"][mode]["registered_screen_cells"]
        if len(rows) != shard["count"]:
            raise ValueError(f"Wrong count in {path}")
        yield from rows


class BatchExperiment(GlobalExperiment):
    def __init__(self, mode, schedule):
        super().__init__({"mode": mode, "preprocess": "p01", "quality": "stock",
                          "reconstruction": "fritsch_carlson_s2"})
        self.flutter_defines = ()
        self.receipt = {}
        self.schedule = schedule

    def worker_source(self, source):
        prefix = 'import { createReadStream } from "node:fs";\nimport { createInterface } from "node:readline";\n'
        return prefix + replace(source, '''const input = await Deno.readTextFile(Deno.args[0]);
for (const line of input.trimEnd().split("\\n")) {''',
                                '''const lines = createInterface({ input: createReadStream(Deno.args[0]), crlfDelay: Infinity });
for await (const line of lines) {''')

    def install(self, stack, checkout, test, env):
        test = super().install(stack, checkout, test, env)
        env["AETRON_EXHAUSTIVE_SCHEDULE"] = str(self.schedule)
        mode = self.cell["mode"]
        # Replace only the three previous compile-time factor reads. Other flags
        # and math remain at the pinned runtime values.
        def runtime_switches(source):
            mapping = {"kEnableTrajectoryPreprocessing": "exhaustivePreprocess",
                       "kEnableGpsQualityGate": "exhaustiveQuality",
                       "kEnableTrajectoryReconstruction": "exhaustiveReconstruct"}
            return re.sub(r"\b(" + "|".join(mapping) + r")\b", lambda m: mapping[m[1]], source)

        def providers(source):
            if mode == "running":
                source = record(source, checkout, "walking")
            source = runtime_switches(source)
            return replace(source, "    _recordGpsDecision(\n      position: position,\n      decision: decision,",
                           """    if (decision.type == TrackingGpsDecisionType.skip) factorialHit('gps_rejected');
    _recordGpsDecision(
      position: position,
      decision: decision,""")

        def finalize(source):
            source = replace(source, "bool enableTrajectoryPreprocessing = kEnableTrajectoryPreprocessing,",
                             "bool? enableTrajectoryPreprocessing,")
            return replace(source, "    final gpsAnalysis = trackingEngine.analyzeGpsWorkout(",
                           """    enableTrajectoryPreprocessing ??= exhaustivePreprocess;
    final gpsAnalysis = trackingEngine.analyzeGpsWorkout(""")

        patches = {
            WITNESS: lambda s: replace(s, "final factorialCell =", "Map<String, dynamic> factorialCell =") + """
bool get exhaustivePreprocess => factorialIs('preprocess', 'p01');
bool get exhaustiveQuality => factorialIs('quality', 'adaptive');
bool get exhaustiveReconstruct => !factorialIs('reconstruction', 'disabled');
""",
            RECORD + "record_providers.dart": providers,
            RECORD + "workout_session_finalizer.dart": finalize,
            WORKOUT + "trajectory_preprocessing/gps_input_quality_gate.dart": lambda s: replace(
                use_witness(s), "    if (!enableQualityGate) {",
                """    factorialHit(enableQualityGate ? 'adaptive_gate_applied' : 'stock_gate_applied');
    if (!enableQualityGate) {"""),
            WORKOUT + "gps_smoothing_service.dart": lambda s: replace(
                use_witness(s), "      return _smoothPointFixedAlpha(", """      factorialHit('state_fixed_alpha_update');
      return _smoothPointFixedAlpha("""),
        }
        if mode in ("running", "walking"):
            patches[WORKOUT + "workout_tracking_engine.dart"] = lambda s: replace(
                use_witness(s), "  bool supportsStepFallback(String activityType) {",
                """  bool supportsStepFallback(String activityType) {
    factorialHit('arbitration_capability_checked');
    if (factorialIs('lane', 'gnss_only')) return false;""")
        if mode == "running":
            def running_steps(source):
                source = use_witness(source).replace(
                    "nativeCadenceStepsPerSec: sample.nativeCadenceStepsPerSec,",
                    "nativeCadenceStepsPerSec: factorialCadence(sample.nativeCadenceStepsPerSec),")
                return replace(source, "_activeResearchAdapter = useResearchImu",
                               "_activeResearchAdapter = useResearchImu && !factorialIs('detector', 'native')")
            patches[PEDOMETER] = running_steps

        if mode != "cycling":
            original = patches[PEDOMETER] if mode == "running" else use_witness
            patches[PEDOMETER] = lambda s: replace(original(s), "    final generation = ++_trackingGeneration;\n    final adapter = _adapter;",
                """    factorialHit(_activeResearchAdapter == null
        ? 'native_counter_selected' : 'research_step_adapter_selected');
    final generation = ++_trackingGeneration;
    final adapter = _adapter;""")
        if mode == "running":
            adapter = CORE + "sensor/research_walking_step_sensor_adapter.dart"
            patches[adapter] = lambda s: replace(use_witness(s), "          if (preferOperatingSystem) {",
                """          if (preferOperatingSystem) {
            factorialHit('xu_observer_sample');""")
        elif mode == "walking":
            adapter = CORE + "sensor/research_walking_step_sensor_adapter.dart"
            patches[adapter] = lambda s: replace(use_witness(s), "    if (reference == null) {",
                """    if (reference == null) {
      factorialHit('oxford_stream_sample');""")
        for path, transform in patches.items():
            edit(stack, checkout, path, transform)

        test = replace(test, "      'factorial_calls': factorialCalls,",
                       """      'configuration_id': factorialCell['id'],
      'reconstructed_path': jsonDecode(row.matchedRouteJson),
      'factorial_calls': factorialCalls,""")
        test = replace(test, "    final lines = File(env['AETRON_INTEGRATED_INPUT']!).openRead()",
                       """    final schedules = jsonDecode(
        File(env['AETRON_EXHAUSTIVE_SCHEDULE']!).readAsStringSync()) as List;
    try {
      for (final configuration in schedules) {
        factorialCell = Map<String, dynamic>.from(configuration as Map);
        print('Replaying ${factorialCell['id']}');
        final lines = File(env['AETRON_INTEGRATED_INPUT']!).openRead()""")
        test = replace(test, "    var completed = 0;\n    try {", "    var completed = 0;")
        test = replace(test, "      await sink.close();\n    }\n    expect(completed, isPositive);",
                       "      await sink.close();\n    }")
        test = replace(test, "    } finally {\n      await sink.close();",
                       "      expect(completed, isPositive);\n      await sink.flush();\n      }\n    } finally {\n      await sink.close();")
        test = replace(test, "        final row = result!;",
                       "        final row = result!..['configuration_id'] = factorialCell['id'];")
        self.receipt = {
            "batch": load(self.schedule), "adapter_sha256": source_hash(),
            "instrumented_sources": {**self.receipt.get("instrumented_sources", {}),
                                     **{p: digest(checkout / p) for p in patches},
                                     TEST: sha256(test.encode()).hexdigest()},
        }
        return test


def partition(selected, size):
    it = iter(selected)
    while batch := list(itertools.islice(it, size)):
        yield batch


@contextmanager
def claim(path):
    with path.open("a") as handle:
        try:
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            yield False
            return
        yield True


def save_batch(root, worktree, mode, batch, frozen):
    results = root / "receipts" / mode
    results.mkdir(parents=True, exist_ok=True)
    name = batch[0]["id"] + "_" + batch[-1]["id"]
    complete = results / f"{name}.json"
    raw_path = results / f"{name}.jsonl.gz"
    if complete.is_file():
        previous = load(complete)
        if (previous["batch"] != batch or previous["runtime_sha"] != PIN or
                previous["input_sha256"] != frozen["input_sha256"] or
                previous["adapter_sha256"] != source_hash() or
                previous["compressed_output_sha256"] != digest(raw_path)):
            raise ValueError(f"Previous batch receipt mismatch: {complete}")
        return
    with claim(results / f"{name}.lock") as acquired:
        if not acquired or complete.exists():
            return
        scratch = root / "scratch"
        scratch.mkdir(exist_ok=True)
        work = Path(tempfile.mkdtemp(prefix=name + "-", dir=scratch))
        schedule = work / "schedule.json"
        schedule.write_text(json.dumps(batch))
        print(f"{mode} {name}", flush=True)
        started = monotonic()
        library = Path.home() / ".pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib"
        try:
            run(worktree, "post", "flutter", "deno", root / f"{mode}.jsonl", work, library,
                experiment=BatchExperiment(mode, schedule))
        except subprocess.CalledProcessError:
            print(f"FAILED_EXECUTION {name} diagnostic {work}", flush=True)
            raise
        receipt = load(work / "post-receipt.json")
        summary = {**receipt, "wall_s": monotonic() - started, "bytes_uncompressed": 0, "sample_bytes": 0}
        transient = work / "records.jsonl.gz"
        with gzip.open(transient, "wb", compresslevel=3) as archive:
            with (work / "post-results.jsonl").open("rb") as stream:
                for line in stream:
                    summary["bytes_uncompressed"] += len(line)
                    summary["sample_bytes"] = max(summary["sample_bytes"], len(line))
                    archive.write(line)
        summary["compressed_bytes"] = transient.stat().st_size
        summary["compressed_output_sha256"] = digest(transient)
        os.replace(transient, raw_path)
        pending = work / "verified.json"
        pending.write_text(json.dumps(summary, indent=2) + "\n")
        os.replace(pending, complete)
        for filename in ("post-client.jsonl", "post-results.jsonl"):
            (work / filename).unlink()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("root", type=Path)
    p.add_argument("worktree", type=Path)
    p.add_argument("mode", choices=("walking", "running", "cycling"))
    p.add_argument("--cell", action="append", help="Engineering check or targeted retry")
    p.add_argument("--batch-size", type=int, default=8)
    p.add_argument("--worker", type=int, default=0)
    p.add_argument("--workers", type=int, default=1)
    p.add_argument("--limit-batches", type=int)
    p.add_argument("--start", type=int, default=0)
    a = p.parse_args()
    if not 0 <= a.worker < a.workers or a.batch_size < 1 or a.start < 0:
        p.error("Invalid worker partition")
    if PIN != EXPERIMENT_RUNTIME or git(a.worktree, "rev-parse", "HEAD") != PIN:
        p.error("Use the frozen experimental runtime")
    root = a.root.resolve()
    frozen_manifest = load(RESEARCH / "exhaustive_primary_input_manifest.json")
    if load(root / "input_manifest.json") != frozen_manifest:
        raise ValueError("Primary manifest differs from its tracked freeze")
    if digest(root / "matrix/index.json") != load(RESEARCH / "exhaustive_execution_plan.json")["matrix_index_sha256"]:
        raise ValueError("Configuration index differs from its tracked freeze")
    frozen = frozen_manifest[a.mode]
    if digest(root / f"{a.mode}.jsonl") != frozen["input_sha256"]:
        raise ValueError("Primary sensor bytes differ")
    all_rows = list(registry(root, a.mode))
    selected = [c for c in all_rows if c["id"] in a.cell] if a.cell else all_rows[a.start:]
    if not selected or (a.cell and len(set(a.cell)) != len(selected)):
        raise ValueError("Unknown or empty configuration subset")
    own = (b for i, b in enumerate(partition(selected, a.batch_size)) if i % a.workers == a.worker)
    for batch in itertools.islice(own, a.limit_batches):
        save_batch(root, a.worktree.resolve(), a.mode, batch, frozen)


if __name__ == "__main__":
    main()
