"""Observe Group C on frozen SHL development inputs; never tune or supply truth."""

import argparse
from collections import Counter, defaultdict
from hashlib import sha256 as digest
import json
from pathlib import Path
from unittest.mock import patch

from dataset import sha256
from final_replay import ApplicationReplay, application_local_directory
from replay import CORE, HERE, TEST, dart_import, edit, replace, run
from shl_score import classification, reference_at, ENVIRONMENT, score_session, transitions

RESEARCH = HERE.parents[2] / "docs/research"
PIN = "5ce3e8404de5d2a4ab85b13097134c138ec90552"
WITNESS = CORE + "final_replay_witness.dart"


def records(path):
    with path.open() as stream:
        yield from map(json.loads, stream)


def verify_archive(root):
    published = json.loads((RESEARCH / "benchmark_1a_group_a_round1_20261205.json").read_text())
    proof = published["candidate"]["receipt"]
    manifest = json.loads((root / "input_manifest.json").read_text())
    checks = {
        "runtime": proof["runtime_sha"] == PIN,
        "input": sha256(root / "sensor-input.jsonl") == proof["input_sha256"],
        "results": sha256(root / "post-results.jsonl") == proof["host_result_sha256"],
        "receipt": json.loads((root / "post-receipt.json").read_text()) == proof,
        "reference": sha256(root / "reference.json") == manifest["reference_sha256"] ==
        "1ba807774baa64d649e76da5e0c2bfeba4eed38b24aa3e57427bb307f5f111ff",
    }
    if not all(checks.values()):
        raise ValueError(checks)
    return checks


def prepare(root, output):
    checks = verify_archive(root)
    refs = json.loads((root / "reference.json").read_text())
    chosen = {k: v for k, v in refs.items() if v["dataset"] == "SHL"}
    if len(chosen) != 88:
        raise ValueError("Frozen SHL roster differs")
    output.mkdir(parents=True, exist_ok=True)
    seen = set()
    with (output / "sensor-input.jsonl").open("w") as target:
        for row in records(root / "sensor-input.jsonl"):
            if row["id"] in chosen:
                if row["id"] in seen:
                    raise ValueError("Duplicate input session")
                seen.add(row["id"])
                # No label, profile, platform activity, counter or synthetic channel is added.
                target.write(json.dumps(row, separators=(",", ":"), allow_nan=False) + "\n")
    if seen != chosen.keys():
        raise ValueError("Missing input session")
    (output / "reference.json").write_text(json.dumps(chosen, allow_nan=False))
    manifest = {"parent_checks": checks, "ids": sorted(seen),
                "parent_input_sha256": sha256(root / "sensor-input.jsonl"),
                "input_sha256": sha256(output / "sensor-input.jsonl"),
                "reference_sha256": sha256(output / "reference.json"),
                "scope": "Observation-only fixed-source diagnostic, no candidate or new full Benchmark 1A"}
    (output / "input_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")


