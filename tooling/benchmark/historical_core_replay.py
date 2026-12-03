"""Paired GNSS replay through Record and the finalizer at historical Git pins.

Run in disposable detached checkouts with pinned Flutter dependencies resolved.
The only temporary source addition in each checkout exposes the existing Record
handler and finalizer to a Flutter test. Current runtime code is never edited.
"""
import argparse
import csv
import hashlib
import io
import json
import math
import os
from datetime import datetime, timedelta, timezone
from pathlib import Path, PurePosixPath
import statistics
import subprocess
from zipfile import ZipFile

from prepare_tu_wien_bike_reference import geographic, write_csv

PINS = {
    "pre": "52b774a877fb0898836e82a51ec6a774a5af9246",
    "transition": "1184c55f22a9a496a2f9026638dc77baea73efe3",
    "post": "0d58fc96e79688ec0bf278958c30136e7929760e",
}
RECORD = Path("lib/features/workout/presentation/screens/record/record_providers.dart")
TEST = Path("test/historical_core_audit_replay_test.dart")
MARKER = "  void _onPosition(Position position) {"

HOOK = '''
  // Appended by the historical audit in a detached checkout only.
  __CLOCK_FIELD__

  void historicalAuditStart(
    String activity,
    DateTime startedAt,
    DateTime Function() replayClock,
    Stopwatch replayStopwatch,
  ) {
    __PREPROCESSOR__
    state = WorkoutSessionState(
      status: RecordingState.active,
      activityType: activity,
      trackingMode: 'outdoor',
      modeDecisionLocked: true,
      startedAt: startedAt,
    );
  }

  void historicalAuditFix(Position position) => _onPosition(position);

  double historicalAuditSave(DateTime finishedAt) {
    _flushRouteBufferToState(force: true);
    final elapsed = finishedAt.difference(state.startedAt!).inSeconds;
    final finalization = _sessionFinalizer.finalize(
      state: state.copyWith(durationSeconds: elapsed, __ACTIVE_MS__),
      userId: 'historical-audit',
      finishedAt: finishedAt,
      caloriesBurned: 0,
      fallbackStrideLengthMeters: state.strideLengthMeters,
      trackingEngine: _trackingEngine,
      rawGpsPositions: List<Position>.unmodifiable(_rawGpsPositions),
      filteredRouteSegments: __SEGMENTS__,
      __ALGORITHM__
      __COVERAGE__
    );
    return finalization.session.distanceKm * 1000;
  }

'''
PREPROCESSOR = '''
    if (kEnableTrajectoryPreprocessing ||
        kEnableTrajectoryPreprocessingShadowMode) {
      _streamingPreprocessor = TrajectoryPreprocessor.forActivity(
        activity,
        debugLocationMode: kDebugLocationMode,
      ).createStreamingSession(
        enableQualityGate: kEnableGpsQualityGate,
        enableShadowMode: kEnableGpsQualityGateShadowMode,
      );
    }
    _stopwatch.start();'''

