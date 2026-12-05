import 'dart:async';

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
import 'package:fitness_exercise_application/features/workout/domain/services/research_walking_step_length.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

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

class _MotionDependencyHarness {
  _MotionDependencyHarness(this.tester, {bool failGpsStartup = false})
    : origin = DateTime.utc(2026, 12, 5, 11, 0, 0),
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
  String? profileOwner = 'owner_sc_a4';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const motionChannel = MethodChannel('com.aetron.app/motion_activity');

  Future<void> sendMotionEvent(Map<String, Object?> payload) {
    return TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          motionChannel.name,
          const StandardMethodCodec().encodeSuccessEnvelope(payload),
          null,
        );
  }

  Map<String, Object?> motionPayload({
    required DateTime timestamp,
    bool available = true,
    bool stationary = false,
    bool walking = false,
    bool running = false,
    bool cycling = false,
    bool automotive = false,
    bool unknown = false,
    int confidence = 1,
    String? reason,
  }) {
    final us = timestamp.microsecondsSinceEpoch;
    if (!available) {
      return {
        'available': false,
        'reason': reason ?? 'inactive',
        'received_time_us': us,
      };
    }
    return {
      'available': true,
      'stationary': stationary,
      'walking': walking,
      'running': running,
      'cycling': cycling,
      'automotive': automotive,
      'unknown': unknown,
      'confidence': confidence,
      'start_time_us': us - 200000,
      'received_time_us': us,
    };
  }

  Position gpsFix(DateTime timestamp, double lat, {double speed = 1.4}) =>
      Position(
        latitude: lat,
        longitude: 106.0,
        timestamp: timestamp,
        accuracy: 5.0,
        altitude: 0.0,
        altitudeAccuracy: 0.0,
        heading: 0.0,
        headingAccuracy: 0.0,
        speed: speed,
        speedAccuracy: 0.5,
      );

  group('SC-A4 Shared Motion Dependency Contracts', () {
    testWidgets(
      'Pause/resume lifecycle cancels and restarts motion channel; post-resume prospective stationary suppresses contiguous GNSS edge while recovery/gap abstains',
      (tester) async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        var listens = 0, cancels = 0;
        messenger.setMockMethodCallHandler(motionChannel, (call) async {
          if (call.method == 'listen') listens++;
          if (call.method == 'cancel') cancels++;
          return null;
        });
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final h = _MotionDependencyHarness(tester, failGpsStartup: false);
        try {
          h.notifier.setUserProfile(
            profileUserId: 'owner_sc_a4',
            heightCm: 175,
            gender: 'male',
          );
          await h.start('Walking');
          expect(listens, equals(1));

          await h.pumpMs(1000);
          h.locations.emit(gpsFix(h.now(), 10.000000));
          await h.pumpMs(1000);
          h.locations.emit(gpsFix(h.now(), 10.000014));
          await h.pumpMs(50);
          final prePauseDist = h.state.distanceMeters;
          expect(prePauseDist, greaterThan(1.0));

          // Active stationary before pause is cleared across pause/resume.
          await sendMotionEvent(motionPayload(timestamp: h.now(), stationary: true));
          await h.pause();
          expect(cancels, equals(1));

          await h.pumpMs(2000);
          await h.resume();
          expect(listens, equals(2));

          // Post-resume fix before new motion cue -> seed/anchor + contiguous edge credits normally
          await h.pumpMs(1000);
          h.locations.emit(gpsFix(h.now(), 10.000050));
          await h.pumpMs(1000);
          h.locations.emit(gpsFix(h.now(), 10.000064));
          await h.pumpMs(50);
          final afterResumeMoveDist = h.state.distanceMeters;
          expect(afterResumeMoveDist, greaterThan(prePauseDist));

          // New post-resume stationary observation: edge #4->#5 (started BEFORE receipt) credits,
          // while prospective contiguous edge #5->#6 (started AFTER receipt) is suppressed.
          await h.pumpMs(1000);
          await sendMotionEvent(
            motionPayload(timestamp: h.now(), stationary: true, confidence: 2),
          );
          await h.pumpMs(1000);
          h.locations.emit(gpsFix(h.now(), 10.000078));
          await h.pumpMs(50);
          final anchorAtStationaryStart = h.state.distanceMeters;
          expect(anchorAtStationaryStart, greaterThan(afterResumeMoveDist));
          await h.pumpMs(4000);
          h.locations.emit(gpsFix(h.now(), 10.000110, speed: 0.0));
          await h.pumpMs(50);
          expect(h.state.distanceMeters, closeTo(anchorAtStationaryStart, 1e-9));

          // Enter step_fallback and emit slow-walking Forest Oak steps while stationary=true
          h.notifier.replayEnvironmentEvent(
            const ClassifierEvent(
              TrackingEnvironment.indoor,
              'outage fallback',
              confidence: 1.0,
              fallbackSuggested: true,
            ),
          );
          await h.pumpMs(1000);
          final expectedStepM = ResearchWalkingStepLength.estimateHeightPriorMeters(
            heightMeters: 1.75,
            profileGroup: 'male',
          )!;
          final tOak = h.now();
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 10,
              activeSessionSteps: 10,
              deltaSteps: 10,
              currentCadenceSpm: 88,
              avgCadenceSpm: 88,
              timestamp: tOak,
              capturedAt: tOak,
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
              motionIntervals: [
                (start: tOak.subtract(const Duration(seconds: 10)), end: tOak),
              ],
            ),
          );
          final afterStepDist = anchorAtStationaryStart + 10 * expectedStepM;
          expect(h.state.gpsFallbackActive, isTrue);
          expect(h.state.distanceMeters, closeTo(afterStepDist, 1e-9));

          // 78ed461 GNSS recovery suppresses jump edge cleanly
          await h.pumpMs(1000);
          h.locations.emit(gpsFix(h.now(), 10.000160));
          await h.pumpMs(50);
          expect(h.state.gpsFallbackActive, isFalse);
          expect(h.state.distanceMeters, closeTo(afterStepDist, 1e-9));

          // Walking activity observation restores contiguous GNSS crediting
          await h.pumpMs(1000);
          await sendMotionEvent(
            motionPayload(timestamp: h.now(), walking: true, confidence: 2),
          );
          await h.pumpMs(1000);
          h.locations.emit(gpsFix(h.now(), 10.000174));
          await h.pumpMs(50);
          expect(h.state.distanceMeters, greaterThan(afterStepDist));
        } finally {
          await h.stop();
          expect(cancels, equals(2));
          await h.dispose();
          messenger.setMockMethodCallHandler(motionChannel, null);
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets(
      'WP-07 + WP-10 + WP-11 + WP-12: active CMMotionActivity.stationary (confidence 0) does not suppress slow Walking Forest Oak steps, Pratama Eq. 3 distance, cadence, or trigger Auto-Pause',
      (tester) async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(motionChannel, (_) async => null);
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final h = _MotionDependencyHarness(tester, failGpsStartup: true);
        try {
          h.notifier.setUserProfile(
            profileUserId: 'owner_sc_a4',
            heightCm: 175,
            gender: 'male',
          );
          await h.start('Walking');
          await h.pumpMs(500);
          await sendMotionEvent(
            motionPayload(timestamp: h.now(), stationary: true, confidence: 0),
          );
          await h.pumpMs(1000);

          final expectedStepM = ResearchWalkingStepLength.estimateHeightPriorMeters(
            heightMeters: 1.75,
            profileGroup: 'male',
          )!;
          final tEnd = h.now();
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 14,
              activeSessionSteps: 14,
              deltaSteps: 14,
              currentCadenceSpm: 84,
              avgCadenceSpm: 84,
              timestamp: tEnd,
              capturedAt: tEnd,
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
              motionIntervals: [
                (start: tEnd.subtract(const Duration(seconds: 10)), end: tEnd),
              ],
            ),
          );
          await h.pumpMs(50);

          expect(h.state.stepCount, equals(14));
          expect(h.state.currentCadenceSpm, equals(84));
          expect(h.state.stepDistanceMeters, closeTo(14 * expectedStepM, 1e-9));
          expect(h.state.distanceMeters, closeTo(14 * expectedStepM, 1e-9));
          expect(h.state.stepLengthSource, equals('pratama_2012_eq3'));
          expect(h.state.isAutoPaused, isFalse);
          await h.stop();
          expect(h.repository.saved.last.steps, equals(14));
          expect(
            h.repository.saved.last.distanceKm * 1000.0,
            closeTo(14 * expectedStepM, 1e-9),
          );
        } finally {
          await h.dispose();
          messenger.setMockMethodCallHandler(motionChannel, null);
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets(
      'WP-08 + WP-11 + WP-12: active CMMotionActivity.stationary (confidence 2) preserves delayed Running native CMPedometer batches and deltaSteps==0 distance ticks without Auto-Pause',
      (tester) async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(motionChannel, (_) async => null);
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final h = _MotionDependencyHarness(tester, failGpsStartup: true);
        try {
          await h.start('Running');
          await h.pumpMs(500);
          await sendMotionEvent(
            motionPayload(timestamp: h.now(), stationary: true, confidence: 2),
          );
          await h.pumpMs(1000);

          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 16,
              activeSessionSteps: 16,
              deltaSteps: 16,
              currentCadenceSpm: 168,
              avgCadenceSpm: 168,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.iosCoreMotion,
              isCadenceAvailable: true,
              nativeDistanceDeltaMeters: 18.4,
            ),
          );
          await h.pumpMs(1000);
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 16,
              activeSessionSteps: 16,
              deltaSteps: 0,
              currentCadenceSpm: 168,
              avgCadenceSpm: 168,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.iosCoreMotion,
              isCadenceAvailable: true,
              nativeDistanceDeltaMeters: 4.6,
            ),
          );

          expect(h.state.stepCount, equals(16));
          expect(h.state.stepDistanceMeters, closeTo(23.0, 1e-9));
          expect(h.state.stepLengthSource, equals('apple_cmpedometer_distance'));
          expect(h.state.isAutoPaused, isFalse);
          await h.stop();
        } finally {
          await h.dispose();
          messenger.setMockMethodCallHandler(motionChannel, null);
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets(
      'WP-12 + WP-05: overlapping stationary+walking, unknown, and available=false (inactive) abstain so contiguous GNSS edges credit Haversine meters',
      (tester) async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(motionChannel, (_) async => null);
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final h = _MotionDependencyHarness(tester, failGpsStartup: false);
        try {
          await h.start('Walking');

          for (final payloadBuilder in [
            (DateTime ts) => motionPayload(
              timestamp: ts,
              stationary: true,
              walking: true,
              confidence: 2,
            ),
            (DateTime ts) =>
                motionPayload(timestamp: ts, unknown: true, confidence: 2),
            (DateTime ts) => motionPayload(
              timestamp: ts,
              available: false,
              reason: 'inactive',
            ),
          ]) {
            final before = h.state.distanceMeters;
            await h.pumpMs(1000);
            await sendMotionEvent(payloadBuilder(h.now()));
            await h.pumpMs(1000);
            final latBase = 10.0 + (before * 1e-5);
            h.locations.emit(gpsFix(h.now(), latBase));
            await h.pumpMs(1000);
            h.locations.emit(gpsFix(h.now(), latBase + 0.000018));
            await h.pumpMs(50);
            expect(h.state.distanceMeters, greaterThan(before));
          }

          await h.stop();
        } finally {
          await h.dispose();
          messenger.setMockMethodCallHandler(motionChannel, null);
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );
  });
}
