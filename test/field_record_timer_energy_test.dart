import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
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
  @override
  Future<void> startTracking(String activityType) async {}
  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  void stopTracking() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Repo implements WorkoutRepository {
  WorkoutSession? saved;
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Record timer jitter yields a partial capture-edge energy estimate',
    (tester) async {
      var nowUs = 0;
      final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
      final repo = _Repo(), raw = _Coordinator();
      final container = ProviderContainer(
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
          workoutRecordingCoordinatorProvider.overrideWithValue(raw),
        ],
      );
      final listener = container.listen(workoutSessionProvider, (_, _) {});
      final notifier = container.read(workoutSessionProvider.notifier);
      Position fix(int us, int index) => Position(
        latitude: 10 + index * .000018,
        longitude: 106.7,
        timestamp: at(us),
        accuracy: 3,
        altitude: 0,
        altitudeAccuracy: 1,
        heading: 0,
        headingAccuracy: 1,
        speed: 2,
        speedAccuracy: 0.2,
      );
      notifier.setUserProfile(heightCm: 170, weightKg: 70, gender: 'male');
      notifier.startWorkout('Walking', startupGpsLock: fix(0, 0));
      await tester.pump();
      notifier.replayEnvironmentEvent(
        const ClassifierEvent(
          TrackingEnvironment.outdoor,
          'synthetic test',
          confidence: 1,
        ),
      );
      for (var i = 1; i <= 4; i++) {
        // First displacement spans 1.25 s; it must also pass the real
        // trajectory speed/acceleration gate before testing timer jitter.
        nowUs = i * 1000000 + 250000;
        gps.events.add(fix(nowUs, i));
        await tester.pump();
        nowUs = (i + 1) * 1020000;
        await tester.pump(const Duration(seconds: 1));
      }
      var stopped = false;
      final stop = notifier.stopWorkout().then((_) => stopped = true);
      for (var i = 0; i < 50 && !stopped; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(stopped, isTrue);
      await stop;
      final audit = jsonDecode(repo.saved!.routeMatchMetricsJson);
      expect(
        container.read(workoutSessionProvider).status,
        RecordingState.finished,
      );
      expect(
        audit['coverage']['metric_availability']['calories'],
        'partial_estimate',
      );
      expect(
        audit['calorie_scope'],
        'accepted_capture_edges_under_tick_budget_v1',
      );
      listener.close();
      container.dispose();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
      await tester.pump(Duration.zero);
    },
  );
  for (final boundary in [
    "late-repeat",
    "late-stop",
    "pause",
    "sensor-switch",
  ]) {
    testWidgets('default Record lifecycle $boundary', (tester) async {
      var nowUs = 0;
      final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
      final repo = _Repo(), raw = _Coordinator();
      final container = ProviderContainer(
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
          workoutRecordingCoordinatorProvider.overrideWithValue(raw),
        ],
      );
      final listener = container.listen(workoutSessionProvider, (_, _) {});
      final notifier = container.read(workoutSessionProvider.notifier);
      Position fix(int us, int index) => Position(
        latitude: 10 + index * .000018,
        longitude: 106.7,
        timestamp: at(us),
        accuracy: 3,
        altitude: 0,
        altitudeAccuracy: 1,
        heading: 0,
        headingAccuracy: 1,
        speed: 2,
        speedAccuracy: 0.2,
      );
      notifier.setUserProfile(heightCm: 170, weightKg: 70, gender: 'male');
      notifier.startWorkout('Walking', startupGpsLock: fix(0, 0));
      await tester.pump();
      notifier.replayEnvironmentEvent(
        const ClassifierEvent(
          TrackingEnvironment.outdoor,
          'synthetic test',
          confidence: 1,
        ),
      );
      // Owner 2026-12-15: native startup counts do not require IMU support.
      const expected = 2;
      Future<void> settle(Future<void> operation) async {
        var done = false;
        final pending = operation.then((_) => done = true);
        for (var attempt = 0; attempt < 50 && !done; attempt++) {
          await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          await tester.pump(const Duration(milliseconds: 1));
        }
        expect(done, isTrue);
        await pending;
      }

      for (var i = 1; i <= 4; i++) {
        // First displacement spans 1.25 s; it must also pass the real
        // trajectory speed/acceleration gate before testing timer jitter.
        nowUs = i * 1000000 + 250000;
        if (i == 3) {
          steps.events.add(
            WorkoutStepUpdate(
              totalSessionSteps: 2,
              activeSessionSteps: 2,
              deltaSteps: 2,
              currentCadenceSpm: 120,
              avgCadenceSpm: 120,
              timestamp: at(nowUs),
              capturedAt: at(nowUs),
              isPaused: false,
              source: StepSensorSource.iosCoreMotion,
            ),
          );
          await tester.pump();
          expect(container.read(workoutSessionProvider).stepCount, 2);
          expect(acquisition.observedSteps, 2);
          if (boundary == "pause") {
            await settle(notifier.pauseWorkout());
            expect(
              container.read(workoutSessionProvider).status,
              RecordingState.paused,
            );
            nowUs += 50000;
            await settle(notifier.resumeWorkout());
          } else if (boundary == "sensor-switch") {
            steps.events.add(
              WorkoutStepUpdate(
                totalSessionSteps: 2,
                activeSessionSteps: 2,
                deltaSteps: 0,
                currentCadenceSpm: 0,
                avgCadenceSpm: 0,
                timestamp: at(nowUs),
                capturedAt: at(nowUs),
                isPaused: false,
                source: StepSensorSource.forestOak,
              ),
            );
            await tester.pump();
          }
        }
        gps.events.add(fix(nowUs, i));
        await tester.pump();
        if (i == 2) {
          steps.events.add(
            WorkoutStepUpdate(
              totalSessionSteps: 0,
              activeSessionSteps: 0,
              deltaSteps: 0,
              currentCadenceSpm: 0,
              avgCadenceSpm: 0,
              timestamp: at(nowUs),
              capturedAt: at(nowUs),
              isPaused: false,
              source: StepSensorSource.iosCoreMotion,
            ),
          );
          await tester.pump();
        }
        if (i >= 3) {
          expect(container.read(workoutSessionProvider).stepCount, expected);
          expect(acquisition.observedSteps, expected);
          expect(raw.rawSteps, 2);
        }
        if (boundary == "late-stop" && i == 3) break;
        nowUs = (i + 1) * 1020000;
        await tester.pump(const Duration(seconds: 1));
      }
      var stopped = false;
      final stop = notifier.stopWorkout().then((_) => stopped = true);
      for (var i = 0; i < 50 && !stopped; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(stopped, isTrue);
      await stop;
      final audit = jsonDecode(repo.saved!.routeMatchMetricsJson);
      expect(repo.saved!.steps, expected);
      expect(audit["motion_validation"]["accepted_steps"], expected);
      expect(audit["motion_validation"]["uncertain_steps"], 2 - expected);
      expect(acquisition.observedSteps, expected);
      expect(raw.rawSteps, 2);
      expect(
        container.read(workoutSessionProvider).status,
        RecordingState.finished,
      );
      listener.close();
      container.dispose();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
      await tester.pump(Duration.zero);
    });
  }
}
