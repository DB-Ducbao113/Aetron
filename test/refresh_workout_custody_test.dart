// The transport below is an in-memory Supabase test transport.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/profile/domain/repositories/user_profile_repository.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isar/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Session _session(String owner) => Session(
  accessToken: 'test-token-$owner',
  tokenType: 'bearer',
  user: User(
    id: owner,
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  ),
);

class _Auth extends Fake implements GoTrueClient {
  Session current = _session('a');
  final events = StreamController<AuthState>.broadcast(sync: true);
  @override
  Session get currentSession => current;
  @override
  User get currentUser => current.user;
  @override
  Stream<AuthState> get onAuthStateChange => events.stream;
  void switchTo(String id) {
    current = _session(id);
    events.add(AuthState(AuthChangeEvent.signedIn, current));
  }
}

class _Client extends SupabaseClient {
  _Client(http.Client transport)
    : super(
        'https://example.invalid',
        'key',
        httpClient: transport,
        accessToken: () async => null,
      );
  final fakeAuth = _Auth();
  @override
  GoTrueClient get auth => fakeAuth;
}

class _Store extends PendingWorkoutSyncStore {
  _Store() : super(DatabaseHelper.instance);
  final operations = <PendingWorkoutSyncOperation>[];
  @override
  Future<List<PendingWorkoutSyncOperation>> listForUser(String userId) async =>
      operations.where((item) => item.userId == userId).toList();
  @override
  Future<List<PendingWorkoutSyncOperation>> listDue(
    String userId, {
    DateTime? now,
  }) async => [];
}

class _Remote extends WorkoutRemoteDataSource {
  _Remote(super.client);
  List<WorkoutSession> rows = [];
  Completer<List<WorkoutSession>>? gate;
  Completer<void>? started;
  bool offline = false;
  @override
  Future<List<WorkoutSession>> getSessionsByUser(String userId) {
    if (started != null && !started!.isCompleted) started!.complete();
    if (offline) return Future.error(StateError('offline'));
    return gate?.future ?? Future.value(rows);
  }

  @override
  Future<void> saveSession(WorkoutSession session) async =>
      throw StateError('offline upload');
}

class _Profile extends Fake implements UserProfileRepository {
  int reads = 0;
  @override
  Future<ProfileReadResult> refreshProfile(OperationStamp stamp) async {
    reads++;
    return const ProfileReadResult(
      profile: null,
      fetch: FetchOutcome.empty,
      persistence: PersistOutcome.notApplicable,
    );
  }
}

