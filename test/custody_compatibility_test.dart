import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/local/user_profile_local_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';

class _ProfileLocal extends Fake implements UserProfileLocalDataSource {
  @override
  Future<void> deleteProfile(String owner) async {}
}

class _ProfileRemote extends Fake implements UserProfileRemoteDataSource {
  bool timeout = false;
  int signouts = 0;
  @override
  Future<void> deleteAllUserData(String owner) async {
    if (timeout) throw TimeoutException('synthetic RPC response lost');
  }

  @override
  Future<void> signOutIfCurrentUser(String owner) async {
    signouts++;
  }
}

Session _session(String owner) => Session(
  accessToken: 'synthetic',
  tokenType: 'bearer',
  user: User(
    id: owner,
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  ),
);
UserProfileRepositoryImpl _profileRepository(_ProfileRemote remote) {
  final session = _session(_ownerA);
  final sampler = LiveDataViewSampler(() => session, () => _ownerA);
  return UserProfileRepositoryImpl(
    _ProfileLocal(),
    remote,
    sampler: sampler,
    lane: SharedOwnerDomainLane(sampler),
  );
}

class _Raw extends Fake implements RawTrackingRemoteDataSource {}

class _Remote extends Fake implements WorkoutRemoteDataSource {}

class _Processing extends Fake implements WorkoutProcessingRemoteDataSource {}

const _ownerA = 'synthetic-owner-A';
const _ownerB = 'synthetic-owner-B';
const _sessionA = 'synthetic-session-A';
const _sessionB = 'synthetic-session-B';
const _channel = MethodChannel('plugins.flutter.io/path_provider');

Future<void> _open(Directory directory) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (_) async => directory.path);
  final cache =
      Platform.environment['PUB_CACHE'] ??
      '${Platform.environment['HOME']}/.pub-cache';
  final library =
      '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
  await Isar.initializeIsarCore(
    libraries: {Abi.macosArm64: library, Abi.macosX64: library},
  );
  await LocalDB.init();
}

Future<File> _marker(Directory root, String session, String owner) async {
  final dir = Directory('${root.path}/raw-session-owners');
  await dir.create(recursive: true);
  final file = File('${dir.path}/${Uri.encodeComponent(session)}.json');
  await file.writeAsString(jsonEncode({'sessionId': session, 'userId': owner}));
  return file;
}

