// Independent Unit 1 QA-REPRO: C01–C05 storage, marker, conflict, claim, and late-write lifecycle.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';

import 'support/custody_repro_harness.dart';

Future<void> _seedMarkerOnlyAAndFullB(Directory root) async {
  await openIsolatedLocalDb(root);
  // Owner A: marker + raw GPS + raw step interval, NO workout row.
  await writeLegacyOwnerMarker(root, kSessionA, kOwnerA);
  await LocalDB.saveRawGpsPoint(syntheticGpsPoint(kSessionA, kBaseUtc));
  await LocalDB.saveRawStepInterval(syntheticStepInterval(kSessionA, kBaseUtc));

  // Owner B: workout row + marker + raw GPS + raw step interval.
  await LocalDB.saveSession(
    LocalWorkout.fromEntity(syntheticWorkout(kSessionB, kOwnerB)),
  );
  await writeLegacyOwnerMarker(root, kSessionB, kOwnerB);
  await LocalDB.saveRawGpsPoint(syntheticGpsPoint(kSessionB, kBaseUtc));
  await LocalDB.saveRawStepInterval(syntheticStepInterval(kSessionB, kBaseUtc));
  await Isar.getInstance()!.close();
}

Future<ProcessResult> _runSeedSubprocess(Directory temp) => Process.run(
  'flutter',
  [
    'test',
    '--no-pub',
    '--concurrency=1',
    'test/custody_repro_storage_test.dart',
    '--plain-name',
    'c01-subprocess-seed-helper',
  ],
  environment: {...Platform.environment, 'CUSTODY_REPRO_SEED_DIR': temp.path},
);

