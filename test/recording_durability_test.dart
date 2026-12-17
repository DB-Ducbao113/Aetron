import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/repositories/iod_experiment_storage.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/iod_composite_classifier.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';

class _QuietAcquisition extends IodSensorAcquisitionService {
  final events = StreamController<MotionSensorObservation>.broadcast();
  @override
  Stream<MotionSensorObservation> get motionStream => events.stream;
  @override
  void dispose() {
    unawaited(events.close());
    super.dispose();
  }

  @override
  void start() {}
  @override
  void stop() {}
}

class _RecordingRepository implements WorkoutRepository {
  final attempts = <WorkoutSession>[];
  final persisted = <String, WorkoutSession>{};
  Completer<void>? checkpointBlocker;
  bool rejectFinalSave = false;

  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    attempts.add(session);
    final metrics = jsonDecode(session.routeMatchMetricsJson) as Map;
    if (metrics['recording_checkpoint'] == true) {
      await checkpointBlocker?.future;
    } else if (rejectFinalSave) {
      throw StateError('injected local save failure');
    }
    persisted[session.id] = session;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoStorageCoordinator implements WorkoutRecordingCoordinator {
  @override
  void bufferRawStepInterval(
    int stepsCount, {
    required DateTime? startedAt,
    required String? workoutId,
    DateTime? observationTime,
    String deviceSource = 'pedometer_step_count_stream',
  }) {}
  @override
  Future<void> drainLocalWrites() async {}

  @override
  Future<Map<String, dynamic>> captureCheckpointEvidence() async => {
    'version': 1,
    'gps_max_local_id': 0,
    'step_max_local_id': 0,
    'gps': <List<Object?>>[],
    'steps': <List<Object?>>[],
  };

  @override
  void dispose() {}

  @override
  void reset() {}

  @override
  Future<void> createRemoteWorkoutShell({
    required String? sessionId,
    required DateTime? startedAt,
    required String activityType,
    required String mode,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LocationService implements LocationTrackingService {
  @override
  Stream<Position> get positionStream => Stream<Position>.multi((_) {});
  @override
  Future<void> startTracking(String activityType) async {}
  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  void stopTracking() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StepService implements StepTrackingService {
  @override
  bool get isCadenceAvailable => true;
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
  void stopTracking() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Start the real timeline, then advance the independent monotonic clock.
class _FixedStopwatch extends Fake implements Stopwatch {
  @override
  Duration elapsed = Duration.zero;
  bool _running = false;

  @override
  bool get isRunning => _running;

  @override
  void reset() {
    elapsed = Duration.zero;
  }

  @override
  int get elapsedMicroseconds => elapsed.inMicroseconds;

  @override
  int get elapsedMilliseconds => elapsed.inMilliseconds;

  @override
  void start() {
    _running = true;
  }

  @override
  void stop() {
    _running = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('unused Record provider can be disposed before the first workout', () {
    final container = ProviderContainer(
      overrides: [
        workoutRecordingCoordinatorProvider.overrideWithValue(
          _NoStorageCoordinator(),
        ),
      ],
    );
    final initial = container.read(workoutSessionProvider);
    expect(initial.status, RecordingState.idle);
    expect(container.dispose, returnsNormally);
  });

  test(
    'checkpoint failure does not poison the serialized terminal write',
    () async {
      final persistence = RecordingPersistence<Object>();
      final writes = <String>[];
      final errors = <Object>[];
      final checkpoint = persistence.checkpoint(() async {
        writes.add('checkpoint');
        throw StateError('disk failure');
      }, onError: (error, _) => errors.add(error));
      final value = persistence.freezeFinalization(Object.new);
      await persistence.saveFinal((session) async {
        expect(identical(session, value), isTrue);
        writes.add('final');
      });
      await checkpoint;
      expect(errors, hasLength(1));
      expect(writes, ['checkpoint', 'final']);
    },
  );

  test(
    'final save waits for pending checkpoint, seals queue, and freezes retry',
    () async {
      final persistence = RecordingPersistence<Object>();
      final blocked = Completer<void>();
      final writes = <String>[];
      final checkpoint = persistence.checkpoint(() async {
        writes.add('checkpoint-start');
        await blocked.future;
        writes.add('checkpoint-end');
      }, onError: (_, _) => fail('unexpected checkpoint error'));
      final frozen = persistence.freezeFinalization(Object.new);
      final firstWrite = persistence.saveFinal((session) async {
        expect(identical(session, frozen), isTrue);
        writes.add('final-attempt-1');
        throw StateError('disk full');
      });
      final rejected = expectLater(firstWrite, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      expect(writes, ['checkpoint-start']);
      await persistence.checkpoint(
        () async {
          writes.add('late-checkpoint');
        },
        onError: (_, _) {},
        force: true,
      );
      blocked.complete();
      await checkpoint;
      await rejected;
      expect(
        identical(persistence.freezeFinalization(Object.new), frozen),
        isTrue,
      );
      await persistence.saveFinal((session) async {
        expect(identical(session, frozen), isTrue);
        writes.add('final-attempt-2');
      });
      expect(writes, [
        'checkpoint-start',
        'checkpoint-end',
        'final-attempt-1',
        'final-attempt-2',
      ]);
    },
  );

  test(
    'real recorder pauses early, awaits checkpoint and retries same final session',
    () async {
      final repo = _RecordingRepository()
        ..checkpointBlocker = Completer<void>()
        ..rejectFinalSave = true;
      final acquisition = _QuietAcquisition();
      final steps = _StepService();
      addTearDown(steps.events.close);
      final controller = IodController(
        acquisitionService: acquisition,
        storage: IodExperimentStorage(),
        classifier: IodCompositeClassifier.liveMobile(),
      );
      final watch = _FixedStopwatch();
      final start = DateTime.utc(2026);
      var wall = start;
      var unitPreferenceReads = 0;
      final container = ProviderContainer(
        overrides: [
          workoutRecordingClockProvider.overrideWithValue((
            now: () => wall,
            stopwatch: () => watch,
          )),
          currentUserIdProvider.overrideWith((ref) => null),
          metricUnitsPreferenceProvider.overrideWith((ref) async {
            unitPreferenceReads++;
            return true;
          }),
          workoutRepositoryProvider.overrideWithValue(repo),
          workoutRecordingCoordinatorProvider.overrideWithValue(
            _NoStorageCoordinator(),
          ),
          iodControllerProvider.overrideWith((ref) => controller),
          iodAcquisitionServiceProvider.overrideWithValue(acquisition),
          locationTrackingServiceProvider.overrideWithValue(_LocationService()),
          stepTrackingServiceProvider.overrideWithValue(steps),
        ],
      );
      addTearDown(acquisition.dispose);
      addTearDown(container.dispose);
      final transitions = <RecordingState>[];
      final listener = container.listen(workoutSessionProvider, (_, next) {
        transitions.add(next.status);
      });
      addTearDown(listener.close);
      final notifier = container.read(workoutSessionProvider.notifier);
      notifier.setUserProfile(heightCm: 174, weightKg: 74, gender: 'male');
      notifier.startWorkout('Walking');
      await pumpEventQueue();
      final sessionId = container.read(workoutSessionProvider).sessionId!;
      for (var ms = 0; ms <= 4000; ms += 50) {
        final capture = start.add(Duration(milliseconds: ms));
        acquisition.events.add((
          kind: MotionSensorKind.acceleration,
          timestamp: capture,
          magnitude: 2 + math.sin(2 * math.pi * 1.8 * ms / 1000),
        ));
        acquisition.events.add((
          kind: MotionSensorKind.rotation,
          timestamp: capture,
          magnitude: 0,
        ));
      }
      watch.elapsed = const Duration(seconds: 4);
      wall = start.add(const Duration(seconds: 4));
      await pumpEventQueue();
      steps.events.add(
        WorkoutStepUpdate(
          totalSessionSteps: 10,
          activeSessionSteps: 10,
          deltaSteps: 10,
          currentCadenceSpm: 150,
          avgCadenceSpm: 150,
          timestamp: wall,
          capturedAt: wall,
          isPaused: false,
          source: StepSensorSource.iosCoreMotion,
          nativeDistanceStartedAt: start,
          nativeDistanceDeltaMeters: 8,
        ),
      );
      await pumpEventQueue();
      expect(container.read(workoutSessionProvider).stepCount, 10);
      expect(
        container.read(workoutSessionProvider).distanceMeters,
        greaterThan(0),
      );
      final pausing = notifier.pauseWorkout();
      await pumpEventQueue();
      expect(
        container.read(workoutSessionProvider).status,
        RecordingState.paused,
      );
      expect(repo.attempts, hasLength(1));
      expect(repo.attempts.first.durationSec, 4);
      expect(
        (jsonDecode(repo.attempts.first.routeMatchMetricsJson)
            as Map)['recording_checkpoint'],
        true,
      );

      final stopping = notifier.stopWorkout();
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(workoutSessionProvider).status,
        RecordingState.stopping,
      );
      expect(repo.attempts, hasLength(1));
      repo.checkpointBlocker!.complete();
      await pausing;
      await stopping;
      expect(
        container.read(workoutSessionProvider).status,
        RecordingState.error,
      );
      expect(transitions, isNot(contains(RecordingState.finished)));
      expect(repo.attempts, hasLength(2));
      final frozen = repo.attempts.last;
      expect(frozen.id, sessionId);
      expect(
        (jsonDecode(frozen.routeMatchMetricsJson)
            as Map)['recording_checkpoint'],
        isNull,
      );
      expect(repo.persisted[sessionId], same(repo.attempts.first));

      repo.rejectFinalSave = false;
      await notifier.stopWorkout();
      expect(
        container.read(workoutSessionProvider).status,
        RecordingState.finished,
      );
      expect(repo.attempts, hasLength(3));
      expect(repo.attempts.last, same(frozen));
      expect(repo.persisted[sessionId], same(frozen));
      expect(unitPreferenceReads, 0, reason: 'Live Activities are iOS-only');
      expect(
        container.read(workoutSessionProvider).durationSeconds,
        frozen.durationSec,
      );
    },
  );
}
