import 'dart:async';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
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
import 'package:shared_preferences/shared_preferences.dart';

DateTime at(int us) => DateTime.utc(2026).add(Duration(microseconds: us));

class _Acquisition extends IodSensorAcquisitionService {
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
  Object? startupError;
  Object? restartError;
  bool rescueThrows = false;
  @override
  Future<void> startTracking(String activityType) async {
    starts++;
    if (starts == 1 && startupError != null) throw startupError!;
    if (starts > 1 && restartError != null) throw restartError!;
  }

  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  Future<Position?> getCurrentPositionWithTimeout({
    Position? fallback,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    if (rescueThrows) throw TimeoutException('rescue');
    return null;
  }

  @override
  void stopTracking() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Repo extends Fake implements WorkoutRepository {
  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {}
}

class _Coordinator implements WorkoutRecordingCoordinator {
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
  }) {}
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
  final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
  final repo = _Repo();
  final coordinator = _Coordinator();
  late final container = ProviderContainer(
    overrides: [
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
    const serviceChannel = MethodChannel(
      'flutter.baseflow.com/geolocator_service_updates',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(serviceChannel, (_) async => null);
    final listener = container.listen(workoutSessionProvider, (_, _) {});
    notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
    notifier.startWorkout('Walking');
    await tester.pump(Duration.zero);
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(serviceChannel, null);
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

Position fix(
  int second, {
  double accuracy = 5,
  bool stationary = false,
  int? east,
}) => Position(
  latitude: 0,
  longitude: stationary ? 0 : (east ?? second) * .00001,
  timestamp: at(second * 1000000),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 1,
  heading: 90,
  headingAccuracy: 1,
  speed: stationary ? 0 : 1.1,
  speedAccuracy: .1,
);

class _Platform extends GeolocatorPlatform {
  final source = StreamController<Position>();
  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.always;
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      source.stream;
}

void main() {
  test(
    'native end is observable, while stopping intentionally stays silent',
    () async {
      final original = GeolocatorPlatform.instance;
      final first = _Platform();
      final next = _Platform();
      final service = LocationTrackingService();
      final errors = <Object>[];
      final fixes = <Position>[];
      final listener = service.positionStream.listen(
        fixes.add,
        onError: errors.add,
      );
      try {
        GeolocatorPlatform.instance = first;
        await service.startTracking('walking');
        await first.source.close();
        await Future<void>.delayed(Duration.zero);
        expect(errors, hasLength(1));
        GeolocatorPlatform.instance = next;
        await service.startTracking('walking');
        next.source.add(fix(1));
        await Future<void>.delayed(Duration.zero);
        expect(fixes, hasLength(1));
        service.stopTracking();
        await next.source.close();
        await Future<void>.delayed(Duration.zero);
        expect(errors, hasLength(1));
      } finally {
        service.stopTracking();
        await listener.cancel();
        GeolocatorPlatform.instance = original;
      }
    },
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));
  void scenario(
    String description,
    Future<void> Function(_Harness, WidgetTester) exercise,
  ) {
    testWidgets(description, (tester) async {
      final h = _Harness();
      try {
        await exercise(h, tester);
      } finally {
        h.close();
        await tester.pump(Duration.zero);
      }
    });
  }

  scenario('advancing stale data cannot hide an outage', (h, t) async {
    await h.start(t);
    for (int i = 1; i <= 20; i++) {
      await h.advance(t, 1);
      h.gps.events.add(fix(i - 8));
      await t.pump();
    }
    await h.settleIo(t);
    expect(h.gps.starts, greaterThan(1));
    expect(h.state.distanceMeters, 0);
  });
  for (final stalled in [true, false]) {
    scenario(
      stalled
          ? 'duplicate receipts cannot keep a dead stream alive'
          : 'fresh stationary captures keep the stream alive',
      (h, t) async {
        await h.start(t);
        for (int i = 1; i <= 23; i++) {
          await h.advance(t, 1);
          h.gps.events.add(fix(stalled ? 1 : i, stationary: true));
          await t.pump();
        }
        await h.settleIo(t);
        expect(h.gps.starts, stalled ? 2 : 1);
        expect(h.state.distanceMeters, 0);
      },
    );
  }
  scenario(
    'restart waits for an admitted fix and reanchors without gap credit',
    (h, t) async {
      await h.start(t);
      for (int i = 1; i <= 2; i++) {
        await h.advance(t, 1);
        h.gps.events.add(fix(i));
        await t.pump();
      }
      final before = h.state.distanceMeters;
      await h.advance(t, 12);
      await h.settleIo(t);
      expect(h.gps.starts, 2);
      const success = 'gps_recovery_succeeded';
      for (final point in [fix(2), fix(4), fix(50), fix(14, accuracy: 500)]) {
        h.gps.events.add(point);
        await t.pump();
        expect(h.coordinator.healthEvents, isNot(contains(success)));
      }
      for (int i = 15; i <= 16; i++) {
        await h.advance(t, 1);
        h.gps.events.add(fix(i));
        await t.pump();
      }
      expect(h.state.recordingSource, 'gps');
      expect(h.state.isGpsSignalWeak, isFalse);
      expect(h.state.distanceMeters, before);
      expect(
        h.coordinator.healthEvents.where((e) => e == success),
        hasLength(1),
      );
      for (int i = 17; i <= 21; i++) {
        await h.advance(t, 1);
        h.gps.events.add(fix(i));
        await t.pump();
      }
      expect(h.state.distanceMeters, greaterThan(before));
    },
  );
  scenario('recovery bearing excludes the unmeasured gap', (h, t) async {
    await h.start(t);
    for (var i = 1; i <= 4; i++) {
      await h.advance(t, 1);
      h.gps.events.add(fix(i));
      await t.pump();
    }
    final before = h.state.distanceMeters;
    await h.advance(t, 12);
    await h.settleIo(t);
    // Moved east during loss. The new segment starts heading west.
    for (var i = 17; i <= 18; i++) {
      await h.advance(t, 1);
      h.gps.events.add(fix(i, east: 36 - i));
      await t.pump();
    }
    expect(h.state.recordingSource, 'gps');
    expect(h.state.distanceMeters, before);
    await h.advance(t, 1);
    h.gps.events.add(fix(19, east: 17));
    await t.pump();
    expect(h.state.distanceMeters, greaterThan(before));
    expect(h.state.distanceMeters - before, lessThan(2));
  });
  scenario('a failed rescue read does not prevent stream replacement', (
    h,
    t,
  ) async {
    h.gps.rescueThrows = true;
    await h.start(t);
    await h.advance(t, 12);
    await h.settleIo(t);
    expect(h.gps.starts, 2);
  });
  scenario('permission loss during restart stops automatic retries', (
    h,
    t,
  ) async {
    h.gps.restartError = Exception('permission_denied');
    await h.start(t);
    await h.advance(t, 12);
    await h.settleIo(t);
    expect(h.gps.starts, 2);
    await h.advance(t, 30);
    await h.settleIo(t);
    expect(h.gps.starts, 2);
    expect(
      h.coordinator.healthEvents,
      isNot(contains('gps_recovery_succeeded')),
    );
  });
  for (final denied in [false, true]) {
    scenario(
      denied
          ? 'denied permission is never requested in a loop'
          : 'transient startup failure arms a recovery attempt',
      (h, t) async {
        h.gps.startupError = denied
            ? Exception('permission_denied')
            : TimeoutException('sensor');
        await h.start(t);
        await h.settleIo(t);
        await h.advance(t, 14);
        await h.settleIo(t);
        expect(h.gps.starts, denied ? 1 : 2);
      },
    );
  }
}
