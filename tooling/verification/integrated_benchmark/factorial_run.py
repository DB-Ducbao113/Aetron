"""Run registered factorial cells inside the pinned Record and worker harness."""

import argparse
from hashlib import sha256
import json
from pathlib import Path
import random
import subprocess
from time import monotonic

from dataset import sha256 as file_sha256
import replay
from replay import CORE, HERE, IOD, RECORD, dart_import, edit, replace

WITNESS = CORE + "factorial_witness.dart"
WORKOUT = "lib/features/workout/domain/services/"
EKF = WORKOUT + "ekf/"
PIN = "661f85e33d2cb1dfb6f2cb720879072d46142a67"
STOP = WORKOUT + "stop_detection/imm_stop_detector.dart"


def use_witness(source, *paths):
    imports = [dart_import(p.removeprefix("lib/")) for p in (WITNESS, *paths)]
    return "\n".join(imports) + "\n" + source


def smoother():
    return """GpsSmoothingService _factorialSmoother() {
  final estimator = factorialCell['estimator'] as String?;
  if (estimator != null && estimator.startsWith('cartesian')) {
    return GpsSmoothingService(
      ekf: _CartesianReplayFilter(
        igg3: estimator.contains('igg3'),
        iae: estimator.contains('iae'),
      ),
    );
  }
  if (factorialIs('correction', 'p02_adaptations_off')) {
    return GpsSmoothingService(
      gnssCorrectionEngine: AdaptiveGnssCorrectionEngine(
        enableInnovationGating: false,
        enableAdaptiveCovarianceInflation: false,
        enableTurnRateNoiseScaling: false,
        enableHeadingDeadband: false,
        enableConsecutiveReanchor: false,
      ),
    );
  }
  return GpsSmoothingService();
}
"""


def record(source, checkout, mode):
    if mode == "cycling":
        original = checkout / "tooling/benchmark/gps_saved_distance_replay_test.dart"
        text = original.read_text()
        adapter = text[text.index("class _CartesianReplayFilter"):text.index("double sampledPathDistanceError")]
        adapter = replace(adapter, "    final result = _filter.update(", """    factorialHit('state_cartesian_update');
    final result = _filter.update(""")
        source = use_witness(source, WORKOUT + "gps_smoothing_service.dart",
                             EKF + "extended_kalman_filter.dart", EKF + "innovation_adaptive_filter.dart",
                             WORKOUT + "gnss_correction/adaptive_gnss_correction_engine.dart")
        marker = "  final GpsSmoothingService _gpsSmoothingService = GpsSmoothingService();"
        source = replace(source, marker, "  final GpsSmoothingService _gpsSmoothingService = _factorialSmoother();")
        return source + "\n" + smoother() + "\n" + adapter

    if mode == "walking":
        source = use_witness(source)
        source = replace(source, "    if (stepDecision.shouldActivateGpsFallback) {", """
    final prefersEnvironment = factorialIs('lane', 'environment') &&
        requiresGps && _trackingEngine.supportsStepFallback(state.activityType) &&
        !state.gpsFallbackActive && state.recordingSource == 'gps' &&
        _legacyEnvironmentHint == 'indoor' &&
        (_lastModeFlipTime == null ||
          _clock.now().difference(_lastModeFlipTime!) >= _kModeFlipCooldown);
    factorialHit('arbitration_supported_step');
    if (prefersEnvironment && !stepDecision.shouldActivateGpsFallback) {
      factorialHit('arbitration_environment_only');
    }
    if (stepDecision.shouldActivateGpsFallback || prefersEnvironment) {""")
        source = replace(source, "    final researchLength =\n", "    final proposedResearchLength =\n")
        return replace(source, "    final contribution = _trackingEngine.computeIndoorStepContribution(", """
    if (proposedResearchLength != null) factorialHit('step_length_renaudin_available');
    final researchLength = factorialIs('length', 'fallback') ? null : proposedResearchLength;
    factorialHit(researchLength == null ? 'step_length_fallback' : 'step_length_renaudin');
    final contribution = _trackingEngine.computeIndoorStepContribution(""")
    source = use_witness(source, STOP)
    source = replace(source, "  void _onPosition(Position position) {", """  final _factorialImm = ImmStopDetector(
    pStayStationary: 0.99, pStayMoving: 0.99, qMovingAccelStd: 0.5,
  );
  bool? _factorialImmStopped;

  void _onPosition(Position position) {
    _factorialImmStopped = null;""")
    source = replace(source, "    final rawSample = TrajectoryRawSample(", """    if (factorialIs('motion', 'imm') &&
        position.accuracy.isFinite && position.accuracy > 0 &&
        position.latitude.isFinite && position.longitude.isFinite) {
      _factorialImmStopped = _factorialImm.update(
        point: livePoint,
        timestamp: position.timestamp,
        accuracyMeters: position.accuracy,
        speedMs: position.speed >= 0 ? position.speed : null,
      ).isStopped;
      factorialHit('motion_imm_fix');
    } else {
      factorialHit('motion_current_fix');
    }

    final rawSample = TrajectoryRawSample(""")
    source = source.replace("isStationaryByGps: smoothingUpdate.isStationary,",
                            "isStationaryByGps: _factorialImmStopped ?? smoothingUpdate.isStationary,")
    source = source.replace("isStationaryByGps: true,", "isStationaryByGps: _factorialImmStopped ?? true,")
    # The controller is recreated at the beginning of every replay session.
    return source