DART = r'''
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
__IOD_IMPORT__

class _DiscardTransport implements WorkoutRecordingCoordinator {
  @override
  dynamic noSuchMethod(Invocation call) {
    if ({
      #bufferRawGpsPoint,
      #queueLiveRouteSnapshot,
      #dispose,
    }.contains(call.memberName)) {
      return null;
    }
    return super.noSuchMethod(call);
  }
}

class _ReplayStopwatch implements Stopwatch {
  final DateTime Function() _now;
  DateTime? _startedAt;
  int _stored = 0;

  _ReplayStopwatch(this._now);

  @override
  bool get isRunning => _startedAt != null;

  @override
  int get frequency => Duration.microsecondsPerSecond;

  @override
  Duration get elapsed => Duration(microseconds: elapsedMicroseconds);

  @override
  int get elapsedTicks => elapsedMicroseconds;

  @override
  int get elapsedMicroseconds =>
      _stored + (_startedAt == null ? 0 : _now().difference(_startedAt!).inMicroseconds);

  @override
  int get elapsedMilliseconds => elapsed.inMilliseconds;

  @override
  void start() => _startedAt ??= _now();

  @override
  void stop() {
    _stored = elapsedMicroseconds;
    _startedAt = null;
  }

  @override
  void reset() {
    _stored = 0;
    if (isRunning) _startedAt = _now();
  }
}

final _record = StateNotifierProvider<WorkoutSessionNotifier, WorkoutSessionState>(
  WorkoutSessionNotifier.new,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('matched historical GNSS through the Record handler and finalizer', () {
    final files = Platform.environment;
    final input = jsonDecode(File(files['AETRON_HISTORICAL_INPUT']!).readAsStringSync()) as List;
    final output = <String, dynamic>{};
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) {};
    addTearDown(() => debugPrint = originalDebugPrint);

    for (final raw in input) {
      final data = raw as Map;
      final fixes = data['fixes'] as List;
      DateTime stamp(dynamic milliseconds) =>
          DateTime.fromMillisecondsSinceEpoch(milliseconds as int, isUtc: true);
      var now = stamp(fixes.first[0]);
      final container = ProviderContainer(overrides: [
        currentUserIdProvider.overrideWith((ref) => 'historical-audit'),
        workoutRecordingCoordinatorProvider.overrideWithValue(_DiscardTransport()),
        __POST_OVERRIDES__
      ]);
      try {
        final notifier = container.read(_record.notifier);
        notifier.historicalAuditStart(
          data['activity'] as String, now, () => now, _ReplayStopwatch(() => now),
        );
        final display = <List<num>>[];
        int? prior;
        for (final fix in fixes) {
          final time = fix[0] as int;
          expect(prior == null || time > prior, isTrue);
          prior = time;
          final captured = stamp(time);
          now = captured;
          double reading(int index) => (fix[index] as num).toDouble();
          notifier.historicalAuditFix(Position(
            timestamp: captured,
            latitude: reading(1),
            longitude: reading(2),
            accuracy: reading(3),
            speed: reading(4),
            heading: reading(5),
            altitude: reading(6),
            headingAccuracy: reading(7),
            speedAccuracy: reading(8),
            altitudeAccuracy: 0,
          ));
          final p = container.read(_record).smoothedCurrentLatLng;
          if (p != null) display.add([time, p.latitude, p.longitude]);
        }
        final live = container.read(_record).distanceMeters;
        final saved = notifier.historicalAuditSave(now);
        expect(live.isFinite && live >= 0 && saved.isFinite && saved >= 0, isTrue);
        output[data['case'] as String] = {
          'display': display, 'live_m': live, 'saved_m': saved,
        };
      } finally {
        container.dispose();
      }
    }
    File(files['AETRON_HISTORICAL_RESULT']!).writeAsStringSync(jsonEncode(output));
  });
}
'''
IOD_IMPORT = '''
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/repositories/iod_experiment_storage.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
'''
POST_OVERRIDES = '''
        workoutRecordingClockProvider.overrideWithValue((
          now: () => now,
          stopwatch: () => _ReplayStopwatch(() => now),
        )),
        iodAcquisitionServiceProvider.overrideWithValue(IodSensorAcquisitionService(now: () => now)),
        iodStorageProvider.overrideWithValue(IodExperimentStorage()),
'''


def sha(data):
    return hashlib.sha256(data).hexdigest()


def distance(a, b):
    lat1, lat2 = math.radians(a[0]), math.radians(b[0])
    dlat, dlon = lat2 - lat1, math.radians(b[1] - a[1])
    h = math.sin(dlat / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon / 2) ** 2
    return 2 * 6371008.8 * math.asin(math.sqrt(min(1.0, h)))


def path_length(points):
    return sum(distance(a, b) for a, b in zip(points, points[1:]))


def window(truth, times):
    """Longest contiguous one-second reference span, with phone fixes at both ends."""
    stamps = sorted(truth)
    start = left = right = 0
    for i, time in enumerate(stamps):
        if i and time - stamps[i - 1] != 1000:
            start = i
        if start == i and time not in times:
            start += 1
        if time in times and i + 1 - start > right - left:
            left, right = start, i + 1
    return stamps[left:right]


def number(row, key, default=0.0):
    value = row.get(key)
    return float(value) if value not in (None, "") else default


def csv_rows(file):
    with file.open(newline="", encoding="utf-8-sig") as stream:
        return list(csv.DictReader(stream))