class GroupCTrace(ApplicationReplay):
    def install(self, stack, checkout, test, env):
        test = super().install(stack, checkout, test, env)
        edit(stack, checkout, WITNESS, lambda source: source + """
List<Map<String, Object?>> groupCEpochs = [];
Map<String, Object?> groupCParts = {};
""")
        witness = dart_import(WITNESS.removeprefix("lib/")) + "\n"

        def observe_controller(source):
            source = replace(source, "    final prediction = _classifier.predict(snapshot);", """
    groupCParts = {};
    final prediction = _classifier.predict(snapshot);
    groupCEpochs.add({
      't_us': snapshot.timestamp.difference(finalReplayOrigin!).inMicroseconds,
      'snapshot': snapshot.toJson(), 'prediction': prediction.toJson(),
      'parts': Map.of(groupCParts),
    });""")
            return witness + source

        edit(stack, checkout, "lib/features/iod/presentation/providers/iod_controller.dart", observe_controller)

        def observe_classifier(source):
            source = replace(source, "      final wImu = 0.45 * warmupScale;", """
      final wImu = 0.45 * warmupScale;
      groupCParts.addAll({'mlp_raw_out': pRaw, 'imu_out': pImuCal, 'imu_weight': wImu});""")
            source = replace(source, "    final state = pPostOutdoor >= 0.5", """
    groupCParts.addAll({'emission_out': emissionOutdoor, 'posterior_out': pPostOutdoor,
      'fast_transition': unambiguousGpsSignal, 'total_weight': totalWeight});
    final state = pPostOutdoor >= 0.5""")
            return witness + source

        edit(stack, checkout, "lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart", observe_classifier)
        test = replace(test, "    notifier.startWorkout(activity);", "    groupCEpochs = [];\n    notifier.startWorkout(activity);")
        test = replace(test, "      'gps_algorithm': audit['gps_algorithm'],",
                       "      'group_c_epochs': List.of(groupCEpochs),\n      'gps_algorithm': audit['gps_algorithm'],")
        self.receipt["group_c_observer"] = {
            "scope": "Pure observation of existing snapshots, predictions and live fusion intermediates",
            "harness_sha256": digest(test.encode()).hexdigest(),
            "controller_sha256": sha256(checkout / "lib/features/iod/presentation/providers/iod_controller.dart"),
            "classifier_sha256": sha256(checkout / "lib/features/iod/domain/services/ios_multisensor_iod_classifier.dart"),
        }
        self.receipt["probes"][TEST] = digest(test.encode()).hexdigest()
        self.receipt["probes"][WITNESS] = sha256(checkout / WITNESS)
        return test


