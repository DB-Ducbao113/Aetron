"""Replay the selected application defaults on the frozen development inputs."""

import argparse
from collections import Counter
from contextlib import ExitStack
from datetime import datetime
from hashlib import sha256 as digest
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from unittest.mock import patch

from dataset import sha256
from global_inputs import cases, load, motion, workout
from replay import CORE, HERE, RECORD, TEST, WORKER, dart_import, edit, git, local_directory, replace, run

MODES = ("walking", "running", "cycling")
RESEARCH = Path(__file__).resolve().parents[3] / "docs" / "research"
WITNESS = CORE + "final_replay_witness.dart"
FINALIZER = RECORD + "workout_session_finalizer.dart"

def application_local_directory(source):
    lookup = "final documents = await getApplicationDocumentsDirectory();"
    if lookup not in source:
        return local_directory(source)
    source = replace(source, "class LocalDB {", "Directory? integratedDbDirectory;\n\nclass LocalDB {")
    return replace(source, lookup,
                   "final documents = integratedDbDirectory ?? await getApplicationDocumentsDirectory();")


def verify_archive(root, registry):
    expected = load(RESEARCH / registry)["input_manifest"]
    if load(root / "input_manifest.json") != expected:
        raise ValueError(f"Frozen input manifest differs: {root}")
    for mode, stamps in expected.items():
        for suffix, digest in ((".jsonl", "input_sha256"), ("-reference.json", "reference_sha256")):
            if sha256(root / f"{mode}{suffix}") != stamps[digest]:
                raise ValueError(f"Frozen {mode} archive differs: {root}")
    return expected


def inertial_cohorts(data):
    hapt = load(RESEARCH / "wp09_results_20261201.json")["frozen_manifest"]["inputs"][0]
    for item in hapt["experiments"]:
        who, trial = item["subject"], item["experiment"]
        path = data / "hapt" / "extracted" / "RawData" / f"acc_exp{trial:02d}_user{who:02d}.txt"
        if sha256(path) != item["sha256"]:
            raise ValueError(f"HAPT source differs: {trial}")
        events = [motion(i * 20_000, raw=[float(v) * 9.80665 for v in line.split()])
                  for i, line in enumerate(path.read_text().splitlines())]
        yield "walking", workout(f"HAPT/{trial:02d}", "Walking", events, capture_states=True), {
            "dataset": "HAPT", "group": f"subject-{who:02d}",
            "activity_intervals_us": [[(start - 1) * 20_000, end * 20_000, label <= 3]
                                      for label, start, end in item["intervals"] if 1 <= label <= 6],
        }
    records = load(RESEARCH / "wp08_streaming_g04_manifest_20261201.json")["positive_author_source"]["inputs"][0]
    for trial, truth in enumerate((240, 343, 230, 183, 284), 11):
        path, = (data / "xu_step_counting_20261118").glob(f"{trial}*.txt")
        if sha256(path) != records["trial_source_sha256"][str(trial)]:
            raise ValueError(f"Xu Running source differs: {trial}")
        events = []
        for line in path.read_text().splitlines():
            if not line.strip():
                continue
            t, a, b, c = map(float, line.split())
            timestamp = round(t * 1_000_000)
            if not events or timestamp > events[-1][0]:
                events.append(motion(timestamp, raw=[a, b, c]))
        yield "running", workout(f"XuFlatRunning/{trial}", "Running", events), {
            "dataset": "XuFlatRunning", "group": f"trial-{trial}", "xu_reference_steps": truth,
        }