def prepare_walking(archive, output):
    """Normalize the registered 15 January 2026 Walking NMEA/RTK recordings."""
    utc_winter = timezone(timedelta(hours=1))

    def nmea_coordinate(raw, hemisphere):
        value = float(raw)
        degrees = int(value / 100)
        return (degrees + (value - degrees * 100) / 60) * (-1 if hemisphere in ("S", "W") else 1)

    def second_of_day(raw):
        return int(raw[:2]) * 3600 + int(raw[2:4]) * 60 + int(raw[4:6])

    phones = {"Pixel_7pro": "Pixel_7_Pro", "Pixel_9a": "Pixel_9a"}
    routes = {f"dataset_{index}" for index in range(31, 36)}
    written = set()
    with ZipFile(archive) as source:
        for name in source.namelist():
            path = PurePosixPath(name)
            if len(path.parts) != 5 or path.suffix != ".nmea":
                continue
            root, day, route, phone, _ = path.parts
            if day != "15_01_2026" or route not in routes or phone not in phones:
                continue
            folder = output / phones[phone] / route
            folder.mkdir(parents=True, exist_ok=True)
            if folder in written:
                raise ValueError(f"Duplicate Walking recording {name}")
            written.add(folder)
            fixes, gga, rmc = {}, {}, {}
            for line in source.read(str(path.with_suffix(".txt"))).decode("utf-8-sig").splitlines():
                if line.startswith("Fix,GPS,"):
                    row = line.split(",")
                    fixes.setdefault((int(row[8]) + 500) // 1000, row)
            for line in source.read(name).decode("utf-8-sig").splitlines():
                row = line.split(",")
                if len(row) > 12 and row[1].endswith("GGA") and row[2] and row[3]:
                    gga[second_of_day(row[2])] = row
                if len(row) > 11 and row[1].endswith("RMC") and row[2] and row[3] == "A" and row[4] and row[10]:
                    stamp = datetime.strptime(row[10] + row[2][:6], "%d%m%y%H%M%S")
                    rmc[int(stamp.replace(tzinfo=timezone.utc).timestamp())] = row
            if not rmc or not rmc.keys() <= fixes.keys():
                raise ValueError(f"Missing Android GPS accuracy at one or more NMEA fixes in {name}")
            write_csv(folder / "raw_gps.csv",
                      ("time_ms", "latitude", "longitude", "altitude", "speed", "accuracy", "heading"),
                      ((time * 1000, nmea_coordinate(row[4], row[5]), nmea_coordinate(row[6], row[7]),
                        float((gga.get(time % 86400) or [None] * 11)[10] or 0), float(row[8] or 0) * 0.514444,
                        float(fixes[time][6]), row[9]) for time, row in sorted(rmc.items())))
            truth_member = f"{root}/{day}/{route}/rover_trajectory_data/{route}_trajectory.txt"
            truth_csv = io.StringIO(source.read(truth_member).decode("utf-8-sig"))
            truth = []
            for row in csv.DictReader(truth_csv, delimiter="\t"):
                date = datetime.strptime(row["Date/Time"], "%d.%m.%Y %H:%M:%S")
                time = int(date.replace(tzinfo=utc_winter).timestamp()) * 1000
                lat, lon = geographic(*(float(row[f"WGS84 {axis}"].replace(",", ".")) for axis in "XYZ"))
                truth.append((time, lat, lon, row["Point Role"]))
            write_csv(folder / "truth.csv", ("time_ms", "latitude", "longitude", "quality"), truth)
    if len(written) != 10:
        raise ValueError(f"Expected 10 Walking recordings, got {len(written)}")
    return output


def route_cases(folder, activity):
    roles = {"GNSSPhaseMeasuredRTK"}
    if activity == "Cycling":
        roles.add("GNSSCodeMeasuredRTK")
    for raw in sorted(folder.glob("*/*/raw_gps.csv")):
        truth_file = raw.with_name("truth.csv")
        truth = {
            int(r["time_ms"]): [float(r["latitude"]), float(r["longitude"])]
            for r in csv_rows(truth_file) if r["quality"] in roles
        }
        fixes = {
            int(r["time_ms"]): [
                int(r["time_ms"]), float(r["latitude"]), float(r["longitude"]),
                number(r, "accuracy"), number(r, "speed", -1), number(r, "heading", -1),
                number(r, "altitude"), number(r, "bearing_accuracy"), number(r, "speed_accuracy"),
            ] for r in csv_rows(raw)
        }
        times = window(truth, fixes)
        key = activity + "/" + raw.parent.relative_to(folder).as_posix()
        if len(times) < 61:
            raise ValueError(f"{key}: missing 61-epoch registered route window")
        yield {
            "case": key, "activity": activity,
            "fixes": [fixes[time] for time in sorted(fixes) if times[0] <= time <= times[-1]],
            "truth": {time: truth[time] for time in times},
            "raw_sha256": sha(raw.read_bytes()), "truth_sha256": sha(truth_file.read_bytes()),
        }


def stationary_cases(file, stationary):
    for case in json.loads(file.read_text(encoding="utf-8")):
        if case["stationary"] is not stationary:
            continue
        yield {
            "case": "Hervanta/" + case["case"], "activity": "Walking",
            "known_stationary": stationary,
            "fixes": [
                [t, r["latitude"], r["longitude"], number(r, "accuracy"), number(r, "speed", -1),
                 number(r, "heading", -1), number(r, "altitude"), number(r, "heading_accuracy"),
                 number(r, "speed_accuracy")] for t, r in case["fixes"]
            ],
            "truth": {}, "raw_sha256": sha(file.read_bytes()),
        }


def checkout_trial(name, directory, flutter, input_file, out):
    actual = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=directory, text=True).strip()
    if actual != PINS[name]:
        raise ValueError(f"{name}: expected {PINS[name]}, got {actual}")
    record = directory / RECORD
    test = directory / TEST
    original = record.read_bytes()
    tracked = subprocess.check_output(["git", "show", f"HEAD:{RECORD.as_posix()}"], cwd=directory)
    if original.replace(b"\r\n", b"\n") != tracked or test.exists():
        raise ValueError(f"{name}: audit inputs already modified")
    post = name == "post"
    route = "(state.smoothedRouteSegments.isNotEmpty ? state.smoothedRouteSegments : state.routeSegments)" if post else "state.routeSegments"
    legacy_clock = "_historicalAuditNow = replayClock; _stopwatch = replayStopwatch; _stopwatch.start();"
    hook = HOOK.replace("__PREPROCESSOR__", PREPROCESSOR if post else legacy_clock)
    hook = hook.replace("__CLOCK_FIELD__", "" if post else "DateTime Function() _historicalAuditNow = DateTime.now;")
    hook = hook.replace("__ACTIVE_MS__", "elapsedActiveMs: _stopwatch.elapsedMilliseconds" if post else "")
    hook = hook.replace("__COVERAGE__", (
        "motionCoverage: _motionAccounting.buildSnapshot("
        "elapsedActiveUs: _stopwatch.elapsedMicroseconds, manualPausedUs: 0),"
    ) if post else "")
    hook = hook.replace("__SEGMENTS__", route + ".where((points) => points.isNotEmpty).toList()")
    hook = hook.replace("__ALGORITHM__", "gpsAlgorithm: _gpsSmoothingService.algorithmName," if post else "")
    source = original.decode()
    if not post:
        # The older notifier uses wall-clock reads for route snapshots. Virtual
        # time keeps its original checks operating at the supplied fix cadence.
        stopwatch = "final Stopwatch _stopwatch = Stopwatch();"
        if source.count(stopwatch) != 1:
            raise AssertionError(f"{name}: unexpected stopwatch initialization")
        source = source.replace(stopwatch, "Stopwatch _stopwatch = Stopwatch();")
        source = source.replace("DateTime.now()", "_historicalAuditNow()")
    if source.count(MARKER) != 1:
        raise AssertionError(f"{name}: unexpected Record handler")
    result = out / (name + "-record-output.json")
    log = out / (name + "-flutter.log")
    env = dict(os.environ, AETRON_HISTORICAL_INPUT=str(input_file), AETRON_HISTORICAL_RESULT=str(result))
    try:
        record.write_bytes(source.replace(MARKER, hook + MARKER).encode())
        test.write_text(DART.replace("__IOD_IMPORT__", IOD_IMPORT if post else "")
                        .replace("__POST_OVERRIDES__", POST_OVERRIDES if post else ""), encoding="utf-8")
        with log.open("w", encoding="utf-8") as stream:
            subprocess.run([str(flutter), "test", "--no-pub", "--concurrency=1",
                            "--reporter=expanded", "--dart-define=FLOWFIT_DEBUG_LOCATION=false",
                            TEST.as_posix()], cwd=directory, env=env, stdout=stream,
                           stderr=subprocess.STDOUT, check=True)
        return json.loads(result.read_text(encoding="utf-8"))
    finally:
        record.write_bytes(original)
        if test.exists():
            test.unlink()