def summarize(root, traced, output):
    checks = verify_archive(root)
    refs = json.loads((root / "reference.json").read_text())
    refs = {k: v for k, v in refs.items() if v["dataset"] == "SHL"}
    original = {r["id"]: r for r in records(root / "post-results.jsonl") if r["id"] in refs}
    receipt = json.loads((traced / "post-receipt.json").read_text())
    checks["trace_pin"] = receipt["runtime_sha"] == PIN
    checks["trace_hash"] = receipt["host_result_sha256"] == sha256(traced / "post-results.jsonl")
    checks["trace_input"] = receipt["input_sha256"] == sha256(traced / "sensor-input.jsonl")
    checks["trace_roster"] = json.loads((traced / "reference.json").read_text()) == refs
    selected_input = digest()
    selected_ids = set()
    for source in records(root / "sensor-input.jsonl"):
        if source["id"] in refs:
            if source["id"] in selected_ids:
                raise ValueError("Duplicate parent input session")
            selected_ids.add(source["id"])
            selected_input.update((json.dumps(source, separators=(",", ":"), allow_nan=False) + "\n").encode())
    checks["trace_matches_parent_inputs"] = (
        selected_ids == refs.keys() and selected_input.hexdigest() == receipt["input_sha256"])
    checks["final_observer_harness_hash"] = receipt["probes"][TEST] == receipt["group_c_observer"]["harness_sha256"]
    totals = defaultdict(Counter)
    strata = defaultdict(Counter)
    values = defaultdict(list)
    boundary = defaultdict(Counter)
    seen = set()
    for row in records(traced / "post-results.jsonl"):
        key = row["id"]
        if key in seen or key not in refs:
            raise ValueError("Unexpected or duplicate traced session")
        seen.add(key)
        old = original[key]
        # Timing/performance fields are excluded; measured results and source clocks must agree.
        for field in ("states", "epochs", "client", "worker", "sources", "auto_pause_entries", "motion_intervals", "step_distance_m", "cadence_epochs", "gps_algorithm", "reconstruction_method", "timed_reconstruction"):
            if row.get(field) != old.get(field):
                raise ValueError(f"Observation changed {key}: {field}")
        ref = refs[key]["shl"]
        counts, decisions, availability, _, _, epochs = score_session(row, **ref)
        for task, counter in counts.items():
            totals[task].update(counter)
        totals["decisions"].update(decisions)
        totals["available"].update(availability)
        for task, sequence in epochs.items():
            events, _ = transitions(sequence)
            boundary[task].update(events)
        snapshots = {e["t_us"]: e for e in row["group_c_epochs"]}
        if len(snapshots) != len(row["group_c_epochs"]):
            raise ValueError("Duplicate classifier clock")
        for state in row["states"]:
            t = state[0]
            if t < 11_000_000:
                continue
            e = snapshots[t]
            if e["prediction"]["state"] != state[5]:
                raise ValueError("Snapshot and archived prediction differ")
            truth = ENVIRONMENT.get(reference_at(ref["labels"], ref["start"] + t // 1000))
            group = "all" if truth is None else "indoor" if truth else "outdoor"
            snapshot, parts = e["snapshot"], e["parts"]
            for scope in {"all", group}:
                c = strata[scope]
                c["epochs"] += 1
                c["prediction:" + state[5]] += 1
                c["model:" + e["prediction"]["model_version"]] += 1
                for sensor, present in e["prediction"]["sensor_availability"].items():
                    c["available:" + sensor] += int(present)
                c["speed_present"] += int(snapshot["speed"] is not None)
                c["positive_steps"] += int(snapshot["step_delta"] > 0)
                c["night"] += int(snapshot["is_night_time"] is True)
                if parts:
                    c["fusion_observed"] += 1
                    c["raw_mlp_outdoor"] += int(parts["mlp_raw_out"] >= 0.7) if "mlp_raw_out" in parts else 0
                    c["emission_outdoor"] += int(parts["emission_out"] >= 0.5)
                    c["posterior_outdoor"] += int(parts["posterior_out"] >= 0.5)
                    for name, val in parts.items():
                        if isinstance(val, (int, float)) and not isinstance(val, bool):
                            values[scope + ":" + name].append(val)
                reason = e["prediction"]["reasoning_summary"]
                for cue in ("MagIMU=", "MagIO=", "GPS(acc=", "GPS(blackout=", "Baro(dP="):
                    c["cue:" + cue] += int(cue in reason)
                accuracy = snapshot["horizontal_accuracy"]
                if snapshot["has_gps_fix"] and accuracy is not None:
                    tier = "le12" if accuracy <= 12 else "le25" if accuracy <= 25 else "lt42" if accuracy < 42 else "ge42"
                    c["gps_accuracy:" + tier] += 1
    checks["roster_88"] = seen == refs.keys() and len(seen) == 88
    checks["observer_preserves_all_archived_measurements"] = True
    expected = json.loads((RESEARCH / "benchmark_1a_group_a_round1_20261205.json").read_text())["candidate"]["cohorts"]["running"]["SHL"]
    scored = {k: classification(totals[k]) for k in ("gps_stationary", "iod_indoor", "terminal_moving")}
    checks["published_metrics"] = all(scored[k] == expected[v] for k, v in
                                      (("gps_stationary", "still"), ("iod_indoor", "indoor"), ("terminal_moving", "moving")))
    if not all(checks.values()):
        raise ValueError(checks)
    result = {"runtime": PIN, "scope": "Frozen development observation-only diagnostic; not a new selected configuration",
              "checks": checks, "trace_receipt": receipt, "sessions": len(seen), "classification": scored,
              "strata": dict(strata), "intermediates": {k: {"n": len(v), "min": min(v), "max": max(v), "mean": sum(v) / len(v)} for k, v in values.items()},
              "boundary_proxy": dict(boundary), "decisions": totals["decisions"],
              "runtime_changed": False, "protected_payloads_opened": 0,
              "benchmark_1b": "SEALED", "benchmark_2": "NOT TESTED"}
    output.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    prep = commands.add_parser("prepare")
    prep.add_argument("archive", type=Path); prep.add_argument("output", type=Path)
    trace = commands.add_parser("trace")
    trace.add_argument("input", type=Path); trace.add_argument("checkout", type=Path)
    score = commands.add_parser("summarize")
    score.add_argument("archive", type=Path); score.add_argument("trace", type=Path); score.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.command == "prepare":
        prepare(args.archive, args.output)
    elif args.command == "summarize":
        summarize(args.archive, args.trace, args.output)
    else:
        library = Path.home() / ".pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib"
        with patch("replay.local_directory", application_local_directory):
            run(args.checkout.resolve(), "post", "flutter", "deno", (args.input / "sensor-input.jsonl").resolve(),
                args.input.resolve(), library, experiment=GroupCTrace(PIN))


if __name__ == "__main__":
    main()
