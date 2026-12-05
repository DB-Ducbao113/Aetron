import 'dart:async';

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
    'Group A: 1Hz valid cycling keeps every current-anchor edge between UI snapshots',
    (tester) async {
      final h = _A5Harness(tester, failGpsStartup: false);
      try {
        await h.start('Cycling');
        for (var i = 0; i <= 12; i++) {
          if (i > 0) await h.pumpMs(1000);
          h.locations.emit(
            Position(
              latitude: 0,
              longitude: i * 15.0 / 111319.49079327357,
              timestamp: h.now(),
              accuracy: 4,
              altitude: 0,
              altitudeAccuracy: 0,
              heading: 90,
              headingAccuracy: 1,
              speed: 15,
              speedAccuracy: 1,
            ),
          );
        }
        expect(h.rawGps, hasLength(13));
        expect(h.state.distanceMeters, closeTo(180.0, 1e-5));
        expect(h.state.gpsDistanceMeters, closeTo(180.0, 1e-5));
      } finally {
        await h.stop();
        await h.dispose();
      }
    },
  );

  testWidgets(
    'Group A: first recovery edge never inherits the unsupported gap chord bearing',
    (tester) async {
      final h = _A5Harness(tester, failGpsStartup: false);
      try {
        await h.start('Cycling');
        void fix(double metres) => h.locations.emit(
          Position(
            latitude: 0,
            longitude: metres / 111319.49079327357,
            timestamp: h.now(),
            accuracy: 4,
            altitude: 0,
            altitudeAccuracy: 0,
            heading: 90,
            headingAccuracy: 1,
            speed: 5,
            speedAccuracy: 1,
          ),
        );
        fix(0);
        await h.pumpMs(1000);
        fix(5);
        await h.pumpMs(6000);
        fix(-80);
        final before = h.state.distanceMeters;
        expect(before, closeTo(5, 1e-5)); // no unknown blackout distance
        await h.pumpMs(1000);
        fix(-75);
        expect(h.state.distanceMeters - before, closeTo(5, 1e-5));
        expect(h.rawGps, hasLength(4));
      } finally {
        await h.stop();
        await h.dispose();
      }
    },
  );
  testWidgets('Group A: native startup lock remains the first supported distance anchor', (tester) async {
    final h = _A5Harness(tester, failGpsStartup: false);
    try {
      Position fix(double metres) => Position(latitude: 0,
        longitude: metres / 111319.49079327357, timestamp: h.now(), accuracy: 4,
        altitude: 0, altitudeAccuracy: 0, heading: 90, headingAccuracy: 1,
        speed: 5, speedAccuracy: 1);
      h.notifier.startWorkout('Cycling', startupGpsLock: fix(0));
      await tester.pump(Duration.zero);
      await h.pumpMs(1000); h.locations.emit(fix(5));
      expect(h.state.distanceMeters, closeTo(5, 1e-5));
    } finally { await h.stop(); await h.dispose(); }
  });

}
