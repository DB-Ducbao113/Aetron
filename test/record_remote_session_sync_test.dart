import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_remote_session_sync.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends Fake implements WorkoutRepository {
  int remoteSaves = 0;
  int syncedLocalSaves = 0;
  int retryCalls = 0;
  bool failRemote = false;

  @override
  Future<void> saveSessionRemote(WorkoutSession session) async {
    remoteSaves++;
    if (failRemote) throw StateError('simulated remote failure');
  }

  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    if (isSynced) syncedLocalSaves++;
  }

  @override
  Future<void> syncPendingData() async {
    retryCalls++;
  }
}

class _Coordinator extends Fake implements WorkoutRecordingCoordinator {
  bool remoteReady = false;
  bool drained = true;
  int flushed = 0;
  int processingEnqueues = 0;
  int correctionEnqueues = 0;

  @override
  void markRemoteWorkoutShellReady() {
    remoteReady = true;
  }

  @override
  Future<bool> flushForFinalization(String sessionId) async {
    flushed++;
    return drained;
  }

  @override
  Future<void> enqueueProcessingForSession(WorkoutSession session) async {
    processingEnqueues++;
  }

  @override
  Future<void> enqueueRouteCorrectionForSession(WorkoutSession session) async {
    correctionEnqueues++;
  }
}

WorkoutSessionFinalization _finalization() {
  final now = DateTime.utc(2026, 12, 11);
  const sessionId = '33333333-3333-4333-8333-333333333333';
  final session = WorkoutSession(
    id: sessionId,
    userId: 'owner',
    activityType: 'walking',
    startedAt: now,
    endedAt: now,
    durationSec: 60,
    movingTimeSec: 0,
    distanceKm: 0,
    steps: 0,
    avgSpeedKmh: 0,
    caloriesKcal: 0,
    mode: 'outdoor',
    createdAt: now,
  );
  return WorkoutSessionFinalization(
    sessionId: sessionId,
    caloriesBurned: 0,
    avgSpeedKmh: 0,
    gpsAnalysis: const WorkoutGpsAnalysis(),
    session: session,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const sync = DefaultRecordRemoteSessionSync(isWeb: true);

  test('mobile sync uses only durable outbox after Record disposal', () async {
    final repo = _Repository();
    final coordinator = _Coordinator();
    var callbacks = 0;
    await const DefaultRecordRemoteSessionSync(isWeb: false).sync(
      finalization: _finalization(),
      resolvedUserId: 'owner',
      repository: repo,
      coordinator: coordinator,
      onSessionsChanged: () => callbacks++,
    );
    expect(repo.retryCalls, 1);
    expect(repo.remoteSaves, 0);
    expect(repo.syncedLocalSaves, 0);
    expect(coordinator.flushed, 0);
    expect(coordinator.processingEnqueues, 0);
    expect(callbacks, 1);
  });

  test(
    'anonymous owner never sends a remote write or enqueues raw data',
    () async {
      final repo = _Repository();
      final coordinator = _Coordinator();
      var callbacks = 0;
      await sync.sync(
        finalization: _finalization(),
        resolvedUserId: 'local_user',
        repository: repo,
        coordinator: coordinator,
        onSessionsChanged: () => callbacks++,
      );
      expect(repo.remoteSaves, 0);
      expect(repo.retryCalls, 0);
      expect(repo.syncedLocalSaves, 0);
      expect(coordinator.remoteReady, false);
      expect(callbacks, 0);
    },
  );

  test(
    'only complete raw/processing custody marks the local shell synced',
    () async {
      final repo = _Repository();
      final coordinator = _Coordinator();
      var callbacks = 0;
      await sync.sync(
        finalization: _finalization(),
        resolvedUserId: 'owner',
        repository: repo,
        coordinator: coordinator,
        onSessionsChanged: () => callbacks++,
      );
      expect(repo.remoteSaves, 1);
      expect(coordinator.remoteReady, true);
      expect(coordinator.flushed, 1);
      expect(coordinator.processingEnqueues, 1);
      expect(coordinator.correctionEnqueues, 1);
      expect(repo.syncedLocalSaves, 1);
      expect(repo.retryCalls, 0);
      expect(callbacks, 1);
    },
  );

  test('unfinished raw upload never marks the local shell synced', () async {
    final repo = _Repository();
    final coordinator = _Coordinator()..drained = false;
    var callbacks = 0;
    await sync.sync(
      finalization: _finalization(),
      resolvedUserId: 'owner',
      repository: repo,
      coordinator: coordinator,
      onSessionsChanged: () => callbacks++,
    );
    expect(repo.remoteSaves, 1);
    expect(coordinator.flushed, 1);
    expect(coordinator.processingEnqueues, 0);
    expect(coordinator.correctionEnqueues, 0);
    expect(repo.syncedLocalSaves, 0);
    expect(repo.retryCalls, 1);
  });

  test(
    'remote rejection triggers retry without claiming a synced shell',
    () async {
      final repo = _Repository()..failRemote = true;
      final coordinator = _Coordinator();
      await sync.sync(
        finalization: _finalization(),
        resolvedUserId: 'owner',
        repository: repo,
        coordinator: coordinator,
        onSessionsChanged: () {},
      );
      expect(repo.remoteSaves, 1);
      expect(coordinator.flushed, 0);
      expect(coordinator.remoteReady, false);
      expect(repo.syncedLocalSaves, 0);
      expect(repo.retryCalls, 1);
    },
  );
}
