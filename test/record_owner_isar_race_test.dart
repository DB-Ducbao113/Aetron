import 'dart:async';
import 'dart:io';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_store.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_lifecycle.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'helpers/native_isar_library.dart';

class FakeAuth extends Fake implements GoTrueClient {
  String? owner = 'A';
  @override
  User? get currentUser => owner == null
      ? null
      : User(
          id: owner!,
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: '2026-01-01T00:00:00Z',
        );
}

class FakeClient extends SupabaseClient {
  FakeClient()
    : super(
        'https://example.invalid',
        'synthetic-key',
        accessToken: () async => null,
      );
  final fakeAuth = FakeAuth();
  @override
  GoTrueClient get auth => fakeAuth;
}

class EmptyPending extends Fake implements PendingWorkoutSyncStore {
  @override
  Future<List<PendingWorkoutSyncOperation>> listForUser(String userId) async =>
      [];
}

class LocalOnlyCoordinator extends Fake implements WorkoutRecordingCoordinator {
  @override
  Future<void> drainLocalWrites() async {}
}

class AfterCommitBarrier extends Fake implements WorkoutRepository {
  AfterCommitBarrier(this.real);
  final WorkoutRepository real;
  final committed = Completer<void>();
  final release = Completer<void>();
  bool block = true;
  int writes = 0;
  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    writes++;
    await real.cacheSessionLocal(session, isSynced: isSynced);
    if (block) {
      if (!committed.isCompleted) committed.complete();
      await release.future;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'actual Isar A row survives account switch after commit and A retry',
    () async {
      final dir = await Directory.systemTemp.createTemp('aetron-owner-isar-');
      const path = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(path, (_) async => dir.path);
      await initializeBundledIsar();
      await LocalDB.init();
      expect(Isar.getInstance()!.directory, dir.path);
      final client = FakeClient();
      final real = WorkoutRepositoryImpl(
        WorkoutRemoteDataSource(client),
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: EmptyPending(),
      );
      final repo = AfterCommitBarrier(real);
      final owner = StateProvider<String?>((ref) => 'A');
      final provider = Provider<RecordSessionStore>(
        (ref) => RiverpodRecordSessionStore(ref, LocalOnlyCoordinator()),
      );
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => ref.watch(owner)),
          workoutRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(() async {
        container.dispose();
        client.dispose();
        await Isar.getInstance()?.close();
        messenger.setMockMethodCallHandler(path, null);
        await dir.delete(recursive: true);
      });
      final store = container.read(provider);
      final at = DateTime.utc(2026, 12, 11);
      final session = WorkoutSession(
        id: 'isar-owner-race',
        userId: 'A',
        activityType: 'walking',
        startedAt: at,
        endedAt: at,
        durationSec: 1,
        distanceKm: 0,
        steps: 0,
        avgSpeedKmh: 0,
        caloriesKcal: 0,
        mode: 'indoor',
        createdAt: at,
      );
      final frozen = WorkoutSessionFinalization(
        sessionId: session.id,
        caloriesBurned: 0,
        avgSpeedKmh: 0,
        gpsAnalysis: const WorkoutGpsAnalysis(),
        session: session,
      );
      final queue = RecordingPersistence<WorkoutSessionFinalization>()
        ..freezeFinalization(() => frozen);
      store.registerRecording(session.id);
      addTearDown(() => LocalDB.unregisterRecording(session.id));
      final failed = expectLater(
        store.saveFinalLocally(frozen, queue),
        throwsStateError,
      );
      await repo.committed.future;
      client.fakeAuth.owner = 'B';
      container.read(owner.notifier).state = 'B';
      repo.release.complete();
      await failed;
      final saved = await LocalDB.getSessionById(session.id);
      expect(saved, isNotNull);
      expect(saved!.userId, 'A');
      expect(saved.isSynced, isFalse);
      expect(LocalDB.isRecordingActive(session.id), isTrue);
      client.fakeAuth.owner = 'A';
      container.read(owner.notifier).state = 'A';
      repo.block = false;
      await store.saveFinalLocally(frozen, queue);
      expect(repo.writes, 2);
      expect((await LocalDB.getSessionById(session.id))!.userId, 'A');
      expect(LocalDB.isRecordingActive(session.id), isFalse);
    },
    skip: !supportsBundledIsar,
  );
}
