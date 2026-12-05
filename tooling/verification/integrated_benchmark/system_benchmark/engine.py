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
    "full-thesis-74b190e": "74b190edf61bbd0d5612387dfbf68cede61d1efa",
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
    is_pre = engine_id in ("pre-thesis", "historical-pre-52b774")
    config = {
        "code_path": "WorkoutTrackingEngine + GpsSmoothingService" +
                     ("" if is_pre else " + RuleBasedEnvironmentClassifier") +
                     (" + AdaptiveSourceArbiter + AdaptiveDistanceLedger" if revision is None else ""),
        "clock": "deterministic_observed_capture",
        "smoother": "historical_fixed_alpha" if is_pre else "walking_caramaschi1d_running_adaptive_iir_cycling_lissner_causal_v1",
        "scope": "native_domain_without_platform_or_mobile_ui",
        "pre_thesis_exact_submission_source": False if is_pre else None,
    }
    if freeze is not None:
        config["selected_configuration"] = freeze["configuration"]
    if engine_id == 'full-thesis-74b190e':
        config['bridge_scope'] = 'exact_archived_74b190e_domain_bridge_without_Record_ledger'
        config['selected_configuration'] = json.loads(_git(checkout, 'show', revision + ':docs/research/FINAL_ENGINE_FREEZE.json'))['configuration']
    return {"engine_id": engine_id, "commit": commit,
            "algorithm_version": (
                "Aetron PRE confidence-fixed-alpha @ 52b774a"
                if is_pre else "Aetron adaptive tracking domain @ "+commit[:12]),
            "configuration": config, "config_hash": _digest(config),
            "status": "HISTORICAL_PRE_PROXY" if is_pre else ("FROZEN_SCOPED_SYSTEM_BENCHMARK" if freeze or revision else "UNFROZEN_DEVELOPMENT"),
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
            "var offeredMeters = 0.0;"
            "if (decision.shouldAddDistance && gap == 0 && !filtered.isStationary) {"
            "  if (smoother.algorithm == GpsFilterAlgorithm.adaptiveIirSpeed) { offeredMeters = filtered.speedDistanceMeters ?? 0; }"
            "  else if (smoothed != null) { offeredMeters = Geolocator.distanceBetween(smoothed.latitude, smoothed.longitude, filtered.smoothedPoint.latitude, filtered.smoothedPoint.longitude); }"
            "}"
            "if (!needsAnchor && lastAcceptedTime != null && gap == 0 && ledger.credit(DistanceSource.gps, startUs: lastAcceptedTime.difference(virtualDate(0)).inMicroseconds, endUs: at.difference(virtualDate(0)).inMicroseconds, meters: offeredMeters, receivedAtUs: at.difference(virtualDate(0)).inMicroseconds)) {"
            " row['credit_start_ms'] = lastAcceptedTime.difference(virtualDate(0)).inMicroseconds / 1000; row['credit_end_ms'] = stamp; row['credit_id'] = 'gps:${lastAcceptedTime.microsecondsSinceEpoch}:${at.microsecondsSinceEpoch}';"
            "}"
            "meters = ledger.distanceMeters;"

        ),
        "@@ENV_IMPORT@@": "" if is_pre else (
            "import 'package:fitness_exercise_application/core/services/environment_detector.dart';\n"
            "import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';"
        ),
        "@@ENV_HELPER@@": "" if is_pre else (HERE / "engine_environment.dart.in").read_text(),
        "@@ENV_SETUP@@": "" if is_pre else """
          final environment = ObservedEnvironment();
          final ledger = AdaptiveDistanceLedger(activityType: activity);
          final arbiter = AdaptiveSourceArbiter(activityType: activity);
          DateTime? gpsExpiresAt;
          void selectSourceAt(DateTime at) {
            final scene = switch (environment.current.environment) {
              TrackingEnvironment.indoor => MeasurementEnvironment.indoor,
              TrackingEnvironment.outdoor => MeasurementEnvironment.outdoor,
              _ => MeasurementEnvironment.uncertain,
            };
            final selected = arbiter.resolve(now: at, environment: scene,
              motionAvailable: false, active: !isPaused);
            final before = activeSource;
            activeSource = selected.name;
            final elapsedUs = at.difference(virtualDate(0)).inMicroseconds;
            ledger.updateSources(atUs: elapsedUs,
              gpsAvailable: selected == DistanceSource.gps, motionAvailable: false,
              environment: scene);
            if (before != activeSource) {
              sourceSwitches.add({'timestamp_ms': elapsedUs / 1000,
                'from_source': before, 'to_source': activeSource});
              needsAnchor = true; smoother.reset();
            }
          }
        """,
        "@@ENV_INGEST@@": "" if is_pre else """
          final observedAt = stamp is num ? virtualDate(stamp) : null;
          if (observedAt != null) {
            final deadline = gpsExpiresAt;
            // Clock expiration, not a fabricated measurement. Advance the
            // selected policy before a recovery fix can refresh its support.
            if (deadline != null && observedAt.isAfter(deadline) && activeSource == 'gps') selectSourceAt(deadline);
            selectSourceAt(observedAt);
          }
          if (activity != 'cycling') environment.observe(event);
          if (observedAt != null) selectSourceAt(observedAt);
          row['active_source'] = activeSource;
        """,
        "@@ENV_STATUS@@": "'not_exercised'" if is_pre else "(activity == 'cycling' ? 'not_applicable_cycling' : 'selected_rule_default')",
        "@@ENV_EVENT@@": "row['environment'] = null;" if is_pre else (
            "if (activity != 'cycling') { final verdict = environment.current; "
            "row['environment'] = verdict.environment == TrackingEnvironment.detecting ? 'uncertain' : verdict.environment.name; row['reason'] = verdict.reason; }"
        ),
        "@@SOURCE_IMPORT@@": "" if is_pre else (
            "import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';\n"
            "import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';"
        ),
        "@@SOURCE_PAUSE@@": "" if is_pre else (
            "arbiter.reset(); if (isPaused) { ledger.pause((finite(stamp)! * 1000).round()); } else { ledger.resume((finite(stamp)! * 1000).round()); }"
        ),
        "@@SOURCE_ADMISSION@@": "" if is_pre else (
            "final validDistance = (decision.type != TrackingGpsDecisionType.skip || decision.reason.name == 'tinySegment') && (activity != 'running' || speed >= 0);"
            "arbiter.observeGps(capturedAt: at, receivedAt: at, valid: validDistance, strong: validDistance && accuracy <= tracker.getInitialFixAccuracy(activity));"
            "if (validDistance) gpsExpiresAt = at.add(AdaptiveSourceArbiter.gpsFreshness).add(const Duration(microseconds: 1));"
            "selectSourceAt(at);"
            "if (activeSource != 'gps') { rejected++; row['rejected'] = true; row['reason'] = 'distance_source_unavailable'; row['active_source'] = activeSource; row['distance_m'] = meters; samples.add(row); continue; }"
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
    is_pre = engine_id in ("pre-thesis", "historical-pre-52b774")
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
                harness.write_text((HERE / "engine_74b190.dart.in").read_text() if engine_id == "full-thesis-74b190e" else _materialize_template(is_pre), encoding="utf-8")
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
