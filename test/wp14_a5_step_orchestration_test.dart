import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/native_sensor_platform_channel.dart';
import 'package:fitness_exercise_application/features/iod/data/repositories/iod_experiment_storage.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_record_entry.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';

class _FakeLocations implements LocationTrackingService {
  final fixes = StreamController<Position>.broadcast(sync: true);
  bool failStartup = false;

  void emit(Position position) => fixes.add(position);

  @override
  Future<void> startTracking(String activityType) async {
    if (failStartup) throw StateError('step-only test startup');
  }

  @override
  Stream<Position> get positionStream => fixes.stream;

  @override
  Future<Position?> getLastKnownPosition() async => null;

  @override
  Future<Position?> getCurrentPositionWithTimeout({
    Position? fallback,
    Duration timeout = const Duration(seconds: 4),
  }) async => null;

  @override
  void stopTracking() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSteps implements StepTrackingService {
  final events = StreamController<WorkoutStepUpdate>.broadcast(sync: true);
  bool _cadenceAvailable = false;

  void emit(WorkoutStepUpdate update) {
    _cadenceAvailable = update.isCadenceAvailable;
    events.add(update);
  }

  @override
  bool get isCadenceAvailable => _cadenceAvailable;

  @override
  Stream<WorkoutStepUpdate> get updateStream => events.stream;

  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {}

  @override
  void pauseTracking([DateTime? timestamp]) {}

  @override
  void resumeTracking([DateTime? timestamp]) {}

  @override
  Future<void>? flushPendingWalkingSteps() => null;

  @override
  void stopTracking() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoRemote
    implements
        RawTrackingRemoteDataSource,
        WorkoutRemoteDataSource,
        WorkoutProcessingRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryWorkoutRepository implements WorkoutRepository {
  final saved = <WorkoutSession>[];

  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    saved.add(session);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryIodStorage extends IodExperimentStorage {
  @override
  Future<void> appendRecord(IodRecordEntry entry) async {}
}

class _A5Harness {
  _A5Harness(
    this.tester, {
    bool failGpsStartup = true,
    GpsSmoothingService Function(String)? gpsFactory,
  }) : origin = DateTime.utc(2026, 12, 5, 10, 0, 0),
       wallStart = tester.binding.clock.now() {
    locations.failStartup = failGpsStartup;
    final remote = _NoRemote();
    final iod = IodSensorAcquisitionService(
      now: now,
      nativeChannel: NativeSensorPlatformChannel(isAndroidOverride: false),
    );
    coordinator = WorkoutRecordingCoordinator(
      rawTracking: remote,
      workoutRemote: remote,
      processingRemote: remote,
      currentUserId: () => null,
      snapshotClock: now,
      persistGps: (LocalGPSPoint point) async => rawGps.add(point),
      persistStep: (LocalStepInterval interval) async => rawSteps.add(interval),
    );
    container = ProviderContainer(
      overrides: [
        if (gpsFactory != null)
          workoutGpsSmoothingFactoryProvider.overrideWithValue(gpsFactory),
        appConnectionProvider.overrideWith((ref) => Stream.value(false)),
        currentUserIdProvider.overrideWith((ref) => profileOwner),
        metricUnitsPreferenceProvider.overrideWith((ref) => true),
        workoutRepositoryProvider.overrideWithValue(repository),
        workoutRecordingCoordinatorProvider.overrideWithValue(coordinator),
        locationTrackingServiceProvider.overrideWithValue(locations),
        stepTrackingServiceProvider.overrideWithValue(steps),
        workoutRecordingClockProvider.overrideWithValue((
          now: now,
          stopwatch: tester.binding.clock.stopwatch,
        )),
        iodAcquisitionServiceProvider.overrideWithValue(iod),
        iodStorageProvider.overrideWithValue(_MemoryIodStorage()),
      ],
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final suffix in const [
      'method',
      'user_accel',
      'magnetometer',
      'gyroscope',
      'barometer',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel('dev.fluttercommunity.plus/sensors/$suffix'),
        (_) async => null,
      );
    }
    container.listen(workoutSessionProvider, (_, _) {});
  }

  final WidgetTester tester;
  final DateTime origin;
  final DateTime wallStart;
  final locations = _FakeLocations();
  final steps = _FakeSteps();
  final repository = _MemoryWorkoutRepository();
  final rawGps = <LocalGPSPoint>[];
  final rawSteps = <LocalStepInterval>[];
  late final WorkoutRecordingCoordinator coordinator;
  late final ProviderContainer container;
  String? profileOwner = 'owner_a';

  Duration elapsed() => tester.binding.clock.now().difference(wallStart);
  DateTime now() => origin.add(elapsed());
  WorkoutSessionNotifier get notifier =>
      container.read(workoutSessionProvider.notifier);
  WorkoutSessionState get state => container.read(workoutSessionProvider);

  Future<void> start(String activityType) async {
    notifier.startWorkout(activityType);
    await tester.pump(Duration.zero);
  }

  Future<void> pumpMs(int ms) async {
    await tester.pump(Duration(milliseconds: ms));
  }

  Future<void> settle(Future<void> future) async {
    var completed = false;
    final tracked = future.whenComplete(() => completed = true);
    for (var turn = 0; turn < 20 && !completed; turn++) {
      await tester.pump(Duration.zero);
      if (!completed) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      }
    }
    expect(completed, isTrue);
    await tracked;
  }

  Future<void> pause() => settle(notifier.pauseWorkout());

  Future<void> resume() => settle(notifier.resumeWorkout());

  Future<void> stop() => settle(notifier.stopWorkout());

  Future<void> dispose() async {
    container.dispose();
    await locations.fixes.close();
    await steps.events.close();
  }
}

class _MisleadingDisplay extends GpsSmoothingService {
  _MisleadingDisplay() : super(algorithm: GpsFilterAlgorithm.acceptedGnss);
  int calls = 0;
  bool? lastEvidence;
  bool? lastReturnedCue;

  @override
  GpsSmoothingUpdate smoothAcceptedPoint({
    required String activityType,
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required LatLng? previousSmoothedPoint,
    required LatLng? lastSmoothedRoutePoint,
    required double accuracyMeters,
    required double speedMs,
    required double timeDeltaSec,
    required double gpsGapDurationSec,
    double? sensorHeadingDeg,
    bool resetAnchor = false,
    bool? stationaryEvidence,
  }) {
    calls++;
    lastEvidence = stationaryEvidence;
    final display = super.smoothAcceptedPoint(
      activityType: activityType,
      acceptedPoint: acceptedPoint,
      previousAcceptedPoint: previousAcceptedPoint,
      previousSmoothedPoint: previousSmoothedPoint,
      lastSmoothedRoutePoint: lastSmoothedRoutePoint,
      accuracyMeters: accuracyMeters,
      speedMs: speedMs,
      timeDeltaSec: timeDeltaSec,
      gpsGapDurationSec: gpsGapDurationSec,
      sensorHeadingDeg: sensorHeadingDeg,
      resetAnchor: resetAnchor,
      stationaryEvidence: stationaryEvidence,
    );
    lastReturnedCue = !display.isStationary;
    return GpsSmoothingUpdate(
      smoothedPoint: display.smoothedPoint,
      shouldAppendRoutePoint: display.shouldAppendRoutePoint,
      isStationary: lastReturnedCue!,
      confidence: display.confidence,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final speed in [0.0, 2.0]) {
    testWidgets(
      'B4: misleading display cue cannot own stillness at $speed m/s',
      (tester) async {
        final display = _MisleadingDisplay();
        final h = _A5Harness(
          tester,
          failGpsStartup: false,
          gpsFactory: (_) => display,
        );
        try {
          await h.start('Walking');
          Position fix(double latitude) => Position(
            latitude: latitude,
            longitude: 106,
            timestamp: h.now(),
            accuracy: 5,
            altitude: 0,
            altitudeAccuracy: 0,
            heading: 0,
            headingAccuracy: 0,
            speed: speed,
            speedAccuracy: 1,
          );
          await h.pumpMs(1000);
          h.locations.emit(fix(10));
          await h.pumpMs(1000);
          h.locations.emit(fix(10.000018));
          await h.pumpMs(1000);
          h.locations.emit(fix(10.000036));
          await h.pumpMs(1000);
          expect(h.rawGps.length, greaterThanOrEqualTo(3));
          expect(display.calls, greaterThanOrEqualTo(2));
          expect(display.lastEvidence, speed == 0);
          expect(display.lastReturnedCue, speed != 0);
          expect(h.state.isStationaryByGps, speed == 0);
          if (speed == 0) {
            expect(h.state.distanceMeters, 0);
            expect(h.state.movingTimeSeconds, 0);
          } else {
            expect(h.state.distanceMeters, greaterThan(0));
            expect(h.state.movingTimeSeconds, greaterThan(0));
          }
        } finally {
          await h.stop();
          await h.dispose();
        }
      },
    );
  }

  group('WP-14 A5 Step-Based Orchestration Contracts', () {
    testWidgets(
      'Walking without profile receives auxiliary native distance (delta=0) and late setUserProfile switches cleanly to Pratama Eq. 3',
      (tester) async {
        final h = _A5Harness(tester);
        try {
          await h.start('Walking');
          await h.pumpMs(1000);

          // Forest Oak emits steps without profile and without native distance -> unavailable
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 10,
              activeSessionSteps: 10,
              deltaSteps: 10,
              currentCadenceSpm: 110,
              avgCadenceSpm: 110,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
            ),
          );
          expect(h.state.stepDistanceMeters, equals(0.0));
          expect(h.state.hasUnavailableStepDistance, isTrue);
          expect(h.state.stepLengthSource, equals('unavailable'));

          // CoreMotion auxiliary native distance tick arrives (deltaSteps = 0)
          await h.pumpMs(1000);
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 10,
              activeSessionSteps: 10,
              deltaSteps: 0,
              currentCadenceSpm: 110,
              avgCadenceSpm: 110,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
              nativeDistanceDeltaMeters: 7.4,
            ),
          );
          expect(h.state.stepDistanceMeters, closeTo(7.4, 1e-9));
          expect(h.state.distanceMeters, closeTo(7.4, 1e-9));
          expect(
            h.state.stepLengthSource,
            equals('apple_cmpedometer_distance'),
          );

          // Foreign owner profile arrives -> must be ignored!
          h.notifier.setUserProfile(
            profileUserId: 'foreign_user',
            heightCm: 185,
            gender: 'male',
          );
          await h.pumpMs(1000);
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 20,
              activeSessionSteps: 20,
              deltaSteps: 10,
              currentCadenceSpm: 112,
              avgCadenceSpm: 111,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
            ),
          );
          expect(h.state.stepDistanceMeters, closeTo(7.4, 1e-9));

          // Late async load of matching owner profile -> switches to Pratama Eq. 3
          h.notifier.setUserProfile(
            profileUserId: 'owner_a',
            heightCm: 175,
            gender: 'male',
          );
          await h.pumpMs(1000);
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 30,
              activeSessionSteps: 30,
              deltaSteps: 10,
              currentCadenceSpm: 114,
              avgCadenceSpm: 112,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
            ),
          );
          // Expected: 7.4 + 10 * (0.415 * 1.75 = 0.72625) = 14.6625 m
          expect(h.state.stepDistanceMeters, closeTo(14.6625, 1e-6));
          expect(h.state.stepLengthSource, equals('pratama_2012_eq3'));

