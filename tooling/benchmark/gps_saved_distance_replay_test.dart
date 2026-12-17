import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/extended_kalman_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/innovation_adaptive_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'gnss_p01_p02_active_replay_test.dart' as active;
import 'gnss_phase_selection_test.dart' as data;

/// The longest continuous reference window with raw phone fixes at both ends.
/// A phone fix can be missing inside the window. Distance still includes the
/// corresponding reference motion.
List<int> referenceWindow(Map<int, LatLng> truth, List<data.Fix> fixes) {
  final rawTimes = fixes.map((fix) => fix.$1).toSet();
  final times = truth.keys.toList()..sort();
  var start = 0;
  var bestStart = 0;
  var bestEnd = 0;
  for (var i = 0; i < times.length; i++) {
    final time = times[i];
    if (i > 0 && time - times[i - 1] != 1000) start = i;
    final hasPhoneFix = rawTimes.contains(time);
    if (start == i && !hasPhoneFix) start++;
    if (hasPhoneFix && i + 1 - start > bestEnd - bestStart) {
      bestStart = start;
      bestEnd = i + 1;
    }
  }
  return times.sublist(bestStart, bestEnd);
}

void main() {
  test(
    'public reference replay through workout finalizer and cloud input contract',
    () {
      final root = Directory(
        Platform.environment['GPS_REPLAY_DATA'] ??
            Platform.environment['TU_WIEN_DATA'] ??
            'tooling/data/tu_wien_scientific',
      );
      final activity = Platform.environment['GPS_REPLAY_ACTIVITY'] ?? 'walking';
      final resultPath =
          Platform.environment['GPS_REPLAY_RESULT'] ??
          'tooling/benchmark/results/gps_saved_distance/walking.json';
      final includeCodeRtk =
          Platform.environment['GPS_REPLAY_INCLUDE_CODE_RTK'] == 'true';
      final referenceRole = Platform.environment['GPS_REPLAY_REFERENCE_ROLE'];
      final compareVariants =
          Platform.environment['GPS_REPLAY_COMPARE_VARIANTS'] == 'true';
      final compareRuntime =
          Platform.environment['GPS_REPLAY_RUNTIME_VARIANTS'] == 'true';
      final roles = {
        if (referenceRole != null)
          referenceRole
        else ...{
          'GNSSPhaseMeasuredRTK',
          if (includeCodeRtk) 'GNSSCodeMeasuredRTK',
        },
      };
      final sessions = <Map<String, Object?>>[];
      final skipped = <String>[];
      final routes =
          root
              .listSync(recursive: true)
              .whereType<File>()
              .where((file) => file.uri.pathSegments.last == 'raw_gps.csv')
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      for (final file in routes) {
        final source = file.parent.uri.pathSegments;
        final id = '${source[source.length - 3]}/${source[source.length - 2]}';
        final fixes = data.raw(file.path);
        final truth = data.reference(
          '${file.parent.path}/truth.csv',
          roles: roles,
        );
        final window = referenceWindow(truth, fixes);
        if (window.length < 61) {
          skipped.add(id);
          continue;
        }
        final input = fixes
            .where((fix) => fix.$1 >= window.first && fix.$1 <= window.last)
            .toList();
        final raw = {for (final fix in input) fix.$1: fix.$2};
        final native = readNativeFixMetadata(file);
        final refMeters = pathDistance(window.map((time) => truth[time]!));
        if (refMeters <= 0) {
          skipped.add(id);
          continue;
        }
        final aekf = active.replay(
          input,
          admission: true,
          enableCorrection: true,
          course: false,
          activityType: activity,
          nativeFixMetadata: native,
        );
        final fixedAlpha = active.replay(
          input,
          admission: true,
          enableCorrection: false,
          course: false,
          activityType: activity,
          nativeFixMetadata: native,
          algorithm: GpsSmoothingMode.fixedAlpha,
        );
        final runtimeVariants = {
          if (compareRuntime)
            for (final entry in _cartesianVariants.entries)
              entry.key: active.replay(
                input,
                admission: true,
                enableCorrection: true,
                course: false,
                activityType: activity,
                nativeFixMetadata: native,
                estimator: _CartesianReplayFilter(
                  igg3: entry.value.igg3,
                  iae: entry.value.iae,
                ),
              ),
        };
        for (final arm in runtimeVariants.values) {
          expect(arm.acceptedMeasurements, aekf.acceptedMeasurements, reason: id);
          expect(arm.liveDistanceMeters, aekf.liveDistanceMeters, reason: id);
        }
        final positions = {
          'raw': raw,
          'fixed_alpha': fixedAlpha.positions,
          'aekf': aekf.positions,
          if (compareVariants) ...replayPositionVariants(input),
          if (compareVariants) ...replayPositionVariants(input, shared: aekf),
          for (final entry in runtimeVariants.entries)
            'runtime_${entry.key}': entry.value.positions,
        };
        final common = window
            .where(
              (time) =>
                  positions.values.every((points) => points.containsKey(time)),
            )
            .toList();
        expect(common, isNotEmpty, reason: id);
        final started = aekf.rawPositions.first.timestamp;
        final ended = aekf.rawPositions.last.timestamp;
        final duration = ended.difference(started).inSeconds;
        const trackingEngine = WorkoutTrackingEngine();
        // Public fixes lack the workout timer and smoothed speed history.
        final movingSeconds = aekf.rawPositions
            .where((fix) => trackingEngine.isMoving(fix.speed * 3.6, activity))
            .map((fix) => fix.timestamp.millisecondsSinceEpoch ~/ 1000)
            .toSet()
            .length
            .clamp(0, duration);
        final session = const WorkoutSessionFinalizer()
            .finalize(
              state: WorkoutSessionState(
                status: RecordingState.stopping,
                activityType: activity,
                trackingMode: 'outdoor',
                startedAt: started,
                durationSeconds: duration,
                movingTimeSeconds: movingSeconds,
                distanceMeters: aekf.liveDistanceMeters,
                gpsDistanceMeters: aekf.liveDistanceMeters,
              ),
              userId: 'offline_research',
              finishedAt: ended,
              caloriesBurned: 0,
              fallbackStrideLengthMeters: 0.75,
              trackingEngine: trackingEngine,
              rawGpsPositions: aekf.rawPositions,
              filteredRouteSegments: aekf.displaySegments,
              gpsAlgorithm: 'aekf_4state',
            )
            .session;
        final claim = WorkoutRemoteDataSource.buildResearchResult(session)!;
        final audit = claim['audit'] as Map;
        expect(audit['raw_gps_fix_count'], aekf.rawPositions.length);
        expect(session.distanceKm, isNonNegative);
        sessions.add({
          'session': id,
          'reference_epochs': window.length,
          'common_position_epochs': common.length,
          'reference_distance_m': refMeters,
          'live_gps_distance_m': aekf.liveDistanceMeters,
          'local_saved_distance_m': session.distanceKm * 1000,
          'local_distance_policy': audit['distance_selection_policy'],
          'p03_inserted_points':
              audit['reconstruction_interpolated_points'] ?? 0,
          'position_errors': {
            for (final entry in positions.entries)
              entry.key: scorePosition(common, entry.value, truth),
          },
          if (compareVariants || compareRuntime)
            'sampled_position_path_distance_error_pct': {
              for (final entry in positions.entries)
                entry.key: sampledPathDistanceError(common, entry.value, truth),
            },
          'route_length_m': {
            'raw': pathDistance(input.map((fix) => fix.$2)),
            'fixed_alpha': fixedAlpha.displaySegments.fold<double>(
              0,
              (sum, segment) => sum + pathDistance(segment),
            ),
          },
          'worker_input': {
            'workout': {
              'id': session.id,
              'user_id': session.userId,
              'activity_type': activity,
              'mode': 'outdoor',
              'started_at': started.toIso8601String(),
              'ended_at': ended.toIso8601String(),
              'duration_sec': duration,
              'moving_time_sec': session.movingTimeSec,
              'distance_km': session.distanceKm,
              'avg_speed_kmh': session.avgSpeedKmh,
              'calories_kcal': session.caloriesKcal,
              'steps': session.steps,
              'client_research_result_json': claim,
              'filtered_route_json': claim['filtered_route'],
            },
            'rawGpsPoints': [
              for (final fix in aekf.rawPositions)
                {
                  'timestamp': fix.timestamp.toIso8601String(),
                  'latitude': fix.latitude,
                  'longitude': fix.longitude,
                  'altitude': fix.altitude,
                  'speed': fix.speed,
                  'accuracy': fix.accuracy,
                  'heading': fix.heading,
                  'device_source': 'phone_gps',
                },
            ],
            'rawStepIntervals': [],
            'userProfile': null,
          },
        });
      }
      expect(sessions, isNotEmpty);
      final result = File(resultPath);
      result.parent.createSync(recursive: true);
      result.writeAsStringSync(
        jsonEncode({
          'activity': activity,
          'reference_roles': roles.toList(),
          'sessions': sessions,
          'skipped_sessions': skipped,
        }),
      );
    },
  );
}

