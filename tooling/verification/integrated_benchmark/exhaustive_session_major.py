"""Compare a session-major replay prototype with the frozen batch adapter."""

import argparse
from hashlib import sha256
from itertools import islice, zip_longest
import json
from math import isfinite
from pathlib import Path
from statistics import median
from time import monotonic
from uuid import UUID

from exhaustive_primary import RESEARCH, digest, load
from exhaustive_run import BatchExperiment, registry, source_hash
from replay import TEST, replace, run


IMMUTABLE_INPUT = """Object? _immutableInput(Object? _, Object? value) => switch (value) {
  List<dynamic> list => UnmodifiableListView<dynamic>(list),
  Map<String, dynamic> map => UnmodifiableMapView<String, dynamic>(map),
  _ => value,
};
"""

SPOOL_OUTPUT = """Future<void> _assembleSpools(List<File> spools, File output) async {
  final sink = output.openWrite();
  try {
    for (final spool in spools) {
      await sink.addStream(spool.openRead());
    }
  } finally {
    await sink.close();
  }
}
"""
VARIABLE_FIELDS = [
    "host_record_save_us",
    "worker_input.workout.id",
    "worker_input.workout.client_research_result_json.session_id",
    "worker_input.workout.client_research_result_json.audit.preprocessing_latency_us_per_sample",
]

SESSION_MAJOR_PREFIX = """    final target = File(env['AETRON_INTEGRATED_RECORD']!);
    final schedules = jsonDecode(
      File(env['AETRON_EXHAUSTIVE_SCHEDULE']!).readAsStringSync(),
    ) as List;
    expect(schedules, isNotEmpty);
    final temporarySpools = await target.parent.createTemp('session-major-spools-');
    try {
      final spools = [
        for (var index = 0; index < schedules.length; index++)
          File('${temporarySpools.path}/$index.jsonl'),
      ];
      final sinks = spools.map((file) => file.openWrite()).toList(growable: false);
      var completed = 0;
      try {
        final lines = File(env['AETRON_INTEGRATED_INPUT']!).openRead()
            .transform(utf8.decoder).transform(const LineSplitter());
        await for (final line in lines) {
          final track = jsonDecode(line, reviver: _immutableInput) as Row;
          for (var index = 0; index < schedules.length; index++) {
            factorialCell = Map<String, dynamic>.from(schedules[index] as Map);
"""

SESSION_MAJOR_SUFFIX = """            sinks[index].writeln(jsonEncode(row));
            await sinks[index].flush();
          }
          if (++completed % 25 == 0) print('Replayed $completed tracks through all cells');
        }
        expect(completed, isPositive);
      } finally {
        for (final sink in sinks) {
          await sink.close();
        }
      }
      await _assembleSpools(spools, target);
    } finally {
      await temporarySpools.delete(recursive: true);
    }
"""


def session_major_harness(source):
    source = replace(source, "import 'dart:convert';", "import 'dart:collection';\nimport 'dart:convert';")
    source = replace(source, "void main() {", f"{IMMUTABLE_INPUT}\n{SPOOL_OUTPUT}\nvoid main() {{")
    sites = ("    final sink = File(env['AETRON_INTEGRATED_RECORD']!).openWrite();",
             "        diagnostics.clear();", "        sink.writeln(jsonEncode(row));", "  }, timeout:")
    if any(source.count(site) != 1 for site in sites):
        raise ValueError("Session-major transform does not match the frozen replay harness")
    start, row, end, tail = map(source.index, sites)
    if not start < row < end < tail:
        raise ValueError("Frozen replay harness changed its loop structure")
    row_body = "".join("    " + line for line in source[row:end].splitlines(keepends=True))
    return source[:start] + SESSION_MAJOR_PREFIX + row_body + SESSION_MAJOR_SUFFIX + source[tail:]


class SessionMajorExperiment(BatchExperiment):
    def install(self, stack, checkout, test, env):
        candidate = session_major_harness(super().install(stack, checkout, test, env))
        baseline = self.receipt["adapter_sha256"]
        instrumented = sha256(candidate.encode()).hexdigest()
        adapter = sha256(f"session-major-v1\n{baseline}\n{instrumented}".encode()).hexdigest()
        self.receipt.update(
            adapter_sha256=adapter,
            baseline_adapter_sha256=baseline,
            experiment="session_major_prototype",
            instrumented_sources={**self.receipt["instrumented_sources"], TEST: instrumented},
        )
        return candidate


def comparable_row(row, ids):
    # Raw artifacts retain both measured latencies and fresh session identity.
    # Compare stable behavior after verifying that identity still reconciles.
    if "host_record_save_us" in row:
        host_time = row["host_record_save_us"]
        if type(host_time) is not int or host_time < 0:
            raise ValueError("Invalid host replay duration")
        row["host_record_save_us"] = 0
    if row.get("failure") or row.get("worker_failure"):
        raise ValueError(f"Unsuccessful replay for {row.get('configuration_id')} / {row.get('id')}")
    if "worker_input" in row:
        workout = row["worker_input"]["workout"]
        workout_id = UUID(workout["id"])
        if workout_id.version != 4 or workout_id in ids:
            raise ValueError("Expected a unique UUID v4 for each persisted workout")
        ids.add(workout_id)
        workout["id"] = "recording-uuid"
        research = workout.get("client_research_result_json")
        if research and "session_id" in research:
            if UUID(research["session_id"]) != workout_id:
                raise ValueError("Research claim identity does not match the persisted workout")
            research["session_id"] = "recording-uuid"
        audit = research.get("audit") if research else None
        if isinstance(audit, dict) and audit.get("preprocessing_latency_us_per_sample") is not None:
            latency = audit["preprocessing_latency_us_per_sample"]
            if type(latency) not in (int, float) or not isfinite(latency) or latency < 0:
                raise ValueError("Invalid preprocessing latency per sample")
            audit["preprocessing_latency_us_per_sample"] = 0
    return json.dumps(row, sort_keys=True, separators=(",", ":"), allow_nan=False)