Future<Directory> _setupSeededRestartDir() async {
  final temp = await createCustodyTempDir('aetron-qa-c01-');
  addTearDown(() => closeAndCleanTemp(temp));
  final seed = await _runSeedSubprocess(temp);
  expect(seed.exitCode, 0, reason: '${seed.stdout}\n${seed.stderr}');
  return temp;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('c01-subprocess-seed-helper', () async {
    final dir = Platform.environment['CUSTODY_REPRO_SEED_DIR'];
    if (dir != null) await _seedMarkerOnlyAAndFullB(Directory(dir));
  });

  group('C01 cold subprocess restart marker-only A cleanup', () {
    test('C01a removes marker-only A GPS rows after cold restart', () async {
      final temp = await _setupSeededRestartDir();
      await openIsolatedLocalDb(temp);
      expect(await LocalDB.clearAllForUser(kOwnerA), isTrue);
      expect(await LocalDB.getPointsForSession(kSessionA), isEmpty);
    });

    test('C01b removes marker-only A step intervals after cold restart', () async {
      final temp = await _setupSeededRestartDir();
      await openIsolatedLocalDb(temp);
      expect(await LocalDB.clearAllForUser(kOwnerA), isTrue);
      expect(
        await LocalDB.getUnsyncedStepIntervalsForSession(kSessionA),
        isEmpty,
      );
    });

    test('C01c removes marker-only A marker file after cold restart', () async {
      final temp = await _setupSeededRestartDir();
      await openIsolatedLocalDb(temp);
      expect(await LocalDB.clearAllForUser(kOwnerA), isTrue);
      expect(await markerFile(temp, kSessionA).exists(), isFalse);
    });

    test('C01d preserves B row, GPS, steps, and marker bytes after A cleanup', () async {
      final temp = await _setupSeededRestartDir();
      final bMarkerBefore = await markerFile(temp, kSessionB).readAsBytes();
      await openIsolatedLocalDb(temp);
      final bRowBefore = (await LocalDB.getSessionById(kSessionB))!.toEntity();
      expect(await LocalDB.clearAllForUser(kOwnerA), isTrue);

      final bRowAfter = (await LocalDB.getSessionById(kSessionB))!.toEntity();
      expect(bRowAfter.id, bRowBefore.id);
      expect(bRowAfter.userId, kOwnerB);
      expect(bRowAfter.distanceKm, bRowBefore.distanceKm);
      expect(bRowAfter.steps, bRowBefore.steps);
      expect(await LocalDB.getPointsForSession(kSessionB), hasLength(1));
      expect(
        await LocalDB.getUnsyncedStepIntervalsForSession(kSessionB),
        hasLength(1),
      );
      expect(await markerFile(temp, kSessionB).readAsBytes(), bMarkerBefore);
    });
  });

  group('C02 marker A vs coordinator B interleaved GPS+step writes', () {
    Future<(Directory, File, List<int>)> setupConflict() async {
      final temp = await createCustodyTempDir('aetron-qa-c02-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      final aMarker = await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);
      final before = await aMarker.readAsBytes();
      return (temp, aMarker, before);
    }

    test('C02a refuses interleaved GPS writes from B coordinator', () async {
      final (_, _, _) = await setupConflict();
      final coordinator = makeCoordinator(currentUserId: () => kOwnerB);
      addTearDown(coordinator.dispose);

      coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc),
        workoutId: kSessionA,
      );
      coordinator.bufferRawStepInterval(
        2,
        startedAt: kBaseUtc,
        observationTime: kBaseUtc.add(const Duration(seconds: 2)),
        workoutId: kSessionA,
      );
      coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 3))),
        workoutId: kSessionA,
      );
      coordinator.bufferRawStepInterval(
        3,
        startedAt: kBaseUtc.add(const Duration(seconds: 2)),
        observationTime: kBaseUtc.add(const Duration(seconds: 4)),
        workoutId: kSessionA,
      );

      await expectLater(coordinator.drainLocalWrites(), throwsStateError);
      expect(await LocalDB.getPointsForSession(kSessionA), isEmpty);
    });

    test('C02b refuses interleaved step writes from B coordinator', () async {
      final (_, _, _) = await setupConflict();
      final coordinator = makeCoordinator(currentUserId: () => kOwnerB);
      addTearDown(coordinator.dispose);

      coordinator.bufferRawStepInterval(
        2,
        startedAt: kBaseUtc,
        observationTime: kBaseUtc.add(const Duration(seconds: 2)),
        workoutId: kSessionA,
      );
      coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 2))),
        workoutId: kSessionA,
      );

      await expectLater(coordinator.drainLocalWrites(), throwsStateError);
      expect(
        await LocalDB.getUnsyncedStepIntervalsForSession(kSessionA),
        isEmpty,
      );
    });

    test('C02c leaves marker A bytes unchanged after B attempt', () async {
      final (_, aMarker, before) = await setupConflict();
      final coordinator = makeCoordinator(currentUserId: () => kOwnerB);
      addTearDown(coordinator.dispose);

      coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc),
        workoutId: kSessionA,
      );
      coordinator.bufferRawStepInterval(
        2,
        startedAt: kBaseUtc,
        observationTime: kBaseUtc.add(const Duration(seconds: 2)),
        workoutId: kSessionA,
      );
      try {
        await coordinator.drainLocalWrites();
      } on StateError {
        // Expected refusal.
      }
      expect(await aMarker.readAsBytes(), before);
    });

    test('C02d leaves pre-existing A raw rows and marker unchanged', () async {
      final (_, aMarker, before) = await setupConflict();
      await LocalDB.saveRawGpsPoint(syntheticGpsPoint(kSessionA, kBaseUtc));
      await LocalDB.saveRawStepInterval(
        syntheticStepInterval(kSessionA, kBaseUtc, steps: 5),
      );
      final coordinator = makeCoordinator(currentUserId: () => kOwnerB);
      addTearDown(coordinator.dispose);

      coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 10))),
        workoutId: kSessionA,
      );
      coordinator.bufferRawStepInterval(
        7,
        startedAt: kBaseUtc.add(const Duration(seconds: 10)),
        observationTime: kBaseUtc.add(const Duration(seconds: 12)),
        workoutId: kSessionA,
      );
      try {
        await coordinator.drainLocalWrites();
      } on StateError {
        // Expected refusal.
      }
      final gps = await LocalDB.getPointsForSession(kSessionA);
      final steps = await LocalDB.getUnsyncedStepIntervalsForSession(kSessionA);
      expect(gps, hasLength(1));
      expect(gps.first.timestamp, kBaseUtc);
      expect(steps, hasLength(1));
      expect(steps.first.stepsCount, 5);
      expect(await aMarker.readAsBytes(), before);
    });
  });

  group('C03 unknown, guest, and malformed owner markers fail closed', () {
    Future<Directory> setupUnknownAndGuest() async {
      final temp = await createCustodyTempDir('aetron-qa-c03-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      for (final id in [kGuestOwner, kSessionUnknown]) {
        await LocalDB.saveRawGpsPoint(syntheticGpsPoint(id, kBaseUtc));
        await LocalDB.saveRawStepInterval(syntheticStepInterval(id, kBaseUtc));
      }
      await writeLegacyOwnerMarker(temp, kGuestOwner, kGuestOwner);
      return temp;
    }

    test('C03a preserves unknown raw and guest raw/marker on A cleanup', () async {
      final temp = await setupUnknownAndGuest();
      final guestBefore = await markerFile(temp, kGuestOwner).readAsBytes();
      expect(await LocalDB.clearAllForUser(kOwnerA), isTrue);
      for (final id in [kGuestOwner, kSessionUnknown]) {
        expect(await LocalDB.getPointsForSession(id), hasLength(1));
        expect(
          await LocalDB.getUnsyncedStepIntervalsForSession(id),
          hasLength(1),
        );
      }
      expect(await markerFile(temp, kGuestOwner).readAsBytes(), guestBefore);
    });

    test('C03b malformed JSON marker fails closed (not false-success)', () async {
      final temp = await setupUnknownAndGuest();
      await markerDir(temp).create(recursive: true);
      await File('${markerDir(temp).path}/broken.json').writeAsString('{broken');
      expect(await LocalDB.clearAllForUser(kOwnerA), isFalse);
      expect(await LocalDB.getPointsForSession(kSessionUnknown), hasLength(1));
    });

    test('C03c bad percent-encoding marker filename fails closed', () async {
      final temp = await setupUnknownAndGuest();
      await markerDir(temp).create(recursive: true);
      await File('${markerDir(temp).path}/%ZZ.json').writeAsString(
        jsonEncode({'sessionId': kSessionA, 'userId': kOwnerA}),
      );
      expect(await LocalDB.clearAllForUser(kOwnerA), isFalse);
    });

    test('C03d filename-to-sessionId mismatch fails closed and preserves unrelated raw', () async {
      final temp = await setupUnknownAndGuest();
      await LocalDB.saveRawGpsPoint(syntheticGpsPoint('other-name', kBaseUtc));
      await writeLegacyOwnerMarker(
        temp,
        kSessionA,
        kOwnerA,
        fileName: 'other-name.json',
      );
      expect(await LocalDB.clearAllForUser(kOwnerA), isFalse);
      expect(await LocalDB.getPointsForSession('other-name'), hasLength(1));
      expect(
        await File('${markerDir(temp).path}/other-name.json').exists(),
        isTrue,
      );
    });

    test('C03e symlink marker fails closed and never deletes link target', () async {
      final temp = await setupUnknownAndGuest();
      final outside = File('${temp.path}/outside-secret.json');
      final outsideBytes = jsonEncode({
        'sessionId': kSessionA,
        'userId': kOwnerA,
      });
      await outside.writeAsString(outsideBytes);
      await markerDir(temp).create(recursive: true);
      await Link('${markerDir(temp).path}/$kSessionA.json').create(outside.path);
      expect(await LocalDB.clearAllForUser(kOwnerA), isFalse);
      expect(await outside.exists(), isTrue);
      expect(await outside.readAsString(), outsideBytes);
    });

    test('C03f non-file directory entry in marker folder fails closed', () async {
      final temp = await setupUnknownAndGuest();
      await Directory('${markerDir(temp).path}/not-a-file.json')
          .create(recursive: true);
      expect(await LocalDB.clearAllForUser(kOwnerA), isFalse);
    });
  });

  group('C04 guest claim consistency, exclusions, and I/O failure', () {
    Future<Directory> setupGuestClaim() async {
      final temp = await createCustodyTempDir('aetron-qa-c04-');
      addTearDown(() {
        LocalDB.unregisterRecording('synthetic-guest-active');
        return closeAndCleanTemp(temp);
      });
      await openIsolatedLocalDb(temp);
      for (final id in ['synthetic-guest-finished', 'synthetic-guest-active']) {
        await LocalDB.saveSession(
          LocalWorkout.fromEntity(syntheticWorkout(id, kGuestOwner)),
        );
        await writeLegacyOwnerMarker(temp, id, kGuestOwner);
        await LocalDB.saveRawGpsPoint(syntheticGpsPoint(id, kBaseUtc));
        await LocalDB.saveRawStepInterval(syntheticStepInterval(id, kBaseUtc));
      }
      // Unknown raw without row or marker.
      await LocalDB.saveRawGpsPoint(
        syntheticGpsPoint(kSessionUnknown, kBaseUtc),
      );
      await LocalDB.saveRawStepInterval(
        syntheticStepInterval(kSessionUnknown, kBaseUtc),
      );
      // Owner B reference session.
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(syntheticWorkout(kSessionB, kOwnerB)),
      );
      await writeLegacyOwnerMarker(temp, kSessionB, kOwnerB);
      LocalDB.registerRecording('synthetic-guest-active');
      return temp;
    }

    test('C04a finalized guest row claimed and raw rows remain linked', () async {
      await setupGuestClaim();
      expect(await LocalDB.claimGuestWorkouts(kOwnerA), 1);
      expect(
        (await LocalDB.getSessionById('synthetic-guest-finished'))!.userId,
        kOwnerA,
      );
      expect(
        await LocalDB.getPointsForSession('synthetic-guest-finished'),
        hasLength(1),
      );
      expect(
        await LocalDB.getUnsyncedStepIntervalsForSession(
          'synthetic-guest-finished',
        ),
        hasLength(1),
      );
    });

    test('C04b finalized guest legacy marker matches claimed row owner', () async {
      final temp = await setupGuestClaim();
      expect(await LocalDB.claimGuestWorkouts(kOwnerA), 1);
      final markerJson =
          jsonDecode(
                await markerFile(temp, 'synthetic-guest-finished').readAsString(),
              )
              as Map<String, dynamic>;
      expect(markerJson['userId'], kOwnerA);
    });

    test('C04c excludes active guest, unknown raw, and leaves B untouched', () async {
      final temp = await setupGuestClaim();
      final bBefore = await markerFile(temp, kSessionB).readAsBytes();
      expect(await LocalDB.claimGuestWorkouts(kOwnerA), 1);
      expect(
        (await LocalDB.getSessionById('synthetic-guest-active'))!.userId,
        kGuestOwner,
      );
      final activeJson =
          jsonDecode(
                await markerFile(temp, 'synthetic-guest-active').readAsString(),
              )
              as Map<String, dynamic>;
      expect(activeJson['userId'], kGuestOwner);
      expect(await LocalDB.getPointsForSession(kSessionUnknown), hasLength(1));
      expect(await markerFile(temp, kSessionUnknown).exists(), isFalse);
      expect((await LocalDB.getSessionById(kSessionB))!.userId, kOwnerB);
      expect(await markerFile(temp, kSessionB).readAsBytes(), bBefore);
    });

    test('C04d marker I/O failure during guest claim must not orphan row vs marker or mutate B', () async {
      final temp = await setupGuestClaim();
      final bBefore = await markerFile(temp, kSessionB).readAsBytes();
      final finishedMarker = markerFile(temp, 'synthetic-guest-finished');
      await Process.run('chmod', ['0444', finishedMarker.path]);
      addTearDown(() async {
        await Process.run('chmod', ['0644', finishedMarker.path]);
      });

      var threw = false;
      try {
        await LocalDB.claimGuestWorkouts(kOwnerA);
      } catch (_) {
        threw = true;
      }
      final rowOwner =
          (await LocalDB.getSessionById('synthetic-guest-finished'))!.userId;
      final markerOwner =
          (jsonDecode(await finishedMarker.readAsString())
                  as Map<String, dynamic>)['userId']
              as String;
      // Either operation failed cleanly OR row and marker agree; never orphan.
      expect(rowOwner, markerOwner, reason: 'threw=$threw row=$rowOwner marker=$markerOwner');
      expect((await LocalDB.getSessionById(kSessionB))!.userId, kOwnerB);
      expect(await markerFile(temp, kSessionB).readAsBytes(), bBefore);
    });
  });

  group('C05 delayed GPS+step callbacks released in both orders around cleanup', () {
    Future<void> runDelayedOrder({required bool releaseGpsFirst}) async {
      final temp = await createCustodyTempDir('aetron-qa-c05-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(syntheticWorkout(kSessionB, kOwnerB)),
      );
      final bMarker = await writeLegacyOwnerMarker(temp, kSessionB, kOwnerB);
      final bBefore = await bMarker.readAsBytes();

      final gpsStarted = Completer<void>();
      final stepStarted = Completer<void>();
      final releaseGps = Completer<void>();
      final releaseStep = Completer<void>();
      final coordinator = makeCoordinator(
        currentUserId: () => kOwnerA,
        persistGps: (point) async {
          gpsStarted.complete();
          await releaseGps.future;
          await LocalDB.saveRawGpsPoint(point);
        },
        persistStep: (interval) async {
          stepStarted.complete();
          await releaseStep.future;
          await LocalDB.saveRawStepInterval(interval);
        },
      );
      addTearDown(coordinator.dispose);

      coordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc),
        workoutId: kSessionA,
      );
      coordinator.bufferRawStepInterval(
        2,
        startedAt: kBaseUtc,
        observationTime: kBaseUtc.add(const Duration(seconds: 2)),
        workoutId: kSessionA,
      );
      await Future.wait([gpsStarted.future, stepStarted.future]);

      expect(await LocalDB.clearAllForUser(kOwnerA), isTrue);

      if (releaseGpsFirst) {
        releaseGps.complete();
        await Future<void>.delayed(Duration.zero);
        releaseStep.complete();
      } else {
        releaseStep.complete();
        await Future<void>.delayed(Duration.zero);
        releaseGps.complete();
      }
      try {
        await coordinator.drainLocalWrites();
      } on StateError {
        // Expected rejection for fenced callbacks.
      }

      final gpsAfter = await LocalDB.getPointsForSession(kSessionA);
      final stepsAfter = await LocalDB.getUnsyncedStepIntervalsForSession(
        kSessionA,
      );
      final markerExists = await markerFile(temp, kSessionA).exists();
      expect(await LocalDB.getSessionById(kSessionB), isNotNull);
      expect(await bMarker.readAsBytes(), bBefore);
      expect(
        gpsAfter.isEmpty && stepsAfter.isEmpty && !markerExists,
        isTrue,
        reason:
            'releaseGpsFirst=$releaseGpsFirst gps=${gpsAfter.length} '
            'steps=${stepsAfter.length} markerExists=$markerExists',
      );
    }

    test('C05a GPS released before step cannot resurrect deleted A', () async {
      await runDelayedOrder(releaseGpsFirst: true);
    });

    test('C05b step released before GPS cannot resurrect deleted A', () async {
      await runDelayedOrder(releaseGpsFirst: false);
    });

    test('C05c legitimate new A lifecycle works after cleanup while old epoch stays rejected', () async {
      final temp = await createCustodyTempDir('aetron-qa-c05c-');
      addTearDown(() => closeAndCleanTemp(temp));
      await openIsolatedLocalDb(temp);
      await writeLegacyOwnerMarker(temp, kSessionA, kOwnerA);

      final oldGpsStarted = Completer<void>();
      final releaseOldGps = Completer<void>();
      final oldCoordinator = makeCoordinator(
        currentUserId: () => kOwnerA,
        persistGps: (point) async {
          oldGpsStarted.complete();
          await releaseOldGps.future;
          await LocalDB.saveRawGpsPoint(point);
        },
      );
      addTearDown(oldCoordinator.dispose);

      oldCoordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc),
        workoutId: kSessionA,
      );
      await oldGpsStarted.future;
      expect(await LocalDB.clearAllForUser(kOwnerA), isTrue);

      // Start legitimate new lifecycle for owner A before releasing old callback.
      await writeLegacyOwnerMarker(temp, kSessionA2, kOwnerA);
      final newCoordinator = makeCoordinator(currentUserId: () => kOwnerA);
      addTearDown(newCoordinator.dispose);
      newCoordinator.bufferRawGpsPoint(
        syntheticPosition(kBaseUtc.add(const Duration(seconds: 30))),
        workoutId: kSessionA2,
      );
      newCoordinator.bufferRawStepInterval(
        4,
        startedAt: kBaseUtc.add(const Duration(seconds: 30)),
        observationTime: kBaseUtc.add(const Duration(seconds: 32)),
        workoutId: kSessionA2,
      );
      await newCoordinator.drainLocalWrites();

      releaseOldGps.complete();
      try {
        await oldCoordinator.drainLocalWrites();
      } on StateError {
        // Expected rejection for fenced old-epoch write.
      }

      expect(await LocalDB.getPointsForSession(kSessionA2), hasLength(1));
      expect(
        await LocalDB.getUnsyncedStepIntervalsForSession(kSessionA2),
        hasLength(1),
      );
      expect(await LocalDB.getPointsForSession(kSessionA), isEmpty);
    });
  });
}