Map<String, Map<int, LatLng>> replayPositionVariants(
  List<data.Fix> input, {
  active.Replay? shared,
}) {
  return _cartesianVariants.map((name, settings) {
    final filter = InnovationAdaptiveKalmanFilter(
      // Selected on TU Wien Pixel 7 Pro before replaying PedROAM.
      windowSize: 10,
      enableIae: settings.iae,
      enableIgg3: settings.igg3,
    );
    final output = <int, LatLng>{};
    LatLng? previous;
    for (final fix in input) {
      final time = fix.$1;
      final measurement = shared?.acceptedMeasurements[time];
      if (shared != null && measurement == null) {
        if (previous != null && shared.positions.containsKey(time)) {
          output[time] = previous;
        }
        continue;
      }
      if (measurement?.reset ?? false) filter.reset();
      final estimate = filter.update(
        point: fix.$2,
        timestamp: DateTime.fromMillisecondsSinceEpoch(time, isUtc: true),
        accuracyMeters: measurement?.accuracy ?? fix.$4,
      );
      previous = estimate.position;
      output[time] = previous;
    }
    if (shared != null) {
      expect(output.keys, orderedEquals(shared.positions.keys));
    }
    return MapEntry(shared == null ? name : 'p01_$name', output);
  });
}

const _cartesianVariants = {
  'kalman_cv': (igg3: false, iae: false),
  'igg3': (igg3: true, iae: false),
  'iae': (igg3: false, iae: true),
  'igg3_iae': (igg3: true, iae: true),
};