          // Subsequent delta=0 aux tick must NOT double-count once Pratama is active
          await h.pumpMs(1000);
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 30,
              activeSessionSteps: 30,
              deltaSteps: 0,
              currentCadenceSpm: 114,
              avgCadenceSpm: 112,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
              nativeDistanceDeltaMeters: 7.5,
            ),
          );
          expect(h.state.stepDistanceMeters, closeTo(14.6625, 1e-6));

          await h.stop();
          final saved = h.repository.saved.last;
          final audit =
              jsonDecode(saved.routeMatchMetricsJson) as Map<String, dynamic>;
          expect(saved.steps, equals(30));
          expect(saved.distanceKm * 1000.0, closeTo(14.6625, 1e-6));
          expect(audit['step_distance_m'], closeTo(14.6625, 1e-6));
        } finally {
          await h.dispose();
        }
      },
    );

    testWidgets(
      'Running GNSS -> step_fallback -> GNSS recovery credits native distance deltas only during fallback and preserves 78ed461 boundary',
      (tester) async {
        final h = _A5Harness(tester, failGpsStartup: false);
        Position pos(double lat, double lng, int sec) => Position(
          latitude: lat,
          longitude: lng,
          timestamp: h.origin.add(Duration(seconds: sec)),
          accuracy: 5.0,
          altitude: 0.0,
          heading: 0.0,
          speed: 3.2,
          speedAccuracy: 0.5,
          altitudeAccuracy: 0.0,
          headingAccuracy: 0.0,
        );

        try {
          await h.start('Running');
          await h.pumpMs(1000);

          h.locations.emit(pos(10.000000, 106.0000, 1));
          await h.pumpMs(1000);
          h.locations.emit(pos(10.000030, 106.0000, 2));
          await h.pumpMs(1000);
          h.locations.emit(pos(10.000060, 106.0000, 3));
          await h.pumpMs(1000);
          final gnssDist = h.state.distanceMeters;
          expect(gnssDist, greaterThan(5.0));

          // Outdoor GNSS active -> native distance delta must NOT be double-counted
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 10,
              activeSessionSteps: 10,
              deltaSteps: 10,
              currentCadenceSpm: 170,
              avgCadenceSpm: 170,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.iosCoreMotion,
              isCadenceAvailable: true,
              nativeDistanceDeltaMeters: 12.0,
            ),
          );
          expect(h.state.distanceMeters, closeTo(gnssDist, 1e-6));
          expect(h.state.stepDistanceMeters, equals(0.0));

          // Switch to step_fallback during GNSS outage
          h.notifier.replayEnvironmentEvent(
            const ClassifierEvent(
              TrackingEnvironment.indoor,
              'outage fallback',
              confidence: 1.0,
              fallbackSuggested: true,
            ),
          );
          await h.pumpMs(1000);
          // Delta=0 native distance batch arrives -> credited in fallback
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 10,
              activeSessionSteps: 10,
              deltaSteps: 0,
              currentCadenceSpm: 170,
              avgCadenceSpm: 170,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.iosCoreMotion,
              isCadenceAvailable: true,
              nativeDistanceDeltaMeters: 9.5,
            ),
          );
          expect(h.state.gpsFallbackActive, isTrue);
          expect(h.state.stepDistanceMeters, closeTo(9.5, 1e-6));
          expect(h.state.distanceMeters, closeTo(gnssDist + 9.5, 1e-6));

          // Pause -> updates during pause do not advance distance or steps
          await h.pause();
          await h.pumpMs(1000);
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 15,
              activeSessionSteps: 10,
              deltaSteps: 0,
              currentCadenceSpm: 0,
              avgCadenceSpm: 170,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: true,
              source: StepSensorSource.iosCoreMotion,
              isCadenceAvailable: false,
              nativeDistanceDeltaMeters: 5.0,
            ),
          );
          expect(h.state.stepDistanceMeters, closeTo(9.5, 1e-6));

          await h.resume();
          await h.pumpMs(1000);
          // Recover GNSS across gap: 78ed461 suppresses recovery jump edge
          h.locations.emit(pos(10.000105, 106.0000, 7));
          await h.pumpMs(1000);
          h.locations.emit(pos(10.000135, 106.0000, 8));
          await h.pumpMs(1000);
          expect(h.state.gpsFallbackActive, isFalse);
          expect(h.state.distanceMeters, closeTo(gnssDist + 9.5, 1e-6));

          await h.stop();
          expect(
            h.repository.saved.last.distanceKm * 1000.0,
            closeTo(h.state.distanceMeters, 1e-6),
          );
        } finally {
          await h.dispose();
        }
      },
    );
  });
}
