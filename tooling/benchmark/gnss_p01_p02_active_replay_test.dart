// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/extended_kalman_filter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/gnss_correction_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_raw_signal_continuity.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_preprocessor_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'gnss_phase_selection_test.dart' as data;

typedef Replay = ({
  Map<int, LatLng> positions,
  Map<int, ({double accuracy, bool reset})> acceptedMeasurements,
  List<Position> rawPositions,
  List<List<LatLng>> displaySegments,
  double liveDistanceMeters,
  int accepted,
  int preprocessedRejected,
  int correctionRejected,
  int unordered,
  int breaks,
  double pathMeters,
  double correctedDistanceMeters,
});

Replay replay(
  List<data.Fix> rows, {
  required bool admission,
  required bool enableCorrection,
  required bool course,
  String activityType = 'walking',
  GpsSmoothingMode algorithm = GpsSmoothingMode.ekf4State,
  Map<int, ({double altitude, double headingAccuracy})> nativeFixMetadata =
      const {},
  Map<int, double> speedAccuracyByTime = const {},
  bool applyStationaryDistanceGuard = true,
  ExtendedKalmanFilter? estimator,
  AdaptiveGnssCorrectionEngine? correction,
  KinematicLimits? preprocessingLimits,
  bool bearingLedger = false,
  // Retained fixtures use milliseconds; private trial exports retain micros.
  bool timestampsInMicroseconds = false,
}) {
  const engine = WorkoutTrackingEngine();
  final pre = StreamingTrajectoryPreprocessor(
    limits: preprocessingLimits ?? KinematicLimits.forActivity(activityType),
    enableQualityGate: false,
    enableShadowMode: false,
  );
  final filter = GpsSmoothingService(
    ekf: estimator,
    algorithm: algorithm,
    enableGnssCorrection: enableCorrection,
    gnssCorrectionEngine: correction,
    enableShadowMode: false,
    bearingLedger: bearingLedger,
  );
  final continuity = GpsRawSignalContinuity(gapThresholdSec: 5);
  final route = <LatLng>[];
  final out = <int, LatLng>{};
  final measurements = <int, ({double accuracy, bool reset})>{};
  final rawPositions = <Position>[];
  final displaySegments = <List<LatLng>>[];
  LatLng? anchor, smoothed, display, preview;
  DateTime? last;
  var accepted = 0, preprocessedRejected = 0, breaks = 0;
  var correctionRejected = 0, unordered = 0;
  var resetNextAnchor = false;
  var path = 0.0;
  var liveDistance = 0.0;
  var correctedDistance = 0.0;
  for (var i = 0; i < rows.length; i++) {
    final r = rows[i];
    final t = DateTime.fromMicrosecondsSinceEpoch(
      r.$1 * (timestampsInMicroseconds ? 1 : 1000),
      isUtc: true,
    );
    final metadata = nativeFixMetadata[r.$1];
    final p = Position(
      latitude: r.$2.latitude,
      longitude: r.$2.longitude,
      timestamp: t,
      accuracy: r.$4,
      // Position requires non-null values. Unknown fields use explicit invalid
      // sentinels here; exported raw observations remain untouched.
      altitude: metadata?.altitude ?? double.nan,
      altitudeAccuracy: -1,
      speed: r.$3,
      speedAccuracy: speedAccuracyByTime[r.$1] ?? -1,
      heading: r.$5 ?? -1,
      headingAccuracy: metadata?.headingAccuracy ?? -1,
    );
    rawPositions.add(p);
    if (!continuity.observe(t)) {
      unordered++;
      continue;
    }
    final legacy = engine.evaluateGpsUpdate(
      position: p,
      activityType: activityType,
      routePoints: route,
      currentLatLng: preview,
      distanceAnchorPoint: anchor,
      lastAcceptedPositionTime: last,
      rawGpsGapDurationSec: continuity.pendingGapDurationSec,
      shouldResetAnchorOnResume: resetNextAnchor,
    );
    final processed = admission
        ? pre.processSample(data.sample(r, i, timestamp: t))
        : null;
    final decision = processed == null
        ? legacy
        : engine.resolveTrajectoryPreprocessingDecision(
            legacyDecision: legacy,
            processedSample: processed,
            livePoint: r.$2,
            pendingGapDurationSec: continuity.pendingGapDurationSec,
          );
    preview = decision.previewPoint;
    if (decision.type == TrackingGpsDecisionType.skip) {
      if (legacy.type != TrackingGpsDecisionType.skip) preprocessedRejected++;
      if (smoothed != null) out[r.$1] = smoothed;
      continue;
    }
    final seed =
        route.isEmpty || decision.type == TrackingGpsDecisionType.resetAnchor;
    final gap = decision.shouldBreakRouteForDisplay || seed;
    final dt = last == null ? 1.0 : t.difference(last).inMilliseconds / 1000;
    final accuracy = r.$4 * math.sqrt(decision.covarianceScale);
    final result = filter.smoothAcceptedPoint(
      activityType: activityType,
      acceptedPoint: r.$2,
      previousAcceptedPoint: anchor,
      previousSmoothedPoint: smoothed,
      lastSmoothedRoutePoint: display,
      accuracyMeters: accuracy,
      speedMs: r.$3,
      timeDeltaSec: dt,
      gpsGapDurationSec: decision.gpsGapDurationSec,
      sensorHeadingDeg:
          course || (p.headingAccuracy > 0 && p.headingAccuracy <= 45)
          ? r.$5
          : null,
      resetAnchor: gap,
    );
    if (!result.isMeasurementApplied) {
      correctionRejected++;
      resetNextAnchor = true;
      filter.reset();
      if (smoothed != null) out[r.$1] = smoothed;
      continue;
    }
    resetNextAnchor = false;
    measurements[r.$1] = (accuracy: accuracy, reset: gap);
    final previousSmoothed = smoothed;
    if (!seed && decision.shouldBreakRouteForDisplay) breaks++;
    smoothed = gap ? r.$2 : result.smoothedPoint;
    if (gap || result.shouldAppendRoutePoint) {
      if (!gap && display != null) path += data.d(display, smoothed);
      display = smoothed;
      if (gap || displaySegments.isEmpty) {
        displaySegments.add([smoothed]);
      } else {
        displaySegments.last.add(smoothed);
      }
    }
    final freezeMetrics =
        applyStationaryDistanceGuard &&
        (engine.hasStationaryDistanceEvidence(
              position: p,
              isStationaryByGps: result.isStationary,
            ) ||
            engine.shouldSuppressUnresolvedGpsEdge(
              position: p,
              rawSegmentMeters: decision.rawSegmentMeters,
              captureDeltaSec: dt,
              isStationaryByGps: result.isStationary,
            ));
    if (decision.shouldAddDistance && !freezeMetrics) {
      liveDistance += decision.segmentMeters;
      if (!gap && previousSmoothed != null) {
        correctedDistance +=
            result.speedDistanceMeters ??
            data.d(previousSmoothed, result.smoothedPoint);
      }
    }
    route.add(r.$2);
    anchor = r.$2;
    last = t;
    accepted++;
    continuity.acknowledgeRouteAnchor();
    out[r.$1] = smoothed;
  }
  return (
    positions: out,
    acceptedMeasurements: measurements,
    rawPositions: rawPositions,
    displaySegments: displaySegments,
    liveDistanceMeters: liveDistance,
    accepted: accepted,
    preprocessedRejected: preprocessedRejected,
    correctionRejected: correctionRejected,
    unordered: unordered,
    breaks: breaks,
    pathMeters: path,
    correctedDistanceMeters: correctedDistance,
  );
}