def finalizer(source):
    source = use_witness(source)
    source = replace(source, "        final candidate = reconstructionEngine.reconstructTrajectory(", """        final chosenMethod = switch (factorialCell['reconstruction']) {
          'linear_chord' => ReconstructionMethod.linearChord,
          'monotone_pchip' => ReconstructionMethod.monotonePchip,
          'fritsch_carlson_s2' => ReconstructionMethod.fritschCarlsonS2,
          _ => reconstructionMethod,
        };
        factorialHit('reconstruction_called');
        final candidate = reconstructionEngine.reconstructTrajectory(""")
    source = replace(source, "              reconstructionMethod ??", "              chosenMethod ??")
    return replace(source, "          reconstructionResult = candidate;", """          reconstructionResult = candidate;
          factorialHit('reconstruction_persisted');
          factorialReconstruction = [
            for (final p in candidate.points) [
              p.timestamp.difference(factorialOrigin).inMicroseconds,
              p.point.latitude, p.point.longitude, p.isInterpolated, p.gapType.name,
            ],
          ];""")


def ekf(source):
    source = use_witness(source)
    return replace(source, "    final residual = Matrix4x4.identity() - gain;", """    final residual = Matrix4x4.identity() - gain;
    if (factorialIs('estimator', 'heading_simplified')) {
      factorialHit('state_heading_simplified_update');
      _p = residual * _p;
      _p.symmetrizeAndClamp();
      return;
    }
    factorialHit('state_heading_joseph_update');""")


def adapter(source):
    source = use_witness(source)
    for statement, label in (("steps += forestOak.addSample(sensorUs, event.x, event.y, event.z);", "oak_sample"),
                             ("final reference = _oxfordReference;", "oxford_dispatch")):
        if label == "oak_sample":
            source = replace(source, statement, f"factorialHit('{label}');\n      {statement}")
        else:
            source = replace(source, statement, statement + f"\n    if (reference != null) factorialHit('{label}');")
    return source


