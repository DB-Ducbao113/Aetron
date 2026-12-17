"""Use the registered factor substitutions only inside detached replay worktrees."""

import argparse
import json
from pathlib import Path
import subprocess
from time import monotonic

from dataset import sha256
from factorial_run import CORE, EKF, PIN, RECORD, WORKOUT, Experiment, record, use_witness
from replay import TEST, edit, replace, run
IOD_CLASSIFIER = "lib/features/iod/domain/services/iod_composite_classifier.dart"
STOP_INTERFACE = WORKOUT + "stop_detection/stop_detector_interface.dart"
ZHENG = WORKOUT + "stop_detection/zheng_stay_point_detector.dart"


class GlobalExperiment(Experiment):
    def __init__(self, cell):
        super().__init__(cell)
        self.flutter_defines = (
            f"--dart-define=FLOWFIT_ENABLE_TRAJECTORY_PREPROCESSING={str(cell['preprocess'] == 'p01').lower()}",
            f"--dart-define=FLOWFIT_ENABLE_GPS_QUALITY_GATE={str(cell['quality'] == 'adaptive').lower()}",
            f"--dart-define=FLOWFIT_ENABLE_TRAJECTORY_RECONSTRUCTION={str(cell['reconstruction'] != 'disabled').lower()}",
        )
        self.receipt["flutter_defines"] = self.flutter_defines

    def install(self, stack, checkout, test, env):
        test = super().install(stack, checkout, test, env)
        mode = self.cell["mode"]
        changed = {}
        def patch(path, template):
            edit(stack, checkout, path, template)
            changed[path] = sha256(checkout / path)

        def combined(s):
            if mode != "cycling":
                s = record(s, checkout, "cycling")
            if mode != "running":
                s = record(s, checkout, "running")
            s = use_witness(s, STOP_INTERFACE, ZHENG)
            s = replace(s, "  final _factorialImm = ImmStopDetector(",
                        "  final StopDetector _factorialImm = factorialIs('motion', 'zheng')\n"
                        "    ? ZhengStayPointDetector(thetaDMeters: 100, thetaT: const Duration(seconds: 120))\n"
                        "    : ImmStopDetector(")
            s = replace(s, "if (factorialIs('motion', 'imm') &&",
                        "if (!factorialIs('motion', 'gps_stationary') &&")
            s = replace(s, "factorialHit('motion_imm_fix');",
                        "factorialHit('motion_' + (factorialCell['motion'] as String) + '_fix');")
            # Detached 661f85e3 uses the historical selector API.
            s = replace(s, "  final estimator = factorialCell['estimator'] as String?;",
                        """  final estimator = factorialCell['estimator'] as String?;
  if (estimator == 'fixed_alpha') {
    return GpsSmoothingService(algorithm: GpsFilterAlgorithm.fixedAlpha, enableGnssCorrection: false);
  }
  if (estimator == 'raw') return GpsSmoothingService(ekf: _AcceptedRawDisplayFilter());""")
            # Counter at the actual point where streaming trajectory admission receives observations.
            s = replace(s, "    final rawSample = TrajectoryRawSample(",
                        "    factorialHit(kEnableTrajectoryPreprocessing ? 'p01_offered' : 'legacy_offered');\n"
                        "    factorialHit(kEnableGpsQualityGate ? 'quality_adaptive' : 'quality_stock');\n"
                        "    final rawSample = TrajectoryRawSample(")
            return s + """
class _AcceptedRawDisplayFilter extends ExtendedKalmanFilter {
  @override
  EkfEstimate update({
    required LatLng measurementPoint, required double accuracyMeters,
    required double timeDeltaSec, double? speedMs, double? headingDeg, String? activityType,
  }) {
    factorialHit('state_raw_update');
    return EkfEstimate(
      position: measurementPoint,
      speedMs: speedMs ?? 0,
      headingDeg: headingDeg ?? 0,
      positionVariance: accuracyMeters * accuracyMeters,
      isMeasurementApplied: true,
    );
  }
}
"""

        patch(RECORD + "record_providers.dart", combined)
        if mode != "cycling":
            from factorial_run import ekf, finalizer
            patch(RECORD + "workout_session_finalizer.dart", finalizer)
            patch(EKF + "extended_kalman_filter.dart", ekf)
            patch(EKF + "innovation_adaptive_filter.dart", lambda s: replace(
                replace(use_witness(s), "    if (enableIae && _innovations.length >= windowSize) {",
                        "    if (enableIae && _innovations.length >= windowSize) {\n      factorialHit('iae_window');"),
                "    if (enableIgg3) {", "    if (enableIgg3) {\n      factorialHit('igg3_weight');"))
            patch(WORKOUT + "gnss_correction/adaptive_gnss_correction_engine.dart", lambda s: replace(
                use_witness(s), "    // Robust input validation and numerical sanitization",
                "    factorialHit(enableInnovationGating ? 'p02_adaptive' : 'p02_fixed');\n"
                "    // Robust input validation and numerical sanitization"))
        if mode == "walking":
            test = replace(test, "useOxfordReference: factorialIs('detector', 'oxford') ? true : null,",
                           "useOxfordReference: factorialIs('detector', 'oxford') ? true :\n"
                           "        factorialIs('detector', 'oxford_stream') ? false : null,")
            patch(CORE + "step_tracking_service.dart", lambda s: replace(
                s, "_activeResearchAdapter = useResearchImu",
                "_activeResearchAdapter = useResearchImu && !factorialIs('detector', 'native')"))
            if self.cell.get("lane") == "gnss_only":
                patch(WORKOUT + "workout_tracking_engine.dart", lambda s: replace(
                    use_witness(s), "  bool supportsStepFallback(String activityType) {",
                    "  bool supportsStepFallback(String activityType) {\n"
                    "    if (factorialIs('lane', 'gnss_only')) return false;"))
        if mode != "running":
            test = use_witness(test, IOD_CLASSIFIER)
            test = replace(test, "iodStorageProvider.overrideWithValue(MemoryIod()),",
                           "iodStorageProvider.overrideWithValue(MemoryIod()),\n"
                           "    if (factorialIs('iod', 'magio')) "
                           "iodClassifierProvider.overrideWithValue(IodCompositeClassifier.magIoResearch()),")
            test = replace(test, "Future<void> appendRecord(IodRecordEntry entry) async {}",
                           "Future<void> appendRecord(IodRecordEntry entry) async {\n"
                           "    factorialHit('iod_model:' + entry.prediction.modelVersion);\n  }")
        test = replace(test, "iodStorageProvider.overrideWithValue(MemoryIod()),",
                       "iodStorageProvider.overrideWithValue(MemoryIod()),\n"
                       "    if (factorialIs('iod', 'ios_hmm')) "
                       "iodClassifierProvider.overrideWithValue(IodCompositeClassifier.iosMultiSensor()),")
        test = replace(test, "  factorialStart(start);", "  factorialStart(start);\n  final hostTimer = Stopwatch()..start();")
        test = replace(test, "      'factorial_calls': factorialCalls,", """      'factorial_calls': factorialCalls,
      'host_record_save_us': hostTimer.elapsedMicroseconds,
      'offered_events': events.length,""")
        if self.cell.get("cadence_probe"):
            test = replace(test, "  final states = <List<Object?>>[];",
                           "  final states = <List<Object?>>[];\n  final cadenceEpochs = <List<Object?>>[];")
            test = replace(test, "        if (captureStates) {", """        if ((track['id'] as String).startsWith('OxfordWPD/')) {
          final state = container.read(workoutSessionProvider);
          cadenceEpochs.add([platformTurn.inMicroseconds,
            sensors.service.isCadenceAvailable ? state.currentCadenceSpm : null]);
        }
        if (captureStates) {""")
            test = replace(test, "      'factorial_calls': factorialCalls,",
                           "      'factorial_calls': factorialCalls,\n      'cadence_epochs': cadenceEpochs,")
        self.receipt["instrumented_sources"].update(changed)
        from hashlib import sha256 as digest
        self.receipt["instrumented_sources"][TEST] = digest(test.encode()).hexdigest()
        return test


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("cycling", "walking", "running"))
    parser.add_argument("inputs", type=Path)
    parser.add_argument("checkout", type=Path)
    parser.add_argument("registry", type=Path)
    parser.add_argument("--cell", action="append")
    parser.add_argument("--manifest", type=Path, help="Frozen input manifest for the global screen")
    args = parser.parse_args()
    root = args.inputs.resolve()
    registry = json.loads(args.registry.read_text())
    registered = registry["modes"][args.mode]["registered_screen_cells"]
    generated = json.loads((root / "input_manifest.json").read_text())
    frozen = json.loads(args.manifest.read_text()) if args.manifest else registry.get("input_manifest", generated)
    if generated != frozen:
        raise ValueError("Generated input manifest differs from the frozen manifest")
    frozen = frozen[args.mode]
    source = root / f"{args.mode}.jsonl"
    if sha256(source) != frozen["input_sha256"]:
        raise ValueError("Experimental input checksum does not match the registry")
    cells = [c for c in registered if not args.cell or c["id"] in args.cell]
    isar = Path.home() / ".pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib"
    failures = []
    for cell in cells:
        out = root / "runs" / cell["id"]
        out.mkdir(parents=True, exist_ok=True)
        receipt = out / "post-receipt.json"
        if receipt.is_file():
            old = json.loads(receipt.read_text())
            if not (old["runtime_sha"] == PIN and old["cell"] == cell and
                    old["input_sha256"] == frozen["input_sha256"] and
                    old["host_result_sha256"] == sha256(out / "post-results.jsonl")):
                raise ValueError(f"Mismatched existing receipt: {out}")
            continue
        start = monotonic()
        try:
            print(cell["id"], flush=True)
            run(args.checkout.resolve(), "post", "flutter", "deno", source, out, isar,
                experiment=GlobalExperiment(cell))
        except (ValueError, subprocess.CalledProcessError) as e:
            failures.append(cell["id"])
            print(e, flush=True)
        finally:
            (out / "host_wall_seconds.txt").write_text(f"{monotonic() - start:.3f}\n")
    if failures:
        raise SystemExit(f"Failed cells: {failures}")


if __name__ == "__main__":
    main()
