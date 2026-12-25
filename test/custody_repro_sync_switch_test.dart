// Independent Unit 1 QA-REPRO: C08, C09, C10 / SEC-D09 switch, refresh, tombstone, and sync idempotency.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/custody_repro_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('C08 / SEC-D09 A1 -> B -> A2 held GPS, step, profile, workout callbacks', () {
    Future<Map<String, Object>> runSwitchMatrix({required bool duringDelete}) async {
      final temp = await createCustodyTempDir('aetron-qa-c08-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);
      await writeLegacyOwnerMarker(temp, kSessionB, kOwnerB);
      await writeLegacyOwnerMarker(temp, kSessionA2, kOwnerA);

      final sessionA1 = syntheticSession(kOwnerA, accessToken: 'token-a1');
      final sessionB = syntheticSession(kOwnerB, accessToken: 'token-b');
      final sessionA2 = syntheticSession(kOwnerA, accessToken: 'token-a2');
      var activeOwner = kOwnerA;
      Session activeSession = sessionA1;

      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.url.path.contains('/storage/')) return jsonResponse(req, []);
          return jsonResponse(req, null);
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sampler = LiveDataViewSampler(
        () => activeSession,
        () => activeOwner,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle();
      final profileRepo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );
      final workoutRepo = WorkoutRepositoryImpl(
        WorkoutRemoteDataSource(client),
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: InMemoryPendingSyncStore(),
        dataViewSampler: sampler,
        ownerDomainLane: lane,
      );

      final a1Coordinator = makeCoordinator(currentUserId: () => activeOwner);
      final bCoordinator = makeCoordinator(currentUserId: () => activeOwner);
      final a2Coordinator = makeCoordinator(currentUserId: () => activeOwner);
      addTearDown(a1Coordinator.dispose);
      addTearDown(bCoordinator.dispose);
      addTearDown(a2Coordinator.dispose);

      // Hold A1 profile write & workout mutation stamps (separate from delete).
      final a1View = sampler.sample(kOwnerA)!;
      final a1ProfileStamp = lane.beginMutation(a1View, RefreshDomain.profile);
      final a1WorkoutStamp = lane.beginMutation(a1View, RefreshDomain.workouts);

      // Initial valid A1 baseline point.
      a1Coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc),
        workoutId: kSessionA,
      );
      await a1Coordinator.drainLocalWrites();

      if (duringDelete) {
        try {
          await profileRepo.deleteAccount(kOwnerA);
        } catch (_) {
          // Record observable outcomes below.
        }
      }

      // Switch A1 -> B.
      activeOwner = kOwnerB;
      activeSession = sessionB;
      client.fakeAuth.userId = kOwnerB;
      sampler.onSdkEvent();

      bCoordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 5))),
        workoutId: kSessionB,
      );
      await bCoordinator.drainLocalWrites();
      await profileRepo.cacheLocal(
        syntheticProfileModel(kOwnerB, weightKg: 65).toEntity(),
      );
      await workoutRepo.cacheSessionLocal(syntheticWorkout(kSessionB, kOwnerB));

      // Attempt stale A1 GPS & step writes while B is active.
      a1Coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 6))),
        workoutId: kSessionA,
      );
      a1Coordinator.bufferRawStepInterval(
        3,
        startedAt: kBaseUtc.add(const Duration(seconds: 5)),
        observationTime: kBaseUtc.add(const Duration(seconds: 7)),
        workoutId: kSessionA,
      );
      try {
        await a1Coordinator.drainLocalWrites();
      } on StateError {
        // Expected rejection.
      }

      final a1ProfileInB = await lane.admitWrite(
        a1ProfileStamp,
        () async => PersistOutcome.committed,
      );
      final a1WorkoutInB = await lane.admitWrite(
        a1WorkoutStamp,
        () async => PersistOutcome.committed,
      );

      // Switch B -> A2 (same owner ID, new segment & session).
      activeOwner = kOwnerA;
      activeSession = sessionA2;
      client.fakeAuth.userId = kOwnerA;
      sampler.onSdkEvent();

      a2Coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 10))),
        workoutId: kSessionA2,
      );
      await a2Coordinator.drainLocalWrites();
      await profileRepo.cacheLocal(
        syntheticProfileModel(kOwnerA, weightKg: 72).toEntity(),
      );
      await workoutRepo.cacheSessionLocal(syntheticWorkout(kSessionA2, kOwnerA));

      // Attempt stale A1 GPS, step, profile, workout callbacks during A2.
      a1Coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 11))),
        workoutId: kSessionA,
      );
      a1Coordinator.bufferRawStepInterval(
        4,
        startedAt: kBaseUtc.add(const Duration(seconds: 10)),
        observationTime: kBaseUtc.add(const Duration(seconds: 12)),
        workoutId: kSessionA,
      );
      try {
        await a1Coordinator.drainLocalWrites();
      } on StateError {
        // Expected rejection.
      }

      final a1ProfileInA2 = await lane.admitWrite(
        a1ProfileStamp,
        () async => PersistOutcome.committed,
      );
      final a1WorkoutInA2 = await lane.admitWrite(
        a1WorkoutStamp,
        () async => PersistOutcome.committed,
      );

      return {
        'a1GpsCount': (await LocalDB.getPointsForSession(kSessionA)).length,
        'a1StepCount':
            (await LocalDB.getUnsyncedStepIntervalsForSession(kSessionA)).length,
        'bGpsCount': (await LocalDB.getPointsForSession(kSessionB)).length,
        'bProfileWeight':
            (await profiles.dataSource.readDurableProfile(kOwnerB))?.weightKg ?? -1,
        'bWorkoutExists': await LocalDB.getSessionById(kSessionB) != null,
        'a2GpsCount': (await LocalDB.getPointsForSession(kSessionA2)).length,
        'a2ProfileWeight':
            (await profiles.dataSource.readDurableProfile(kOwnerA))?.weightKg ?? -1,
        'a2WorkoutExists': await LocalDB.getSessionById(kSessionA2) != null,
        'a1ProfileInB': a1ProfileInB,
        'a1WorkoutInB': a1WorkoutInB,
        'a1ProfileInA2': a1ProfileInA2,
        'a1WorkoutInA2': a1WorkoutInA2,
      };
    }

    test('C08a outside delete: profile/workout lane rejects A1 while B and A2 work', () async {
      final result = await runSwitchMatrix(duringDelete: false);
      expect(result['bGpsCount'], 1);
      expect(result['bProfileWeight'], 65.0);
      expect(result['bWorkoutExists'], isTrue);
      expect(result['a2GpsCount'], 1);
      expect(result['a2ProfileWeight'], 72.0);
      expect(result['a2WorkoutExists'], isTrue);
      expect(result['a1ProfileInB'], PersistOutcome.quarantined);
      expect(result['a1WorkoutInB'], PersistOutcome.quarantined);
      expect(result['a1ProfileInA2'], PersistOutcome.quarantined);
      expect(result['a1WorkoutInA2'], PersistOutcome.quarantined);
    });

    test('C08b outside delete: stale A1 raw GPS and steps rejected during B and A2', () async {
      final result = await runSwitchMatrix(duringDelete: false);
      final gps = result['a1GpsCount']! as int;
      final steps = result['a1StepCount']! as int;
      expect(
        gps == 1 && steps == 0,
        isTrue,
        reason: 'expected gps=1 steps=0, got gps=$gps steps=$steps',
      );
    });

    test('C08c inside delete: profile/workout lane rejects A1 while B and A2 work', () async {
      final result = await runSwitchMatrix(duringDelete: true);
      expect(result['bGpsCount'], 1);
      expect(result['bProfileWeight'], 65.0);
      expect(result['bWorkoutExists'], isTrue);
      expect(result['a2GpsCount'], 1);
      expect(result['a2ProfileWeight'], 72.0);
      expect(result['a2WorkoutExists'], isTrue);
      expect(result['a1ProfileInB'], PersistOutcome.quarantined);
      expect(result['a1WorkoutInB'], PersistOutcome.quarantined);
      expect(result['a1ProfileInA2'], PersistOutcome.quarantined);
      expect(result['a1WorkoutInA2'], PersistOutcome.quarantined);
    });

    test('C08d inside delete: deleted A1 raw GPS and steps do not resurrect during B and A2', () async {
      final result = await runSwitchMatrix(duringDelete: true);
      final gps = result['a1GpsCount']! as int;
      final steps = result['a1StepCount']! as int;
      expect(
        gps == 0 && steps == 0,
        isTrue,
        reason: 'expected gps=0 steps=0, got gps=$gps steps=$steps',
      );
    });
  });

  group('C09 / SEC-D09 refresh vs remote deletion, delayed hydration vs tombstone, B unaffected', () {
    Future<Map<String, Object?>> runDeleteRefreshRace({
      required bool releaseBeforeRemoteCompletes,
      required bool timeoutRemote,
    }) async {
      final temp = await createCustodyTempDir('aetron-qa-c09-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);

      final rpcEntered = Completer<void>();
      final releaseRpc = Completer<void>();
      final sessionA = syntheticSession(kOwnerA, accessToken: 'token-a');
      final sessionB = syntheticSession(kOwnerB, accessToken: 'token-b');
      var activeOwner = kOwnerA;
      Session activeSession = sessionA;

      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.url.path.contains('/storage/')) return jsonResponse(req, []);
          if (req.url.path.endsWith('/rpc/delete_user_account')) {
            rpcEntered.complete();
            await releaseRpc.future;
            if (timeoutRemote) {
              throw TimeoutException('synthetic RPC timeout');
            }
            return jsonResponse(req, null);
          }
          if (req.url.path.contains('/rest/v1/user_profiles')) {
            return jsonResponse(req, {
              'id': activeOwner,
              'user_id': activeOwner,
              'weight_kg': 68,
              'height_cm': 170,
              'gender': 'female',
              'created_at': kBaseUtc.toIso8601String(),
              'updated_at': kBaseUtc.toIso8601String(),
            });
          }
          return workoutRowsResponse(req, [syntheticWorkout(kSessionB, kOwnerB)]);
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sampler = LiveDataViewSampler(
        () => activeSession,
        () => activeOwner,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle();
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      final oldProfileRead = lane.beginRead(
        sampler.sample(kOwnerA)!,
        RefreshDomain.profile,
      );
      final oldWorkoutRead = lane.beginRead(
        sampler.sample(kOwnerA)!,
        RefreshDomain.workouts,
      );

      final deletion = repo.deleteAccount(kOwnerA);
      await rpcEntered.future;

      late PersistOutcome profileOutcome;
      late PersistOutcome workoutOutcome;
      var profileCommitted = false;
      var workoutCommitted = false;

      if (releaseBeforeRemoteCompletes) {
        profileOutcome = await lane.admitWrite(oldProfileRead, () async {
          profileCommitted = true;
          return PersistOutcome.committed;
        });
        workoutOutcome = await lane.admitWrite(oldWorkoutRead, () async {
          workoutCommitted = true;
          return PersistOutcome.committed;
        });
        releaseRpc.complete();
      } else {
        releaseRpc.complete();
      }

      if (timeoutRemote) {
        await expectLater(deletion, throwsA(isA<TimeoutException>()));
      } else {
        await deletion;
      }

      if (!releaseBeforeRemoteCompletes) {
        profileOutcome = await lane.admitWrite(oldProfileRead, () async {
          profileCommitted = true;
          return PersistOutcome.committed;
        });
        workoutOutcome = await lane.admitWrite(oldWorkoutRead, () async {
          workoutCommitted = true;
          return PersistOutcome.committed;
        });
      }

      // Owner B refresh still succeeds.
      activeOwner = kOwnerB;
      activeSession = sessionB;
      client.fakeAuth.userId = kOwnerB;
      sampler.onSdkEvent();
      final bRead = lane.beginRead(
        sampler.sample(kOwnerB)!,
        RefreshDomain.profile,
      );
      final bResult = await repo.refreshProfile(bRead);

      return {
        'profileCommitted': profileCommitted,
        'profileOutcome': profileOutcome,
        'workoutCommitted': workoutCommitted,
        'workoutOutcome': workoutOutcome,
        'bFetch': bResult.fetch,
        'bOwner': bResult.profile?.userId,
      };
    }

    test('C09a profile+workout refresh released before remote delete finishes; B refreshes', () async {
      final result = await runDeleteRefreshRace(
        releaseBeforeRemoteCompletes: true,
        timeoutRemote: false,
      );
      expect(result['profileCommitted'], isFalse);
      expect(result['profileOutcome'], PersistOutcome.quarantined);
      expect(result['bFetch'], FetchOutcome.success);
      expect(result['bOwner'], kOwnerB);
      expect(
        result['workoutCommitted'],
        isFalse,
        reason: 'Workout refresh read must be fenced during profile deletion',
      );
      expect(result['workoutOutcome'], PersistOutcome.quarantined);
    });

    test('C09b profile+workout refresh released after remote delete timeout; B refreshes', () async {
      final result = await runDeleteRefreshRace(
        releaseBeforeRemoteCompletes: false,
        timeoutRemote: true,
      );
      expect(result['profileCommitted'], isFalse);
      expect(result['profileOutcome'], PersistOutcome.quarantined);
      expect(result['bFetch'], FetchOutcome.success);
      expect(result['bOwner'], kOwnerB);
      expect(
        result['workoutCommitted'],
        isFalse,
        reason: 'Workout refresh read must be fenced after A deletion timeout',
      );
      expect(result['workoutOutcome'], PersistOutcome.quarantined);
    });

    test('C09c delayed cloud hydration cannot resurrect session with pending delete tombstone', () async {
      final temp = await createCustodyTempDir('aetron-qa-c09c-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);

      final client = FakeSupabaseClient(
        MockClient((req) async => jsonResponse(req, [])),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);
      final pending = InMemoryPendingSyncStore();
      await pending.enqueueDeleteSession(userId: kOwnerA, sessionId: kSessionA);
      final repo = WorkoutRepositoryImpl(
        WorkoutRemoteDataSource(client),
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: pending,
      );

      await repo.replaceLocalCache(kOwnerA, [
        syntheticWorkout(kSessionA, kOwnerA),
        syntheticWorkout(kSessionA2, kOwnerA),
      ]);
      expect(await LocalDB.getSessionById(kSessionA), isNull);
      expect(await LocalDB.getSessionById(kSessionA2), isNotNull);
      final visible = await repo.getSessionsLocal(kOwnerA);
      expect(visible.map((s) => s.id), [kSessionA2]);

      client.fakeAuth.userId = kOwnerB;
      await repo.replaceLocalCache(kOwnerB, [syntheticWorkout(kSessionB, kOwnerB)]);
      expect((await repo.getSessionsLocal(kOwnerB)).map((s) => s.id), [kSessionB]);
    });

    test('C09d delayed cloud hydration cannot resurrect workouts under pending deleteAll tombstone', () async {
      final temp = await createCustodyTempDir('aetron-qa-c09d-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);

      final client = FakeSupabaseClient(
        MockClient((req) async => jsonResponse(req, [])),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);
      final pending = InMemoryPendingSyncStore();
      await pending.enqueueDeleteAll(kOwnerA);
      final repo = WorkoutRepositoryImpl(
        WorkoutRemoteDataSource(client),
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: pending,
      );

      await repo.replaceLocalCache(kOwnerA, [syntheticWorkout(kSessionA, kOwnerA)]);
      expect(await LocalDB.getSessionById(kSessionA), isNull);
      expect(await repo.getSessionsLocal(kOwnerA), isEmpty);

      client.fakeAuth.userId = kOwnerB;
      await repo.replaceLocalCache(kOwnerB, [syntheticWorkout(kSessionB, kOwnerB)]);
      expect((await repo.getSessionsLocal(kOwnerB)).map((s) => s.id), [kSessionB]);
    });
  });

  group('C10 / SEC-D09 pending A/B timeout/retry, tombstone vs hydration, DTO & request counts', () {
    test('C10a delete timeout keeps same key, retries cleanly, preserves B queue, exact request counts', () async {
      final temp = await createCustodyTempDir('aetron-qa-c10a-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);

      var deleteAttempts = 0;
      var failFirst = true;
      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.method == 'DELETE' &&
              req.url.path.contains('/rest/v1/workout_sessions')) {
            deleteAttempts++;
            if (failFirst) {
              failFirst = false;
              throw TimeoutException('synthetic delete timeout');
            }
            return jsonResponse(req, []);
          }
          return jsonResponse(req, []);
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final pending = InMemoryPendingSyncStore();
      await pending.enqueueDeleteSession(userId: kOwnerA, sessionId: kSessionA);
      await pending.enqueueDeleteSession(userId: kOwnerB, sessionId: kSessionB);
      final keyABefore = pending.operations
          .singleWhere((op) => op.userId == kOwnerA)
          .key;
      final keyBBefore = pending.operations
          .singleWhere((op) => op.userId == kOwnerB)
          .key;

      final repo = WorkoutRepositoryImpl(
        WorkoutRemoteDataSource(client),
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: pending,
      );

      await repo.syncPendingData();
      expect(deleteAttempts, 1);
      expect(pending.failedKeys, [keyABefore]);
      await pending.enqueueDeleteSession(userId: kOwnerA, sessionId: kSessionA);
      expect(
        pending.operations.where((op) => op.userId == kOwnerA),
        hasLength(1),
      );
      expect(
        pending.operations.singleWhere((op) => op.userId == kOwnerA).key,
        keyABefore,
      );
      expect(
        pending.operations.singleWhere((op) => op.userId == kOwnerB).key,
        keyBBefore,
      );

      await repo.syncPendingData();
      expect(deleteAttempts, 2);
      expect(pending.operations.where((op) => op.userId == kOwnerA), isEmpty);
      expect(pending.completedKeys, [keyABefore]);
      expect(
        pending.operations.singleWhere((op) => op.userId == kOwnerB).key,
        keyBBefore,
      );
    });

    test('C10b tombstone blocks upload of deleted A workout while non-tombstoned A2 still uploads', () async {
      final temp = await createCustodyTempDir('aetron-qa-c10b-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);

      await LocalDB.saveSession(
        LocalWorkout.fromEntity(
          syntheticWorkout(kSessionA, kOwnerA),
          isSynced: false,
        ),
      );
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(
          syntheticWorkout(kSessionA2, kOwnerA),
          isSynced: false,
        ),
      );

      final uploadedIds = <String>[];
      final deleteIds = <String>[];
      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.method == 'DELETE' &&
              req.url.path.contains('/rest/v1/workout_sessions')) {
            deleteIds.add(req.url.queryParameters['id'] ?? '');
            return jsonResponse(req, []);
          }
          if (req.method == 'POST' &&
              req.url.path.contains('/rest/v1/workout_sessions')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            uploadedIds.add(body['id'] as String);
            return jsonResponse(req, body, 201);
          }
          if (req.method == 'POST' &&
              req.url.path.contains('/rest/v1/workout_processing_jobs')) {
            return jsonResponse(req, {'id': 'synthetic-job-1'}, 201);
          }
          if (req.method == 'POST' &&
              req.url.path.contains('/rest/v1/workout_processing_events')) {
            return jsonResponse(req, {'id': 'synthetic-evt-1'}, 201);
          }
          if (req.url.path.contains('/rpc/')) {
            return jsonResponse(req, <String, dynamic>{});
          }
          return jsonResponse(req, []);
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final pending = InMemoryPendingSyncStore();
      await pending.enqueueDeleteSession(userId: kOwnerA, sessionId: kSessionA);
      final repo = WorkoutRepositoryImpl(
        WorkoutRemoteDataSource(client),
        RawTrackingRemoteDataSource(client),
        WorkoutProcessingRemoteDataSource(client),
        client,
        pendingSyncStore: pending,
      );

      await repo.syncPendingData();
      expect(deleteIds, ['eq.$kSessionA']);
      expect(uploadedIds, [kSessionA2]);
      expect(await LocalDB.getSessionById(kSessionA), isNull);
      expect((await LocalDB.getSessionById(kSessionA2))?.isSynced, isTrue);
    });

    test('C10c buildResearchResult DTO stays stable across switch and excludes custody metadata', () {
      final workout = syntheticWorkout(
        kSessionA,
        kOwnerA,
        routeMatchMetricsJson: jsonEncode({
          'scientific_result_version': 1,
          'source': 'synthetic',
        }),
      );
      final first = WorkoutRemoteDataSource.buildResearchResult(workout)!;
      final retry = WorkoutRemoteDataSource.buildResearchResult(workout)!;
      expect(first, equals(retry));
      expect(first.containsKey('raw_session_owners'), isFalse);
      expect(first.containsKey('local_calorie_proofs_v1'), isFalse);
      expect(first['session_id'], kSessionA);
      expect(first['version'], 1);
    });
  });
}