void main() {
  final hervantaPath = Platform.environment['HERVANTA_GPS_FIXES_JSON'];
  if (hervantaPath != null) {
    test(
      'Hervanta GPS distance with and without the live stationary guard',
      () {
        final cases = jsonDecode(File(hervantaPath).readAsStringSync()) as List;
        for (final rawCase in cases) {
          final row = rawCase as Map<String, dynamic>;
          final observations = (row['fixes'] as List).cast<List>();
          final fixes = <data.Fix>[
            for (final fix in observations)
              (
                fix[0] as int,
                LatLng(
                  (fix[1]['latitude'] as num).toDouble(),
                  (fix[1]['longitude'] as num).toDouble(),
                ),
                (fix[1]['speed'] as num?)?.toDouble() ?? -1,
                (fix[1]['accuracy'] as num?)?.toDouble() ?? double.infinity,
                null,
              ),
          ];
          final uncertainty = <int, double>{
            for (final fix in observations)
              fix[0] as int:
                  (fix[1]['speed_accuracy'] as num?)?.toDouble() ?? 0,
          };
          final distances = <double>[
            for (final guard in [false, true])
              replay(
                fixes,
                admission: true,
                enableCorrection: true,
                course: false,
                speedAccuracyByTime: uncertainty,
                applyStationaryDistanceGuard: guard,
              ).liveDistanceMeters,
          ];
          expect(distances.last, inInclusiveRange(0, distances.first));
          if (row['stationary'] == true) {
            expect(
              distances.last,
              closeTo(0, 1e-9),
              reason: row['case'] as String,
            );
          } else {
            expect(distances.last, isPositive, reason: row['case'] as String);
          }
          print(
            jsonEncode({
              'case': row['case'],
              'stationary': row['stationary'],
              'previous_m': distances.first,
              'guarded_m': distances.last,
            }),
          );
        }
      },
    );
  }

  const factorNames = [
    'gated_only',
    'without_gate',
    'without_inflation',
    'without_heading_deadband',
    'without_turn_scaling',
    'without_reanchor',
  ];
  final factorsOutput = Platform.environment['AETRON_P02_FACTORS_REPORT'];
  final admissionOutput = Platform.environment['AETRON_P01_FACTORS_REPORT'];
  final walking = KinematicLimits.walking();
  final admissionFactors = {
    if (admissionOutput != null) ...{
      'p01_without_accuracy': walking.copyWith(
        maxAccuracyMeters: double.infinity,
      ),
      'p01_without_acceleration': walking.copyWith(
        maxAccelerationMs2: double.infinity,
      ),
      'p01_without_heading_reversal': walking.copyWith(
        acuteHeadingReversalThresholdDeg: double.infinity,
      ),
      'p01_without_gap': walking.copyWith(
        outageGapThresholdSeconds: double.infinity,
      ),
    },
  };
  test('trajectory admission and adaptive GNSS correction active pipeline replay on TU Wien phase RTK', () {
    final base =
        Platform.environment['TU_WIEN_DATA'] ?? '../../tu_wien_scientific';
    final errors = <String, List<double>>{
      for (final k in [
        'raw',
        'legacy_ekf',
        'p01_ekf',
        'p01_p02',
        'p01_p02_course',
        if (factorsOutput != null) ...factorNames,
        ...admissionFactors.keys,
      ])
        k: [],
    };
    final distances = <String, List<double>>{
      for (final k in errors.keys) k: [],
    };
    final sessions = <Map<String, dynamic>>[];
    for (final device in ['Pixel_7_Pro', 'Pixel_9a']) {
      for (final route in [31, 32, 33, 34, 35]) {
        final root = '$base/$device/dataset_$route';
        final rows = data.raw('$root/raw_gps.csv'),
            truth = data.reference('$root/truth.csv');
        final measured = {
          if (factorsOutput != null)
            for (final name in ['p01_p02', ...factorNames])
              name: _MeasuredCorrection(name),
        };
        final results = {
          'legacy_ekf': replay(rows, admission: false, enableCorrection: false, course: false),
          'p01_ekf': replay(rows, admission: true, enableCorrection: false, course: false),
          for (final arm in admissionFactors.entries)
            arm.key: replay(
              rows,
              admission: true,
              enableCorrection: false,
              course: false,
              preprocessingLimits: arm.value,
            ),
          'p01_p02': replay(
            rows,
            admission: true,
            enableCorrection: true,
            course: false,
            correction: measured['p01_p02'],
          ),
          if (factorsOutput != null)
            for (final name in factorNames)
              name: replay(
                rows,
                admission: true,
                enableCorrection: true,
                course: false,
                correction: measured[name],
              ),
          'p01_p02_course': replay(rows, admission: true, enableCorrection: true, course: true),
        };
        final positions = {
          'raw': {for (final r in rows) r.$1: r.$2},
          for (final e in results.entries) e.key: e.value.positions,
        };
        final ts =
            truth.keys
                .where((t) => positions.values.every((p) => p.containsKey(t)))
                .toList()
              ..sort();
        expect(ts, isNotEmpty);
        final report = <String, dynamic>{};
        for (final e in positions.entries) {
          final err = [for (final t in ts) data.d(e.value[t]!, truth[t]!)];
          errors[e.key]!.addAll(err);
          var td = 0.0, pd = 0.0;
          for (var i = 1; i < ts.length; i++) {
            if (ts[i] - ts[i - 1] != 1000) continue;
            td += data.d(truth[ts[i - 1]]!, truth[ts[i]]!);
            pd += data.d(e.value[ts[i - 1]]!, e.value[ts[i]]!);
          }
          if (td > 0) distances[e.key]!.add((pd - td).abs() / td * 100);
          final r = results[e.key];
          report[e.key] = {
            ...data.stats(err),
            'adjacent_distance_error_pct': td > 0
                ? (pd - td).abs() / td * 100
                : null,
            if (r != null) ...{
              'accepted': r.accepted,
              'p01_extra_rejects': r.preprocessedRejected,
              'route_breaks': r.breaks,
              'display_path_m': r.pathMeters,
            },
            if (measured[e.key] case final engine?)
              'correction_result_dart_calls': engine.outcomes,
          };
        }
        sessions.add({
          'device': device,
          'route': route,
          'raw': rows.length,
          'common': ts.length,
          'models': report,
        });
      }
    }
    final result = {
      'scope':
          'Shared production validation, trajectory admission resolver, smoothing service; walking public data; route buffers updated on every accepted sample, no app lifecycle/indoor/backend replay. Held last output on rejects. GPS course branch assumes exported course is usable; native heading accuracy unavailable. Distance only contiguous matched timestamps.',
      'source_doi': '10.48436/y6gxm-6mg51',
      'models': {
        for (final k in errors.keys)
          k: {
            ...data.stats(errors[k]!),
            'mean_adjacent_distance_error_pct':
                distances[k]!.reduce((a, b) => a + b) / distances[k]!.length,
          },
      },
      'sessions': sessions,
    };
    final output = File(
      factorsOutput ??
          admissionOutput ??
          'tooling/benchmark/results/gnss_p01_p02_active_20261118/manifest.json',
    );
    output.parent.createSync(recursive: true);
    output.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(result),
    );
    print(jsonEncode({...result}..remove('sessions')));
  });
}

