"""Revision-pinned Aetron host engine bridge using Flutter's real Dart runtime.

This deliberately invokes Aetron's existing WorkoutTrackingEngine and
GpsSmoothingService (and the current RuleBasedEnvironmentClassifier). It does
not approximate them in Python. It runs one disposable test harness per batch,
without modifying production sources, and never sends reference labels/tracks.
"""

from __future__ import annotations

from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
PRE_PIN = "52b774a877fb0898836e82a51ec6a774a5af9246"
REGISTRY = {
    # PRE pin is documented by FINAL_ALGORITHM_SUMMARY, but may not be the
    # exact original thesis submission source. Keep that distinction explicit.
    "historical-pre-52b774": PRE_PIN,
    "pre-thesis": PRE_PIN,
    "full-thesis": None,  # current checked-out engineering revision, not frozen
}


def _git(checkout: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(checkout), *args],
                                   text=True, stderr=subprocess.PIPE).strip()


def _digest(value: dict) -> str:
    return hashlib.sha256(json.dumps(value, sort_keys=True,
                                     separators=(",", ":")).encode()).hexdigest()


def engine_info(engine_id: str, checkout: Path) -> dict:
    if engine_id not in REGISTRY:
        raise ValueError(f"Unregistered engine revision: {engine_id}; available {list(REGISTRY)}")
    revision = REGISTRY[engine_id]
    freeze_path = checkout / "docs/research/FINAL_ENGINE_FREEZE.json"
    freeze = json.loads(freeze_path.read_text()) if revision is None and freeze_path.exists() else None
    if revision is None and freeze is None and _git(checkout, "status", "--porcelain", "--untracked-files=all"):
        raise ValueError("Full-thesis engine source is dirty; commit source before revision-attributed execution")
    if freeze is not None:
        revision_pin = freeze["runtime_commit"]
        changed = _git(checkout, "diff", "--name-only", revision_pin, "--", "lib", "ios", "android", "backend")
        untracked = _git(checkout, "ls-files", "--others", "--exclude-standard", "--", "lib", "ios", "android", "backend")
        if changed or untracked:
            raise ValueError("Frozen engine source differs from runtime receipt: " + changed + untracked)
    commit = _git(checkout, "rev-parse", revision or (freeze["runtime_commit"] if freeze else "HEAD"))
    if revision and not _git(checkout, "cat-file", "-t", commit) == "commit":
        raise ValueError("Historical engine source commit is unavailable")
    is_pre = revision is not None
    config = {
        "code_path": "WorkoutTrackingEngine + GpsSmoothingService" +
                     ("" if is_pre else " + RuleBasedEnvironmentClassifier"),
        "clock": "deterministic_observed_capture",
        "smoother": "historical_fixed_alpha" if is_pre else "walking_caramaschi1d_running_adaptive_iir_cycling_lissner_causal_v1",
        "scope": "native_domain_without_platform_or_mobile_ui",
        "pre_thesis_exact_submission_source": False if is_pre else None,
    }
    if freeze is not None:
        config["selected_configuration"] = freeze["configuration"]
    return {"engine_id": engine_id, "commit": commit,
            "algorithm_version": (
                "Aetron PRE confidence-fixed-alpha @ 52b774a"
                if is_pre else "Aetron adaptive tracking domain @ "+commit[:12]),
            "configuration": config, "config_hash": _digest(config),
            "status": "HISTORICAL_PRE_PROXY" if is_pre else ("FROZEN_SCOPED_SYSTEM_BENCHMARK" if freeze else "UNFROZEN_DEVELOPMENT"),
            "source_provenance": (
                "docs/research/FINAL_ALGORITHM_SUMMARY.md PRE source audit"
                if is_pre else "checked-out research/adaptive-tracking Dart source"),
            "verified_as_original_pre_thesis_release": False if is_pre else None}


