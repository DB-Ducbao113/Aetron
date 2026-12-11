import 'dart:convert';

import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_lap_tracker.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_calorie_calculator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_checkpoint_store.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_distance_state_reducer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

final class _ReplacementLapProcessor implements RecordLapProcessor {
  @override
  bool get hasUnallocatableLapJump => false;
  @override
  void reset() {}
  @override
  List<WorkoutLapSplit> capture({
    required double totalDistanceMeters,
    required int elapsedSec,
    required List<WorkoutLapSplit> existingSplits,
  }) => existingSplits;
  @override
  List<WorkoutLapSplit> finalize({
    required double totalDistanceMeters,
    required int captureElapsedSec,
    required int finalDurationSec,
    required List<WorkoutLapSplit> existingSplits,
  }) => existingSplits;
}

final class _ReplacementCalorieCalculator implements RecordCalorieCalculator {
  @override
  ({int value, bool available}) calculate({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    required int movingDurationSec,
    required int previousCalories,
    required MotionCoverageSnapshot coverage,
    required bool requiresGpsTracking,
  }) => (value: 42, available: true);
}

final class _ReplacementSensorPort implements WorkoutSensorPort {
  // The test only verifies the DI boundary. Device-dependent methods must
  // have dedicated stream/cancellation tests before a replacement ships.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _AlternativeGpsFilter implements RecordGpsFilterPort {
  int applied = 0;

  @override
  GpsFilterAlgorithm get algorithm => GpsFilterAlgorithm.acceptedGnss;
  @override
  String get algorithmName => 'test_accepted_gnss';
  @override
  bool get usesP02BearingLedger => false;
  @override
  bool get usesSelectedDistance => false;
  @override
  void reset() => applied = 0;
  @override
  void seedAnchor({
    required LatLng point,
    double accuracyMeters = 5,
    double speedMs = 0,
    double? headingDeg,
  }) => applied = 0;

  @override
  GpsSmoothingUpdate smoothAcceptedPoint({
    required String activityType,
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required LatLng? previousSmoothedPoint,
    required LatLng? lastSmoothedRoutePoint,
    required double accuracyMeters,
    required double speedMs,
    double? speedAccuracyMs,
    required double timeDeltaSec,
    required double gpsGapDurationSec,
    double? sensorHeadingDeg,
    bool resetAnchor = false,
  }) {
    applied++;
    return GpsSmoothingUpdate(
      smoothedPoint: acceptedPoint,
      shouldAppendRoutePoint: true,
      isStationary: false,
      confidence: GpsConfidence.high,
    );
  }
}

final class _CheckpointRepository extends Fake implements WorkoutRepository {
  WorkoutSession? local;
  bool? synced;

  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    local = session;
    synced = isSynced;
  }
}