def prepare(development, auxiliary, output, data):
    frozen = verify_archive(development, "global_system_confirmation_registry.json")
    aux_frozen = verify_archive(auxiliary, "global_system_aux_registration.json")
    output.mkdir(parents=True, exist_ok=True)
    refs = {}
    aux_refs = load(auxiliary / "walking-reference.json")

    def emit(stream, track, mode, reference):
        if track.get("activity", "Walking").lower() != mode:
            raise ValueError(f"Wrong Record mode: {track['id']}")
        identifier = f"{mode}/{track['id']}"
        if identifier in refs:
            raise ValueError(f"Duplicate workout: {identifier}")
        refs[identifier] = reference
        track["id"] = identifier
        stream.write(json.dumps(track, separators=(",", ":"), allow_nan=False) + "\n")

    with (output / "sensor-input.jsonl").open("w") as stream:
        for mode in MODES:
            references = load(development / f"{mode}-reference.json")
            for track in cases(development / f"{mode}.jsonl"):
                identifier = track["id"]
                ref = references.pop(identifier)
                if ref["dataset"] == "OxfordWPD":
                    reference = aux_refs[identifier]
                    if ref["steps"] != reference["steps"] or ref["group"] != reference["group"]:
                        raise ValueError(f"Oxford reference differs: {identifier}")
                    ref = reference
                emit(stream, track, mode, ref)
            if references:
                raise ValueError(f"Unused {mode} references")
        for track in cases(auxiliary / "walking.jsonl"):
            ref = aux_refs[track["id"]]
            if ref["dataset"] in ("Cambridge", "PedEval"):
                emit(stream, track, "walking", ref)
        for mode, track, ref in inertial_cohorts(data):
            emit(stream, track, mode, ref)
    (output / "reference.json").write_text(json.dumps(refs, allow_nan=False))
    manifest = {
        "confirmation": frozen, "auxiliary": aux_frozen,
        "input_sha256": sha256(output / "sensor-input.jsonl"),
        "reference_sha256": sha256(output / "reference.json"),
        "windows": dict(Counter(key.split("/")[0] + "/" + ref["dataset"] for key, ref in refs.items())),
    }
    (output / "input_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(manifest["windows"], flush=True)


class ApplicationReplay:
    def __init__(self, pin):
        self.pin = pin
        self.receipt = {"application_defaults": True, "observation_only_probes": True}

    def worker_source(self, source):
        custody = (HERE / "postgres_gps_custody.ts").read_text().replace("export function", "function", 1)
        self.receipt["worker_gps_transport"] = "identical_postgres_sample_keys_v1"
        instrumented = custody + "\n" + replace(
            source, "const canonical = computeCanonicalMetrics(input);",
            "const canonical = computeCanonicalMetrics({...input, "
            "rawGpsPoints: projectIdenticalGpsRows(input.rawGpsPoints)});")
        self.receipt["worker_instrumentation_sha256"] = digest(instrumented.encode()).hexdigest()
        return instrumented

    def install(self, stack, checkout, test, env):
        env["TZ"] = "UTC"
        witness_import = dart_import(WITNESS.removeprefix("lib/")) + "\n"
        edit(stack, checkout, WITNESS, lambda _: """
DateTime? finalReplayOrigin;
List<List<Object?>> finalReplayTrajectory = [];
""")

        def observe(source):
            return witness_import + replace(
                source, "          reconstructionResult = candidate;", """
          reconstructionResult = candidate;
          if (finalReplayOrigin case final origin?) {
            finalReplayTrajectory = [
              for (final point in candidate.points)
                [point.timestamp.difference(origin).inMicroseconds, point.point.latitude,
                  point.point.longitude, point.isInterpolated, point.gapType.name],
            ];
          }""")

        edit(stack, checkout, FINALIZER, observe)
        test = witness_import + replace(
            test, "  final start = clock.now();", """
  final start = clock.now();
  finalReplayOrigin = start;
  finalReplayTrajectory = [];
  final hostTimer = Stopwatch()..start();
  final cadence = <List<Object?>>[];
""")
        test = replace(test, "        if (captureStates) {", """
        if ((track['id'] as String).startsWith('walking/OxfordWPD/')) {
          final state = container.read(workoutSessionProvider);
          cadence.add([platformTurn.inMicroseconds,
            sensors.service.isCadenceAvailable ? state.currentCadenceSpm : null]);
        }
        if (captureStates) {""")
        test = replace(test, "      expect(saved.distanceKm, entry.distanceKm);", """
      expect(saved.routeMatchMetricsJson, entry.routeMatchMetricsJson);
      expect(saved.matchedRouteJson, entry.matchedRouteJson);
      expect(saved.distanceKm, entry.distanceKm);""")
        test = replace(test, "    return {\n      'id': track['id'],", """
    final audit = jsonDecode(row.routeMatchMetricsJson) as Map;
    return {
      'id': track['id'],
      'gps_algorithm': audit['gps_algorithm'],
      'reconstruction_method': audit['reconstruction_method'],
      'step_distance_m': audit['step_distance_m'],
      'cadence_epochs': cadence,
      'host_record_save_us': hostTimer.elapsedMicroseconds,
      'offered_events': events.length,
      if (finalReplayTrajectory.isNotEmpty) 'timed_reconstruction': finalReplayTrajectory,""")
        self.receipt["probes"] = {
            TEST: digest(test.encode()).hexdigest(),
            FINALIZER: sha256(checkout / FINALIZER),
            WITNESS: sha256(checkout / WITNESS),
        }
        return test


def project_identical_gps_rows(points):
    """Apply the persisted GPS identity to identical Isar observations only."""
    by_key = {}
    for point in points:
        stamp = datetime.fromisoformat(point["timestamp"])
        if stamp.utcoffset() is None:
            raise ValueError("Archived GPS time must include a time zone")
        key = (stamp, point["latitude"], point["longitude"])
        first = by_key.setdefault(key, point)
        if point != {**first, "timestamp": point["timestamp"]}:
            raise ValueError("GPS key has different payloads; use the database custody replay")
    return list(by_key.values())


def replay_gps_custody(archive, checkout, output):
    """Re-run the pinned worker on the same Isar data after exact-key projection."""
    receipt = load(archive / "post-receipt.json")
    runtime = receipt["runtime_sha"]
    if git(checkout, "rev-parse", "HEAD") != runtime or git(checkout, "status", "--porcelain"):
        raise ValueError(f"GPS custody replay requires a clean checkout of {runtime}")
    control = archive / "post-results.jsonl"
    if sha256(control) != receipt["host_result_sha256"]:
        raise ValueError("Control host result differs from its receipt")
    archived_client = archive / "post-client.jsonl"
    projected_counts = Counter()
    summary = Counter()
    output.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output) as scratch, ExitStack() as stack:
        projected_input = Path(scratch) / "client.jsonl"
        projected_output = Path(scratch) / "worker.jsonl"
        with archived_client.open() as source, projected_input.open("w") as target:
            for line in source:
                row = json.loads(line)
                claim = row["worker_input"]
                points = claim["rawGpsPoints"]
                projected = project_identical_gps_rows(points)
                if len(projected) == len(points):
                    target.write(line)
                    continue
                projected_counts[row["id"]] += len(points) - len(projected)
                claim["rawGpsPoints"] = projected
                target.write(json.dumps(row, allow_nan=False) + "\n")
        if (checkout / WORKER).exists():
            raise ValueError(f"Instrumentation file already exists: {WORKER}")
        edit(stack, checkout, WORKER, lambda _: (HERE / "worker.ts.in").read_text())
        with projected_output.open("w") as target:
            subprocess.run(
                ["deno", "run", f"--allow-read={projected_input}", "--allow-env",
                 WORKER, str(projected_input)],
                cwd=checkout, stdout=target, check=True,
            )
        for previous, current in zip(cases(control), cases(projected_output), strict=True):
            identifier = previous["id"]
            before_worker = previous.pop("worker")
            after_worker = current.pop("worker")
            if previous != current:
                raise ValueError(f"GPS custody projection changed archived client data: {identifier}")
            if identifier not in projected_counts and before_worker != after_worker:
                raise ValueError(f"GPS custody projection changed worker result without duplicates: {identifier}")
            summary["paired_worker_results"] += 1
            summary["changed_worker_results"] += before_worker != after_worker
            summary["control_distance_disagreements"] += not before_worker["equal_at_mm"]
            summary["projected_distance_disagreements"] += not after_worker["equal_at_mm"]
        results = output / "gps-custody-results.jsonl"
        projected_output.replace(results)
    (output / "gps-custody-receipt.json").write_text(json.dumps({
        "worker_runtime_sha": runtime,
        "archived_isar_input_sha256": sha256(archived_client),
        "control_host_result_sha256": receipt["host_result_sha256"],
        "projected_host_result_sha256": sha256(results),
        "sessions_with_exact_duplicate_gps_rows": len(projected_counts),
        "duplicate_gps_rows_removed": projected_counts.total(),
        **summary,
    }, indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    prep = commands.add_parser("prepare")
    for name in ("development", "auxiliary", "output"):
        prep.add_argument(name, type=Path)
    prep.add_argument("--data", type=Path, default=Path("tooling/data"))
    execute = commands.add_parser("run")
    execute.add_argument("input", type=Path)
    execute.add_argument("checkout", type=Path)
    execute.add_argument("runtime")
    execute.add_argument("--manifest", type=Path, help="Registered mixed-activity input and reference hashes")
    custody = commands.add_parser("worker-gps-custody")
    for name in ("archive", "checkout", "output"):
        custody.add_argument(name, type=Path)
    args = parser.parse_args()
    if args.command == "prepare":
        prepare(args.development, args.auxiliary, args.output, args.data)
        return
    if args.command == "worker-gps-custody":
        replay_gps_custody(args.archive, args.checkout, args.output)
        return
    root = args.input.resolve()
    manifest = load(root / "input_manifest.json")
    if args.manifest and load(args.manifest) != manifest:
        raise ValueError("Prepared input and the registered mixed-activity manifest differ")
    source = root / "sensor-input.jsonl"
    if sha256(source) != manifest["input_sha256"]:
        raise ValueError("Prepared sensor stream differs from its receipt")
    worktree = args.checkout.resolve()
    isar = Path.home() / ".pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib"
    # Keep the frozen component/factorial replay module byte-identical.
    with patch("replay.local_directory", application_local_directory):
        run(worktree, "post", "flutter", "deno", source, root, isar,
            experiment=ApplicationReplay(args.runtime))


if __name__ == "__main__":
    main()
