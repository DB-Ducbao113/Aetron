"""Drive the pinned Record lifecycles and workers in clean detached worktrees."""

import argparse
from contextlib import ExitStack
import json
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

from dataset import PRE, POST, sha256

HERE = Path(__file__).resolve().parent
RECORD = "lib/features/workout/presentation/screens/record/"
CORE = "lib/core/services/"
COORDINATOR = RECORD + "workout_recording_coordinator.dart"
PEDOMETER = CORE + "step_tracking_service.dart"
LOCAL_DB = "lib/features/workout/data/local/local_db.dart"
IOD = "lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart"
PACKAGE = "package:fitness_exercise_application/"
TEST = "test/integrated_archive_host_replay_test.dart"
WORKER = "tooling/integrated_archive_worker.ts"
CLOCK_IMPORT = "import 'package:clock/clock.dart' as integrated_clock;\n"


def replace(source, target, value):
    if source.count(target) != 1:
        raise ValueError(f"Expected exactly one instrumentation site for {target!r}")
    return source.replace(target, value, 1)


def dart_import(path):
    return f"import '{PACKAGE}{path}';"


def harness(post):
    imports = ([] if not post else [
        CORE + "sensor/mock_step_sensor_adapter.dart", CORE + "sensor/research_walking_step_sensor_adapter.dart",
        CORE + "sensor/step_sensor_types.dart", IOD,
        "lib/features/iod/data/datasources/native_sensor_platform_channel.dart",
        "lib/features/iod/data/repositories/iod_experiment_storage.dart",
        "lib/features/iod/domain/models/iod_record_entry.dart",
        "lib/features/iod/presentation/providers/iod_controller.dart",
    ])
    extra = "import 'package:sensors_plus/sensors_plus.dart';" if post else "import 'package:pedometer/pedometer.dart';"
    values = {
        "IMPORTS": "\n".join([extra, *(dart_import(p.removeprefix("lib/")) for p in imports)]),
        "SENSORS": (HERE / ("sensors_post.dart.in" if post else "sensors_pre.dart.in")).read_text(),
        "SETUP": ("final iod = IodSensorAcquisitionService(now: clock.now, "
                  "nativeChannel: NativeSensorPlatformChannel(isAndroidOverride: false));") if post else
                 "integratedPersistGps = saveGps; integratedPersistStep = saveStep;",
        "COORDINATOR": "persistGps: saveGps, persistStep: saveStep, snapshotClock: clock.now," if post else "",
        "OVERRIDES": ("workoutRecordingClockProvider.overrideWithValue((now: clock.now, stopwatch: clock.stopwatch)),"
                      "\niodAcquisitionServiceProvider.overrideWithValue(iod),"
                      "\niodStorageProvider.overrideWithValue(MemoryIod()),") if post else "",
        "REQUIRE_ISAR": "true" if post else "false",
        "IOD_EPOCH": ("if (container.read(iodControllerProvider).latestSnapshot != null) "
                      "...[container.read(iodControllerProvider).currentPrediction.state.code, "
                      "container.read(iodControllerProvider).currentPrediction.sensorAvailability] "
                      "else ...[null, null]") if post else "...[null, null]",
        "MOTION_INTERVALS": "notifier.integratedMotionIntervals()" if post else "null",
        "CHECK_FALLBACK": ("if (activity == 'Walking' && hasCounter && !hasRawAccel) "
                           "expect(sensors.osDeliveries, isPositive, reason: 'Missing IMU must reach OS fallback');") if post else "",
        "DRAIN": "" if post else "await integratedRemoteSync;",
        "CLEANUP": "iod.dispose();" if post else "integratedPersistGps = null; integratedPersistStep = null;",
        "CLIENT": ("'coverage': (jsonDecode(row.routeMatchMetricsJson) as Map)['coverage'],"
                   "'xu_observations': (jsonDecode(row.routeMatchMetricsJson) as Map)['xu_detected_step_count'],") if post else "",
        "CLAIM": "'client_research_result_json': WorkoutRemoteDataSource.buildResearchResult(row)," if post else "",
    }
    return re.sub(r"@@(\w+)@@", lambda match: values[match[1]], (HERE / "record_replay.dart.in").read_text())


def stamp_substitution(source):
    # The clock package delegates to the FakeAsync zone. Only time primitives
    # are swapped. Timers and every policy branch use the original code.
    return CLOCK_IMPORT + source.replace("DateTime.now", "integrated_clock.clock.now").replace(
        "= Stopwatch();", "= integrated_clock.clock.stopwatch();")


