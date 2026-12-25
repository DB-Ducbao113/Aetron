// Pre-Unit1 preservation invariant extracted unchanged from
// test/unit1_custody_invariants_test.dart (test #1). Uses only public APIs
// that exist on untouched pre-Unit1 baseline and repaired Unit 1 source.
// ignore_for_file: depend_on_referenced_packages
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'support/custody_repro_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'ordinary same-owner profile/workout refresh and mutation never invalidate active raw recording',
    () async {
      final temp = await createCustodyTempDir('aetron-u1-neighbor-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);

      final sessionA = syntheticSession(kOwnerA, accessToken: 'token-a');
      final client = FakeSupabaseClient(
        MockClient((req) async {
          if (req.url.path.contains('/rest/v1/user_profiles')) {
            return jsonResponse(req, {
              'id': kOwnerA,
              'user_id': kOwnerA,
              'weight_kg': 70,
              'height_cm': 175,
              'gender': 'male',
              'created_at': kBaseUtc.toIso8601String(),
              'updated_at': kBaseUtc.toIso8601String(),
            });
          }
          return jsonResponse(req, []);
        }),
        initialUserId: kOwnerA,
      );
      addTearDown(client.dispose);

      final sampler = LiveDataViewSampler(() => sessionA, () => kOwnerA);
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

      final recorder = makeCoordinator(currentUserId: () => kOwnerA);
      final secondHelper = makeCoordinator(currentUserId: () => kOwnerA);
      addTearDown(recorder.dispose);
      addTearDown(secondHelper.dispose);

      recorder.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc),
        workoutId: kSessionA,
      );
      await recorder.drainLocalWrites();

      // Ordinary profile refresh + profile mutation + workout refresh + mutation.
      final pRead = lane.beginRead(
        sampler.sample(kOwnerA)!,
        RefreshDomain.profile,
      );
      await profileRepo.refreshProfile(pRead);
      await profileRepo.cacheLocal(
        syntheticProfileModel(kOwnerA, weightKg: 71).toEntity(),
      );
      lane.beginRead(sampler.sample(kOwnerA)!, RefreshDomain.workouts);
      await workoutRepo.cacheSessionLocal(
        syntheticWorkout(kSessionA2, kOwnerA),
      );

      // Healthy recorder continues persisting GPS + steps without error.
      recorder.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 2))),
        workoutId: kSessionA,
      );
      recorder.bufferRawStepInterval(
        5,
        startedAt: kBaseUtc,
        observationTime: kBaseUtc.add(const Duration(seconds: 2)),
        workoutId: kSessionA,
      );
      await recorder.drainLocalWrites();

      // A second coordinator for the same owner also persists cleanly.
      secondHelper.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 4))),
        workoutId: 'synthetic-session-A3',
      );
      await secondHelper.drainLocalWrites();

      expect(await LocalDB.getPointsForSession(kSessionA), hasLength(2));
      expect(
        await LocalDB.getUnsyncedStepIntervalsForSession(kSessionA),
        hasLength(1),
      );
      expect(
        await LocalDB.getPointsForSession('synthetic-session-A3'),
        hasLength(1),
      );
    },
  );
}
