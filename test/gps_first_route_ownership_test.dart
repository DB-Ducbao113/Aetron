import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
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

DateTime at(int us) => DateTime.utc(2026).add(Duration(microseconds: us));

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
  @override
  Future<void> startTracking(String activityType) async {
    starts++;
  }

  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  Future<Position?> getCurrentPositionWithTimeout({
    Position? fallback,
    Duration timeout = const Duration(seconds: 10),
  }) async => throw StateError('No recovery fix in synthetic replay');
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
  int routeCount = 0;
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
  }) {
    routeCount = routeSegments.fold(0, (sum, points) => sum + points.length);
  }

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

class _IndoorEnvironment extends WorkoutEnvironmentController {
  void Function(ClassifierEvent)? onEvent;
  @override
  Future<void> start({
    required String activityType,
    required void Function(ClassifierEvent) onEvent,
    EnvironmentRuleCalibration? ruleCalibration,
    String? deviceKey,
  }) async {
    this.onEvent = onEvent;
  }

  @override
  void addPosition(Position position) => onEvent?.call(
    const ClassifierEvent(TrackingEnvironment.indoor, 'test_indoor_hint'),
  );
}

class _Harness {
  int nowUs = 0;
  final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
  final repo = _Repo();
  final coordinator = _Coordinator();
  late final container = ProviderContainer(
    overrides: [
      recordEnvironmentControllerFactoryProvider.overrideWithValue(
        _IndoorEnvironment.new,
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
  Future<void> start(WidgetTester tester, String activity) async {
    final listener = container.listen(workoutSessionProvider, (_, _) {});
    notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
    notifier.startWorkout(activity);
    await tester.pump();
    addTearDown(() async {
      listener.close();
      container.dispose();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
    });
  }

  Future<void> tick(WidgetTester tester) async {
    nowUs += 1000000;
    await tester.pump(const Duration(seconds: 1));
  }

  void indoor() => notifier.replayEnvironmentEvent(
    const ClassifierEvent(TrackingEnvironment.indoor, 'repeated_sensor_hint'),
  );
  Future<void> batch(WidgetTester tester, int total) async {
    steps.events.add(
      WorkoutStepUpdate(
        totalSessionSteps: total,
        activeSessionSteps: total,
        deltaSteps: 10,
        currentCadenceSpm: 120,
        avgCadenceSpm: 120,
        timestamp: at(nowUs),
        capturedAt: at(nowUs),
        isPaused: false,
        source: StepSensorSource.iosCoreMotion,
        nativeDistanceStartedAt: at(nowUs < 5000000 ? 0 : nowUs - 5000000),
        nativeDistanceDeltaMeters: 7,
      ),
    );
    await tester.pump();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final mode in ['Walking', 'Running']) {
    testWidgets(
      '$mode corroborated route keeps geometry during exclusive step ownership',
      (tester) async {
        final old = debugPrint;
        debugPrint = (String? message, {int? wrapWidth}) {};
        try {
          final h = _Harness();
          await h.start(tester, mode);
          await h.batch(tester, 0);
          for (var i = 1; i <= 35; i++) {
            await h.tick(tester);
            h.indoor();
            if (i % 5 == 0) await h.batch(tester, (i - 5) * 2);
          }
          expect(h.state.recordingSource, 'step_fallback');
          final steps = h.state.stepCount;
          final metres = h.state.distanceMeters;
          for (var i = 0; i < 4; i++) {
            await h.tick(tester);
            h.indoor();
            h.gps.events.add(
              Position(
                latitude: i * 1.4 / 111195,
                longitude: 0,
                timestamp: at(h.nowUs),
                accuracy: 3,
                altitude: 0,
                altitudeAccuracy: 1,
                heading: 0,
                headingAccuracy: 1,
                speed: 1.4,
                speedAccuracy: .1,
              ),
            );
            await tester.pump();
          }
          expect(h.state.recordingSource, 'step_fallback');
          expect(h.state.distanceMeters, metres);
          expect(h.state.stepCount, steps);
          expect(h.coordinator.routeCount, greaterThanOrEqualTo(2));
          var stopped = false;
          final stop = h.notifier.stopWorkout().then((_) => stopped = true);
          for (var i = 0; i < 50 && !stopped; i++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(stopped, isTrue);
          await stop;
          expect(h.repo.saved!.distanceKm * 1000, closeTo(metres, .001));
          expect(h.repo.saved!.steps, steps);
        } finally {
          debugPrint = old;
        }
      },
    );
  }
  for (final mode in ['Walking', 'Running']) {
    testWidgets(
      '$mode GPS recovers and stale future duplicate fixes never extend route or metres',
      (tester) async {
        final old = debugPrint;
        debugPrint = (String? m, {int? wrapWidth}) {};
        try {
          final h = _Harness();
          await h.start(tester, mode);
          await h.batch(tester, 0);
          for (var i = 1; i <= 35; i++) {
            await h.tick(tester);
            h.indoor();
            if (i % 5 == 0) await h.batch(tester, (i - 5) * 2);
          }
          expect(h.state.recordingSource, 'step_fallback');
          final prior = h.state.distanceMeters;
          final steps = h.state.stepCount;
          Position point(int i, {DateTime? timestamp}) => Position(
            latitude: i * 1.4 / 111195,
            longitude: 0,
            timestamp: timestamp ?? at(h.nowUs),
            accuracy: 3,
            altitude: 0,
            altitudeAccuracy: 1,
            heading: 0,
            headingAccuracy: 1,
            speed: i.isOdd ? 0.1 : 1.4,
            speedAccuracy: .4,
          );
          for (var i = 0; i < 24; i++) {
            await h.tick(tester);
            h.indoor();
            h.gps.events.add(point(i));
            await tester.pump();
            if (i < 4) expect(h.state.distanceMeters, prior);
          }
          expect(h.state.recordingSource, 'gps');
          expect(h.state.distanceMeters, greaterThan(prior));
          expect(h.state.stepCount, steps);
          final distance = h.state.distanceMeters;
          final count = h.state.routePoints.length;
          for (final timestamp in [
            at(h.nowUs),
            at(h.nowUs + 2000000),
            at(h.nowUs - 6000000),
          ]) {
            h.gps.events.add(point(30, timestamp: timestamp));
            await tester.pump();
          }
          expect(h.state.routePoints.length, count);
          expect(h.state.distanceMeters, distance);
          expect(h.state.stepCount, steps);
          var stopped = false;
          final stop = h.notifier.stopWorkout().then((_) => stopped = true);
          for (var i = 0; i < 50 && !stopped; i++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(stopped, isTrue);
          await stop;
          expect(h.repo.saved!.distanceKm * 1000, closeTo(distance, .001));
          expect(h.repo.saved!.steps, steps);
        } finally {
          debugPrint = old;
        }
      },
    );
  }
  testWidgets(
    'native batch can own an unresolved zero-GPS gap without overlap',
    (tester) async {
      final old = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {};
      try {
        final h = _Harness();
        await h.start(tester, 'Walking');
        await h.batch(tester, 0);
        var native = 0;
        double? motionBefore;
        double? gpsBefore;
        for (var second = 1; second <= 20; second++) {
          await h.tick(tester);
          h.indoor();
          h.gps.events.add(
            Position(
              latitude:
                  (second <= 10 ? second * 1.4 : 14 + (second - 10) * .7) /
                  111195,
              longitude: 0,
              timestamp: at(h.nowUs),
              accuracy: 3,
              altitude: 0,
              altitudeAccuracy: 1,
              heading: 0,
              headingAccuracy: 1,
              speed: second <= 10 ? 1.4 : .1,
              speedAccuracy: .4,
            ),
          );
          await tester.pump();
          if ([3, 8, 13, 18].contains(second)) {
            native += 10;
            await h.batch(tester, native);
          }
          if (second == 10) {
            motionBefore = h.state.stepDistanceMeters;
            gpsBefore = h.state.gpsDistanceMeters;
          }
        }
        expect(h.state.recordingSource, 'step_fallback');
        expect(h.state.gpsDistanceMeters, gpsBefore);
        expect(h.state.stepDistanceMeters, greaterThan(motionBefore!));
        expect(h.state.stepCount, native);
        final live = h.state.distanceMeters;
        var stopped = false;
        final stop = h.notifier.stopWorkout().then((_) => stopped = true);
        for (var i = 0; i < 50 && !stopped; i++) {
          await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          await tester.pump(const Duration(milliseconds: 100));
        }
        await stop;
        expect(h.repo.saved!.distanceKm * 1000, closeTo(live, .001));
      } finally {
        debugPrint = old;
      }
    },
  );
}
