import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';

DateTime at(int us) => origin.add(Duration(microseconds: us));

class _Acquisition extends IodSensorAcquisitionService {
  int observedSteps = 0;
  @override
  void addStepDelta(int delta) {
    observedSteps += delta;
    super.addStepDelta(delta);
  }

  final events = StreamController<MotionSensorObservation>.broadcast();
  @override
  Stream<MotionSensorObservation> get motionStream => events.stream;
  @override
  void start() {}
  @override
  void stop() {}
  @override
  void dispose() {
    unawaited(events.close());
    super.dispose();
  }
}

class _Steps implements StepTrackingService {
  final events = StreamController<WorkoutStepUpdate>.broadcast();
  @override
  Stream<WorkoutStepUpdate> get updateStream => events.stream;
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
  void resumeTracking([DateTime? timestamp]) {}
  @override
  void stopTracking() {}
  @override
  bool get isCadenceAvailable => true;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Gps implements LocationTrackingService {
  final events = StreamController<Position>.broadcast();
  @override
  Stream<Position> get positionStream => events.stream;
  int starts = 0;
  int failNextStart = 0;
  Completer<void>? startGate;
  @override
  Future<void> ensurePermissionsOrThrow() async {
    if (!_platform.enabled) throw Exception('location_disabled');
    if (_platform.permission == LocationPermission.denied) {
      throw Exception('permission_denied');
    }
  }

  @override
  Future<void> startTracking(String activityType) async {
    starts++;
    final gate = startGate;
    if (gate != null) {
      startGate = null;
      await gate.future;
    }
    if (failNextStart > 0) {
      failNextStart--;
      throw Exception('permission_denied');
    }
    if (!_platform.enabled) throw Exception('location_disabled');
    if (_platform.permission == LocationPermission.denied) {
      throw Exception('permission_denied');
    }
  }

  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  Future<Position?> getCurrentPositionWithTimeout({
    Position? fallback,
    Duration timeout = const Duration(seconds: 10),
  }) async => null;
  @override
  void stopTracking() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Repo implements WorkoutRepository {
  WorkoutSession? saved;
  int deleted = 0;
  @override
  Future<void> deleteSession(String id) async {
    deleted++;
  }

  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    saved = session;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Coordinator implements WorkoutRecordingCoordinator {
  int rawGps = 0;
  final healthEvents = <String>[];
  @override
  Future<Map<String, dynamic>> captureCheckpointEvidence() async => {
    'version': 1,
    'gps_max_local_id': 0,
    'step_max_local_id': 0,
    'gps': <List<Object?>>[],
    'steps': <List<Object?>>[],
  };
  @override
  Future<void> logProcessingEvent({
    required String workoutId,
    required String eventType,
    required String message,
    required Map<String, dynamic> payload,
    String logLevel = 'info',
  }) async {
    healthEvents.add(eventType);
  }

  @override
  void bufferRawGpsPoint(
    Position position, {
    required String? workoutId,
    String deviceSource = 'geolocator_position_stream',
    DateTime? receivedAt,
  }) {
    rawGps++;
  }

  @override
  void queueLiveRouteSnapshot({
    required String? workoutId,
    required List<List<LatLng>> routeSegments,
    required double lastGpsGapDurationSec,
    required bool isGpsSignalWeak,
  }) {}

  int rawSteps = 0;
  @override
  void bufferRawStepInterval(
    int stepsCount, {
    required DateTime? startedAt,
    required String? workoutId,
    DateTime? observationTime,
    String deviceSource = 'pedometer_step_count_stream',
  }) {
    rawSteps += stepsCount;
  }

  @override
  Future<void> createRemoteWorkoutShell({
    required String? sessionId,
    required DateTime? startedAt,
    required String activityType,
    required String mode,
  }) async {}
  @override
  Future<void> drainLocalWrites() async {}
  @override
  void dispose() {}
  @override
  void reset() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Watch extends Fake implements Stopwatch {
  _Watch(this.now);
  final int Function() now;
  int accumulated = 0;
  int? started;
  @override
  void start() {
    started ??= now();
  }

  @override
  void stop() {
    if (started != null) accumulated += now() - started!;
    started = null;
  }

  @override
  void reset() {
    accumulated = 0;
    if (started != null) started = now();
  }

  @override
  Duration get elapsed => Duration(
    microseconds: accumulated + (started == null ? 0 : now() - started!),
  );
  @override
  bool get isRunning => started != null;
  @override
  int get elapsedMicroseconds => elapsed.inMicroseconds;
  @override
  int get elapsedMilliseconds => elapsed.inMilliseconds;
}

class _Harness {
  int nowUs = 0;
  final environment = WorkoutEnvironmentController();
  final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
  final repo = _Repo();
  final coordinator = _Coordinator();
  late final container = ProviderContainer(
    overrides: [
      recordEnvironmentControllerFactoryProvider.overrideWithValue(
        () => environment,
      ),
      currentUserIdProvider.overrideWith((_) => null),
      workoutRecordingClockProvider.overrideWithValue((
        now: () => at(nowUs),
        stopwatch: () => _Watch(() => nowUs),
      )),
      iodAcquisitionServiceProvider.overrideWithValue(acquisition),
      stepTrackingServiceProvider.overrideWithValue(steps),
      locationTrackingServiceProvider.overrideWithValue(gps),
      workoutRepositoryProvider.overrideWithValue(repo),
      workoutRecordingCoordinatorProvider.overrideWithValue(coordinator),
    ],
  );
  WorkoutSessionState get state => container.read(workoutSessionProvider);
  WorkoutSessionNotifier get notifier =>
      container.read(workoutSessionProvider.notifier);
  bool _closed = false;
  void close() {
    if (_closed) return;
    _closed = true;
    container.dispose();
  }

  Future<void> start(WidgetTester tester) async {
    final listener = container.listen(workoutSessionProvider, (_, _) {});
    notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
    notifier.startWorkout(
      activity,
      startupGpsLock: lock,
      guidedProgram: program,
    );
    await tester.pump();
    addTearDown(() async {
      listener.close();
      close();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
    });
  }

  Future<void> advance(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      nowUs += 1000000;
      await tester.pump(const Duration(seconds: 1));
    }
  }

  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
}

late String activity;
late DateTime origin;
Position? lock;
StructuredRunningProgram? program;
Future<void> _settle(_Harness h, WidgetTester t, Future<void> f) async {
  bool done = false;
  f.then((_) => done = true);
  for (int i = 0; i < 70 && !done; i++) {
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
    await t.pump();
  }
  expect(done, true);
  await f;
}

late _Platform _platform;

class _Platform extends GeolocatorPlatform {
  bool enabled = false;
  LocationPermission permission = LocationPermission.whileInUse;
  int requests = 0;
  final status = StreamController<ServiceStatus>.broadcast(sync: true);
  @override
  Future<bool> isLocationServiceEnabled() async => enabled;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return permission;
  }

  @override
  Stream<ServiceStatus> getServiceStatusStream() => status.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
    'restored access during recovery cooldown retries without another signal',
    (t) async {
      final previous = GeolocatorPlatform.instance;
      _platform = _Platform();
      GeolocatorPlatform.instance = _platform;
      activity = 'Walking';
      origin = DateTime.utc(2026);
      lock = null;
      program = null;
      final h = _Harness();
      await h.start(t);
      await h.advance(t, 5);
      await h.settleIo(t);
      expect(h.gps.starts, 1);
      _platform.enabled = true;
      h.gps.failNextStart = 1;
      _platform.status.add(ServiceStatus.enabled);
      await h.settleIo(t);
      expect(h.gps.starts, 2);
      _platform.status.add(ServiceStatus.enabled);
      await h.settleIo(t);
      await h.advance(t, 20);
      await h.settleIo(t);
      expect(
        h.gps.starts,
        3,
        reason:
            'access remains granted; recovery should retry after cooldown without another external event',
      );
      h.close();
      GeolocatorPlatform.instance = previous;
      await _platform.status.close();
    },
  );
  testWidgets('burst inside cooldown coalesces at the original boundary', (
    t,
  ) async {
    final previous = GeolocatorPlatform.instance;
    _platform = _Platform();
    GeolocatorPlatform.instance = _platform;
    activity = 'Walking';
    origin = DateTime.utc(2026);
    lock = null;
    program = null;
    final h = _Harness();
    await h.start(t);
    await h.advance(t, 5);
    await h.settleIo(t);
    _platform.enabled = true;
    h.gps.failNextStart = 1;
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    expect(h.gps.starts, 2);
    for (var i = 0; i < 5; i++) {
      _platform.status.add(ServiceStatus.enabled);
      await h.settleIo(t);
    }
    await h.advance(t, 14);
    await h.settleIo(t);
    expect(h.gps.starts, 2);
    await h.advance(t, 1);
    await h.settleIo(t);
    expect(h.gps.starts, 3);
    expect(_platform.requests, 0);
    expect(h.state.status, RecordingState.active);
    h.close();
    GeolocatorPlatform.instance = previous;
    await _platform.status.close();
  });
  testWidgets('signal while recovery start is pending is coalesced', (t) async {
    final previous = GeolocatorPlatform.instance;
    _platform = _Platform();
    GeolocatorPlatform.instance = _platform;
    activity = 'Running';
    origin = DateTime.utc(2026);
    lock = null;
    program = null;
    final h = _Harness();
    await h.start(t);
    await h.advance(t, 5);
    await h.settleIo(t);
    _platform.enabled = true;
    h.gps.failNextStart = 1;
    final gate = Completer<void>();
    h.gps.startGate = gate;
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    expect(h.gps.starts, 2);
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    gate.complete();
    await h.settleIo(t);
    await h.advance(t, 20);
    await h.settleIo(t);
    expect(h.gps.starts, 3);
    expect(_platform.requests, 0);
    h.close();
    GeolocatorPlatform.instance = previous;
    await _platform.status.close();
  });
  testWidgets('pending retry cannot restart GPS while manually paused', (
    t,
  ) async {
    final previous = GeolocatorPlatform.instance;
    _platform = _Platform();
    GeolocatorPlatform.instance = _platform;
    activity = 'Walking';
    origin = DateTime.utc(2026);
    lock = null;
    program = null;
    final h = _Harness();
    await h.start(t);
    await h.advance(t, 5);
    await h.settleIo(t);
    _platform.enabled = true;
    h.gps.failNextStart = 1;
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    await _settle(h, t, h.notifier.pauseWorkout());
    await h.advance(t, 20);
    await h.settleIo(t);
    expect(h.gps.starts, 2);
    expect(h.state.status, RecordingState.paused);
    expect(_platform.requests, 0);
    h.close();
    GeolocatorPlatform.instance = previous;
    await _platform.status.close();
  });
  testWidgets('pending retry is cancelled on disposal', (t) async {
    final previous = GeolocatorPlatform.instance;
    _platform = _Platform();
    GeolocatorPlatform.instance = _platform;
    activity = 'Walking';
    origin = DateTime.utc(2026);
    lock = null;
    program = null;
    final h = _Harness();
    await h.start(t);
    await h.advance(t, 5);
    await h.settleIo(t);
    _platform.enabled = true;
    h.gps.failNextStart = 1;
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    h.close();
    await h.advance(t, 20);
    await h.settleIo(t);
    expect(h.gps.starts, 2);
    expect(_platform.requests, 0);
    GeolocatorPlatform.instance = previous;
    await _platform.status.close();
  });
  testWidgets('pending retry cannot restart GPS after stop', (t) async {
    final previous = GeolocatorPlatform.instance;
    _platform = _Platform();
    GeolocatorPlatform.instance = _platform;
    activity = 'Walking';
    origin = DateTime.utc(2026);
    lock = null;
    program = null;
    final h = _Harness();
    await h.start(t);
    await h.advance(t, 5);
    await h.settleIo(t);
    _platform.enabled = true;
    h.gps.failNextStart = 1;
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    await _settle(h, t, h.notifier.stopWorkout().then((_) {}));
    await h.advance(t, 20);
    await h.settleIo(t);
    expect(h.gps.starts, 2);
    expect(_platform.requests, 0);
    h.close();
    GeolocatorPlatform.instance = previous;
    await _platform.status.close();
  });
  testWidgets('retry rechecks permission without prompting', (t) async {
    final previous = GeolocatorPlatform.instance;
    _platform = _Platform();
    GeolocatorPlatform.instance = _platform;
    activity = 'Walking';
    origin = DateTime.utc(2026);
    lock = null;
    program = null;
    final h = _Harness();
    await h.start(t);
    await h.advance(t, 5);
    await h.settleIo(t);
    _platform.enabled = true;
    h.gps.failNextStart = 1;
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    _platform.permission = LocationPermission.denied;
    await h.advance(t, 20);
    await h.settleIo(t);
    expect(h.gps.starts, 2);
    expect(_platform.requests, 0);
    _platform.permission = LocationPermission.whileInUse;
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    expect(h.gps.starts, 3);
    expect(_platform.requests, 0);
    h.close();
    GeolocatorPlatform.instance = previous;
    await _platform.status.close();
  });
  testWidgets('resuming supersedes the old session generation retry', (
    t,
  ) async {
    final previous = GeolocatorPlatform.instance;
    _platform = _Platform();
    GeolocatorPlatform.instance = _platform;
    activity = 'Walking';
    origin = DateTime.utc(2026);
    lock = null;
    program = null;
    final h = _Harness();
    await h.start(t);
    await h.advance(t, 5);
    await h.settleIo(t);
    _platform.enabled = true;
    h.gps.failNextStart = 1;
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    await _settle(h, t, h.notifier.pauseWorkout());
    await _settle(h, t, h.notifier.resumeWorkout());
    await h.settleIo(t);
    expect(h.gps.starts, 3);
    for (var i = 0; i < 8; i++) {
      await h.advance(t, 2);
      h.gps.events.add(
        Position(
          latitude: 0,
          longitude: 0,
          timestamp: at(h.nowUs),
          accuracy: 3,
          altitude: 0,
          altitudeAccuracy: 1,
          heading: 0,
          headingAccuracy: 1,
          speed: 0,
          speedAccuracy: .1,
        ),
      );
      await t.pump();
    }
    await h.settleIo(t);
    expect(h.gps.starts, 3);
    expect(_platform.requests, 0);
    expect(h.state.status, RecordingState.active);
    h.close();
    GeolocatorPlatform.instance = previous;
    await _platform.status.close();
  });
  for (final cause in ['service', 'denied']) {
    testWidgets(
      'access restored $cause does not prompt and coalesces signals',
      (t) async {
        final previous = GeolocatorPlatform.instance;
        _platform = _Platform();
        GeolocatorPlatform.instance = _platform;
        if (cause == 'denied') {
          _platform.enabled = true;
          _platform.permission = LocationPermission.denied;
        }
        activity = 'Walking';
        origin = DateTime.utc(2026);
        lock = null;
        program = null;
        final h = _Harness();
        await h.start(t);
        await h.advance(t, 5);
        await h.settleIo(t);
        expect(
          h.state.errorMessage,
          cause == 'service' ? 'location_disabled' : 'permission_denied',
        );
        for (var i = 0; i < 3; i++) {
          WidgetsBinding.instance.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await t.pump();
        }
        await h.settleIo(t);
        expect(h.gps.starts, 1);
        expect(_platform.requests, 0);
        _platform.enabled = true;
        _platform.permission = LocationPermission.whileInUse;
        _platform.status.add(ServiceStatus.enabled);
        _platform.status.add(ServiceStatus.enabled);
        WidgetsBinding.instance.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await h.settleIo(t);
        expect(h.gps.starts, 2);
        expect(_platform.requests, 0);
        expect(h.state.status, RecordingState.active);
        _platform.status.add(ServiceStatus.enabled);
        await h.settleIo(t);
        expect(h.gps.starts, 2);
        h.close();
        GeolocatorPlatform.instance = previous;
        await _platform.status.close();
      },
    );
  }
  testWidgets('manual pause blocks restored event', (t) async {
    final previous = GeolocatorPlatform.instance;
    _platform = _Platform();
    GeolocatorPlatform.instance = _platform;
    activity = 'Walking';
    origin = DateTime.utc(2026);
    lock = null;
    program = null;
    final h = _Harness();
    await h.start(t);
    await h.advance(t, 5);
    await h.settleIo(t);
    await _settle(h, t, h.notifier.pauseWorkout());
    expect(h.state.status, RecordingState.paused);
    _platform.enabled = true;
    _platform.status.add(ServiceStatus.enabled);
    await h.settleIo(t);
    expect(h.gps.starts, 1);
    expect(_platform.requests, 0);
    h.close();
    GeolocatorPlatform.instance = previous;
    await _platform.status.close();
  });
}