class Experiment:
    pin = PIN

    def __init__(self, cell):
        self.cell = cell
        self.receipt = {"cell": cell}

    def install(self, stack, checkout, test, env):
        mode = self.cell["mode"]
        env.update(TZ="UTC", AETRON_FACTORIAL_CELL=json.dumps(self.cell))
        patches = {
            WITNESS: lambda _: (HERE / "factorial_witness.dart.in").read_text(),
            RECORD + "record_providers.dart": lambda s: record(s, checkout, mode),
        }
        test = use_witness(test)
        if mode == "cycling":
            patches.update({
                RECORD + "workout_session_finalizer.dart": finalizer,
                EKF + "extended_kalman_filter.dart": ekf,
                EKF + "innovation_adaptive_filter.dart": lambda s: replace(
                    replace(use_witness(s), "    if (enableIae && _innovations.length >= windowSize) {",
                            "    if (enableIae && _innovations.length >= windowSize) {\n      factorialHit('iae_window');"),
                    "    if (enableIgg3) {", "    if (enableIgg3) {\n      factorialHit('igg3_weight');"),
                WORKOUT + "gnss_correction/adaptive_gnss_correction_engine.dart": lambda s: replace(
                    use_witness(s), "    // Robust input validation and numerical sanitization",
                    "    factorialHit(enableInnovationGating ? 'p02_adaptive' : 'p02_fixed');\n"
                    "    // Robust input validation and numerical sanitization"),
            })
        if mode == "walking":
            patches[CORE + "sensor/research_walking_step_sensor_adapter.dart"] = adapter
            patches[replay.PEDOMETER] = lambda s: use_witness(s).replace(
                "nativeCadenceStepsPerSec: sample.nativeCadenceStepsPerSec,",
                "nativeCadenceStepsPerSec: factorialCadence(sample.nativeCadenceStepsPerSec),")
            test = replace(test, "fallback: counter, rawStream: () => accel.stream,\n    ),",
                           "fallback: counter, rawStream: () => accel.stream,\n"
                           "      useOxfordReference: factorialIs('detector', 'oxford') ? true : null,\n    ),")
        if mode == "running":
            test = use_witness(test, "lib/features/iod/domain/services/iod_composite_classifier.dart").replace(
                dart_import(WITNESS.removeprefix("lib/")) + "\n", "", 1)
            test = replace(test, "iodStorageProvider.overrideWithValue(MemoryIod()),",
                           "iodStorageProvider.overrideWithValue(MemoryIod()),\n"
                           "    if (factorialIs('iod', 'magio')) "
                           "iodClassifierProvider.overrideWithValue(IodCompositeClassifier.magIoResearch()),")
            test = replace(test, "Future<void> appendRecord(IodRecordEntry entry) async {}",
                           "Future<void> appendRecord(IodRecordEntry entry) async {\n"
                           "    factorialHit('iod_model:' + entry.prediction.modelVersion);\n  }")
        test = replace(test, "  final start = clock.now();", "  final start = clock.now();\n  factorialStart(start);")
        test = replace(test, "    notifier.startWorkout(activity);", """
    if (track['height_cm'] case final num height) notifier.setUserProfile(heightCm: height.toDouble());
    notifier.startWorkout(activity);""")
        test = replace(test, "      expect(saved.distanceKm, entry.distanceKm);",
                       "      expect(saved.matchedRouteJson, entry.matchedRouteJson);\n"
                       "      expect(saved.distanceKm, entry.distanceKm);")
        test = replace(test, "      'sources': sources.toList(),", """      'sources': sources.toList(),
      'factorial_calls': factorialCalls,
      if (factorialReconstruction.isNotEmpty) 'timed_reconstruction': factorialReconstruction,
      'saved_route_status': row.routeMatchStatus,
      'step_distance_m': (jsonDecode(row.routeMatchMetricsJson) as Map)['step_distance_m'],""")
        test = test.replace("wall.elapsed < const Duration(seconds: 20)", "wall.elapsed < const Duration(seconds: 90)")
        for path, patch in patches.items():
            edit(stack, checkout, path, patch)
        self.receipt["instrumented_sources"] = {
            **{path: file_sha256(checkout / path) for path in patches},
            replay.TEST: sha256(test.encode()).hexdigest(),
        }
        return test


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("cycling", "walking", "running"))
    parser.add_argument("inputs", type=Path)
    parser.add_argument("checkout", type=Path)
    parser.add_argument("--cell")
    parser.add_argument("--flutter", default="flutter")
    parser.add_argument("--deno", default="deno")
    args = parser.parse_args()
    root = args.inputs.resolve()
    checkout = args.checkout.resolve()
    matrix = json.loads((root / "matrix.json").read_text())
    source = root / f"{args.mode}.jsonl"
    input_hash = file_sha256(source)
    if input_hash != matrix["input_sha256"][args.mode]:
        raise ValueError("Replay inputs differ from the registered hash")
    cells = [c for c in matrix["cells"] if c["mode"] == args.mode and (not args.cell or c["id"] == args.cell)]
    if not cells:
        parser.error("No registered cells selected")
    random.Random(matrix["randomization_seed"]).shuffle(cells)
    isar = Path.home() / ".pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib"
    failures = []
    for cell in cells:
        output = root / "runs" / cell["id"]
        output.mkdir(parents=True, exist_ok=True)
        receipt_path = output / "post-receipt.json"
        if receipt_path.is_file():
            receipt = json.loads(receipt_path.read_text())
            if (receipt["cell"] == cell and receipt["runtime_sha"] == PIN
                    and receipt["input_sha256"] == input_hash
                    and receipt["host_result_sha256"] == file_sha256(output / "post-results.jsonl")):
                continue
            raise ValueError(f"Existing replay receipt differs from the registry: {output}")
        print(cell["id"], flush=True)
        start = monotonic()
        try:
            replay.run(checkout, "post", args.flutter, args.deno, source, output, isar, experiment=Experiment(cell))
        except (ValueError, subprocess.CalledProcessError) as error:
            failures.append(cell["id"])
            print(error, flush=True)
        finally:
            (output / "host_wall_seconds.txt").write_text(f"{monotonic() - start:.3f}\n")
    if failures:
        raise SystemExit(f"Failed cells: {failures}")


if __name__ == "__main__":
    main()