// Test-only substitution through the same service, retaining its display gate.
class _CartesianReplayFilter extends ExtendedKalmanFilter {
  _CartesianReplayFilter({required bool igg3, required bool iae})
    : _filter = InnovationAdaptiveKalmanFilter(
        windowSize: 10,
        enableIae: iae,
        enableIgg3: igg3,
      );

  final InnovationAdaptiveKalmanFilter _filter;
  DateTime _time = DateTime.utc(2026);

  @override
  void reset() => _filter.reset();

  @override
  void init({
    required LatLng initialPoint,
    double initialAccuracyMeters = 5,
    double initialSpeedMs = 0,
    double? initialHeadingDeg,
    bool resetCorrectionEngine = true,
  }) {
    _time = DateTime.utc(2026);
    _filter.update(
      point: initialPoint,
      timestamp: _time,
      accuracyMeters: initialAccuracyMeters,
    );
  }

  @override
  EkfEstimate update({
    required LatLng measurementPoint,
    required double accuracyMeters,
    required double timeDeltaSec,
    double? speedMs,
    double? headingDeg,
    String? activityType,
  }) {
    _time = _time.add(Duration(microseconds: (timeDeltaSec * 1e6).round()));
    final result = _filter.update(
      point: measurementPoint,
      timestamp: _time,
      accuracyMeters: accuracyMeters,
    );
    return EkfEstimate(
      position: result.position,
      speedMs: result.speedMs,
      headingDeg: 0,
      positionVariance: (result.posVarEast + result.posVarNorth) / 2,
      isMeasurementApplied: !result.rejected,
    );
  }
}

double sampledPathDistanceError(
  List<int> times,
  Map<int, LatLng> prediction,
  Map<int, LatLng> truth,
) {
  final predictedMeters = pathDistance(times.map((time) => prediction[time]!));
  final truthMeters = pathDistance(times.map((time) => truth[time]!));
  expect(truthMeters, isPositive);
  return 100 * (predictedMeters - truthMeters).abs() / truthMeters;
}

double pathDistance(Iterable<LatLng> points) {
  LatLng? previous;
  var distance = 0.0;
  for (final point in points) {
    if (previous != null) distance += data.d(previous, point);
    previous = point;
  }
  return distance;
}

Map<String, double> scorePosition(
  Iterable<int> times,
  Map<int, LatLng> prediction,
  Map<int, LatLng> truth,
) => data.stats([
  for (final time in times) data.d(prediction[time]!, truth[time]!),
]);

/// The older walking fixture has no native bearing-accuracy column.
Map<int, ({double altitude, double headingAccuracy})> readNativeFixMetadata(
  File file,
) {
  final lines = file.readAsLinesSync();
  final header = lines.first.split(',');
  final bearingAccuracy = header.indexOf('bearing_accuracy');
  final altitude = header.indexOf('altitude');
  return {
    for (final cols in lines.skip(1).map((line) => line.split(',')))
      int.parse(cols.first): (
        altitude: altitude < 0 ? 0 : double.tryParse(cols[altitude]) ?? 0,
        headingAccuracy: bearingAccuracy < 0
            ? 0
            : double.tryParse(cols[bearingAccuracy]) ?? 0,
      ),
  };
}