def local_directory(source):
    source = replace(source, "class LocalDB {", "Directory? integratedDbDirectory;\n\nclass LocalDB {")
    return replace(source, "dir = await getApplicationDocumentsDirectory();",
                   "dir = integratedDbDirectory ?? await getApplicationDocumentsDirectory();")


def pre_record(source):
    source = replace(source, "class WorkoutSessionNotifier extends",
                     "Future<void>? integratedRemoteSync;\n\nclass WorkoutSessionNotifier extends")
    return replace(source, "unawaited(_syncSessionRemoteInBackground(",
                   "unawaited(integratedRemoteSync = _syncSessionRemoteInBackground(")


def post_record(source):
    return replace(source, "  final _motionAccounting = WorkoutMotionAccounting();",
                   """  final _motionAccounting = WorkoutMotionAccounting();

  Map<String, List<List<int>>> integratedMotionIntervals() {
    final snapshot = _motionAccounting.buildSnapshot(
      elapsedActiveUs: _stopwatch.elapsedMicroseconds,
      manualPausedUs: _pauseStopwatch.elapsedMicroseconds,
    );
    return {
      'moving': [for (final interval in snapshot.movingIntervalsUs)
        [interval.startUs, interval.endUs]],
      'stationary': [for (final interval in snapshot.stationaryIntervalsUs)
        [interval.startUs, interval.endUs]],
    };
  }""")


def pre_pedometer(source):
    source = replace(source, "/// Session-based", "Stream<StepCount>? integratedPedometerStream;\n\n/// Session-based")
    source = replace(source, "await ensurePermissionsOrThrow();",
                     "if (integratedPedometerStream == null) await ensurePermissionsOrThrow();")
    return replace(source, "Pedometer.stepCountStream.listen(",
                   "(integratedPedometerStream ?? Pedometer.stepCountStream).listen(")


def pre_persistence(source):
    source = replace(source, "class WorkoutRecordingCoordinator {",
                     "Future<void> Function(LocalGPSPoint)? integratedPersistGps;\n"
                     "Future<void> Function(LocalStepInterval)? integratedPersistStep;\n\n"
                     "class WorkoutRecordingCoordinator {")
    source = replace(source, "LocalDB.saveRawGpsPoint(localPoint)",
                     "(integratedPersistGps ?? LocalDB.saveRawGpsPoint)(localPoint)")
    return replace(source, "LocalDB.saveRawStepInterval(localInterval)",
                   "(integratedPersistStep ?? LocalDB.saveRawStepInterval)(localInterval)")


def post_iod(source):
    channels = {
        "UserAccel": ("UserAccelerometerEvent", "userAccelerometerEventStream"),
        "Gyro": ("GyroscopeEvent", "gyroscopeEventStream"),
        "Mag": ("MagnetometerEvent", "magnetometerEventStream"),
        "Pressure": ("BarometerEvent", "barometerEventStream"),
    }
    declarations = "".join(f"Stream<{event}>? integrated{name};\n" for name, (event, _) in channels.items())
    class_name = "class IodSensorAcquisitionService {"
    source = replace(source, class_name, declarations + "\n" + class_name)
    for name, (_, factory) in channels.items():
        source = replace(source, f"{factory}().listen(", f"(integrated{name} ?? {factory}()).listen(")
    return source


def git(checkout, *args):
    return subprocess.check_output(["git", *args], cwd=checkout, text=True).strip()


def edit(stack, checkout, name, transform):
    path = checkout / name
    original = path.read_bytes() if path.exists() else None
    if original is None:
        stack.callback(path.unlink, missing_ok=True)
    else:
        stack.callback(path.write_bytes, original)
    path.write_text(transform(original.decode() if original else ""), encoding="utf-8")


