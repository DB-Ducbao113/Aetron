"""Replay the selected application defaults on the frozen development inputs."""

import argparse
from collections import Counter
from hashlib import sha256 as digest
import json
from pathlib import Path
from unittest.mock import patch

from dataset import sha256
from global_inputs import cases, load, motion, workout
from replay import CORE, RECORD, TEST, dart_import, edit, local_directory, replace, run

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
    args = parser.parse_args()
    if args.command == "prepare":
        prepare(args.development, args.auxiliary, args.output, args.data)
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