def score(cases, outputs):
    receipt = {}
    for case in cases:
        ref, per_version = case["truth"], {}
        results = {name: output[case["case"]] for name, output in outputs.items()}
        displays = {
            name: {int(t): [lat, lon] for t, lat, lon in result["display"]}
            for name, result in results.items()
        }
        # Freeze the primary scoring support to PRE ∩ POST ∩ reference.
        # A transition row, when supplied, must be covered by that same mask to be scored.
        common = sorted(set(ref).intersection(displays["pre"], displays["post"]))
        reference_m = path_length(list(ref.values())) if ref else (0 if case.get("known_stationary") else None)
        for name, value in results.items():
            display = displays[name]
            covered = len(set(display).intersection(ref))
            errors = [distance(display[time], ref[time]) for time in common] if all(t in display for t in common) else []
            per_version[name] = {
                "available_display_epochs": covered,
                "common_mae_m": statistics.mean(errors) if errors else None,
                "common_rmse_m": math.sqrt(statistics.mean(x * x for x in errors)) if errors else None,
                "live_m": value["live_m"],
                "saved_m": value["saved_m"],
                "saved_ape_pct": 100 * abs(value["saved_m"] - reference_m) / reference_m if reference_m else None,
            }
        raw = {row[0]: row[1:3] for row in case["fixes"]}
        raw_errors = [distance(raw[time], ref[time]) for time in common]
        receipt[case["case"]] = {
            "input_fixes": len(case["fixes"]), "reference_epochs": len(ref),
            "shared_position_epochs": len(common), "reference_m": reference_m,
            "common_mask_sha256": sha(json.dumps(common).encode()),
            "raw_sha256": case["raw_sha256"], "truth_sha256": case.get("truth_sha256"),
            "raw_position_rmse_m": math.sqrt(statistics.mean(x * x for x in raw_errors)) if raw_errors else None,
            "per_version": per_version,
        }
    return receipt