def run(checkout, arm, flutter, deno, source, out, isar_library, *, experiment=None):
    pin = experiment.pin if experiment else POST if arm == "post" else PRE
    if git(checkout, "rev-parse", "HEAD") != pin or git(checkout, "status", "--porcelain"):
        raise ValueError(f"{arm} requires a clean checkout of {pin}")
    if subprocess.run(["git", "symbolic-ref", "-q", "HEAD"], cwd=checkout).returncode == 0:
        raise ValueError(f"{arm} requires a detached checkout")
    if not (checkout / ".dart_tool/package_config.json").is_file():
        subprocess.run([flutter, "pub", "get"], cwd=checkout, check=True)
    client = out / f"{arm}-client.jsonl"
    env = dict(os.environ, AETRON_INTEGRATED_INPUT=str(source), AETRON_INTEGRATED_RECORD=str(client),
               AETRON_INTEGRATED_ISAR=str(isar_library))
    with ExitStack() as stack:
        env["AETRON_INTEGRATED_DB"] = stack.enter_context(TemporaryDirectory(prefix=f"{arm}-isar-", dir=out))
        edit(stack, checkout, LOCAL_DB, local_directory)
        for name in [PEDOMETER, CORE + "environment_detector.dart", COORDINATOR]:
            def patch(text):
                if arm == "pre" and name == PEDOMETER:
                    text = pre_pedometer(text)
                if arm == "pre" and name == COORDINATOR:
                    text = pre_persistence(text)
                return stamp_substitution(text)
            edit(stack, checkout, name, patch)
        if arm == "pre":
            edit(stack, checkout, RECORD + "record_providers.dart", lambda text: stamp_substitution(pre_record(text)))
        else:
            edit(stack, checkout, RECORD + "record_providers.dart", post_record)
            edit(stack, checkout, CORE + "sensor/research_walking_step_sensor_adapter.dart", stamp_substitution)
            edit(stack, checkout, IOD, post_iod)
        for name in (TEST, WORKER):
            if (checkout / name).exists():
                raise ValueError(f"Instrumentation file already exists: {name}")
        test_source = harness(arm == "post")
        if experiment:
            test_source = experiment.install(stack, checkout, test_source, env)
        edit(stack, checkout, TEST, lambda _: test_source)
        print(f"{arm} Record {pin}", flush=True)
        experiment_flags = getattr(experiment, "flutter_defines", ())
        with (out / f"{arm}-flutter.log").open("w") as log:
            subprocess.run([flutter, "test", "--no-pub", "--concurrency=1", "--reporter=expanded",
                            "--dart-define=FLOWFIT_DEBUG_LOCATION=false",
                            "--dart-define=FLOWFIT_DEBUG_MOCK_PLAYBACK=false", *experiment_flags, TEST],
                           cwd=checkout, env=env, stdout=log, stderr=subprocess.STDOUT, check=True)
        worker_source = (HERE / "worker.ts.in").read_text()
        if experiment and hasattr(experiment, "worker_source"):
            worker_source = experiment.worker_source(worker_source)
        edit(stack, checkout, WORKER, lambda _: worker_source)
        print(f"{arm} worker {pin}", flush=True)
        with (out / f"{arm}-results.jsonl").open("w") as output, (out / f"{arm}-worker.log").open("w") as log:
            subprocess.run([deno, "run", f"--allow-read={client}", "--allow-env", WORKER, str(client)],
                           cwd=checkout, stdout=output, stderr=log, check=True)
    if git(checkout, "status", "--porcelain"):
        raise RuntimeError(f"Unexpected modifications in {checkout}")
    (out / f"{arm}-receipt.json").write_text(json.dumps({"runtime_sha": pin, "input_sha256": sha256(source),
                                                        "debug_location": False, "debug_mock_playback": False,
                                                        "host_result_sha256": sha256(out / f"{arm}-results.jsonl"),
                                                        **(experiment.receipt if experiment else {})},
                                                       indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path, help="label-free JSONL from dataset.py")
    parser.add_argument("output", type=Path)
    parser.add_argument("--pre", type=Path)
    parser.add_argument("--post", type=Path)
    parser.add_argument("--flutter", default="flutter")
    parser.add_argument("--deno", default="deno")
    default_library = Path.home() / ".pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib"
    parser.add_argument("--isar-library", type=Path, default=default_library)
    args = parser.parse_args()
    if not args.isar_library.is_file():
        parser.error("provide the host Isar native library via --isar-library")
    if not args.pre and not args.post:
        parser.error("supply --pre and/or --post")
    args.output.mkdir(parents=True, exist_ok=True)
    for arm in ("pre", "post"):
        checkout = getattr(args, arm)
        if checkout:
            run(checkout.resolve(), arm, args.flutter, args.deno, args.input.resolve(), args.output.resolve(),
                args.isar_library.resolve())


if __name__ == "__main__":
    main()
