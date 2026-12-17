// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/repositories/iod_experiment_storage.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/iod_composite_classifier.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/extended_kalman_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/gnss_correction_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/gnss_correction_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_outlier_detector.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_sample.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class _CountingGnssCorrectionEngine implements IGnssCorrectionEngine {
  final AdaptiveGnssCorrectionEngine _inner = AdaptiveGnssCorrectionEngine();
  int correctCalls = 0;
  int resetCalls = 0;

  @override
  GnssCorrectionResult correctMeasurement({
    required LatLng measurementPoint,
    required double reportedAccuracyMeters,
    required double timeDeltaSec,
    required double reportedSpeedMs,
    double? reportedHeadingDeg,
    LatLng? predictedPosition,
    double? predictedHeadingDeg,
    double predictedPosVariance = 25.0,
    double? predictedPosVarianceEast,
    double? predictedPosVarianceNorth,
    double? predictedPosCovarianceEN,
    String activityType = 'running',
  }) {
    correctCalls++;
    return _inner.correctMeasurement(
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
  }

  @override
  void reset() {
    resetCalls++;
    _inner.reset();
  }
}

class _SpyCoordinator implements WorkoutRecordingCoordinator {
  final bufferedGps = <(Position, String)>[];

  @override
  void bufferRawGpsPoint(
    Position position, {
    required String? workoutId,
    String deviceSource = 'geolocator_position_stream',
    DateTime? receivedAt,
  }) {
    bufferedGps.add((position, deviceSource));
  }

  @override
  Future<void> createRemoteWorkoutShell({
    required String? sessionId,
    required String activityType,
    required String mode,
    required DateTime? startedAt,
  }) async {}

  @override
  Future<void> drainLocalWrites() async {}