Position _position({
  required DateTime timestamp,
  double latitude = 10.0,
  double longitude = 106.0,
}) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: timestamp,
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Independent lap processor', () {
    test('completed + final partial lap conserve measured distance/time', () {
      final processor = RecordLapTracker();
      final full = processor.capture(
        totalDistanceMeters: 1000,
        elapsedSec: 300,
        existingSplits: const [],
      );
      expect(full, hasLength(1));
      expect(full.single.distanceKm, 1.0);
      expect(full.single.durationSeconds, 300);
      final finalSplits = processor.finalize(
        totalDistanceMeters: 1350,
        captureElapsedSec: 420,
        finalDurationSec: 420,
        existingSplits: full,
      );
      expect(finalSplits, hasLength(2));
      expect(
        finalSplits.fold<double>(0, (sum, lap) => sum + lap.distanceKm),
        closeTo(1.35, 1e-12),
      );
      expect(
        finalSplits.fold<int>(0, (sum, lap) => sum + lap.durationSeconds),
        420,
      );
      expect(processor.hasUnallocatableLapJump, isFalse);
    });

    test('a multi-kilometre jump cannot forge lap boundaries', () {
      final processor = RecordLapTracker();
      final splits = processor.capture(
        totalDistanceMeters: 2310,
        elapsedSec: 120,
        existingSplits: const [],
      );
      expect(splits, isEmpty);
      expect(processor.hasUnallocatableLapJump, isTrue);
      expect(
        processor.finalize(
          totalDistanceMeters: 2600,
          captureElapsedSec: 180,
          finalDurationSec: 180,
          existingSplits: splits,
        ),
        isEmpty,
      );
      processor.reset();
      expect(processor.hasUnallocatableLapJump, isFalse);
      expect(
        processor.capture(
          totalDistanceMeters: 1000,
          elapsedSec: 200,
          existingSplits: const [],
        ),
        hasLength(1),
      );
    });

    test(
      'terminal duration must not change stopwatch-backed boundary timing',
      () {
        final processor = RecordLapTracker();
        final first = processor.capture(
          totalDistanceMeters: 1000,
          elapsedSec: 100,
          existingSplits: const [],
        );
        final finalSplits = processor.finalize(
          totalDistanceMeters: 2000,
          captureElapsedSec: 200,
          finalDurationSec: 300,
          existingSplits: first,
        );
        expect(finalSplits, hasLength(2));
        expect(finalSplits.last.durationSeconds, 100);
      },
    );
  });

  group('Input adapters never authorize distance', () {
    const gps = DefaultRecordGpsObservationPolicy();
    const steps = DefaultRecordStepObservationPolicy();
    final receipt = DateTime.utc(2026, 12, 11, 8);

    test(
      'GPS invalid coordinates and future capture remain distinguishable',
      () {
        expect(
          gps.hasUsableCoordinates(
            _position(timestamp: receipt, latitude: double.nan),
          ),
          isFalse,
        );
        expect(
          gps.hasUsableCoordinates(
            _position(timestamp: receipt, longitude: 180.1),
          ),
          isFalse,
        );
        final future = _position(
          timestamp: receipt.add(const Duration(milliseconds: 1)),
        );
        expect(gps.isFutureCapture(future, receipt), isTrue);
        expect(
          gps.archiveSource(
            isSignalWeak: false,
            requiresAnchorReset: false,
            isFutureCapture: true,
          ),
          'geolocator_position_stream_future_at_receipt',
        );
        expect(
          gps.archiveSource(
            isSignalWeak: true,
            requiresAnchorReset: false,
            isFutureCapture: false,
          ),
          'geolocator_position_stream_recovery',
        );
      },
    );

    test('step policy prevents stale totals and pre-resume observations', () {
      expect(steps.isOutdatedTotal(observed: 10, lastObserved: 12), isTrue);
      expect(steps.isOutdatedTotal(observed: 12, lastObserved: 12), isFalse);
      final resume = receipt;
      final before = receipt.subtract(const Duration(microseconds: 1));
      expect(
        steps.capturedBeforeResume(resumedAt: resume, capturedAt: before),
        isTrue,
      );
      expect(
        steps.hasPlausibleCapture(
          capture: before,
          receipt: receipt,
          resumedAt: resume,
        ),
        isFalse,
      );
      expect(
        steps.hasPlausibleCapture(
          capture: receipt.add(const Duration(seconds: 1)),
          receipt: receipt,
          resumedAt: null,
        ),
        isFalse,
      );
    });
  });

  test('calorie policy has no dependency on GPS streams or Riverpod', () {
    const calculator = StandardRecordCalorieCalculator();
    final t = DateTime.utc(2026, 12, 11);
    final profile = UserProfile(
      id: 'sample',
      userId: 'sample',
      weightKg: 60,
      heightCm: 170,
      gender: 'male',
      createdAt: t,
      updatedAt: t,
    );
    final coverage = WorkoutMotionAccounting().buildSnapshot(
      elapsedActiveUs: 1000000,
      manualPausedUs: 0,
    );
    final result = calculator.calculate(
      profile: profile,
      activityType: 'walking',
      distanceMeters: 0,
      durationSec: 1,
      movingDurationSec: 0,
      previousCalories: 0,
      coverage: coverage,
      requiresGpsTracking: true,
    );
    expect(result.value, greaterThanOrEqualTo(0));
  });

  test('separate lap/calorie/sensor implementations install without edits', () {
    final lap = _ReplacementLapProcessor();
    final calorie = _ReplacementCalorieCalculator();
    final sensor = _ReplacementSensorPort();
    final container = ProviderContainer(
      overrides: [
        recordLapProcessorFactoryProvider.overrideWithValue(() => lap),
        recordCalorieCalculatorProvider.overrideWithValue(calorie),
        recordSensorControllerProvider.overrideWithValue(sensor),
      ],
    );
    addTearDown(container.dispose);
    expect(container.read(recordLapProcessorFactoryProvider)(), same(lap));
    expect(container.read(recordCalorieCalculatorProvider), same(calorie));
    expect(container.read(recordSensorControllerProvider), same(sensor));
  });

  test('GPS filter algorithm can be replaced through the Record port', () {
    final replacement = _AlternativeGpsFilter();
    final container = ProviderContainer(
      overrides: [
        gpsSmoothingFactoryProvider.overrideWithValue(
          (activity) => replacement,
        ),
      ],
    );
    addTearDown(container.dispose);
    final port = container.read(gpsSmoothingFactoryProvider)('Walking');
    expect(port, same(replacement));
    final result = port.smoothAcceptedPoint(
      activityType: 'walking',
      acceptedPoint: const LatLng(10, 106),
      previousAcceptedPoint: null,
      previousSmoothedPoint: null,
      lastSmoothedRoutePoint: null,
      accuracyMeters: 5,
      speedMs: 0,
      timeDeltaSec: 1,
      gpsGapDurationSec: 0,
    );
    expect(result.isMeasurementApplied, isTrue);
    expect(replacement.applied, 1);
    port.reset();
    expect(replacement.applied, 0);
  });

  test('lifecycle policy is replaceable and preserves other metrics', () {
    const lifecycle = WorkoutSessionLifecycle();
    final startedAt = DateTime.utc(2026, 12, 11);
    final initialized = lifecycle.createInitializingState(
      sessionId: 'fixture',
      activityType: 'walking',
      trackingMode: 'outdoor',
      environmentHint: 'outdoor',
      recordingSource: 'gps',
      modeDecisionLocked: true,
      strideLengthMeters: 0.7,
      startedAt: startedAt,
    );
    expect(initialized.status, RecordingState.initializing);
    final active = lifecycle.activate(
      current: initialized,
      recordingSource: 'gps',
    );
    final updated = active.copyWith(distanceMeters: 42, stepCount: 18);
    final paused = lifecycle.pause(
      current: updated,
      pauseAutoStopRemainingSeconds: 900,
    );
    expect(paused.status, RecordingState.paused);
    expect(paused.distanceMeters, 42);
    expect(paused.stepCount, 18);
    final resumed = lifecycle.resume(paused);
    expect(resumed.status, RecordingState.active);
    expect(resumed.distanceMeters, 42);
    expect(resumed.stepCount, 18);
    final stopping = lifecycle.stopping(resumed);
    expect(stopping.status, RecordingState.stopping);
    final finished = lifecycle.finish(
      current: stopping,
      caloriesBurned: 3,
      avgSpeedKmh: 2,
      sessionId: 'fixture',
      gpsAnalysis: const WorkoutGpsAnalysis(),
    );
    expect(finished.status, RecordingState.finished);
    expect(finished.distanceMeters, 42);
    expect(finished.stepCount, 18);
  });

  test(
    'checkpoint store archives locally without changing final session',
    () async {
      final repo = _CheckpointRepository();
      const store = LocalRecordCheckpointStore();
      final now = DateTime.utc(2026, 12, 11);
      final session = WorkoutSession(
        id: '22222222-2222-4222-8222-222222222222',
        userId: 'owner',
        activityType: 'walking',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 1)),
        durationSec: 60,
        movingTimeSec: 20,
        distanceKm: 0.01,
        steps: 12,
        avgSpeedKmh: 0.6,
        caloriesKcal: 0,
        mode: 'outdoor',
        createdAt: now,
        routeMatchMetricsJson: '{"source_revision":"unchanged"}',
      );
      final queue = RecordingPersistence<WorkoutSession>();
      var pauseSaved = false;
      final errors = <Object>[];
      await store.persist(
        queue: queue,
        repository: repo,
        finalizedSession: session,
        isPauseSnapshot: true,
        force: false,
        onPauseSaved: () => pauseSaved = true,
        onError: (error, _) => errors.add(error),
      );
      expect(pauseSaved, isTrue);
      expect(errors, isEmpty);
      expect(repo.synced, isFalse);
      expect(repo.local, isNotNull);
      final metrics = jsonDecode(repo.local!.routeMatchMetricsJson) as Map;
      expect(metrics['recording_checkpoint'], isTrue);
      expect(metrics['source_revision'], 'unchanged');
      expect(
        (jsonDecode(session.routeMatchMetricsJson) as Map).containsKey(
          'recording_checkpoint',
        ),
        isFalse,
      );
    },
  );

  test('GPS and motion credits update only their owned distance component', () {
    const reducer = StandardRecordDistanceStateReducer();
    const lastFix = LatLng(10, 106);
    const newFix = LatLng(10.00001, 106);
    final current = WorkoutSessionState(
      status: RecordingState.active,
      sessionId: 'immutable-session',
      activityType: 'walking',
      trackingMode: 'indoor',
      recordingSource: 'step_fallback',
      distanceMeters: 25,
      gpsDistanceMeters: 10,
      stepDistanceMeters: 15,
      stepCount: 20,
      routePoints: const [lastFix],
    );
    final gps = reducer.acceptGps(
      current: current,
      canonicalDistanceMeters: 27,
      creditedGpsMeters: 2,
      livePoint: newFix,
      displayedPoint: newFix,
      routeCandidate: newFix,
      breakDisplayRoute: true,
      gpsConfidence: GpsConfidence.high,
      stationary: false,
      speedKmh: 5,
      lapSplits: const [],
      caloriesKcal: 2,
      caloriesAvailable: true,
      gpsGapDurationSec: 0,
    );
    expect(gps.recordingSource, 'gps');
    expect(gps.gpsDistanceMeters, 12);
    expect(gps.stepDistanceMeters, 15);
    expect(gps.stepCount, 20);
    expect(gps.distanceMeters, 27);
    expect(gps.sessionId, current.sessionId);
    expect(gps.gpsGapMarker, newFix);
    expect(current.distanceMeters, 25);

    final motion = reducer.acceptMotion(
      current: gps,
      canonicalDistanceMeters: 30,
      creditedMotionMeters: 3,
      isAutoPaused: false,
      lapSplits: const [],
      caloriesKcal: 3,
      caloriesAvailable: true,
    );
    expect(motion.gpsDistanceMeters, 12);
    expect(motion.stepDistanceMeters, 18);
    expect(motion.stepCount, 20);
    expect(motion.routePoints, same(gps.routePoints));
    expect(motion.sessionId, current.sessionId);
    expect(motion.distanceMeters, 30);
  });
}
