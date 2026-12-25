// New-behavior Unit 1 custody invariant tests supplementing frozen QA-REPRO
// suites. Pre-Unit1 preservation test #1 was split unchanged into
// test/unit1_custody_preservation_test.dart (F-U1R-07).
// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/raw_session_custody_store.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'support/custody_repro_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'claimGuestWorkouts rolls back atomically on real marker directory I/O failure',
    () async {
      final temp = await createCustodyTempDir('aetron-u1-claim-io-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);

      await LocalDB.saveSession(
        LocalWorkout.fromEntity(syntheticWorkout('guest-io-1', kGuestOwner)),
      );
      final guestMarker = await writeLegacyOwnerMarker(
        temp,
        'guest-io-1',
        kGuestOwner,
      );
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(syntheticWorkout(kSessionB, kOwnerB)),
      );
      final bMarker = await writeLegacyOwnerMarker(temp, kSessionB, kOwnerB);
      final bBefore = await bMarker.readAsBytes();

      await Process.run('chmod', ['0555', markerDir(temp).path]);
      addTearDown(() async {
        await Process.run('chmod', ['0755', markerDir(temp).path]);
      });

      await expectLater(
        LocalDB.claimGuestWorkouts(kOwnerA),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        (await LocalDB.getSessionById('guest-io-1'))!.userId,
        kGuestOwner,
      );
      final markerMap =
          jsonDecode(await guestMarker.readAsString()) as Map<String, dynamic>;
      expect(markerMap['userId'], kGuestOwner);
      expect((await LocalDB.getSessionById(kSessionB))!.userId, kOwnerB);
      expect(await bMarker.readAsBytes(), bBefore);
    },
  );

  test(
    'claimGuestWorkouts skips guest row whose existing marker belongs to another owner',
    () async {
      final temp = await createCustodyTempDir('aetron-u1-claim-foreign-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);

      await LocalDB.saveSession(
        LocalWorkout.fromEntity(syntheticWorkout('guest-conflict', kGuestOwner)),
      );
      final marker = await writeLegacyOwnerMarker(
        temp,
        'guest-conflict',
        kOwnerB,
      );
      final before = await marker.readAsBytes();

      expect(await LocalDB.claimGuestWorkouts(kOwnerA), 0);
      expect(
        (await LocalDB.getSessionById('guest-conflict'))!.userId,
        kGuestOwner,
      );
      expect(await marker.readAsBytes(), before);
    },
  );

  test(
    'pre-avatar mismatch retry does not clear an existing durable delete fence',
    () async {
      final temp = await createCustodyTempDir('aetron-u1-fence-sticky-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      final client = FakeSupabaseClient(
        MockClient((req) async => jsonResponse(req, req.url.path.contains('/storage/') ? [] : null)),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sessionA = syntheticSession(kOwnerA);
      final sampler = LiveDataViewSampler(() => sessionA, () => kOwnerA);
      final lane = SharedOwnerDomainLane(sampler);
      final profiles = TestProfileLocalBundle()..db.failDelete = true;
      await profiles.dataSource.insertProfile(syntheticProfileModel(kOwnerA));
      final repo = UserProfileRepositoryImpl(
        profiles.dataSource,
        UserProfileRemoteDataSource(client),
        sampler: sampler,
        lane: lane,
      );

      // First attempt fails during local profile delete -> durable fence persisted.
      await expectLater(
        repo.deleteAccount(kOwnerA),
        throwsA(isA<ProfileCustodyException>()),
      );
      expect(RawSessionCustodyStore.isOwnerFenced(temp.path, kOwnerA), isTrue);

      // Second attempt hits pre-avatar owner mismatch -> existing fence MUST remain.
      client.fakeAuth.userId = kOwnerB;
      await expectLater(repo.deleteAccount(kOwnerA), throwsStateError);
      expect(RawSessionCustodyStore.isOwnerFenced(temp.path, kOwnerA), isTrue);
      expect(lane.isQuarantined(kOwnerA, RefreshDomain.profile), isTrue);

      // Successful retry clears durable fence and allows clean sign-out.
      client.fakeAuth.userId = kOwnerA;
      profiles.db.failDelete = false;
      await repo.deleteAccount(kOwnerA);
      expect(RawSessionCustodyStore.isOwnerFenced(temp.path, kOwnerA), isFalse);
      expect(client.fakeAuth.signOuts, 1);
    },
  );

  test(
    'non-file entry in delete-fence directory fails closed against raw writes',
    () async {
      final temp = await createCustodyTempDir('aetron-u1-fence-dir-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      await Directory(
        '${temp.path}/${RawSessionCustodyStore.deleteFenceDirectoryName}/$kOwnerA.json',
      ).create(recursive: true);

      final coordinator = makeCoordinator(currentUserId: () => kOwnerA);
      addTearDown(coordinator.dispose);
      coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc),
        workoutId: kSessionA,
      );
      await expectLater(coordinator.drainLocalWrites(), throwsStateError);
      expect(await LocalDB.getPointsForSession(kSessionA), isEmpty);
    },
  );
}