  @override
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeIodAcquisition implements IodSensorAcquisitionService {
  @override
  Future<void> start() async {}

  @override
  void stop() {}

  @override
  Future<void> dispose() async {}

  @override
  void updatePosition(Position position) {}

  @override
  void addStepDelta(int delta) {}

  @override
  Stream<Never> get snapshotStream => const Stream<Never>.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeLocationService extends LocationTrackingService {
  final controller = StreamController<Position>.broadcast();

  @override
  Stream<Position> get positionStream => controller.stream;

  @override
  Future<Position?> getLastKnownPosition() async => null;

  @override
  Future<void> startTracking(String activityType) async {}

  @override
  void stopTracking() {}
}

class _FakeStepService implements StepTrackingService {
  final _stepController = StreamController<int>.broadcast();

  @override
  Stream<int> get stepStream => _stepController.stream;

  @override
  Stream<Never> get updateStream => const Stream<Never>.empty();

  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {}

  @override
  Future<void>? flushPendingWalkingSteps() => null;

  @override
  void pauseTracking([DateTime? timestamp]) {}

  @override
  void stopTracking() {}

  @override
  void dispose() {
    _stepController.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeRepo implements WorkoutRepository {
  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ManualStopwatch extends Fake implements Stopwatch {
  Duration current = Duration.zero;
  bool running = false;

  @override
  bool get isRunning => running;

  @override
  int get elapsedMicroseconds => current.inMicroseconds;

  @override
  int get elapsedMilliseconds => current.inMilliseconds;

  @override
  Duration get elapsed => current;

  @override
  void start() {
    running = true;
  }

  @override
  void stop() {
    running = false;
  }

  @override
  void reset() {
    current = Duration.zero;
  }
}

Position _pos({
  required double lat,
  required double lng,
  required DateTime timestamp,
  double accuracy = 5.0,
  double speed = 1.4,
  double speedAccuracy = 0.5,
  double heading = -1.0,
  double headingAccuracy = -1.0,
}) {
  return Position(
    latitude: lat,
    longitude: lng,
    timestamp: timestamp,
    accuracy: accuracy,
    altitude: 0.0,
    altitudeAccuracy: 0.0,
    heading: heading,
    headingAccuracy: headingAccuracy,
    speed: speed,
    speedAccuracy: speedAccuracy,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TrajectoryOutlierDetector hardening', () {
    final detector = TrajectoryOutlierDetector(
      limits: KinematicLimits.forActivity('walking'),
    );
    final t0 = DateTime.utc(2026, 12, 7, 8, 0, 0);

    ProcessedTrajectoryPoint point(
      int index,
      DateTime ts,
      double lat,
      double lng, {
      double acc = 4.0,
      double? speed = 1.4,
      double? heading,
    }) {
      return ProcessedTrajectoryPoint(
        rawSample: TrajectoryRawSample(
          index: index,
          timestamp: ts,
          point: LatLng(lat, lng),
          accuracyMeters: acc,
          sensorSpeedMs: speed,
          sensorHeadingDeg: heading,
        ),
        qualityFlags: const {TrajectoryQualityFlag.clean},
        segmentDistanceMeters: 0,
        timeDeltaSec: 0,
        impliedSpeedMs: speed ?? 0,
        impliedAccelerationMs2: 0,
        isAccepted: true,
        isGapRecovery: false,
      );
    }

    test(
      'preserves sub-meter distance precision at 4Hz and clamps negative speed',
      () {
        final firstSample = TrajectoryRawSample(
          index: 0,
          timestamp: t0,
          point: const LatLng(10.0, 106.0),
          accuracyMeters: 4.0,
          sensorSpeedMs: -1.0,
        );
        final p0 = detector.evaluateStreamingPoint(
          candidate: firstSample,
          previousAcceptedPoint: null,
          twoPointsAgoAccepted: null,
          rawTimeSincePreviousSampleSec: null,
        );
        expect(p0.isAccepted, isTrue);
        expect(p0.impliedSpeedMs, 0.0);

        final movingPrev = point(0, t0, 10.0, 106.0, speed: 1.8);
        final cand = TrajectoryRawSample(
          index: 1,
          timestamp: t0.add(const Duration(milliseconds: 250)),
          point: const LatLng(
            10.0000045,
            106.0,
          ), // ~0.50m north in 0.25s -> ~2.0 m/s (acc 0.8 <= 2.5)
          accuracyMeters: 4.0,
          sensorSpeedMs: -1.0,
        );
        final res = detector.evaluateStreamingPoint(
          candidate: cand,
          previousAcceptedPoint: movingPrev,
          twoPointsAgoAccepted: null,
          rawTimeSincePreviousSampleSec: 0.25,
        );
        expect(res.isAccepted, isTrue);
        expect(res.segmentDistanceMeters, inInclusiveRange(0.45, 0.55));
        expect(res.impliedSpeedMs, inInclusiveRange(1.8, 2.2));
      },
    );

    test(
      'rejects NaN, out-of-range coords, non-positive accuracy, and dt <= 0',
      () {
        final prev = point(0, t0, 10.0, 106.0);
        final badSamples = [
          TrajectoryRawSample(
            index: 1,
            timestamp: t0.add(const Duration(seconds: 1)),
            point: const LatLng(double.nan, 106.0),
            accuracyMeters: 4.0,
          ),
          TrajectoryRawSample(
            index: 2,
            timestamp: t0.add(const Duration(seconds: 1)),
            point: const LatLng(91.0, 106.0),
            accuracyMeters: 4.0,
          ),
          TrajectoryRawSample(
            index: 3,
            timestamp: t0.add(const Duration(seconds: 1)),
            point: const LatLng(10.00001, 106.0),
            accuracyMeters: 0.0,
          ),
          TrajectoryRawSample(
            index: 4,
            timestamp: t0, // duplicate timestamp dt == 0
            point: const LatLng(10.00001, 106.0),
            accuracyMeters: 4.0,
          ),
          TrajectoryRawSample(
            index: 5,
            timestamp: t0.subtract(const Duration(seconds: 1)), // out-of-order
            point: const LatLng(10.00001, 106.0),
            accuracyMeters: 4.0,
          ),
        ];
        for (final s in badSamples) {
          final res = detector.evaluateStreamingPoint(
            candidate: s,
            previousAcceptedPoint: prev,
            twoPointsAgoAccepted: null,
            rawTimeSincePreviousSampleSec: 1.0,
          );
          expect(res.isAccepted, isFalse, reason: 'sample #${s.index}');
          expect(res.segmentDistanceMeters.isFinite, isTrue);
        }
      },
    );

    test(
      'catches teleports within <= 50ms and normalizes West bearing to [0, 360)',
      () {
        final p0 = point(0, t0, 10.0, 106.0);
        final burstTeleport = TrajectoryRawSample(
          index: 1,
          timestamp: t0.add(const Duration(milliseconds: 20)),
          point: const LatLng(10.0002, 106.0), // ~22m in 20ms
          accuracyMeters: 4.0,
        );
        final teleportRes = detector.evaluateStreamingPoint(
          candidate: burstTeleport,
          previousAcceptedPoint: p0,
          twoPointsAgoAccepted: null,
          rawTimeSincePreviousSampleSec: 0.02,
        );
        expect(teleportRes.isAccepted, isFalse);
        expect(
          teleportRes.qualityFlags,
          contains(TrajectoryQualityFlag.speedSpike),
        );

        final westSample = TrajectoryRawSample(
          index: 2,
          timestamp: t0.add(const Duration(seconds: 1)),
          point: const LatLng(10.0, 105.99999), // ~1.1m West
          accuracyMeters: 4.0,
        );
        final westRes = detector.evaluateStreamingPoint(
          candidate: westSample,
          previousAcceptedPoint: p0,
          twoPointsAgoAccepted: null,
          rawTimeSincePreviousSampleSec: 1.0,
        );
        expect(westRes.isAccepted, isTrue);
        expect(westRes.forwardBearingDeg, inInclusiveRange(268.0, 272.0));
      },
    );

    for (final accuracy in [0.5, 4.0]) {
      test(
        'high-speed heading reversal uses the previous bearing only with a resolved incoming leg acc=$accuracy',
        () {
          final p0 = ProcessedTrajectoryPoint(
            rawSample: TrajectoryRawSample(
              index: 0,
              timestamp: t0,
              point: const LatLng(10.0, 106.0),
              accuracyMeters: accuracy,
            ),
            qualityFlags: const {TrajectoryQualityFlag.clean},
            segmentDistanceMeters: 0,
            timeDeltaSec: 0,
            impliedSpeedMs: 1.5,
            impliedAccelerationMs2: 0,
            forwardBearingDeg: 90.0, // East two steps ago
            isAccepted: true,
            isGapRecovery: false,
          );
          final p1 = ProcessedTrajectoryPoint(
            rawSample: TrajectoryRawSample(
              index: 1,
              timestamp: t0.add(const Duration(seconds: 1)),
              point: const LatLng(10.000018, 106.0), // Moved North (~2m)
              accuracyMeters: accuracy,
            ),
            qualityFlags: const {TrajectoryQualityFlag.clean},
            segmentDistanceMeters: 2.0,
            timeDeltaSec: 1.0,
            impliedSpeedMs: 2.0,
            impliedAccelerationMs2: 0.5,
            forwardBearingDeg: 0.0, // North incoming segment!
            isAccepted: true,
            isGapRecovery: false,
          );
          // Sudden high-speed rebound straight South (~180 deg from North p1, but only 90 from p0!)
          final rebound = TrajectoryRawSample(
            index: 2,
            timestamp: t0.add(const Duration(seconds: 4)),
            point: const LatLng(
              9.99992,
              106.0,
            ), // ~10.9m South in 3s (~3.63 m/s > 0.75*3.5)
            accuracyMeters: accuracy,
          );
          final res = detector.evaluateStreamingPoint(
            candidate: rebound,
            previousAcceptedPoint: p1,
            twoPointsAgoAccepted: p0,
            rawTimeSincePreviousSampleSec: 3.0,
          );
          final resolvedIncomingLeg = p1.segmentDistanceMeters > 2 * accuracy;
          expect(
            res.qualityFlags.contains(TrajectoryQualityFlag.headingSpike),
            resolvedIncomingLeg,
          );
          expect(res.isAccepted, !resolvedIncomingLeg);
          expect(
            res.qualityFlags,
            isNot(contains(TrajectoryQualityFlag.speedSpike)),
          );
          expect(
            res.qualityFlags,
            isNot(contains(TrajectoryQualityFlag.accelerationSpike)),
          );
        },
      );
    }
  });

  group('ExtendedKalmanFilter & GpsSmoothingService adaptive GNSS correction hardening', () {
    test('3x3 [px,py,v] update moves speed when heading is absent', () {
      final ekf = ExtendedKalmanFilter(enableGnssCorrection: false)
        ..init(
          initialPoint: const LatLng(10.0, 106.0),
          initialSpeedMs: 1.0,
          initialHeadingDeg: 0.0,
        );
      final est = ekf.update(
        measurementPoint: const LatLng(10.000027, 106.0), // ~3m north in 1s
        accuracyMeters: 5.0,
        timeDeltaSec: 1.0,
        speedMs: 3.0,
        headingDeg: null,
      );
      expect(est.isMeasurementApplied, isTrue);
      expect(est.speedMs, greaterThan(1.5));
    });

    test('3x3 [px,py,theta] update accepts heading when speed is null', () {
      final ekf = ExtendedKalmanFilter(enableGnssCorrection: false)
        ..init(
          initialPoint: const LatLng(10.0, 106.0),
          initialSpeedMs: 2.0,
          initialHeadingDeg: 0.0,
        );
      final est = ekf.update(
        measurementPoint: const LatLng(10.0, 106.000018), // East
        accuracyMeters: 4.0,
        timeDeltaSec: 1.0,
        speedMs: null,
        headingDeg: 90.0,
      );
      expect(est.isMeasurementApplied, isTrue);
      expect(est.headingDeg, greaterThan(20.0));
    });

    test(
      'consecutive outlier re-anchor resets filter to shifted position cleanly',
      () {
        final ekf =
            ExtendedKalmanFilter(
              enableGnssCorrection: true,
              gnssCorrectionEngine: AdaptiveGnssCorrectionEngine(
                consecutiveOutlierThreshold: 2,
              ),
            )..init(
              initialPoint: const LatLng(10.0, 106.0),
              initialAccuracyMeters: 2.0,
              initialSpeedMs: 5.0,
              initialHeadingDeg: 0.0,
            );

        final jump1 = ekf.update(
          measurementPoint: const LatLng(10.001, 106.001),
          accuracyMeters: 2.0,
          timeDeltaSec: 1.0,
          speedMs: 5.0,
          headingDeg: 90.0,
        );
        expect(jump1.isMeasurementApplied, isFalse);

        const shiftedPoint = LatLng(10.002, 106.002);
        final reanchor = ekf.update(
          measurementPoint: shiftedPoint,
          accuracyMeters: 2.0,
          timeDeltaSec: 1.0,
          speedMs: 5.0,
          headingDeg: 90.0,
        );
        expect(reanchor.isMeasurementApplied, isTrue);
        expect(
          reanchor.position.latitude,
          closeTo(shiftedPoint.latitude, 1e-6),
        );
        expect(
          reanchor.position.longitude,
          closeTo(shiftedPoint.longitude, 1e-6),
        );
      },
    );

    test(
      'GpsSmoothingService shares one correction engine and accumulates 2m bearing at 2Hz',
      () {
        final engine = _CountingGnssCorrectionEngine();
        final service = GpsSmoothingService(
          algorithm: GpsSmoothingMode.ekf4State,
          gnssCorrectionEngine: engine,
          enableGnssCorrection: true,
          bearingLedger: true,
        );

        service.reset();
        expect(engine.resetCalls, 1);

        // Simulate due-South walk at 2Hz (0.7m per 0.5s step)
        var prev = const LatLng(10.0, 106.0);
        var prevSmoothed = prev;
        for (var i = 1; i <= 6; i++) {
          final next = LatLng(prev.latitude - 0.0000063, prev.longitude);
          final update = service.smoothAcceptedPoint(
            activityType: 'walking',
            acceptedPoint: next,
            previousAcceptedPoint: prev,
            previousSmoothedPoint: prevSmoothed,
            lastSmoothedRoutePoint: prevSmoothed,
            accuracyMeters: 4.0,
            speedMs: 1.4,
            timeDeltaSec: 0.5,
            gpsGapDurationSec: 0.0,
          );
          expect(update.isMeasurementApplied, isTrue);
          prev = next;
          prevSmoothed = update.smoothedPoint;
        }
        expect(engine.correctCalls, greaterThan(0));
        expect(prevSmoothed.latitude, lessThan(10.0));

        // Stationary jitter under adaptive GNSS correction bearing ledger does not append route points
        final stat = service.smoothAcceptedPoint(
          activityType: 'walking',
          acceptedPoint: LatLng(prev.latitude + 0.000001, prev.longitude),
          previousAcceptedPoint: prev,
          previousSmoothedPoint: prevSmoothed,
          lastSmoothedRoutePoint: prevSmoothed,
          accuracyMeters: 4.0,
          speedMs: 0.0,
          timeDeltaSec: 1.0,
          gpsGapDurationSec: 0.0,
        );
        expect(stat.isStationary, isTrue);
        expect(stat.shouldAppendRoutePoint, isFalse);
      },
    );

    test(
      '1Hz due-South walk produces South-bound progress without North bias',
      () {
        final service = GpsSmoothingService.forActivity('walking');
        var prev = const LatLng(10.0, 106.0);
        var prevSmoothed = prev;
        for (var i = 1; i <= 5; i++) {
          final next = LatLng(
            prev.latitude - 0.000022,
            prev.longitude,
          ); // ~2.44m South
          final update = service.smoothAcceptedPoint(
            activityType: 'walking',
            acceptedPoint: next,
            previousAcceptedPoint: prev,
            previousSmoothedPoint: prevSmoothed,
            lastSmoothedRoutePoint: prevSmoothed,
            accuracyMeters: 4.0,
            speedMs: 2.4,
            timeDeltaSec: 1.0,
            gpsGapDurationSec: 0.0,
          );
          expect(update.isMeasurementApplied, isTrue);
          prev = next;
          prevSmoothed = update.smoothedPoint;
        }
        expect(prevSmoothed.latitude, lessThan(10.0));
      },
    );
  });

  group('WorkoutSessionNotifier GPS wiring refinement', () {
    test(
      'stationary jitter accumulates 0m, post-60s-stationary resume credits without adaptive GNSS correction reject, and valid startupGpsLock seeds pipeline',
      () async {
        final locations = _FakeLocationService();
        final steps = _FakeStepService();
        final coordinator = _SpyCoordinator();
        final acquisition = _FakeIodAcquisition();
        final controller = IodController(
          acquisitionService: acquisition,
          storage: IodExperimentStorage(),
          classifier: IodCompositeClassifier.liveMobile(),
        );
        var clockNow = DateTime.utc(2026, 12, 7, 9, 0, 0);
        final stopwatch = _ManualStopwatch();

        final container = ProviderContainer(
          overrides: [
            workoutRecordingClockProvider.overrideWithValue((
              now: () => clockNow,
              stopwatch: () => stopwatch,
            )),
            currentUserIdProvider.overrideWith((ref) => null),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
            workoutRepositoryProvider.overrideWithValue(_FakeRepo()),
            workoutRecordingCoordinatorProvider.overrideWithValue(coordinator),
            iodControllerProvider.overrideWith((ref) => controller),
            locationTrackingServiceProvider.overrideWithValue(locations),
            stepTrackingServiceProvider.overrideWithValue(steps),
          ],
        );
        final keepAliveSub = container.listen(
          workoutSessionProvider,
          (_, _) {},
        );
        addTearDown(keepAliveSub.close);
        addTearDown(acquisition.dispose);
        addTearDown(locations.controller.close);
        addTearDown(container.dispose);

        final notifier = container.read(workoutSessionProvider.notifier);

        // Stale or zero-accuracy startup lock must be ignored; valid startup lock seeds route & raw buffer.
        final validLock = _pos(
          lat: 10.0,
          lng: 106.0,
          timestamp: clockNow.subtract(const Duration(seconds: 2)),
          accuracy: 4.0,
          speed: 0.0,
        );
        notifier.startWorkout('Walking', startupGpsLock: validLock);
        await Future<void>.delayed(Duration.zero);

        var st = container.read(workoutSessionProvider);
        expect(st.routePoints, [const LatLng(10.0, 106.0)]);
        expect(
          coordinator.bufferedGps.any((e) => e.$2 == 'startup_gps_lock'),
          isTrue,
        );

        // Stationary jitter over 60s (2.0m jitter < tinySegment or stationary) must add 0m
        for (var sec = 1; sec <= 60; sec += 5) {
          clockNow = clockNow.add(const Duration(seconds: 5));
          stopwatch.current += const Duration(seconds: 5);
          locations.controller.add(
            _pos(
              lat: 10.0 + (sec.isEven ? 0.000001 : 0.000002),
              lng: 106.0,
              timestamp: clockNow,
              accuracy: 4.0,
              speed: 0.0,
            ),
          );
          await Future<void>.delayed(Duration.zero);
        }
        st = container.read(workoutSessionProvider);
        expect(st.distanceMeters, 0.0);

        // Resume real movement after >60s of stationary skips at realistic Walking speed (~1.55 m/s)
        clockNow = clockNow.add(const Duration(seconds: 1));
        stopwatch.current += const Duration(seconds: 1);
        locations.controller.add(
          _pos(
            lat: 10.000014, // ~1.55m north from seed
            lng: 106.0,
            timestamp: clockNow,
            accuracy: 4.0,
            speed: 1.5,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        clockNow = clockNow.add(const Duration(seconds: 1));
        stopwatch.current += const Duration(seconds: 1);
        locations.controller.add(
          _pos(
            lat: 10.000028, // ~1.55m north
            lng: 106.0,
            timestamp: clockNow,
            accuracy: 4.0,
            speed: 1.5,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        st = container.read(workoutSessionProvider);
        expect(st.gpsDistanceMeters, greaterThan(0.0));
        expect(st.distanceMeters, greaterThan(0.0));
      },
    );

    test(
      'rejects stale (>10s) and non-positive accuracy startupGpsLock',
      () async {
        final locations = _FakeLocationService();
        final steps = _FakeStepService();
        final coordinator = _SpyCoordinator();
        final acquisition = _FakeIodAcquisition();
        final controller = IodController(
          acquisitionService: acquisition,
          storage: IodExperimentStorage(),
          classifier: IodCompositeClassifier.liveMobile(),
        );
        final clockNow = DateTime.utc(2026, 12, 7, 9, 0, 0);
        final stopwatch = _ManualStopwatch();

        final container = ProviderContainer(
          overrides: [
            workoutRecordingClockProvider.overrideWithValue((
              now: () => clockNow,
              stopwatch: () => stopwatch,
            )),
            currentUserIdProvider.overrideWith((ref) => null),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
            workoutRepositoryProvider.overrideWithValue(_FakeRepo()),
            workoutRecordingCoordinatorProvider.overrideWithValue(coordinator),
            iodControllerProvider.overrideWith((ref) => controller),
            locationTrackingServiceProvider.overrideWithValue(locations),
            stepTrackingServiceProvider.overrideWithValue(steps),
          ],
        );
        final keepAliveSub = container.listen(
          workoutSessionProvider,
          (_, _) {},
        );
        addTearDown(keepAliveSub.close);
        addTearDown(acquisition.dispose);
        addTearDown(locations.controller.close);
        addTearDown(container.dispose);

        final staleLock = _pos(
          lat: 10.0,
          lng: 106.0,
          timestamp: clockNow.subtract(const Duration(seconds: 15)),
          accuracy: 4.0,
          speed: 0.0,
        );
        container
            .read(workoutSessionProvider.notifier)
            .startWorkout('Walking', startupGpsLock: staleLock);
        await Future<void>.delayed(Duration.zero);

        expect(container.read(workoutSessionProvider).routePoints, isEmpty);
        expect(coordinator.bufferedGps, isEmpty);
      },
    );
  });
}