def summarize(cases, pins):
    summary = {}
    for activity in ("Walking", "Cycling"):
        routes = [case for name, case in cases.items() if name.startswith(activity + "/")]
        shared = sum(case["shared_position_epochs"] for case in routes)
        if not shared:
            raise ValueError(f"{activity}: no paired position support")
        metrics = {}
        for name in pins:
            values = [case["per_version"][name] for case in routes]
            if any(not v["available_display_epochs"] for v in values):
                raise ValueError(f"{activity}: missing displayed route in {name}")
            weights = [case["shared_position_epochs"] for case in routes]
            rmse = [v["common_rmse_m"] for v in values]
            mae = [v["common_mae_m"] for v in values]
            metrics[name] = {
                "display_rmse_m": math.sqrt(sum(n * x * x for n, x in zip(weights, rmse)) / shared)
                if all(x is not None for x in rmse) else None,
                "display_mae_m": sum(n * x for n, x in zip(weights, mae)) / shared
                if all(x is not None for x in mae) else None,
                "live_distance_mae_m": statistics.mean(
                    abs(v["live_m"] - case["reference_m"]) for v, case in zip(values, routes)),
                "saved_distance_mae_m": statistics.mean(
                    abs(v["saved_m"] - case["reference_m"]) for v, case in zip(values, routes)),
                "saved_distance_mape_pct": statistics.mean(v["saved_ape_pct"] for v in values),
            }
        summary[activity] = {
            "routes": len(routes),
            "reference_epochs": sum(case["reference_epochs"] for case in routes),
            "shared_position_epochs": shared,
            "raw_position_rmse_m": math.sqrt(sum(case["shared_position_epochs"] * case["raw_position_rmse_m"] ** 2
                                                 for case in routes) / shared),
            "per_version": metrics,
        }
    return summary


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("walking", "cycling", "hervanta", "flutter", "out", *PINS):
        p.add_argument("--" + name, type=Path, required=name != "transition")
    a = p.parse_args()
    a.out.mkdir(parents=True, exist_ok=True)
    walking = prepare_walking(a.walking, a.out / "walking") if a.walking.is_file() else a.walking
    cases = [*route_cases(walking, "Walking"), *route_cases(a.cycling, "Cycling"),
             *stationary_cases(a.hervanta, True), *stationary_cases(a.hervanta, False)]
    input_file = a.out / "matched-input.json"
    # Reference coordinates are deliberately withheld from the app.
    input_file.write_text(json.dumps([{k: v for k, v in c.items() if k != "truth"} for c in cases]), encoding="utf-8")
    outputs = {}
    for name in PINS:
        checkout = getattr(a, name)
        if checkout is not None:
            print(f"Replaying {name} at {PINS[name]}", flush=True)
            outputs[name] = checkout_trial(name, checkout, a.flutter, input_file, a.out)
    receipt = {"pins": {k: PINS[k] for k in outputs}, "input_sha256": sha(input_file.read_bytes()),
               "protocol": "Outdoor GPS Record handler and finalizer with virtual clock, no native sensor or network",
               "cases": score(cases, outputs)}
    receipt["summary"] = summarize(receipt["cases"], outputs)
    (a.out / "historical_core_results.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
