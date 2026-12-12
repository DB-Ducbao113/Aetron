import 'dart:async';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_store.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeRepository extends Fake implements WorkoutRepository {
  final List<String> events;
  bool fail = true;
  FakeRepository(this.events);
  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    events.add('save:${session.id}:$isSynced');
    if (fail) throw StateError('disk failure');
  }
}

class FakeCoordinator extends Fake implements WorkoutRecordingCoordinator {
  FakeCoordinator(this.events);
  final List<String> events;
  @override
  Future<void> drainLocalWrites() async {
    events.add('drain');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'final store waits for checkpoint, retains registration on failure and retries same session',
    () async {
      final events = <String>[];
      final repo = FakeRepository(events);
      final coordinator = FakeCoordinator(events);
      final storeProvider = Provider<RecordSessionStore>(
        (ref) => RiverpodRecordSessionStore(ref, coordinator),
      );
      final container = ProviderContainer(
        overrides: [
          workoutRepositoryProvider.overrideWith((ref) => repo),
          currentUserIdProvider.overrideWith((ref) => 'owner'),
        ],
      );
      addTearDown(container.dispose);
      final store = container.read(storeProvider);
      final at = DateTime.utc(2026, 12, 11);
      final session = WorkoutSession(
        id: 'synthetic',
        userId: 'owner',
        activityType: 'walking',
        startedAt: at,
        endedAt: at,
        durationSec: 1,
        distanceKm: 0,
        steps: 0,
        avgSpeedKmh: 0,
        caloriesKcal: 0,
        mode: 'outdoor',
        createdAt: at,
      );
      final finalization = WorkoutSessionFinalization(
        sessionId: session.id,
        caloriesBurned: 0,
        avgSpeedKmh: 0,
        gpsAnalysis: const WorkoutGpsAnalysis(),
        session: session,
      );
      final queue = RecordingPersistence<WorkoutSessionFinalization>();
      final blocked = Completer<void>();
      final checkpoint = queue.checkpoint(() async {
        events.add('checkpoint-start');
        await blocked.future;
        events.add('checkpoint-end');
      }, onError: (_, _) => fail('checkpoint failed'));
      queue.freezeFinalization(() => finalization);
      store.registerRecording(session.id);
      addTearDown(() => LocalDB.unregisterRecording(session.id));
      final failed = expectLater(
        store.saveFinalLocally(finalization, queue),
        throwsStateError,
      );
      await Future<void>.delayed(Duration.zero);
      expect(events, ['drain', 'checkpoint-start']);
      expect(LocalDB.isRecordingActive(session.id), isTrue);
      blocked.complete();
      await checkpoint;
      await failed;
      expect(LocalDB.isRecordingActive(session.id), isTrue);
      repo.fail = false;
      await store.saveFinalLocally(finalization, queue);
      expect(LocalDB.isRecordingActive(session.id), isFalse);
      expect(events, [
        'drain',
        'checkpoint-start',
        'checkpoint-end',
        'save:synthetic:false',
        'drain',
        'save:synthetic:false',
      ]);
    },
  );
}
