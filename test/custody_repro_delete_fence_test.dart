// Independent Unit 1 QA-REPRO: C06/SEC-D07 3-way delete failure & C07/SEC-D08 local cleanup failure.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';

import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isar/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show StorageException;

import 'support/custody_repro_harness.dart';

Future<void> _probeRestartRawWriteBlocked(Directory temp) async {
  await openIsolatedLocalDb(temp);
  final coordinator = makeCoordinator(currentUserId: () => kOwnerA);
  try {
    coordinator.bufferRawGpsPoint(
      syntheticPosition(kBaseUtc.add(const Duration(minutes: 5))),
      workoutId: kSessionA,
    );
    await coordinator.drainLocalWrites();
  } finally {
    coordinator.dispose();
    await Isar.getInstance()?.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('c07-restart-probe-helper', () async {
    final dir = Platform.environment['CUSTODY_REPRO_C07_DIR'];
    if (dir != null) await _probeRestartRawWriteBlocked(Directory(dir));
  });

  group('C06 / SEC-D07 3-way delete failure classification and avatar race', () {
    test('C06a definite pre-avatar owner/session mismatch performs zero I/O and leaves lane usable', () async {
      final temp = await createCustodyTempDir('aetron-qa-c06a-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(syntheticWorkout(kSessionA, kOwnerA)),
      );
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);
      await LocalDB.saveRawGpsPoint(syntheticGpsPoint(kSessionA, kBaseUtc));

      final requests = <String>[];
      final client = FakeSupabaseClient(
        MockClient((req) async {
          requests.add('${req.method} ${req.url.path}');
          return jsonResponse(req, null);
        }),
        initialUserId: kOwnerB, // Transport auth already B before deleteAccount(A).
      );
      addTearDown(client.dispose);

      // Sampler still exposes view for A to reach deleteAllUserData pre-check.
      final sessionA = syntheticSession(kOwnerA);
      final sampler = LiveDataViewSampler(
        () => sessionA,
        () => kOwnerA,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle();
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerB));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      await expectLater(repo.deleteAccount(kOwnerA), throwsStateError);
      expect(requests, isEmpty);
      expect(client.fakeAuth.signOuts, 0);
      expect(await profiles.dataSource.readDurableProfile(kOwnerA), isNotNull);
      expect(await profiles.dataSource.readDurableProfile(kOwnerB), isNotNull);
      expect(await LocalDB.getSessionById(kSessionA), isNotNull);
      expect(await LocalDB.getPointsForSession(kSessionA), hasLength(1));
      // Definite zero-side-effect failure must not permanently quarantine A.
      expect(lane.isQuarantined(kOwnerA, RefreshDomain.profile), isFalse);
    });

    test('C06b account switch during held avatar never issues RPC against B and quarantines A', () async {
      final temp = await createCustodyTempDir('aetron-qa-c06b-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      final avatarEntered = Completer<void>();
      final releaseAvatar = Completer<void>();
      final rpcCalls = <String>[];
      late FakeSupabaseClient client;
      client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.url.path.contains('/storage/v1/object/list/')) {
            avatarEntered.complete();
            await releaseAvatar.future;
            return jsonResponse(req, []);
          }
          if (req.url.path.contains('/rpc/delete_user_account')) {
            rpcCalls.add('user=${client.fakeAuth.userId}');
          }
          return jsonResponse(req, null);
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sessionA = syntheticSession(kOwnerA);
      final sampler = LiveDataViewSampler(
        () => sessionA,
        () => kOwnerA,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle();
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      final deletion = repo.deleteAccount(kOwnerA);
      final expectingThrow = expectLater(deletion, throwsStateError);
      await avatarEntered.future;
      client.fakeAuth.userId = kOwnerB;
      releaseAvatar.complete();
      await expectingThrow;

      // Control: target A must NEVER invoke RPC against now-active B.
      expect(rpcCalls, isEmpty);
      expect(client.fakeAuth.signOuts, 0);
      // SEC-D07: post-avatar-before-RPC failure is NOT definite zero-side-effect.
      expect(lane.isQuarantined(kOwnerA, RefreshDomain.profile), isTrue);
    });

    test('C06c strict avatar 500 propagation stops before RPC and retains fence/quarantine for A', () async {
      final temp = await createCustodyTempDir('aetron-qa-c06c-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      final avatarCalls = <String>[];
      final rpcCalls = <String>[];
      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.url.path.contains('/storage/')) {
            avatarCalls.add('${req.method} ${req.url.path}');
            return jsonResponse(req, {'error': 'storage failed'}, 500);
          }
          if (req.url.path.endsWith('/rpc/delete_user_account')) {
            rpcCalls.add('${req.method} ${req.url.path}');
            throw http.ClientException('synthetic network drop');
          }
          return jsonResponse(req, null);
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sessionA = syntheticSession(kOwnerA);
      final sampler = LiveDataViewSampler(
        () => sessionA,
        () => kOwnerA,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle();
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      await expectLater(
        repo.deleteAccount(kOwnerA),
        throwsA(isA<StorageException>()),
      );
      // deleteAvatarObject propagates HTTP 500 strictly instead of swallowing it,
      // stopping before RPC while keeping owner quarantine/fence enforced.
      expect(avatarCalls, isNotEmpty);
      expect(rpcCalls, isEmpty);
      expect(client.fakeAuth.signOuts, 0);
      expect(lane.isQuarantined(kOwnerA, RefreshDomain.profile), isTrue);
    });

    test('C06d post-RPC timeout keeps profile lane quarantined and preserves B', () async {
      final temp = await createCustodyTempDir('aetron-qa-c06d-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(syntheticWorkout(kSessionB, kOwnerB)),
      );
      final bMarker = await writeLegacyOwnerMarker(temp, kSessionB, kOwnerB);
      final bBefore = await bMarker.readAsBytes();

      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.url.path.contains('/storage/')) {
            return jsonResponse(req, []);
          }
          throw TimeoutException('synthetic RPC timeout');
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sessionA = syntheticSession(kOwnerA);
      final sampler = LiveDataViewSampler(
        () => sessionA,
        () => kOwnerA,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle();
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerB));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      await expectLater(
        repo.deleteAccount(kOwnerA),
        throwsA(isA<TimeoutException>()),
      );
      expect(client.fakeAuth.signOuts, 0);
      expect(await profiles.dataSource.readDurableProfile(kOwnerA), isNotNull);
      expect(await profiles.dataSource.readDurableProfile(kOwnerB), isNotNull);
      expect(await LocalDB.getSessionById(kSessionB), isNotNull);
      expect(await bMarker.readAsBytes(), bBefore);
      expect(
        lane.isQuarantined(kOwnerA, RefreshDomain.profile),
        isTrue,
        reason: 'profile lane must stay quarantined on post-RPC timeout',
      );
    });

    test('C06e post-RPC timeout blocks subsequent delayed A raw GPS writes and preserves B', () async {
      final temp = await createCustodyTempDir('aetron-qa-c06e-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(syntheticWorkout(kSessionB, kOwnerB)),
      );
      final bMarker = await writeLegacyOwnerMarker(temp, kSessionB, kOwnerB);
      final bBefore = await bMarker.readAsBytes();

      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.url.path.contains('/storage/')) {
            return jsonResponse(req, []);
          }
          throw TimeoutException('synthetic RPC timeout');
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sessionA = syntheticSession(kOwnerA);
      final sampler = LiveDataViewSampler(
        () => sessionA,
        () => kOwnerA,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle();
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerB));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      final coordinator = makeCoordinator(currentUserId: () => kOwnerA);
      addTearDown(coordinator.dispose);
      coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc),
        workoutId: kSessionA,
      );
      await coordinator.drainLocalWrites();

      await expectLater(
        repo.deleteAccount(kOwnerA),
        throwsA(isA<TimeoutException>()),
      );
      expect(client.fakeAuth.signOuts, 0);
      expect(await bMarker.readAsBytes(), bBefore);

      coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 1))),
        workoutId: kSessionA,
      );
      try {
        await coordinator.drainLocalWrites();
      } on StateError {
        // Expected owner-wide fence rejection.
      }
      final aGps = await LocalDB.getPointsForSession(kSessionA);
      expect(aGps, hasLength(1), reason: 'post-RPC timeout must fence raw A');
    });
  });

  group('C07 / SEC-D08 local cleanup failure surfaces error, keeps fence and receipt', () {
    test('C07a false clearAllForUser surfaces error, avoids sign-out, preserves B', () async {
      // Force LocalDB.clearAllForUser to return false via unavailable path provider.
      final temp = await createCustodyTempDir('aetron-qa-c07a-');
      addTearDown(() => closeAndCleanTemp(temp));
      await Isar.getInstance()?.close();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            kPathProviderChannel,
            (_) async => throw StateError('synthetic storage unavailable'),
          );
      expect(await LocalDB.clearAllForUser(kOwnerA), isFalse);

      final client = FakeSupabaseClient(
        MockClient((req) async => jsonResponse(req, req.url.path.contains('/storage/') ? [] : null)),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sessionA = syntheticSession(kOwnerA);
      final sampler = LiveDataViewSampler(
        () => sessionA,
        () => kOwnerA,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle();
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerB));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      await expectLater(repo.deleteAccount(kOwnerA), throwsA(anything));
      expect(client.fakeAuth.signOuts, 0);
      expect(await profiles.dataSource.readDurableProfile(kOwnerB), isNotNull);
    });

    test('C07b local profile delete failure surfaces error, avoids sign-out, fences raw A', () async {
      final temp = await createCustodyTempDir('aetron-qa-c07b-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      final client = FakeSupabaseClient(
        MockClient((req) async => jsonResponse(req, req.url.path.contains('/storage/') ? [] : null)),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sessionA = syntheticSession(kOwnerA);
      final sampler = LiveDataViewSampler(
        () => sessionA,
        () => kOwnerA,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle()..db.failDelete = true;
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerB));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      final coordinator = makeCoordinator(currentUserId: () => kOwnerA);
      addTearDown(coordinator.dispose);

      await expectLater(
        repo.deleteAccount(kOwnerA),
        throwsA(isA<ProfileCustodyException>()),
      );
      expect(client.fakeAuth.signOuts, 0);
      expect(lane.isQuarantined(kOwnerA, RefreshDomain.profile), isTrue);
      expect(await profiles.dataSource.readDurableProfile(kOwnerB), isNotNull);

      coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc),
        workoutId: kSessionA,
      );
      try {
        await coordinator.drainLocalWrites();
      } on StateError {
        // Expected owner-wide fence rejection.
      }
      expect(await LocalDB.getPointsForSession(kSessionA), isEmpty);
    });

    test('C07c restart after failed local cleanup keeps durable fence blocking A raw writes', () async {
      final temp = await createCustodyTempDir('aetron-qa-c07c-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      final client = FakeSupabaseClient(
        MockClient((req) async => jsonResponse(req, req.url.path.contains('/storage/') ? [] : null)),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sessionA = syntheticSession(kOwnerA);
      final sampler = LiveDataViewSampler(
        () => sessionA,
        () => kOwnerA,
      );
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle()..db.failDelete = true;
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      try {
        await repo.deleteAccount(kOwnerA);
      } catch (_) {
        // Expected failure before restart.
      }
      await Isar.getInstance()?.close();

      // Cold subprocess opens same temp dir and attempts a new A raw write.
      final probe = await Process.run(
        'flutter',
        [
          'test',
          '--no-pub',
          '--concurrency=1',
          'test/custody_repro_delete_fence_test.dart',
          '--plain-name',
          'c07-restart-probe-helper',
        ],
        environment: {...Platform.environment, 'CUSTODY_REPRO_C07_DIR': temp.path},
      );
      await openIsolatedLocalDb(temp);
      final resurrected = await LocalDB.getPointsForSession(kSessionA);
      expect(
        resurrected,
        isEmpty,
        reason:
            'After restart following failed local cleanup, durable receipt/fence '
            'must block A raw writes (probeExit=${probe.exitCode})',
      );
    });
  });
}