class _MeasuredCorrection extends AdaptiveGnssCorrectionEngine {
  _MeasuredCorrection(String arm)
    : super(
        enableInnovationGating: arm != 'without_gate',
        enableAdaptiveCovarianceInflation:
            arm != 'gated_only' && arm != 'without_inflation',
        enableTurnRateNoiseScaling:
            arm != 'gated_only' && arm != 'without_turn_scaling',
        enableHeadingDeadband:
            arm != 'gated_only' && arm != 'without_heading_deadband',
        enableConsecutiveReanchor:
            arm != 'gated_only' && arm != 'without_reanchor',
      );

  final outcomes = <String, int>{};

  @override
  GnssCorrectionResult correctMeasurement({
    required LatLng measurementPoint,
    required double reportedAccuracyMeters,
    required double timeDeltaSec,
    required double reportedSpeedMs,
    required double? reportedHeadingDeg,
    required LatLng? predictedPosition,
    required double? predictedHeadingDeg,
    required double predictedPosVariance,
    double? predictedPosVarianceEast,
    double? predictedPosVarianceNorth,
    double? predictedPosCovarianceEN,
    required String activityType,
  }) {
    final result = super.correctMeasurement(
      measurementPoint: measurementPoint,
      reportedAccuracyMeters: reportedAccuracyMeters,
      timeDeltaSec: timeDeltaSec,
      reportedSpeedMs: reportedSpeedMs,
      reportedHeadingDeg: reportedHeadingDeg,
      predictedPosition: predictedPosition,
      predictedHeadingDeg: predictedHeadingDeg,
      predictedPosVariance: predictedPosVariance,
      predictedPosVarianceEast: predictedPosVarianceEast,
      predictedPosVarianceNorth: predictedPosVarianceNorth,
      predictedPosCovarianceEN: predictedPosCovarianceEN,
      activityType: activityType,
    );
    final name = result.isAccepted ? result.quality.name : 'rejected';
    outcomes.update(name, (n) => n + 1, ifAbsent: () => 1);
    return result;
  }
}