def compare_artifacts(control, candidate, *, expected=None, required_key=None):
    first_ids, second_ids = set(), set()
    with control.open() as baseline, candidate.open() as experiment:
        count = 0
        for count, (original, optimized) in enumerate(zip_longest(baseline, experiment), 1):
            if original is None or optimized is None:
                raise ValueError(f"Different artifact lengths at row {count}")
            left, right = json.loads(original), json.loads(optimized)
            left_key = left.get("configuration_id"), left.get("id")
            if expected is not None and (count > len(expected) or left_key != expected[count - 1]):
                raise ValueError(f"Unexpected roster at row {count}, configuration and workout {left_key}")
            if required_key and (not left.get(required_key) or not right.get(required_key)):
                raise ValueError(f"Missing {required_key} evidence at row {count}")
            if comparable_row(left, first_ids) != comparable_row(right, second_ids):
                raise ValueError(f"Replay differs at row {count}, configuration and workout {left_key}")
        if not count:
            raise ValueError("No replay rows to compare")
        if expected is not None and count != len(expected):
            raise ValueError(f"Verified {count} rows, expected {len(expected)}")
    return count


def timing_summary(client):
    host_times, preprocessing_latencies = [], []
    with client.open() as stream:
        for row in map(json.loads, stream):
            host = row.get("host_record_save_us")
            if host is not None:
                host_times.append(host)
            workout = row.get("worker_input", {}).get("workout", {})
            research = workout.get("client_research_result_json") or {}
            audit = research.get("audit") or {}
            latency = audit.get("preprocessing_latency_us_per_sample")
            if latency is not None:
                preprocessing_latencies.append(latency)
    return {"median_host_record_save_us": median(host_times) if host_times else None,
            "median_preprocessing_latency_us_per_sample": median(preprocessing_latencies)
            if preprocessing_latencies else None}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("primary", type=Path)
    parser.add_argument("detached_worktree", type=Path, help="Clean checkout dedicated to this comparison")
    parser.add_argument("output", type=Path, help="New experimental directory outside the campaign store")
    parser.add_argument("mode", choices=("walking", "running", "cycling"))
    parser.add_argument("--cell", action="append", required=True)
    parser.add_argument("--first-tracks", type=int, help="Terminal smoke only. Omit to replay the full cohort")
    parser.add_argument("--candidate-first", action="store_true", help="Reverse the paired replay order")
    args = parser.parse_args()
    primary, output = args.primary.resolve(), args.output.resolve()
    if output.is_relative_to(primary):
        parser.error("Keep this unaccepted prototype outside the live campaign store")
    if args.first_tracks is not None and args.first_tracks < 2:
        parser.error("Session-major smoke needs at least two workouts")
    manifest = load(RESEARCH / "exhaustive_primary_input_manifest.json")
    plan = load(RESEARCH / "exhaustive_execution_plan.json")
    if (load(primary / "input_manifest.json") != manifest
            or digest(primary / "matrix/index.json") != plan["matrix_index_sha256"]):
        raise ValueError("Frozen primary or registry manifest differs")
    requested = set(args.cell)
    cells = [cell for cell in registry(primary, args.mode) if cell["id"] in requested]
    if len(requested) < 2 or len(cells) != len(requested) or len(cells) != len(args.cell):
        parser.error("Choose at least two distinct registered cells for the same mode")
    source = primary / f"{args.mode}.jsonl"
    references = primary / f"{args.mode}-reference.json"
    expected_input = manifest[args.mode]
    if digest(source) != expected_input["input_sha256"] or digest(references) != expected_input["reference_sha256"]:
        raise ValueError("Frozen input or reference digest differs")
    workouts = list(load(references))[:args.first_tracks]
    expected = [(cell["id"], workout) for cell in cells for workout in workouts]
    output.mkdir(parents=True)
    if args.first_tracks is not None:
        with source.open("rb") as archive, (output / "smoke.jsonl").open("wb") as smoke:
            smoke.writelines(islice(archive, args.first_tracks))
        source = output / "smoke.jsonl"
    schedule = output / "schedule.json"
    schedule.write_text(json.dumps(cells))
    library = Path.home() / ".pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib"
    wall = {}
    arms = (("control", BatchExperiment), ("candidate", SessionMajorExperiment))
    for name, adapter in (reversed(arms) if args.candidate_first else arms):
        trial = output / name
        trial.mkdir()
        started = monotonic()
        run(args.detached_worktree.resolve(), "post", "flutter", "deno", source, trial, library,
            experiment=adapter(args.mode, schedule))
        wall[name] = monotonic() - started
    result = {"baseline_adapter_sha256": source_hash(), "input_sha256": digest(source),
              "cells": [cell["id"] for cell in cells], "full_cohort": args.first_tracks is None,
              "variable_fields": VARIABLE_FIELDS, "arm_order": list(wall), "wall_s": wall}
    try:
        result["exact_behavior_rows"] = {
            artifact: compare_artifacts(output / "control" / artifact, output / "candidate" / artifact,
                                        expected=expected, required_key=key)
            for artifact, key in (("post-client.jsonl", "worker_input"), ("post-results.jsonl", "worker"))
        }
        result["timing"] = {name: timing_summary(output / name / "post-client.jsonl") for name in wall}
    except ValueError as exc:
        result["failure"] = str(exc)
        raise
    finally:
        (output / "parity.json").write_text(json.dumps(result, indent=2) + "\n")
        print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
