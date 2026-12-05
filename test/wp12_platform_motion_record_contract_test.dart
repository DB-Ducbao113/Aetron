import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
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
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'platform motion cannot suppress accepted GPS edge starting before receipt',
    (tester) async {
      const channel = MethodChannel('com.aetron.app/motion_activity');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      int listens = 0, cancels = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'listen') listens++;
        if (call.method == 'cancel') cancels++;
        return null;
      });
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final h = _A5Harness(tester, failGpsStartup: false);
      try {
        await h.start('Walking');
        expect(listens, 1);
        Position fix(double latitude) => Position(
          latitude: latitude,
          longitude: 106,
          timestamp: h.now(),
          accuracy: 5,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 1,
        );
        await h.pumpMs(1000);
        h.locations.emit(fix(10));
        await h.pumpMs(1000);
        final us = h.now().microsecondsSinceEpoch;
        await messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeSuccessEnvelope({
            'available': true,
            'stationary': true,
            'walking': false,
            'running': false,
            'cycling': false,
            'automotive': false,
            'unknown': false,
            'confidence': 1,
            'start_time_us': us - 1000000,
            'received_time_us': us,
          }),
          null,
        );
        await h.pumpMs(3000);
        h.locations.emit(fix(10.00007));
        await h.pumpMs(50);
        expect(h.rawGps.length, 2);
        expect(h.state.distanceMeters, greaterThan(0));
        expect(h.state.isStationaryByGps, false);
      } finally {
        await h.stop();
        expect(cancels, 1);
        await h.dispose();
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets('platform motion cannot suppress Forest Oak step counts', (
    tester,
  ) async {
    const channel = MethodChannel('com.aetron.app/motion_activity');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    int listens = 0, cancels = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'listen') listens++;
      if (call.method == 'cancel') cancels++;
      return null;
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final h = _A5Harness(tester, failGpsStartup: false);
    try {
      await h.start('Walking');
      expect(listens, 1);
      Position fix(double latitude) => Position(
        latitude: latitude,
        longitude: 106,
        timestamp: h.now(),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 1,
      );
      await h.pumpMs(500);
      final us = h.now().microsecondsSinceEpoch;
      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeSuccessEnvelope({
          'available': true,
          'stationary': true,
          'walking': false,
          'running': false,
          'cycling': false,
          'automotive': false,
          'unknown': false,
          'confidence': 1,
          'start_time_us': us - 400000,
          'received_time_us': us,
        }),
        null,
      );
      await h.pumpMs(500);
      h.locations.emit(fix(10));
      await h.pumpMs(4000);
      h.locations.emit(fix(10.00007));
      await h.pumpMs(50);
      expect(h.rawGps.length, 2);
      h.steps.emit(
        WorkoutStepUpdate(
          totalSessionSteps: 3,
          activeSessionSteps: 3,
          deltaSteps: 3,
          currentCadenceSpm: 110,
          avgCadenceSpm: 110,
          timestamp: h.now(),
          capturedAt: h.now(),
          isPaused: false,
          source: StepSensorSource.forestOak,
          isCadenceAvailable: true,
          motionIntervals: [
            (
              start: h.origin.add(const Duration(seconds: 2)),
              end: h.origin.add(const Duration(seconds: 4)),
            ),
          ],
        ),
      );
      expect(h.state.stepCount, 3);
      expect(
        h.state.distanceMeters,
        0,
      ); // native cue only suppresses this GNSS edge
      await h.stop();
      final metrics =
          jsonDecode(h.repository.saved.last.routeMatchMetricsJson)
              as Map<String, dynamic>;
      final custody =
          metrics['platform_motion_activity'] as Map<String, dynamic>;
      expect(custody['scope'], 'foreground_gnss_edge_eligibility_only');
      expect(custody['events'], hasLength(1));
      expect(custody['events'][0]['received_time_us'], us);
      expect(custody['events'][0]['stationary'], true);
      expect(h.repository.saved.last.steps, 3);
      final cloud = WorkoutRemoteDataSource.buildResearchResult(
        h.repository.saved.last,
      );
      expect(cloud, isNotNull);
      expect(jsonEncode(cloud), isNot(contains(kPlatformMotionActivityKey)));
      final merged = ScientificResultMetadata.mergeCache(
        jsonEncode(metrics),
        jsonEncode({
          'client_research_summary': {
            'version': 1,
            'audit': {'from_server': true},
          },
          'server_field': 'preserved',
        }),
      );
      final cached = jsonDecode(merged) as Map<String, dynamic>;
      expect(cached[kPlatformMotionActivityKey], custody);
      expect(cached['server_field'], 'preserved');
      expect(
        jsonEncode(
          ScientificResultMetadata.withoutLocalEvidence({
            'nested': [cached],
          }),
        ),
        isNot(contains(kPlatformMotionActivityKey)),
      );
    } finally {
      await h.stop();
      expect(cancels, 1);
      await h.dispose();
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    }
  });
  testWidgets(
    'a malformed native callback must not block terminal local save',
    (tester) async {
      const channel = MethodChannel('com.aetron.app/motion_activity');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      int listens = 0, cancels = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'listen') listens++;
        if (call.method == 'cancel') cancels++;
        return null;
      });
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final h = _A5Harness(tester, failGpsStartup: false);
      try {
        await h.start('Walking');
        expect(listens, 1);
        Position fix(double latitude) => Position(
          latitude: latitude,
          longitude: 106,
          timestamp: h.now(),
          accuracy: 5,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 1,
        );
        await h.pumpMs(500);
        final us = h.now().microsecondsSinceEpoch;
        await messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeSuccessEnvelope({
            'available': true,
            'stationary': true,
            'walking': false,
            'running': false,
            'cycling': false,
            'automotive': false,
            'unknown': false,
            'confidence': double.nan,
            'start_time_us': us - 400000,
            'received_time_us': us,
          }),
          null,
        );
        await h.pumpMs(500);
        h.locations.emit(fix(10));
        await h.pumpMs(4000);
        h.locations.emit(fix(10.00007));
        await h.pumpMs(50);
        expect(h.rawGps.length, 2);
        h.steps.emit(
          WorkoutStepUpdate(
            totalSessionSteps: 3,
            activeSessionSteps: 3,
            deltaSteps: 3,
            currentCadenceSpm: 110,
            avgCadenceSpm: 110,
            timestamp: h.now(),
            capturedAt: h.now(),
            isPaused: false,
            source: StepSensorSource.forestOak,
            isCadenceAvailable: true,
            motionIntervals: [
              (
                start: h.origin.add(const Duration(seconds: 2)),
                end: h.origin.add(const Duration(seconds: 4)),
              ),
            ],
          ),
        );
        expect(h.state.stepCount, 3);
        expect(
          h.state.distanceMeters,
          greaterThan(0),
        ); // native cue only suppresses this GNSS edge
        await h.stop();
        final metrics =
            jsonDecode(h.repository.saved.last.routeMatchMetricsJson)
                as Map<String, dynamic>;
        expect(metrics['scientific_result_version'], 1);
        expect(h.repository.saved.last.steps, 3);
      } finally {
        await h.stop();
        expect(cancels, 1);
        await h.dispose();
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