WorkoutSession _workout(String id, String owner, {String metrics = '{}'}) =>
    WorkoutSession(
      id: id,
      userId: owner,
      activityType: 'walking',
      startedAt: DateTime.utc(2026),
      endedAt: DateTime.utc(2026, 1, 1, 0, 1),
      createdAt: DateTime.utc(2026),
      durationSec: 60,
      movingTimeSec: 60,
      distanceKm: 1,
      steps: 100,
      avgSpeedKmh: 3,
      caloriesKcal: 5,
      mode: 'outdoor',
      routeMatchMetricsJson: metrics,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  setUpAll(() async {
    temp = await Directory.systemTemp.createTemp('refresh-workout-custody-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => temp.path);
    final cache =
        Platform.environment['PUB_CACHE'] ??
        '${Platform.environment['HOME']}/.pub-cache';
    final library =
        '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
    await Isar.initializeIsarCore(
      libraries: {Abi.macosArm64: library, Abi.macosX64: library},
    );
    await LocalDB.init();
  });
  tearDownAll(() async {
    await Isar.getInstance()?.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await temp.delete(recursive: true);
  });

  test(
    'metadata admits only finalized local owned rows in the current lane',
    () async {
      final client = _Client(MockClient((_) async => http.Response('[]', 200)));
      addTearDown(client.dispose);
      addTearDown(client.fakeAuth.events.close);
      final sampler = LiveDataViewSampler(
        () => client.fakeAuth.currentSession,
        () => client.fakeAuth.currentUser.id,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final store = _Store();
      final repo = WorkoutRepositoryImpl(
        WorkoutRemoteDataSource(client),
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: store,
        dataViewSampler: sampler,
        ownerDomainLane: lane,
      );
      OperationStamp stamp() =>
          lane.beginRead(sampler.sample('a')!, RefreshDomain.workouts);
      Future<FieldMetadataResult> read(String id, OperationStamp op) =>
          repo.readEligibleFieldMetadata(
            stamp: op,
            featureOwner: 'a',
            workoutId: id,
          );
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(_workout('eligible', 'a'), isSynced: true),
      );
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(_workout('foreign', 'b')),
      );
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(
          _workout('checkpoint', 'a', metrics: '{"recording_checkpoint":true}'),
        ),
      );
      final eligible = await read('eligible', stamp());
      expect(eligible.state, FieldMetadataState.eligible);
      expect(eligible.value!.session.id, 'eligible');
      expect(eligible.value!.isSynced, isTrue);
      expect(
        (await read('foreign', stamp())).state,
        FieldMetadataState.unavailable,
      );
      expect(
        (await read('checkpoint', stamp())).state,
        FieldMetadataState.unavailable,
      );
      LocalDB.registerRecording('eligible');
      expect(
        (await read('eligible', stamp())).state,
        FieldMetadataState.unavailable,
      );
      LocalDB.unregisterRecording('eligible');
      store.operations.add(
        PendingWorkoutSyncOperation.deleteSession(
          userId: 'a',
          sessionId: 'eligible',
        ),
      );
      expect(
        (await read('eligible', stamp())).state,
        FieldMetadataState.unavailable,
      );
      store.operations.clear();
      final stale = stamp();
      client.fakeAuth.switchTo('b');
      sampler.onSdkEvent();
      client.fakeAuth.switchTo('a');
      sampler.onSdkEvent();
      expect(
        (await read('eligible', stale)).state,
        FieldMetadataState.invalidated,
      );
      final mutation = lane.beginMutation(
        sampler.sample('a')!,
        RefreshDomain.workouts,
      );
      lane.finishMutation(mutation, PersistOutcome.unknown);
      expect(
        (await read('eligible', stamp())).state,
        FieldMetadataState.unavailable,
      );
    },
  );

  test(
    'remote refresh keeps pending edits and tombstones and retains cache on error',
    () async {
      final client = _Client(MockClient((_) async => http.Response('[]', 200)));
      addTearDown(client.dispose);
      addTearDown(client.fakeAuth.events.close);
      final sampler = LiveDataViewSampler(
        () => client.fakeAuth.currentSession,
        () => client.fakeAuth.currentUser.id,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final store = _Store();
      final remote = _Remote(client)
        ..rows = [
          _workout('pending-edit', 'a').copyWith(distanceKm: 3),
          _workout('deleted-row', 'a'),
        ];
      final repo = WorkoutRepositoryImpl(
        remote,
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: store,
        dataViewSampler: sampler,
        ownerDomainLane: lane,
      );
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(_workout('pending-edit', 'a')),
      );
      store.operations.add(
        PendingWorkoutSyncOperation.deleteSession(
          userId: 'a',
          sessionId: 'deleted-row',
        ),
      );
      final first = await repo.refreshStamped(
        lane.beginRead(sampler.sample('a')!, RefreshDomain.workouts),
      );
      expect(first.result.fetch, FetchOutcome.success);
      expect(first.result.persistence, PersistOutcome.pending);
      expect(
        first.sessions!.singleWhere((s) => s.id == 'pending-edit').distanceKm,
        1,
      );
      expect(first.sessions!.where((s) => s.id == 'deleted-row'), isEmpty);
      expect(await LocalDB.getSessionById('deleted-row'), isNull);
      remote.offline = true;
      final failed = await repo.refreshStamped(
        lane.beginRead(sampler.sample('a')!, RefreshDomain.workouts),
      );
      expect(failed.result.fetch, FetchOutcome.error);
      expect(failed.sessions, isNull);
      expect((await LocalDB.getSessionById('pending-edit'))!.distanceKm, 1);
    },
  );

  test(
    'foreign and stale A to B to A remote snapshots cannot enter the cache',
    () async {
      final client = _Client(MockClient((_) async => http.Response('[]', 200)));
      addTearDown(client.dispose);
      addTearDown(client.fakeAuth.events.close);
      final sampler = LiveDataViewSampler(
        () => client.fakeAuth.currentSession,
        () => client.fakeAuth.currentUser.id,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final remote = _Remote(client)..rows = [_workout('foreign-cloud', 'b')];
      final repo = WorkoutRepositoryImpl(
        remote,
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: _Store(),
        dataViewSampler: sampler,
        ownerDomainLane: lane,
      );
      final foreign = await repo.refreshStamped(
        lane.beginRead(sampler.sample('a')!, RefreshDomain.workouts),
      );
      expect(foreign.result.fetch, FetchOutcome.error);
      expect(await LocalDB.getSessionById('foreign-cloud'), isNull);
      remote.gate = Completer<List<WorkoutSession>>();
      remote.started = Completer<void>();
      final old = repo.refreshStamped(
        lane.beginRead(sampler.sample('a')!, RefreshDomain.workouts),
      );
      await remote.started!.future;
      client.fakeAuth.switchTo('b');
      sampler.onSdkEvent();
      client.fakeAuth.switchTo('a');
      sampler.onSdkEvent();
      remote.gate!.complete([_workout('obsolete-cloud', 'a')]);
      final stale = await old;
      expect(stale.result.fetch, FetchOutcome.invalidated);
      expect(await LocalDB.getSessionById('obsolete-cloud'), isNull);
      remote.gate = Completer<List<WorkoutSession>>();
      remote.started = Completer<void>();
      final oldError = repo.refreshStamped(
        lane.beginRead(sampler.sample('a')!, RefreshDomain.workouts),
      );
      await remote.started!.future;
      client.fakeAuth.switchTo('b');
      sampler.onSdkEvent();
      client.fakeAuth.switchTo('a');
      sampler.onSdkEvent();
      remote.gate!.completeError(StateError('obsolete offline error'));
      expect((await oldError).result.fetch, FetchOutcome.invalidated);
    },
  );

  test(
    'active checkpoint persists while refresh holds the workout lane',
    () async {
      final client = _Client(MockClient((_) async => http.Response('[]', 200)));
      addTearDown(client.dispose);
      addTearDown(client.fakeAuth.events.close);
      final sampler = LiveDataViewSampler(
        () => client.fakeAuth.currentSession,
        () => client.fakeAuth.currentUser.id,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final remote = _Remote(client)
        ..gate = Completer<List<WorkoutSession>>()
        ..started = Completer<void>();
      final repo = WorkoutRepositoryImpl(
        remote,
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: _Store(),
        dataViewSampler: sampler,
        ownerDomainLane: lane,
      );
      final refreshing = repo.refreshStamped(
        lane.beginRead(sampler.sample('a')!, RefreshDomain.workouts),
      );
      await remote.started!.future.timeout(const Duration(seconds: 5));
      const id = 'recording-during-refresh';
      LocalDB.registerRecording(id);
      addTearDown(() => LocalDB.unregisterRecording(id));
      final checkpoint = _workout(
        id,
        'a',
        metrics: '{"recording_checkpoint":true}',
      );
      await repo
          .cacheSessionLocal(checkpoint)
          .timeout(const Duration(seconds: 5));
      expect(remote.gate!.isCompleted, isFalse);
      final local = await LocalDB.getSessionById(id);
      expect(local, isNotNull);
      expect(LocalDB.isRecordingCheckpoint(local!), isTrue);
      remote.gate!.complete([]);
      expect(
        (await refreshing).result.fetch,
        anyOf(FetchOutcome.empty, FetchOutcome.success),
      );
    },
  );

  test(
    'app provider runs real Profile, Goal and Workout handlers in one cycle',
    () async {
      final requests = <String>[];
      final client = _Client(
        MockClient((request) async {
          requests.add(request.url.path);
          return http.Response(
            request.url.path.contains('user_goals') ? 'null' : '[]',
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      addTearDown(client.fakeAuth.events.close);
      final sampler = LiveDataViewSampler(
        () => client.fakeAuth.currentSession,
        () => client.fakeAuth.currentUser.id,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final repo = WorkoutRepositoryImpl(
        WorkoutRemoteDataSource(client),
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: _Store(),
        dataViewSampler: sampler,
        ownerDomainLane: lane,
      );
      final profile = _Profile();
      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(client),
          refreshDataViewSamplerProvider.overrideWithValue(sampler),
          refreshOwnerDomainLaneProvider.overrideWithValue(lane),
          workoutRepositoryProvider.overrideWithValue(repo),
          userProfileRepositoryProvider.overrideWithValue(profile),
        ],
      );
      addTearDown(container.dispose);
      final result = await container
          .read(appRefreshCoordinatorProvider)
          .refresh('a');
      expect(
        result.domains.keys,
        containsAll([
          RefreshDomain.profile,
          RefreshDomain.goal,
          RefreshDomain.workouts,
        ]),
      );
      expect(profile.reads, 1);
      expect(requests.any((path) => path.contains('user_goals')), isTrue);
      expect(requests.any((path) => path.contains('workout_sessions')), isTrue);
    },
  );
}
