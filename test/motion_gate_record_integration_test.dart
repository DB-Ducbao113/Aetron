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
import 'helpers/motion_audit/replay.dart';
import 'motion_gate_refinement_test.dart' show evaluationPolicy;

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
  test('default Record trusts native steps while preserving distance ownership', () async {
    var nowUs = 0;
    final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
    final repo = _Repo();
    final raw = _Coordinator();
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
    addTearDown(() async {
      listener.close();
      container.dispose();
      acquisition.dispose();
      await steps.events.close();
      await gps.events.close();
    });
    final notifier = container.read(workoutSessionProvider.notifier);
    notifier.setUserProfile(heightCm: 170, weightKg: 70, gender: 'male');
    notifier.startWorkout('Walking');
    await pumpEventQueue();
    WorkoutStepUpdate update(int count, int second) => WorkoutStepUpdate(
      totalSessionSteps: count,
      activeSessionSteps: count,
      deltaSteps: count,
      currentCadenceSpm: 120,
      avgCadenceSpm: 120,
      timestamp: at(second * 1000000),
      capturedAt: at(second * 1000000),
      isPaused: false,
      source: StepSensorSource.iosCoreMotion,
      nativeDistanceDeltaMeters: count == 0 ? null : 1.4,
      nativeDistanceStartedAt: count == 0 ? null : at(0),
    );
    steps.events.add(update(0, 0));
    await pumpEventQueue();
    nowUs = 1000000;
    steps.events.add(update(2, 1));
    await pumpEventQueue();
    final state = container.read(workoutSessionProvider);
    expect(raw.rawSteps, 2);
    expect(state.stepCount, 2);
    expect(state.distanceMeters, 0);
    expect(state.currentCadenceSpm, 120);
    await notifier.stopWorkout();
    expect(repo.saved!.steps, 2);
    final audit = jsonDecode(repo.saved!.routeMatchMetricsJson) as Map;
    expect(
      audit['motion_validation']['uncertain_steps'],
      0,
    ); // Owner 2026-12-15 native trust.
  });
  for (final source in [
    StepSensorSource.iosCoreMotion,
    StepSensorSource.androidStepCounter,
  ]) {
    test(
      'first positive batch survives Start and Resume without zero callback: $source',
      () async {
        var nowUs = 0;
        final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
        final repo = _Repo();
        final raw = _Coordinator();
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
        addTearDown(() async {
          listener.close();
          container.dispose();
          acquisition.dispose();
          await steps.events.close();
          await gps.events.close();
        });
        final notifier = container.read(workoutSessionProvider.notifier);
        notifier.startWorkout('Walking');
        await pumpEventQueue();
        void send(int count) => steps.events.add(
          WorkoutStepUpdate(
            totalSessionSteps: count,
            activeSessionSteps: count,
            deltaSteps: 2,
            currentCadenceSpm: 60,
            avgCadenceSpm: 60,
            timestamp: at(nowUs),
            capturedAt: at(nowUs),
            isPaused: false,
            source: source,
          ),
        );
        nowUs = 2000000;
        send(2);
        await pumpEventQueue();
        expect(container.read(workoutSessionProvider).stepCount, 2);
        nowUs = 3000000;
        await notifier.pauseWorkout();
        nowUs = 4000000;
        await notifier.resumeWorkout();
        nowUs = 6000000;
        send(4);
        await pumpEventQueue();
        expect(container.read(workoutSessionProvider).stepCount, 4);
        await notifier.stopWorkout();
        expect(repo.saved!.steps, 4);
      },
    );
  }
  test(
    'real Record opt-in holds startup distance, resolves once, and freezes consistent final metrics',
    () async {
      var nowUs = 0;
      final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
      final repo = _Repo();
      final raw = _Coordinator();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((_) => null),
          experimentalMotionPolicyProvider.overrideWithValue(
            evaluationPolicy(),
          ),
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
      addTearDown(() async {
        listener.close();
        container.dispose();
        acquisition.dispose();
        await steps.events.close();
        await gps.events.close();
      });
      final notifier = container.read(workoutSessionProvider.notifier);
      notifier.setUserProfile(heightCm: 170, weightKg: 70, gender: 'male');
      notifier.startWorkout('Walking');
      await pumpEventQueue();
      WorkoutStepUpdate update(int second) => WorkoutStepUpdate(
        totalSessionSteps: second * 2,
        activeSessionSteps: second * 2,
        deltaSteps: second == 0 ? 0 : 2,
        currentCadenceSpm: 120,
        avgCadenceSpm: 120,
        timestamp: at(second * 1000000),
        capturedAt: at(second * 1000000),
        isPaused: false,
        source: StepSensorSource.iosCoreMotion,
        nativeDistanceDeltaMeters: second == 0 ? null : 1.4,
        nativeDistanceStartedAt: second == 0
            ? null
            : at((second - 1) * 1000000),
      );
      steps.events.add(update(0));
      await pumpEventQueue();
      final samples = signals('gait');
      var index = 0;
      for (var second = 1; second <= 4; second++) {
        nowUs = second * 1000000;
        while (index < samples.length && samples[index].us <= nowUs) {
          acquisition.events.add(samples[index++].observation);
        }
        await pumpEventQueue();
        steps.events.add(update(second));
        await pumpEventQueue();
        final state = container.read(workoutSessionProvider);
        expect(state.distanceMeters, closeTo(second < 4 ? 0 : 5.6, 1e-9));
        expect(state.stepCount, second < 4 ? 0 : 8);
      }
      steps.events.add(update(4));
      await pumpEventQueue();
      expect(
        container.read(workoutSessionProvider).distanceMeters,
        closeTo(5.6, 1e-9),
      );
      expect(raw.rawSteps, 8);
      await notifier.stopWorkout();
      expect(
        container.read(workoutSessionProvider).status,
        RecordingState.finished,
      );
      expect(repo.saved!.steps, 8);
      expect(repo.saved!.distanceKm, closeTo(.0056, 1e-12));
      final audit = jsonDecode(repo.saved!.routeMatchMetricsJson) as Map;
      expect(
        audit['motion_validation']['motion_policy'],
        'experimental_slac_features_v1',
      );
      expect(audit['motion_validation']['pending_steps'], 0);
      expect(audit['adaptive_tracking']['steps'], 8);
      expect(
        audit['step_distance_sources_m']['ios_core_motion_device_estimate'],
        closeTo(5.6, 1e-9),
      );
    },
  );
}