Future<void> _seed(Directory root) async {
  await _open(root);
  final time = DateTime.utc(2026);
  for (final item in [(_sessionA, _ownerA), (_sessionB, _ownerB)]) {
    await _marker(root, item.$1, item.$2);
    await LocalDB.saveRawGpsPoint(
      LocalGPSPoint()
        ..sessionId = item.$1
        ..timestamp = time
        ..latitude = 10
        ..longitude = 106
        ..confidence = 'high',
    );
    await LocalDB.saveRawStepInterval(
      LocalStepInterval()
        ..sessionId = item.$1
        ..intervalStart = time
        ..intervalEnd = time.add(const Duration(seconds: 2))
        ..stepsCount = 2,
    );
  }
  await Isar.getInstance()!.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('synthetic-seed-helper', () async {
    final dir = Platform.environment['CUSTODY_SEED_DIR'];
    if (dir != null) await _seed(Directory(dir));
  });

  test(
    'C01 marker-only custody survives process restart and deletes only owner A',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'aetron-custody-synthetic-',
      );
      addTearDown(() async {
        await Isar.getInstance()?.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_channel, null);
        await temp.delete(recursive: true);
      });
      final seed = await Process.run(
        'flutter',
        [
          'test',
          '--no-pub',
          '--concurrency=1',
          'test/custody_compatibility_test.dart',
          '--plain-name',
          'synthetic-seed-helper',
        ],
        environment: {...Platform.environment, 'CUSTODY_SEED_DIR': temp.path},
      );
      expect(seed.exitCode, 0, reason: '${seed.stdout}\n${seed.stderr}');
      final bMarker = File(
        '${temp.path}/raw-session-owners/${Uri.encodeComponent(_sessionB)}.json',
      );
      final bBefore = await bMarker.readAsBytes();
      await _open(temp);
      expect(await LocalDB.clearAllForUser(_ownerA), isTrue);
      expect(await LocalDB.getPointsForSession(_sessionA), isEmpty);
      expect(
        await LocalDB.getUnsyncedStepIntervalsForSession(_sessionA),
        isEmpty,
      );
      expect(
        await File(
          '${temp.path}/raw-session-owners/${Uri.encodeComponent(_sessionA)}.json',
        ).exists(),
        isFalse,
      );
      expect(await LocalDB.getPointsForSession(_sessionB), hasLength(1));
      expect(
        await LocalDB.getUnsyncedStepIntervalsForSession(_sessionB),
        hasLength(1),
      );
      expect(await bMarker.readAsBytes(), bBefore);
    },
  );

  test(
    'C02 owner conflict refuses raw writes through the recording coordinator',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'aetron-custody-conflict-',
      );
      addTearDown(() async {
        await Isar.getInstance()?.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_channel, null);
        await temp.delete(recursive: true);
      });
      await _open(temp);
      final aMarker = await _marker(temp, _sessionA, _ownerA);
      final before = await aMarker.readAsBytes();
      final coordinator = WorkoutRecordingCoordinator(
        rawTracking: _Raw(),
        workoutRemote: _Remote(),
        processingRemote: _Processing(),
        currentUserId: () => _ownerB,
      );
      addTearDown(coordinator.dispose);
      final time = DateTime.utc(2026);
      coordinator.bufferRawGpsPoint(
        Position(
          latitude: 10,
          longitude: 106,
          timestamp: time,
          accuracy: 5,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        ),
        workoutId: _sessionA,
      );
      coordinator.bufferRawStepInterval(
        2,
        startedAt: time,
        observationTime: time.add(const Duration(seconds: 2)),
        workoutId: _sessionA,
      );
      await expectLater(coordinator.drainLocalWrites(), throwsStateError);
      expect(await LocalDB.getPointsForSession(_sessionA), isEmpty);
      expect(
        await LocalDB.getUnsyncedStepIntervalsForSession(_sessionA),
        isEmpty,
      );
      expect(await aMarker.readAsBytes(), before);
    },
  );

  test(
    'C03 unknown and guest raw stay untouched and malformed marker reports failure',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'aetron-custody-unknown-',
      );
      addTearDown(() async {
        await Isar.getInstance()?.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_channel, null);
        await temp.delete(recursive: true);
      });
      await _open(temp);
      const guest = 'synthetic-guest';
      const unknown = 'synthetic-unknown';
      final time = DateTime.utc(2026);
      for (final id in [guest, unknown]) {
        await LocalDB.saveRawGpsPoint(
          LocalGPSPoint()
            ..sessionId = id
            ..timestamp = time
            ..latitude = 10
            ..longitude = 106
            ..confidence = 'high',
        );
        await LocalDB.saveRawStepInterval(
          LocalStepInterval()
            ..sessionId = id
            ..intervalStart = time
            ..intervalEnd = time.add(const Duration(seconds: 2))
            ..stepsCount = 2,
        );
      }
      final guestMarker = await _marker(temp, guest, 'local_user');
      final guestBefore = await guestMarker.readAsBytes();
      await File(
        '${temp.path}/raw-session-owners/broken.json',
      ).writeAsString('{broken');
      expect(await LocalDB.clearAllForUser(_ownerA), isFalse);
      for (final id in [guest, unknown]) {
        expect(await LocalDB.getPointsForSession(id), hasLength(1));
        expect(
          await LocalDB.getUnsyncedStepIntervalsForSession(id),
          hasLength(1),
        );
      }
      expect(await guestMarker.readAsBytes(), guestBefore);
    },
  );

  test(
    'C04 guest claim updates its durable marker but excludes active sessions',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'aetron-custody-claim-',
      );
      addTearDown(() async {
        LocalDB.unregisterRecording('synthetic-active');
        await Isar.getInstance()?.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_channel, null);
        await temp.delete(recursive: true);
      });
      await _open(temp);
      final time = DateTime.utc(2026);
      for (final id in ['synthetic-finished', 'synthetic-active']) {
        final workout = WorkoutSession(
          id: id,
          userId: 'local_user',
          activityType: 'walking',
          startedAt: time,
          endedAt: time.add(const Duration(seconds: 10)),
          createdAt: time,
          durationSec: 10,
          movingTimeSec: 10,
          distanceKm: .01,
          steps: 10,
          avgSpeedKmh: 3.6,
          caloriesKcal: 1,
          mode: 'indoor',
        );
        await LocalDB.saveSession(LocalWorkout.fromEntity(workout));
        await _marker(temp, id, 'local_user');
      }
      LocalDB.registerRecording('synthetic-active');
      expect(await LocalDB.claimGuestWorkouts(_ownerA), 1);
      expect(
        (await LocalDB.getSessionById('synthetic-finished'))!.userId,
        _ownerA,
      );
      final claimed =
          jsonDecode(
                await File(
                  '${temp.path}/raw-session-owners/synthetic-finished.json',
                ).readAsString(),
              )
              as Map;
      expect(claimed['userId'], _ownerA);
      expect(
        (await LocalDB.getSessionById('synthetic-active'))!.userId,
        'local_user',
      );
      final active =
          jsonDecode(
                await File(
                  '${temp.path}/raw-session-owners/synthetic-active.json',
                ).readAsString(),
              )
              as Map;
      expect(active['userId'], 'local_user');
    },
  );

  test(
    'C06 timeout after delete request quarantines subsequent old raw callbacks',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'aetron-custody-timeout-',
      );
      addTearDown(() async {
        await Isar.getInstance()?.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_channel, null);
        await temp.delete(recursive: true);
      });
      await _open(temp);
      await _marker(temp, _sessionA, _ownerA);
      final remote = _ProfileRemote()..timeout = true;
      final coordinator = WorkoutRecordingCoordinator(
        rawTracking: _Raw(),
        workoutRemote: _Remote(),
        processingRemote: _Processing(),
        currentUserId: () => _ownerA,
      );
      addTearDown(coordinator.dispose);
      final time = DateTime.utc(2026);
      Position point(DateTime capture) => Position(
        latitude: 10,
        longitude: 106,
        timestamp: capture,
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
      coordinator.bufferRawGpsPoint(point(time), workoutId: _sessionA);
      await coordinator.drainLocalWrites();
      expect(await LocalDB.getPointsForSession(_sessionA), hasLength(1));
      await expectLater(
        _profileRepository(remote).deleteAccount(_ownerA),
        throwsA(isA<TimeoutException>()),
      );
      coordinator.bufferRawGpsPoint(
        point(time.add(const Duration(seconds: 1))),
        workoutId: _sessionA,
      );
      try {
        await coordinator.drainLocalWrites();
      } on StateError {
        /* rejected stale callback */
      }
      expect(await LocalDB.getPointsForSession(_sessionA), hasLength(1));
      expect(remote.signouts, 0);
    },
  );

  test(
    'C07 remote success with unavailable raw cleanup must report failure and retain session',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            _channel,
            (_) async => throw StateError('synthetic storage unavailable'),
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_channel, null),
      );
      final remote = _ProfileRemote();
      await expectLater(
        _profileRepository(remote).deleteAccount(_ownerA),
        throwsA(anything),
      );
      expect(remote.signouts, 0);
    },
  );

  test(
    'C05 queued GPS and step writes cannot resurrect deleted marker-only data',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'aetron-custody-late-',
      );
      addTearDown(() async {
        await Isar.getInstance()?.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_channel, null);
        await temp.delete(recursive: true);
      });
      await _open(temp);
      await _marker(temp, _sessionA, _ownerA);
      final gpsStarted = Completer<void>();
      final stepStarted = Completer<void>();
      final releaseGps = Completer<void>();
      final releaseStep = Completer<void>();
      final coordinator = WorkoutRecordingCoordinator(
        rawTracking: _Raw(),
        workoutRemote: _Remote(),
        processingRemote: _Processing(),
        currentUserId: () => _ownerA,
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
      final time = DateTime.utc(2026);
      coordinator.bufferRawGpsPoint(
        Position(
          latitude: 10,
          longitude: 106,
          timestamp: time,
          accuracy: 5,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        ),
        workoutId: _sessionA,
      );
      coordinator.bufferRawStepInterval(
        2,
        startedAt: time,
        observationTime: time.add(const Duration(seconds: 2)),
        workoutId: _sessionA,
      );
      await Future.wait([gpsStarted.future, stepStarted.future]);
      expect(await LocalDB.clearAllForUser(_ownerA), isTrue);
      releaseGps.complete();
      releaseStep.complete();
      try {
        await coordinator.drainLocalWrites();
      } on StateError {
        /* fenced pending writes */
      }
      expect(await LocalDB.getPointsForSession(_sessionA), isEmpty);
      expect(
        await LocalDB.getUnsyncedStepIntervalsForSession(_sessionA),
        isEmpty,
      );
      expect(
        await File('${temp.path}/raw-session-owners/$_sessionA.json').exists(),
        isFalse,
      );
    },
  );

  test(
    'C08 A to B to A keeps old coordinator fenced and permits new lifecycle',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'aetron-custody-switch-',
      );
      addTearDown(() async {
        await Isar.getInstance()?.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_channel, null);
        await temp.delete(recursive: true);
      });
      await _open(temp);
      var owner = _ownerA;
      final first = WorkoutRecordingCoordinator(
        rawTracking: _Raw(),
        workoutRemote: _Remote(),
        processingRemote: _Processing(),
        currentUserId: () => owner,
      );
      final second = WorkoutRecordingCoordinator(
        rawTracking: _Raw(),
        workoutRemote: _Remote(),
        processingRemote: _Processing(),
        currentUserId: () => owner,
      );
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      final time = DateTime.utc(2026);
      Position point(int offset) => Position(
        latitude: 10,
        longitude: 106,
        timestamp: time.add(Duration(seconds: offset)),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
      await _marker(temp, _sessionA, _ownerA);
      first.bufferRawGpsPoint(point(0), workoutId: _sessionA);
      await first.drainLocalWrites();
      owner = _ownerB;
      first.bufferRawGpsPoint(point(1), workoutId: _sessionA);
      try {
        await first.drainLocalWrites();
      } on StateError {
        // A fenced callback may fail its durability acknowledgement.
      }
      owner = _ownerA;
      const next = 'synthetic-session-A2';
      second.bufferRawGpsPoint(point(2), workoutId: next);
      await second.drainLocalWrites();
      first.bufferRawGpsPoint(point(3), workoutId: _sessionA);
      try {
        await first.drainLocalWrites();
      } on StateError {
        // A fenced callback may fail its durability acknowledgement.
      }
      expect(await LocalDB.getPointsForSession(_sessionA), hasLength(1));
      expect(await LocalDB.getPointsForSession(next), hasLength(1));
    },
  );

  test(
    'C09 deletion fences a previously admitted workout refresh after timeout',
    () async {
      final session = _session(_ownerA);
      final sampler = LiveDataViewSampler(() => session, () => _ownerA);
      final lane = SharedOwnerDomainLane(sampler);
      final view = sampler.sample(_ownerA)!;
      final oldWorkoutRead = lane.beginRead(view, RefreshDomain.workouts);
      final remote = _ProfileRemote()..timeout = true;
      final repo = UserProfileRepositoryImpl(
        _ProfileLocal(),
        remote,
        sampler: sampler,
        lane: lane,
      );
      await expectLater(
        repo.deleteAccount(_ownerA),
        throwsA(isA<TimeoutException>()),
      );
      var issued = false;
      final outcome = await lane.admitWrite(oldWorkoutRead, () async {
        issued = true;
        return PersistOutcome.committed;
      });
      expect(issued, isFalse);
      expect(outcome, PersistOutcome.quarantined);
    },
  );

  test(
    'C10 partial control: pending deletion keys stay owner scoped and stable',
    () {
      final first = PendingWorkoutSyncOperation.deleteSession(
        userId: _ownerA,
        sessionId: _sessionA,
      );
      final retry = PendingWorkoutSyncOperation.deleteSession(
        userId: _ownerA,
        sessionId: _sessionA,
      );
      final other = PendingWorkoutSyncOperation.deleteSession(
        userId: _ownerB,
        sessionId: _sessionA,
      );
      expect(first.key, retry.key);
      expect(first.key, isNot(other.key));
      expect(PendingWorkoutSyncStore.hiddenSessionIds([first]), {_sessionA});
      expect(PendingWorkoutSyncStore.deletesAll([first]), isFalse);
    },
  );
}