def _materialize_template(is_pre: bool) -> str:
    template = (HERE / "engine_replay.dart.in").read_text(encoding="utf-8")
    substitutions = {
        "@@SMOOTHER@@": "const GpsSmoothingService()" if is_pre
                        else "GpsSmoothingService.forActivity(activity)",
        "@@SPEED_ANCHOR@@": "" if is_pre else "smoother.anchorRunningSpeed(speed);",
        "@@RAW_GAP_ARG@@": "" if is_pre else "rawGpsGapDurationSec: rawGap,",
        "@@DISTANCE_RULE@@": (
            "if (decision.shouldAddDistance && gap == 0) "
            "meters += decision.segmentMeters;" if is_pre else
            "if (decision.shouldAddDistance && gap == 0 && !filtered.isStationary) {"
            "  if (smoother.algorithm == GpsFilterAlgorithm.adaptiveIirSpeed) {"
            "    meters += filtered.speedDistanceMeters ?? 0;"
            "  } else {"
            "    final from = smoothed;"
            "    if (from != null) meters += Geolocator.distanceBetween("
            "      from.latitude, from.longitude, filtered.smoothedPoint.latitude, filtered.smoothedPoint.longitude);"
            "  }"
            "}"
        ),
        "@@ENV_IMPORT@@": "" if is_pre else (
            "import 'package:fitness_exercise_application/core/services/environment_detector.dart';\n"
            "import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';"
        ),
        "@@ENV_SETUP@@": "" if is_pre else "final classifier = RuleBasedEnvironmentClassifier();",
        "@@ENV_STATUS@@": "'not_exercised'" if is_pre else "(activity == 'cycling' ? 'not_applicable_cycling' : 'rule_based_native')",
        "@@ENV_EVENT@@": "row['environment'] = null;" if is_pre else (
            "if (activity != 'cycling') { final s = IodSensorSnapshot("
            "timestamp: virtualDate(stamp),"
            "hasLightSensor: finite(event['ambient_lux']) != null,"
            "ambientLux: finite(event['ambient_lux']),"
            "hasGpsFix: finite(event['gps_horizontal_accuracy_m']) != null,"
            "horizontalAccuracy: finite(event['gps_horizontal_accuracy_m']),"
            "hasImuData: finite(event['magnetic_variance']) != null,"
            "magneticVariance: finite(event['magnetic_variance']),"
            "hasProximitySensor: finite(event['proximity_cm']) != null,"
            "proximityCm: finite(event['proximity_cm']),"
            "isNightTime: event['is_night_time'] == true,"
            ");"
            "final verdict = classifier.classify(s);"
            "row['environment'] = verdict.environment == TrackingEnvironment.detecting"
            " ? 'uncertain' : verdict.environment.name;"
            "row['reason'] = verdict.reason; }"
        ),
    }
    for key, value in substitutions.items():
        template = template.replace(key, value)
    if "@@" in template:
        raise ValueError("Unreplaced native engine template marker")
    return template


@contextmanager
def _checkout_for_revision(engine_id: str, checkout: Path):
    revision = REGISTRY[engine_id]
    if revision is None:
        yield checkout
        return
    with tempfile.TemporaryDirectory(prefix="aetron-system-pre-") as parent:
        location = Path(parent) / "checkout"
        subprocess.run(["git", "-C", str(checkout), "worktree", "add",
                        "--detach", str(location), revision], check=True,
                       capture_output=True, text=True)
        try:
            yield location
        finally:
            subprocess.run(["git", "-C", str(checkout), "worktree", "remove",
                            "--force", str(location)], check=False,
                           capture_output=True, text=True)


def _native_batch(engine_id: str, sessions: list[dict], checkout: Path) -> list[dict]:
    is_pre = REGISTRY[engine_id] is not None
    with _checkout_for_revision(engine_id, checkout) as target:
        with tempfile.TemporaryDirectory(prefix="aetron-system-batch-") as directory:
            scratch = Path(directory)
            input_path = scratch / "input.json"
            output_path = scratch / "output.json"
            input_path.write_text(json.dumps(sessions, allow_nan=False), encoding="utf-8")
            harness = target / "test/aetron_system_benchmark_replay_test.dart"
            if harness.exists():
                raise FileExistsError(f"Unexpected existing benchmark test: {harness}")
            try:
                harness.write_text(_materialize_template(is_pre), encoding="utf-8")
                if not (target / ".dart_tool/package_config.json").exists():
                    # External pub caches, never copy/modify app source modules.
                    command = ["flutter", "pub", "get", "--offline"]
                    init = subprocess.run(command, cwd=target, text=True,
                                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                          timeout=150)
                    if init.returncode:
                        raise RuntimeError("Flutter dependency resolution failed:\n"+
                                           init.stdout[-2500:])
                env = dict(os.environ)
                env["AETRON_BENCHMARK_INPUT"] = str(input_path)
                env["AETRON_BENCHMARK_OUTPUT"] = str(output_path)
                invocation = ["flutter", "test", "--no-pub",
                              "--concurrency=1", "--reporter=expanded",
                              "test/aetron_system_benchmark_replay_test.dart"]
                proc = subprocess.run(invocation, cwd=target, env=env,
                                      capture_output=True, text=True, timeout=300)
                if proc.returncode or not output_path.is_file():
                    raise RuntimeError("Aetron Flutter engine replay failed (code "+
                                       str(proc.returncode)+"):\n"+
                                       (proc.stdout+"\n"+proc.stderr)[-3800:])
                outputs = json.loads(output_path.read_text(encoding="utf-8"))
                if len(outputs) != len(sessions) or [
                        x.get("session_id") for x in outputs] != [
                        x.get("session_id") for x in sessions]:
                    raise ValueError("Native engine replay session IDs/order changed")
                return outputs
            finally:
                harness.unlink(missing_ok=True)


def run_batch(engine_id: str, sessions: list[dict], checkout: Path) -> list[dict]:
    engine_info(engine_id, checkout)
    # Immutable source checkout and label-free event view are caller contracts.
    return _native_batch(engine_id, sessions, checkout) if sessions else []


def run_engine(engine_id: str, session: dict, checkout: Path) -> dict:
    return run_batch(engine_id, [session], checkout)[0]
