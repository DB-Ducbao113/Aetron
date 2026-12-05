import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/native_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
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
import 'package:sensors_plus/sensors_plus.dart';

const _codec = StandardMethodCodec();

void _deliverNativeEvent(String channel, Object payload) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        channel,
        _codec.encodeSuccessEnvelope(payload),
        null,
      );
}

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

class _D2Harness {
  _D2Harness(this.tester, {bool failGpsStartup = true})
    : origin = DateTime.utc(2026, 12, 4, 10, 0, 0),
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
  String? profileOwner = 'local_user';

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
    final settled = notifier.stopWorkout().whenComplete(() => completed = true);
    for (var turn = 0; turn < 12 && !completed; turn++) {
      await tester.pump(Duration.zero);
      if (!completed) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      }
    }
    expect(completed, isTrue);
    await settled;
  }

  Future<void> dispose() async {
    container.dispose();
    await locations.fixes.close();
    await steps.events.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Pratama Eq. (3) numeric parity for 1.75 m male and female', () {
    expect(
      ResearchWalkingStepLength.estimateHeightPriorMeters(
        heightMeters: 1.75,
        profileGroup: 'male',
      ),
      closeTo(0.72625, 1e-12),
    );
    expect(
      ResearchWalkingStepLength.estimateHeightPriorMeters(
        heightMeters: 1.75,
        profileGroup: 'female',
      ),
      closeTo(0.72275, 1e-12),
    );
  });

  test(
    'NativeStepSensorAdapter validates cumulative distance, rejects malformed/regressing/nil and resets per session',
    () async {
      const methods = MethodChannel('com.aetron.app/step_sensor');
      const eventName = 'com.aetron.app/step_sensor_events';
      const events = MethodChannel(eventName);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(methods, (call) async {
        return switch (call.method) {
          'checkStatus' => {
            'isAvailable': true,
            'hasPermission': true,
            'isCadenceAvailable': true,
            'isDistanceAvailable': true,
            'isHistoricalQueryAvailable': true,
          },
          _ => null,
        };
      });
      messenger.setMockMethodCallHandler(events, (_) async => null);

      final adapter = NativeStepSensorAdapter();
      final samples = <StepSensorSample>[];
      final sub = adapter.sampleStream.listen(samples.add);
      final baseMs = 1700000000000;
      try {
        final status = await adapter.checkStatus();
        expect(status.isDistanceAvailable, isTrue);

        await adapter.startStream();
        await Future<void>.delayed(Duration.zero);

        for (final packet in [
          {'rawSteps': 100, 'timestampMs': baseMs, 'distance': 50.0},
          {'rawSteps': 105, 'timestampMs': baseMs + 2000, 'distance': 54.5},
          {'rawSteps': 107, 'timestampMs': baseMs + 3000, 'distance': 53.0},
          {
            'rawSteps': 109,
            'timestampMs': baseMs + 4000,
            'distance': double.nan,
          },
          {'rawSteps': 111, 'timestampMs': baseMs + 5000, 'distance': -3.0},
          {'rawSteps': 113, 'timestampMs': baseMs + 6000, 'distance': 'bad'},
          {'rawSteps': 115, 'timestampMs': baseMs + 7000, 'distance': null},
          {'rawSteps': 120, 'timestampMs': baseMs + 8000, 'distance': 60.25},
        ]) {
          _deliverNativeEvent(eventName, {...packet, 'source': 'iosCoreMotion'});
        }
        await Future<void>.delayed(Duration.zero);

        expect(samples.map((s) => s.rawSteps), [
          100,
          105,
          107,
          109,
          111,
          113,
          115,
          120,
        ]);
        expect(samples.map((s) => s.nativeDistanceMeters), [
          0.0,
          4.5,
          null, // regression rejected
          null, // NaN rejected
          null, // negative rejected
          null, // non-num rejected
          null, // nil preserved as null
          10.25, // 60.25 - 50.0
        ]);

        // Reset per session on stopStream + startStream.
        await adapter.stopStream();
        samples.clear();
        await adapter.startStream();
        await Future<void>.delayed(Duration.zero);
        _deliverNativeEvent(eventName, {
          'rawSteps': 200,
          'timestampMs': baseMs + 20000,
          'distance': 10.0,
          'source': 'iosCoreMotion',
        });
        _deliverNativeEvent(eventName, {
          'rawSteps': 204,
          'timestampMs': baseMs + 22000,
          'distance': 13.2,
          'source': 'iosCoreMotion',
        });
        await Future<void>.delayed(Duration.zero);
        expect(samples[0].nativeDistanceMeters, 0.0);
        expect(samples[1].nativeDistanceMeters, closeTo(3.2, 1e-12));
      } finally {
        await sub.cancel();
        adapter.dispose();
        messenger.setMockMethodCallHandler(methods, null);
        messenger.setMockMethodCallHandler(events, null);
      }
    },
  );

  test(
    'StepTrackingService emits monotone native distance deltas and isolates paused distance',
    () async {
      final adapter = MockStepSensorAdapter();
      final service = StepTrackingService(adapter: adapter);
      final updates = <WorkoutStepUpdate>[];
      final sub = service.updateStream.listen(updates.add);
      final t0 = DateTime.utc(2026, 12, 4, 10);
      try {
        await service.startTracking(activityType: 'Running');
        adapter.emitSample(
          rawSteps: 100,
          timestamp: t0,
          nativeDistanceMeters: 0.0,
          source: StepSensorSource.iosCoreMotion,
        );
        await Future<void>.delayed(Duration.zero);
        adapter.emitSample(
          rawSteps: 110,
          timestamp: t0.add(const Duration(seconds: 3)),
          nativeDistanceMeters: 12.5,
          source: StepSensorSource.iosCoreMotion,
        );
        await Future<void>.delayed(Duration.zero);
        service.pauseTracking(t0.add(const Duration(seconds: 4)));
        adapter.emitSample(
          rawSteps: 120,
          timestamp: t0.add(const Duration(seconds: 8)),
          nativeDistanceMeters: 25.0,
          source: StepSensorSource.iosCoreMotion,
        );
        await Future<void>.delayed(Duration.zero);
        service.resumeTracking(t0.add(const Duration(seconds: 10)));
        adapter.emitSample(
          rawSteps: 125,
          timestamp: t0.add(const Duration(seconds: 12)),
          nativeDistanceMeters: 31.0,
          source: StepSensorSource.iosCoreMotion,
        );
        await Future<void>.delayed(Duration.zero);
        // Regressing native distance must be rejected cleanly.
        adapter.emitSample(
          rawSteps: 128,
          timestamp: t0.add(const Duration(seconds: 14)),
          nativeDistanceMeters: 29.0,
          source: StepSensorSource.iosCoreMotion,
        );
        await Future<void>.delayed(Duration.zero);

        final activeUpdates = updates.where((u) => u.deltaSteps > 0).toList();
        expect(
          activeUpdates.map((u) => u.nativeDistanceDeltaMeters),
          [12.5, 6.0, null],
        );
      } finally {
        await sub.cancel();
        service.dispose();
      }
    },
  );

  testWidgets('D2 lane selection matrix across Walking, Running and Cycling', (
    tester,
  ) async {
    // 1. Walking with valid owner profile (regardless of cadence) -> Pratama Eq. 3
    {
      final h = _D2Harness(tester);
      try {
        h.notifier.setUserProfile(
          profileUserId: 'local_user',
          heightCm: 175,
          gender: 'male',
        );
        await h.start('Walking');
        await h.pumpMs(1000);
        h.steps.emit(
          WorkoutStepUpdate(
            totalSessionSteps: 10,
            activeSessionSteps: 10,
            deltaSteps: 10,
            currentCadenceSpm: 120,
            avgCadenceSpm: 120,
            timestamp: h.now(),
            capturedAt: h.now(),
            isPaused: false,
            source: StepSensorSource.forestOak,
            isCadenceAvailable: true,
          ),
        );
        expect(h.state.stepCount, 10);
        expect(h.state.distanceMeters, closeTo(10 * 0.72625, 1e-9));
        expect(h.state.stepLengthSource, 'pratama_2012_eq3');
        expect(h.state.hasUnavailableStepDistance, isFalse);
        await h.stop();
        final audit = jsonDecode(h.repository.saved.last.routeMatchMetricsJson) as Map;
        expect(audit['step_length_source'], 'pratama_2012_eq3');
      } finally {
        await h.dispose();
      }
    }

    // 2. Walking without valid owner profile, WITH native distance -> CMPedometerData.distance delta
    {
      final h = _D2Harness(tester);
      try {
        await h.start('Walking');
        await h.pumpMs(1000);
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
            source: StepSensorSource.iosCoreMotion,
            isCadenceAvailable: true,
            nativeDistanceDeltaMeters: 7.4,
          ),
        );
        expect(h.state.stepCount, 10);
        expect(h.state.distanceMeters, closeTo(7.4, 1e-9));
        expect(h.state.stepLengthSource, 'apple_cmpedometer_distance');
        expect(h.state.hasUnavailableStepDistance, isFalse);
        await h.stop();
        final audit = jsonDecode(h.repository.saved.last.routeMatchMetricsJson) as Map;
        expect(audit['step_length_source'], 'apple_cmpedometer_distance');
      } finally {
        await h.dispose();
      }
    }

    // 3. Walking without valid profile and WITHOUT native distance -> 0 m, steps counted, unavailable
    {
      final h = _D2Harness(tester);
      try {
        await h.start('Walking');
        await h.pumpMs(1000);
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
          ),
        );
        expect(h.state.stepCount, 10);
        expect(h.state.distanceMeters, 0.0);
        expect(h.state.stepLengthSource, 'unavailable');
        expect(h.state.hasUnavailableStepDistance, isTrue);
        await h.stop();
        final saved = h.repository.saved.last;
        expect(saved.distanceKm, 0.0);
        expect(saved.steps, 10);
        final audit = jsonDecode(saved.routeMatchMetricsJson) as Map;
        expect(audit['step_length_source'], 'unavailable');
        expect(audit['step_distance_unavailable'], isTrue);
        expect(
          audit['coverage']['metric_availability']['distance'],
          'unavailable',
        );
      } finally {
        await h.dispose();
      }
    }

    // 4. Running WITH native distance (even with profile set) -> CMPedometerData.distance delta
    {
      final h = _D2Harness(tester);
      try {
        h.notifier.setUserProfile(
          profileUserId: 'local_user',
          heightCm: 175,
          gender: 'male',
        );
        await h.start('Running');
        await h.pumpMs(1000);
        h.steps.emit(
          WorkoutStepUpdate(
            totalSessionSteps: 20,
            activeSessionSteps: 20,
            deltaSteps: 20,
            currentCadenceSpm: 175,
            avgCadenceSpm: 175,
            timestamp: h.now(),
            capturedAt: h.now(),
            isPaused: false,
            source: StepSensorSource.iosCoreMotion,
            isCadenceAvailable: true,
            nativeDistanceDeltaMeters: 24.6,
          ),
        );
        expect(h.state.stepCount, 20);
        expect(h.state.distanceMeters, closeTo(24.6, 1e-9));
        expect(h.state.stepLengthSource, 'apple_cmpedometer_distance');
        expect(h.state.hasUnavailableStepDistance, isFalse);
        await h.stop();
        final audit = jsonDecode(h.repository.saved.last.routeMatchMetricsJson) as Map;
        expect(audit['step_length_source'], 'apple_cmpedometer_distance');
      } finally {
        await h.dispose();
      }
    }

    // 5. Running WITHOUT native distance -> 0 m, steps counted, unavailable
    {
      final h = _D2Harness(tester);
      try {
        h.notifier.setUserProfile(
          profileUserId: 'local_user',
          heightCm: 175,
          gender: 'male',
        );
        await h.start('Running');
        await h.pumpMs(1000);
        h.steps.emit(
          WorkoutStepUpdate(
            totalSessionSteps: 20,
            activeSessionSteps: 20,
            deltaSteps: 20,
            currentCadenceSpm: 175,
            avgCadenceSpm: 175,
            timestamp: h.now(),
            capturedAt: h.now(),
            isPaused: false,
            source: StepSensorSource.androidStepCounter,
            isCadenceAvailable: false,
          ),
        );
        expect(h.state.stepCount, 20);
        expect(h.state.distanceMeters, 0.0);
        expect(h.state.stepLengthSource, 'unavailable');
        expect(h.state.hasUnavailableStepDistance, isTrue);
        await h.stop();
        final audit = jsonDecode(h.repository.saved.last.routeMatchMetricsJson) as Map;
        expect(audit['step_length_source'], 'unavailable');
        expect(audit['step_distance_unavailable'], isTrue);
      } finally {
        await h.dispose();
      }
    }

    // 6. Cycling -> zero pedestrian steps and zero step distance
    {
      final h = _D2Harness(tester);
      try {
        h.notifier.setUserProfile(
          profileUserId: 'local_user',
          heightCm: 175,
          gender: 'male',
        );
        await h.start('Cycling');
        await h.pumpMs(1000);
        h.steps.emit(
          WorkoutStepUpdate(
            totalSessionSteps: 50,
            activeSessionSteps: 50,
            deltaSteps: 50,
            currentCadenceSpm: 100,
            avgCadenceSpm: 100,
            timestamp: h.now(),
            capturedAt: h.now(),
            isPaused: false,
            source: StepSensorSource.iosCoreMotion,
            isCadenceAvailable: true,
            nativeDistanceDeltaMeters: 40.0,
          ),
        );
        expect(h.state.stepCount, 0);
        expect(h.state.stepDistanceMeters, 0.0);
        expect(h.state.distanceMeters, 0.0);
        expect(h.state.stepLengthSource, isNull);
        await h.stop();
        final saved = h.repository.saved.last;
        expect(saved.steps, 0);
        expect(saved.distanceKm, 0.0);
      } finally {
        await h.dispose();
      }
    }
  });

  testWidgets(
    'GNSS recovery after unavailable-distance step_fallback suppresses jump edge and marks partial_estimate unaligned',
    (tester) async {
      final h = _D2Harness(tester);
      Position pos(double lat, double lon, int sec, {double speed = 1.4}) =>
          Position(
            latitude: lat,
            longitude: lon,
            timestamp: h.origin.add(Duration(seconds: sec)),
            accuracy: 4.0,
            altitude: 10.0,
            altitudeAccuracy: 3.0,
            heading: 0.0,
            headingAccuracy: 10.0,
            speed: speed,
            speedAccuracy: 0.5,
          );
      try {
        h.locations.failStartup = false;
        h.notifier.setUserProfile(
          profileUserId: 'local_user',
          heightCm: null,
          gender: null,
        );
        await h.start('Walking');
        await h.pumpMs(1000);

        // Walking GNSS fixes moving north at ~1.44 m/s (0.000013 deg lat / s).
        h.locations.emit(pos(10.000000, 106.0000, 1));
        await h.pumpMs(1000);
        h.locations.emit(pos(10.000013, 106.0000, 2));
        await h.pumpMs(1000);
        h.locations.emit(pos(10.000026, 106.0000, 3));
        await h.pumpMs(1000);
        final preOutageDistanceM = h.state.distanceMeters;
        expect(preOutageDistanceM, greaterThan(2.0));

        // Enter step_fallback (simulating indoor/outage classifier handoff) while
        // steps accumulate with unavailable step distance (0.0 m).
        await h.pumpMs(1000);
        h.notifier.replayEnvironmentEvent(
          const ClassifierEvent(
            TrackingEnvironment.indoor,
            'test outage fallback',
            confidence: 1.0,
            fallbackSuggested: true,
          ),
        );
        await h.pumpMs(1000);
        h.steps.emit(
          WorkoutStepUpdate(
            totalSessionSteps: 30,
            activeSessionSteps: 30,
            deltaSteps: 30,
            currentCadenceSpm: 110,
            avgCadenceSpm: 110,
            timestamp: h.now(),
            capturedAt: h.now(),
            isPaused: false,
            source: StepSensorSource.pedometerPlugin,
            isCadenceAvailable: true,
          ),
        );
        expect(h.state.gpsFallbackActive, isTrue);
        expect(h.state.stepDistanceMeters, 0.0);
        expect(h.state.hasUnavailableStepDistance, isTrue);
        expect(h.state.stepLengthSource, 'unavailable');

        // GNSS recovers ~7 m north across the 3s gap; recoveringFromSteps must
        // suppress adding that recovery jump edge and break the display route.
        await h.pumpMs(1000);
        h.locations.emit(pos(10.000090, 106.0000, 6));
        await h.pumpMs(1000);
        expect(h.state.gpsFallbackActive, isFalse);
        expect(h.state.distanceMeters, closeTo(preOutageDistanceM, 1e-6));

        await h.stop();
        final saved = h.repository.saved.last;
        final audit =
            jsonDecode(saved.routeMatchMetricsJson) as Map<String, dynamic>;
        final coverage = audit['coverage'] as Map<String, dynamic>;
        final availability =
            coverage['metric_availability'] as Map<String, dynamic>;
        expect(
          audit['gps_live_distance_m'] as num,
          closeTo(preOutageDistanceM, 1e-6),
        );
        expect(audit['step_distance_m'], 0.0);
        expect(audit['step_length_source'], 'unavailable');
        expect(audit['step_distance_unavailable'], isTrue);
        expect(
          coverage['distance_time_alignment'],
          'unaligned_partial_or_aggregate',
        );
        expect(availability['distance'], 'partial_estimate');
      } finally {
        await h.dispose();
      }
    },
  );

  test('removed unsourced step-length constants no longer appear in lib/', () {
    const bannedConstants = [
      '0.13276343484996747',
      '0.02165970371270505',
      '0.27545807799439775',
      '0.3210564550962659',
      '0.7252540911327735',
      '-1.680950042382748',
      '0.754066389702336',
      '1.213448418900747',
      '1.8835808833567846',
      '2.868713395240551',
      'renaudin2012_rbds_fit',
      'renaudin2012_sledataset2_fit',
      'renaudin_cohort_mean_frequency_or_population_step',
    ];
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue);
    final violations = <String>[];
    for (final entity in libDir.listSync(recursive: true).whereType<File>()) {
      if (!entity.path.endsWith('.dart')) continue;
      final content = entity.readAsStringSync();
      for (final constant in bannedConstants) {
        if (content.contains(constant)) {
          violations.add('${entity.path}: contains $constant');
        }
      }
    }
    expect(violations, isEmpty);
  });

  test(
    'A4 Defects 1-3: ResearchWalkingStepSensorAdapter and StepTrackingService preserve iOS distance across OS fallback, Walking aux listener, and rawDelta==0 ticks',
    () async {
      // Defect 1 + 2: Running OS fallback forwards nativeDistanceMeters including rawDelta == 0 ticks
      final runningFallback = _ConfigurableDistanceAdapter(
        isDistanceAvailable: true,
      );
      final runningAdapter = ResearchWalkingStepSensorAdapter(
        fallback: runningFallback,
        running: true,
        preferOperatingSystem: true,
        rawStream: () => const Stream<AccelerometerEvent>.empty(),
      );
      final runningService = StepTrackingService(
        adapter: runningFallback,
        runningResearchAdapter: runningAdapter,
      );
      final runningUpdates = <WorkoutStepUpdate>[];
      final runSub = runningService.updateStream.listen(runningUpdates.add);
      final t0 = DateTime.now().toUtc().subtract(const Duration(seconds: 20));

      try {
        await runningService.startTracking(
          activityType: 'Running',
          useResearchImu: true,
        );
        await pumpEventQueue();
        runningFallback.emitSample(
          rawSteps: 100,
          timestamp: t0,
          nativeDistanceMeters: 0.0,
          source: StepSensorSource.iosCoreMotion,
        );
        runningFallback.emitSample(
          rawSteps: 100, // rawDelta == 0 while native distance advances!
          timestamp: t0.add(const Duration(seconds: 2)),
          nativeDistanceMeters: 4.8,
          source: StepSensorSource.iosCoreMotion,
        );
        await pumpEventQueue();
        expect(runningService.currentActiveSteps, equals(0));
        expect(
          runningUpdates.any(
            (u) =>
                u.deltaSteps == 0 &&
                (u.nativeDistanceDeltaMeters ?? 0) > 4.79,
          ),
          isTrue,
        );
      } finally {
        await runSub.cancel();
        runningService.dispose();
      }

      // Defect 3a: When fallback isDistanceAvailable == false, Forest Oak never starts fallback stream
      final noDistFallback = _ConfigurableDistanceAdapter(
        isDistanceAvailable: false,
      );
      final noDistRawCtrl = StreamController<AccelerometerEvent>.broadcast();
      final walkNoDistAdapter = ResearchWalkingStepSensorAdapter(
        fallback: noDistFallback,
        rawStream: () => noDistRawCtrl.stream,
      );
      final noDistStartFut = walkNoDistAdapter.startStream();
      await pumpEventQueue();
      noDistRawCtrl.add(AccelerometerEvent(0, 9.81, 0, t0));
      await noDistStartFut;
      await pumpEventQueue();
      expect(noDistFallback.isStreaming, isFalse);
      await walkNoDistAdapter.stopStream();
      walkNoDistAdapter.dispose();
      await noDistRawCtrl.close();

      // Defect 3b: When fallback isDistanceAvailable == true, Forest Oak forwards aux native distance with source forestOak
      final distFallback = _ConfigurableDistanceAdapter(
        isDistanceAvailable: true,
      );
      final rawCtrl = StreamController<AccelerometerEvent>.broadcast();
      final walkDistAdapter = ResearchWalkingStepSensorAdapter(
        fallback: distFallback,
        rawStream: () => rawCtrl.stream,
      );
      final walkService = StepTrackingService(
        adapter: distFallback,
        researchAdapter: walkDistAdapter,
      );
      final walkUpdates = <WorkoutStepUpdate>[];
      final walkSub = walkService.updateStream.listen(walkUpdates.add);
      try {
        final startFut = walkService.startTracking(
          activityType: 'Walking',
          useResearchImu: true,
        );
        await pumpEventQueue();
        rawCtrl.add(AccelerometerEvent(0, 9.81, 0, t0));
        await startFut;
        await pumpEventQueue();
        expect(distFallback.isStreaming, isTrue);

        distFallback.emitSample(
          rawSteps: 200,
          timestamp: t0.add(const Duration(seconds: 1)),
          nativeDistanceMeters: 0.0,
          source: StepSensorSource.iosCoreMotion,
        );
        distFallback.emitSample(
          rawSteps: 210,
          timestamp: t0.add(const Duration(seconds: 3)),
          nativeDistanceMeters: 6.2,
          source: StepSensorSource.iosCoreMotion,
        );
        await pumpEventQueue();
        final auxUpdate = walkUpdates.firstWhere(
          (u) => (u.nativeDistanceDeltaMeters ?? 0) > 0,
        );
        expect(auxUpdate.source, equals(StepSensorSource.forestOak));
        expect(auxUpdate.deltaSteps, equals(0));
        expect(auxUpdate.nativeDistanceDeltaMeters, closeTo(6.2, 1e-9));
      } finally {
        await walkSub.cancel();
        walkService.dispose();
        await rawCtrl.close();
      }
    },
  );
}

class _ConfigurableDistanceAdapter extends MockStepSensorAdapter {
  final bool _distanceAvailable;
  _ConfigurableDistanceAdapter({required bool isDistanceAvailable})
    : _distanceAvailable = isDistanceAvailable;

  @override
  Future<StepSensorStatus> checkStatus() async {
    return StepSensorStatus(
      isAvailable: isAvailable,
      hasPermission: hasPermission,
      isCadenceAvailable: isCadenceAvailable,
      isDistanceAvailable: _distanceAvailable,
      isHistoricalQueryAvailable: isHistoricalQueryAvailable,
    );
  }
}
