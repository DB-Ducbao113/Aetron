import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/custody_repro_harness.dart';

LocalStepInterval _stepInterval(String sessionId, DateTime start) =>
    LocalStepInterval()
      ..sessionId = sessionId
      ..intervalStart = start
      ..intervalEnd = start.add(const Duration(seconds: 1))
      ..stepsCount = 5
      ..deviceSource = 'pedometer_step_count_stream';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('guest deletion retains raw GPS and steps with unknown owner', () async {
    final root = await createCustodyTempDir('guest-unknown-gps-');
    addTearDown(() => closeAndCleanTemp(root));
    await openIsolatedLocalDb(root);

    await LocalDB.saveRawGpsPoint(syntheticGpsPoint(kSessionA, kBaseUtc));
    await LocalDB.saveRawStepInterval(_stepInterval(kSessionA, kBaseUtc));
    expect(await LocalDB.getPointsForSession(kSessionA), hasLength(1));
    expect(await LocalDB.getStepIntervalsForSession(kSessionA), hasLength(1));

    await expectLater(
      LocalDB.deleteSessionData(kSessionA, ownerId: 'local_user'),
      throwsStateError,
    );
    expect(
      await LocalDB.getPointsForSession(kSessionA),
      hasLength(1),
      reason: 'unknown ownership must not be attributed to the guest',
    );
    expect(
      await LocalDB.getStepIntervalsForSession(kSessionA),
      hasLength(1),
      reason: 'unknown ownership must not be attributed to the guest',
    );
  });

  test('guest deletion removes positively owned local_user raw and workout rows', () async {
    final root = await createCustodyTempDir('guest-owned-delete-');
    addTearDown(() => closeAndCleanTemp(root));
    await openIsolatedLocalDb(root);

    const rawOnlySession = 'guest-raw-only';
    await LocalDB.saveRawGpsPoint(
      syntheticGpsPoint(rawOnlySession, kBaseUtc),
      ownerId: 'local_user',
    );
    await LocalDB.saveRawStepInterval(
      _stepInterval(rawOnlySession, kBaseUtc),
      ownerId: 'local_user',
    );
    expect(await LocalDB.getPointsForSession(rawOnlySession), hasLength(1));
    expect(
      await LocalDB.getStepIntervalsForSession(rawOnlySession),
      hasLength(1),
    );

    await LocalDB.deleteSessionData(rawOnlySession, ownerId: 'local_user');
    expect(await LocalDB.getPointsForSession(rawOnlySession), isEmpty);
    expect(await LocalDB.getStepIntervalsForSession(rawOnlySession), isEmpty);

    const workoutSession = 'guest-workout';
    await LocalDB.saveSession(
      LocalWorkout.fromEntity(syntheticWorkout(workoutSession, 'local_user')),
    );
    await LocalDB.saveRawGpsPoint(
      syntheticGpsPoint(workoutSession, kBaseUtc),
      ownerId: 'local_user',
    );
    await LocalDB.deleteSessionData(workoutSession, ownerId: 'local_user');
    expect(await LocalDB.getSessionById(workoutSession), isNull);
    expect(await LocalDB.getPointsForSession(workoutSession), isEmpty);
  });

  test('guest deletion retains another owner raw and workout rows', () async {
    final root = await createCustodyTempDir('guest-cross-owner-');
    addTearDown(() => closeAndCleanTemp(root));
    await openIsolatedLocalDb(root);

    const rawSession = 'owner-a-raw-only';
    await LocalDB.saveRawGpsPoint(
      syntheticGpsPoint(rawSession, kBaseUtc),
      ownerId: kOwnerA,
    );
    await LocalDB.saveRawStepInterval(
      _stepInterval(rawSession, kBaseUtc),
      ownerId: kOwnerA,
    );
    await LocalDB.saveSession(
      LocalWorkout.fromEntity(syntheticWorkout(kSessionA, kOwnerA)),
    );
    await LocalDB.saveRawGpsPoint(
      syntheticGpsPoint(kSessionA, kBaseUtc),
      ownerId: kOwnerA,
    );

    await expectLater(
      LocalDB.deleteSessionData(rawSession, ownerId: 'local_user'),
      throwsStateError,
    );
    await expectLater(
      LocalDB.deleteSessionData(kSessionA, ownerId: 'local_user'),
      throwsStateError,
    );
    expect(await LocalDB.getPointsForSession(rawSession), hasLength(1));
    expect(await LocalDB.getStepIntervalsForSession(rawSession), hasLength(1));
    expect(await LocalDB.getSessionById(kSessionA), isNotNull);
    expect(await LocalDB.getPointsForSession(kSessionA), hasLength(1));
  });

  test('account switch does not leak guest delete into another owner or unknown orphan', () async {
    final root = await createCustodyTempDir('guest-switch-isolation-');
    addTearDown(() => closeAndCleanTemp(root));
    await openIsolatedLocalDb(root);

    const unknownOrphan = 'legacy-unknown-orphan';
    const ownerBSession = 'owner-b-session';
    const guestSession = 'guest-session';

    await LocalDB.saveRawGpsPoint(syntheticGpsPoint(unknownOrphan, kBaseUtc));
    await LocalDB.saveRawGpsPoint(
      syntheticGpsPoint(ownerBSession, kBaseUtc),
      ownerId: kOwnerB,
    );
    await LocalDB.saveRawGpsPoint(
      syntheticGpsPoint(guestSession, kBaseUtc),
      ownerId: 'local_user',
    );

    // Authenticated delete on unknown orphan fails closed too.
    await expectLater(
      LocalDB.deleteSessionData(unknownOrphan, ownerId: kOwnerA),
      throwsStateError,
    );
    // Guest delete only removes guest-owned session.
    await LocalDB.deleteSessionData(guestSession, ownerId: 'local_user');
    await expectLater(
      LocalDB.deleteSessionData(ownerBSession, ownerId: 'local_user'),
      throwsStateError,
    );
    await expectLater(
      LocalDB.deleteSessionData(unknownOrphan, ownerId: 'local_user'),
      throwsStateError,
    );

    expect(await LocalDB.getPointsForSession(guestSession), isEmpty);
    expect(await LocalDB.getPointsForSession(ownerBSession), hasLength(1));
    expect(await LocalDB.getPointsForSession(unknownOrphan), hasLength(1));
  });

  test('deleting empty nonexistent session is an idempotent no-op', () async {
    final root = await createCustodyTempDir('guest-empty-noop-');
    addTearDown(() => closeAndCleanTemp(root));
    await openIsolatedLocalDb(root);

    await LocalDB.deleteSessionData('never-written', ownerId: 'local_user');
    await LocalDB.deleteSessionData('never-written', ownerId: kOwnerA);
  });
}
