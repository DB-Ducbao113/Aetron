import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/core/services/cadence_calculator_service.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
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
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

class _FakeLocations implements LocationTrackingService {
  final fixes = StreamController<Position>.broadcast(sync: true);

  @override
  Future<void> startTracking(String activityType) async {
    throw StateError('step-only test startup');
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

class _GroupBHarness {
  _GroupBHarness(this.tester)
    : origin = DateTime.now().toUtc().subtract(const Duration(minutes: 2)),
      wallStart = tester.binding.clock.now() {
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
  String? profileOwner = 'owner_group_b';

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

  Future<void> stop() async {
    var completed = false;
    final tracked = notifier.stopWorkout().whenComplete(() => completed = true);
    for (var turn = 0; turn < 20 && !completed; turn++) {
      await tester.pump(Duration.zero);
      if (!completed) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      }
    }
    expect(completed, isTrue);
    await tracked;
  }

  Future<void> dispose() async {
    container.dispose();
    await locations.fixes.close();
    await steps.events.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Group B Explicit Cross-Component Contracts', () {
    test(
      'DEP-B1: WP-07/08 delayed batch (>6 s) preserves WP-10 rate anchor without warm-up false-zero or >270 spm clamp',
      () {
        final calc = CadenceCalculatorService();
        final t0 = DateTime.utc(2026, 12, 5, 10, 0, 0);

        // Warm-up anchor (< 1.5 s without native cadence) -> null (unavailable).
        expect(calc.computeInstantCadenceOrNull(activeSteps: 0, timestamp: t0), isNull);
        expect(
          calc.computeInstantCadenceOrNull(
            activeSteps: 2,
            timestamp: t0.add(const Duration(seconds: 1)),
          ),
          isNull,
        );

        // Delayed 10 s batch arrival (> 6 s windowDuration) retains anchor and
        // computes exact 60 * 20 / 10 = 120 spm.
        expect(
          calc.computeInstantCadenceOrNull(
            activeSteps: 20,
            timestamp: t0.add(const Duration(seconds: 10)),
          ),
          equals(120),
        );

        // High-rate burst on a fresh calculator > 270 spm is never clamped to 0.
        final burstCalc = CadenceCalculatorService();
        expect(
          burstCalc.computeInstantCadenceOrNull(activeSteps: 0, timestamp: t0),
          isNull,
        );
        expect(
          burstCalc.computeInstantCadenceOrNull(
            activeSteps: 10,
            timestamp: t0.add(const Duration(seconds: 2)),
          ),
          equals(300),
        );
      },
    );

    testWidgets(
      'DEP-B2: WP-11 Pratama Eq. 3 Walking distance is invariant to WP-10 cadence (null/0/120/>270) and never double-counts native distance',
      (tester) async {
        final h = _GroupBHarness(tester);
        try {
          h.notifier.setUserProfile(
            profileUserId: 'owner_group_b',
            heightCm: 175,
            gender: 'male',
          );
          await h.start('Walking');
          await h.pumpMs(1000);

          final expectedStepM = ResearchWalkingStepLength.estimateHeightPriorMeters(
            heightMeters: 1.75,
            profileGroup: 'male',
          )!;
          expect(expectedStepM, closeTo(0.72625, 1e-12));

          // Batch 1: warm-up unavailable cadence (isCadenceAvailable=false, spm=0)
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 10,
              activeSessionSteps: 10,
              deltaSteps: 10,
              currentCadenceSpm: 0,
              avgCadenceSpm: 0,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: false,
              nativeDistanceDeltaMeters: 99.0,
            ),
          );
          // Batch 2: stationary zero cadence (isCadenceAvailable=true, spm=0)
          await h.pumpMs(1000);
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 20,
              activeSessionSteps: 20,
              deltaSteps: 10,
              currentCadenceSpm: 0,
              avgCadenceSpm: 60,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
              nativeDistanceDeltaMeters: 99.0,
            ),
          );
          // Batch 3: normal cadence (120 spm)
          await h.pumpMs(1000);
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 30,
              activeSessionSteps: 30,
              deltaSteps: 10,
              currentCadenceSpm: 120,
              avgCadenceSpm: 90,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
            ),
          );
          // Batch 4: high cadence (> 270 spm = 280 spm)
          await h.pumpMs(1000);
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 40,
              activeSessionSteps: 40,
              deltaSteps: 10,
              currentCadenceSpm: 280,
              avgCadenceSpm: 140,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
            ),
          );

          expect(h.state.stepCount, equals(40));
          expect(h.state.stepDistanceMeters, closeTo(40 * expectedStepM, 1e-9));
          expect(h.state.distanceMeters, closeTo(40 * expectedStepM, 1e-9));
          expect(h.state.stepLengthSource, equals('pratama_2012_eq3'));
          expect(h.state.hasUnavailableStepDistance, isFalse);

          await h.stop();
          expect(h.repository.saved.last.distanceKm * 1000.0, closeTo(40 * expectedStepM, 1e-9));
        } finally {
          await h.dispose();
        }
      },
    );

    testWidgets(
      'DEP-B3: WP-07 + WP-09 no-GNSS stationary nuisance without profile/native distance keeps steps audited at 0.0 m (unavailable)',
      (tester) async {
        final h = _GroupBHarness(tester);
        try {
          h.profileOwner = null;
          await h.start('Walking');
          await h.pumpMs(1000);

          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 18,
              activeSessionSteps: 18,
              deltaSteps: 18,
              currentCadenceSpm: 95,
              avgCadenceSpm: 95,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
            ),
          );

          expect(h.state.stepCount, equals(18));
          expect(h.state.stepDistanceMeters, equals(0.0));
          expect(h.state.distanceMeters, equals(0.0));
          expect(h.state.stepLengthSource, equals('unavailable'));
          expect(h.state.hasUnavailableStepDistance, isTrue);

          await h.stop();
          final saved = h.repository.saved.last;
          expect(saved.steps, equals(18));
          expect(saved.distanceKm, equals(0.0));
          final audit = jsonDecode(saved.routeMatchMetricsJson) as Map<String, dynamic>;
          expect(audit['step_distance_unavailable'], isTrue);
          expect(audit['step_length_source'], equals('unavailable'));
        } finally {
          await h.dispose();
        }
      },
    );

    test(
      'DEP-B4 (service): StepTrackingService forwards positive nativeDistanceDeltaMeters on rawDelta == 0',
      () async {
        final adapter = MockStepSensorAdapter();
        final service = StepTrackingService(adapter: adapter);
        final updates = <WorkoutStepUpdate>[];
        final sub = service.updateStream.listen(updates.add);
        final t0 = DateTime.utc(2026, 12, 5, 10, 0, 0);
        try {
          await service.startTracking(activityType: 'Running');
          adapter.emitSample(
            rawSteps: 50,
            timestamp: t0,
            nativeDistanceMeters: 0.0,
            source: StepSensorSource.iosCoreMotion,
          );
          await pumpEventQueue();
          adapter.emitSample(
            rawSteps: 50,
            timestamp: t0.add(const Duration(seconds: 2)),
            nativeDistanceMeters: 6.4,
            source: StepSensorSource.iosCoreMotion,
          );
          await pumpEventQueue();

          expect(updates.last.deltaSteps, equals(0));
          expect(updates.last.nativeDistanceDeltaMeters, closeTo(6.4, 1e-12));
        } finally {
          await sub.cancel();
          service.dispose();
        }
      },
    );

    testWidgets(
      'DEP-B4 (record): Running & profile-less Walking credit deltaSteps==0 native distance ticks; Cycling excludes pedestrian updates',
      (tester) async {
        // 1. Running indoor credits deltaSteps == 0 native distance tick
        {
          final h = _GroupBHarness(tester);
          try {
            await h.start('Running');
            await h.pumpMs(1000);
            h.steps.emit(
              WorkoutStepUpdate(
                totalSessionSteps: 12,
                activeSessionSteps: 12,
                deltaSteps: 12,
                currentCadenceSpm: 168,
                avgCadenceSpm: 168,
                timestamp: h.now(),
                capturedAt: h.now(),
                isPaused: false,
                source: StepSensorSource.iosCoreMotion,
                isCadenceAvailable: true,
                nativeDistanceDeltaMeters: 14.2,
              ),
            );
            await h.pumpMs(1000);
            h.steps.emit(
              WorkoutStepUpdate(
                totalSessionSteps: 12,
                activeSessionSteps: 12,
                deltaSteps: 0,
                currentCadenceSpm: 168,
                avgCadenceSpm: 168,
                timestamp: h.now(),
                capturedAt: h.now(),
                isPaused: false,
                source: StepSensorSource.iosCoreMotion,
                isCadenceAvailable: true,
                nativeDistanceDeltaMeters: 5.8,
              ),
            );
            expect(h.state.stepCount, equals(12));
            expect(h.state.stepDistanceMeters, closeTo(20.0, 1e-9));
            expect(h.state.stepLengthSource, equals('apple_cmpedometer_distance'));
            await h.stop();
          } finally {
            await h.dispose();
          }
        }

        // 2. Cycling excludes steps and native distance deltas completely
        {
          final h = _GroupBHarness(tester);
          try {
            h.notifier.setUserProfile(
              profileUserId: 'owner_group_b',
              heightCm: 175,
              gender: 'male',
            );
            await h.start('Cycling');
            await h.pumpMs(1000);
            h.steps.emit(
              WorkoutStepUpdate(
                totalSessionSteps: 25,
                activeSessionSteps: 25,
                deltaSteps: 25,
                currentCadenceSpm: 110,
                avgCadenceSpm: 110,
                timestamp: h.now(),
                capturedAt: h.now(),
                isPaused: false,
                source: StepSensorSource.iosCoreMotion,
                isCadenceAvailable: true,
                nativeDistanceDeltaMeters: 30.0,
              ),
            );
            expect(h.state.stepCount, equals(0));
            expect(h.state.stepDistanceMeters, equals(0.0));
            expect(h.state.distanceMeters, equals(0.0));
            expect(h.state.stepLengthSource, isNull);
            await h.stop();
          } finally {
            await h.dispose();
          }
        }
      },
    );
  });
}
