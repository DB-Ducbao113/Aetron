import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:isar/isar.dart';

import 'helpers/native_isar_library.dart';

class _ControlledRawTrackingRemote implements RawTrackingRemoteDataSource {
  final List<List<RawGpsPointPayload>> uploadedGpsBatches = [];
  bool shouldThrowGps = false;
  int gpsSaveCalls = 0;

  Completer<void>? nextUploadStarted;
  Completer<void>? nextUploadGate;
  Completer<void>? nextUploadCompleted;

  @override
  Future<void> saveRawGpsPoints(List<RawGpsPointPayload> points) async {
    gpsSaveCalls++;
    final started = nextUploadStarted;
    final gate = nextUploadGate;
    final completed = nextUploadCompleted;
    nextUploadStarted = null;
    nextUploadGate = null;
    nextUploadCompleted = null;

    if (started != null && !started.isCompleted) {
      started.complete();
    }
    if (gate != null) {
      await gate.future;
    }
    if (shouldThrowGps) {
      throw StateError('Simulated mid-flight GPS upload failure');
    }
    uploadedGpsBatches.add(List<RawGpsPointPayload>.from(points));
    if (completed != null && !completed.isCompleted) {
      completed.complete();
    }
  }

  @override
  Future<void> saveRawStepIntervals(
    List<RawStepIntervalPayload> intervals,
  ) async {}
}

class _FakeWorkoutRemote implements WorkoutRemoteDataSource {
  @override
  Future<void> createSessionShell({
    required String id,
    required String userId,
    required String activityType,
    required String mode,
    required DateTime startedAt,
    required DateTime createdAt,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SpyProcessingRemote implements WorkoutProcessingRemoteDataSource {
  final List<String> enqueuedWorkouts = [];

  @override
  Future<String?> enqueueDeterministicJob({
    required String workoutId,
    required Map<String, dynamic> payload,
  }) async {
    enqueuedWorkouts.add(workoutId);
    return 'job-$workoutId';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Position _pos({
  required DateTime origin,
  required int offsetSec,
  required double lat,
  required double lng,
}) {
  return Position(
    latitude: lat,
    longitude: lng,
    timestamp: origin.add(Duration(seconds: offsetSec)),
    accuracy: 4.0,
    altitude: 10.0,
    altitudeAccuracy: 1.0,
    heading: 90.0,
    headingAccuracy: 1.0,
    speed: 2.0,
    speedAccuracy: 0.2,
  );
}

LocalGPSPoint _localPoint({
  required String workoutId,
  required DateTime origin,
  required int offsetSec,
  required double lat,
  required double lng,
  String deviceSource = 'geolocator_position_stream',
}) {
  return LocalGPSPoint()
    ..sessionId = workoutId
    ..localWorkoutId = 0
    ..timestamp = origin.add(Duration(seconds: offsetSec)).toUtc()
    ..latitude = lat
    ..longitude = lng
    ..altitude = 10.0
    ..speed = 2.0
    ..accuracy = 4.0
    ..heading = 90.0
    ..deviceSource = deviceSource
    ..confidence = 'high'
    ..isSynced = false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixtureFile = File('docs/research/wp16_s2_fixture_20261201.json');
  final fixture =
      jsonDecode(fixtureFile.readAsStringSync()) as Map<String, dynamic>;
  final origin = DateTime.parse(fixture['origin_utc'] as String).toUtc();
  final casesById = {
    for (final c in (fixture['cases'] as List).cast<Map<String, dynamic>>())
      c['id'] as String: c,
  };

  group(
    'WP-16 S2 exact-ID raw GPS sync acknowledgement (isolated Isar)',
    () {
      late Directory tempDir;
      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');

      setUpAll(() async {
        tempDir = await Directory.systemTemp.createTemp('aetron-wp16-s2-');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
        await initializeBundledIsar();
        await LocalDB.init();
        expect(Isar.getInstance()!.directory, tempDir.path);
      });

      tearDownAll(() async {
        await Isar.getInstance()?.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, null);
        await tempDir.delete(recursive: true);
      });

      setUp(() async {
        final isar = Isar.getInstance()!;
        await isar.writeTxn(() async {
          await isar.clear();
        });
      });

      test(
        'S2-A: delayed older-timestamp point arriving in-flight stays unsynced and uploads on next flush',
        () async {
          final c = casesById['S2-A-delayed-older-inflight']!;
          final workoutId = c['workout_id'] as String;
          final initialBatch =
              (c['initial_batch'] as List).cast<Map<String, dynamic>>();
          final arrival = c['inflight_arrival'] as Map<String, dynamic>;

          final rawRemote = _ControlledRawTrackingRemote();
          final coordinator = WorkoutRecordingCoordinator(
            rawTracking: rawRemote,
            workoutRemote: _FakeWorkoutRemote(),
            processingRemote: _SpyProcessingRemote(),
            currentUserId: () => 'user-s2',
          );
          addTearDown(coordinator.dispose);

          for (final pt in initialBatch) {
            coordinator.bufferRawGpsPoint(
              _pos(
                origin: origin,
                offsetSec: pt['offset_s'] as int,
                lat: (pt['lat'] as num).toDouble(),
                lng: (pt['lng'] as num).toDouble(),
              ),
              workoutId: workoutId,
            );
          }
          await coordinator.drainLocalWrites();

          final inFlightStarted = Completer<void>();
          final releaseInFlight = Completer<void>();
          rawRemote.nextUploadStarted = inFlightStarted;
          rawRemote.nextUploadGate = releaseInFlight;
          coordinator.markRemoteWorkoutShellReady();

          await inFlightStarted.future;

          // While batch [10s, 20s] is in-flight, delayed older point T+15s arrives.
          coordinator.bufferRawGpsPoint(
            _pos(
              origin: origin,
              offsetSec: arrival['offset_s'] as int,
              lat: (arrival['lat'] as num).toDouble(),
              lng: (arrival['lng'] as num).toDouble(),
            ),
            workoutId: workoutId,
          );
          await coordinator.drainLocalWrites();

          // Release batch 1 remote upload.
          releaseInFlight.complete();
          // Observe the persisted acknowledgement, not a wall-clock delay.
          // Isar writes can exceed 50 ms under concurrent test load.
          final deadline = DateTime.now().add(const Duration(seconds: 8));
          while (true) {
            final points = await LocalDB.getPointsForSession(workoutId);
            if (points.where((point) => point.isSynced).length == 2) break;
            if (DateTime.now().isAfter(deadline)) {
              fail('Timed out waiting for the exact first-batch GPS ack');
            }
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }

          // Verify exact Isar state after batch 1 ack: T+15s MUST remain unsynced!
          final allAfter1 = await LocalDB.getPointsForSession(workoutId);
          final unsyncedAfter1 =
              await LocalDB.getUnsyncedGpsPointsForSession(workoutId);
          final syncedOffsets1 = allAfter1
              .where((p) => p.isSynced)
              .map((p) => p.timestamp.difference(origin).inSeconds)
              .toList()
            ..sort();
          final unsyncedOffsets1 = unsyncedAfter1
              .map((p) => p.timestamp.difference(origin).inSeconds)
              .toList()
            ..sort();

          expect(syncedOffsets1, equals([10, 20]));
          expect(
            unsyncedOffsets1,
            equals([15]),
            reason:
                'Delayed older point T+15s was not in batch [10s, 20s] and must stay isSynced=false',
          );

          // Simulate restart/reset before next flush so Isar unsynced backlog is sole custody.
          coordinator.reset();
          coordinator.markRemoteWorkoutShellReady();

          final drained = await coordinator.flushForFinalization(workoutId);
          expect(drained, isTrue);
          expect(
            await LocalDB.getUnsyncedGpsPointsForSession(workoutId),
            isEmpty,
          );

          final uploadedOffsets = rawRemote.uploadedGpsBatches
              .expand((batch) => batch)
              .map((p) => p.timestamp.difference(origin).inSeconds)
              .toList();
          expect(uploadedOffsets, equals([10, 20, 15]));
        },
      );

      test(
        'S2-B: unsorted capture-timestamp batch marks both uploaded rows synced and preserves un-uploaded older row',
        () async {
          final c = casesById['S2-B-unsorted-capture-batch']!;
          final workoutId = c['workout_id'] as String;
          final preexisting =
              c['preexisting_isar_point'] as Map<String, dynamic>;
          final batch =
              (c['unsorted_memory_batch'] as List).cast<Map<String, dynamic>>();

          // Persist T+5s directly in Isar (un-uploaded, not in live memory batch).
          await LocalDB.saveRawGpsPoint(
            _localPoint(
              workoutId: workoutId,
              origin: origin,
              offsetSec: preexisting['offset_s'] as int,
              lat: (preexisting['lat'] as num).toDouble(),
              lng: (preexisting['lng'] as num).toDouble(),
            ),
          );

          final rawRemote = _ControlledRawTrackingRemote();
          final coordinator = WorkoutRecordingCoordinator(
            rawTracking: rawRemote,
            workoutRemote: _FakeWorkoutRemote(),
            processingRemote: _SpyProcessingRemote(),
            currentUserId: () => 'user-s2',
          );
          addTearDown(coordinator.dispose);

          // Mark shell ready before buffering so we control flush 1 explicitly.
          coordinator.markRemoteWorkoutShellReady();

          // Buffer unsorted live batch [T+20s, T+10s] (last.timestamp = 10s < 20s).
          for (final pt in batch) {
            coordinator.bufferRawGpsPoint(
              _pos(
                origin: origin,
                offsetSec: pt['offset_s'] as int,
                lat: (pt['lat'] as num).toDouble(),
                lng: (pt['lng'] as num).toDouble(),
              ),
              workoutId: workoutId,
            );
          }
          await coordinator.drainLocalWrites();

          await coordinator.flushPendingRawTracking(
            workoutId: workoutId,
            force: true,
          );

          expect(rawRemote.uploadedGpsBatches.length, equals(1));
          expect(
            rawRemote.uploadedGpsBatches.first
                .map((p) => p.timestamp.difference(origin).inSeconds)
                .toList(),
            equals([20, 10]),
          );

          final allAfter1 = await LocalDB.getPointsForSession(workoutId);
          final syncedOffsets1 = allAfter1
              .where((p) => p.isSynced)
              .map((p) => p.timestamp.difference(origin).inSeconds)
              .toList()
            ..sort();
          final unsyncedOffsets1 = allAfter1
              .where((p) => !p.isSynced)
              .map((p) => p.timestamp.difference(origin).inSeconds)
              .toList()
            ..sort();

          expect(
            syncedOffsets1,
            equals([10, 20]),
            reason:
                'Both uploaded rows (20s and 10s) must be acknowledged by exact persisted ID',
          );
          expect(
            unsyncedOffsets1,
            equals([5]),
            reason:
                'Un-uploaded older row T+5s must NOT be swept by upToTimestamp',
          );

          // Flush 2 drains remaining Isar backlog (ONLY T+5s).
          final drained = await coordinator.flushForFinalization(workoutId);
          expect(drained, isTrue);
          expect(rawRemote.uploadedGpsBatches.length, equals(2));
          expect(
            rawRemote.uploadedGpsBatches[1]
                .map((p) => p.timestamp.difference(origin).inSeconds)
                .toList(),
            equals([5]),
          );
          expect(
            await LocalDB.getUnsyncedGpsPointsForSession(workoutId),
            isEmpty,
          );
        },
      );

      test(
        'S2-C: mid-flight failure retains custody, blocks enqueue before drain, and retries exact rows cleanly',
        () async {
          final c = casesById['S2-C-partial-failure-retry-custody']!;
          final workoutId = c['workout_id'] as String;
          final points = (c['points'] as List).cast<Map<String, dynamic>>();

          final rawRemote = _ControlledRawTrackingRemote()
            ..shouldThrowGps = true;
          final processingRemote = _SpyProcessingRemote();
          final coordinator = WorkoutRecordingCoordinator(
            rawTracking: rawRemote,
            workoutRemote: _FakeWorkoutRemote(),
            processingRemote: processingRemote,
            currentUserId: () => 'user-s2',
          );
          addTearDown(coordinator.dispose);

          for (final pt in points) {
            coordinator.bufferRawGpsPoint(
              _pos(
                origin: origin,
                offsetSec: pt['offset_s'] as int,
                lat: (pt['lat'] as num).toDouble(),
                lng: (pt['lng'] as num).toDouble(),
              ),
              workoutId: workoutId,
            );
          }
          await coordinator.drainLocalWrites();
          coordinator.markRemoteWorkoutShellReady();

          final drainedOnOutage =
              await coordinator.flushForFinalization(workoutId);
          expect(drainedOnOutage, isFalse);
          expect(coordinator.pendingRawGpsPointCount, equals(3));
          expect(
            (await LocalDB.getUnsyncedGpsPointsForSession(workoutId)).length,
            equals(3),
          );
          // Mirror record_providers.dart:1024-1028 gate: enqueue NEVER runs while !drained.
          if (drainedOnOutage) {
            await coordinator.enqueueProcessingForSession(
              WorkoutSession(
                id: workoutId,
                userId: 'user-s2',
                activityType: 'walking',
                startedAt: origin,
                endedAt: origin.add(const Duration(seconds: 35)),
                durationSec: 35,
                movingTimeSec: 30,
                distanceKm: 0.05,
                steps: 0,
                avgSpeedKmh: 5.0,
                caloriesKcal: 3,
                mode: 'outdoor',
                createdAt: origin,
              ),
            );
          }
          expect(processingRemote.enqueuedWorkouts, isEmpty);

          // Recover transport and retry.
          rawRemote.shouldThrowGps = false;
          final drainedOnRetry =
              await coordinator.flushForFinalization(workoutId);
          expect(drainedOnRetry, isTrue);
          expect(coordinator.pendingRawGpsPointCount, equals(0));
          expect(
            await LocalDB.getUnsyncedGpsPointsForSession(workoutId),
            isEmpty,
          );
          expect(rawRemote.uploadedGpsBatches.length, equals(1));
          expect(
            rawRemote.uploadedGpsBatches.single
                .map((p) => p.timestamp.difference(origin).inSeconds)
                .toList(),
            equals([10, 20, 30]),
          );

          await coordinator.enqueueProcessingForSession(
            WorkoutSession(
              id: workoutId,
              userId: 'user-s2',
              activityType: 'walking',
              startedAt: origin,
              endedAt: origin.add(const Duration(seconds: 35)),
              durationSec: 35,
              movingTimeSec: 30,
              distanceKm: 0.05,
              steps: 0,
              avgSpeedKmh: 5.0,
              caloriesKcal: 3,
              mode: 'outdoor',
              createdAt: origin,
            ),
          );
          expect(processingRemote.enqueuedWorkouts, equals([workoutId]));
        },
      );

      test(
        'S2-D: same-timestamp conflicting coordinates acknowledge only uploaded row ID and preserve cross-workout isolation',
        () async {
          final c = casesById['S2-D-conflict-and-cross-workout-isolation']!;
          final workoutA = c['workout_a'] as String;
          final workoutB = c['workout_b'] as String;
          final uploadedA = c['workout_a_uploaded'] as Map<String, dynamic>;
          final conflictA =
              c['workout_a_conflict_inflight'] as Map<String, dynamic>;
          final pointsB =
              (c['workout_b_points'] as List).cast<Map<String, dynamic>>();

          // Seed Workout B unsynced points at identical timestamps.
          for (final pt in pointsB) {
            await LocalDB.saveRawGpsPoint(
              _localPoint(
                workoutId: workoutB,
                origin: origin,
                offsetSec: pt['offset_s'] as int,
                lat: (pt['lat'] as num).toDouble(),
                lng: (pt['lng'] as num).toDouble(),
              ),
            );
          }

          final rawRemote = _ControlledRawTrackingRemote();
          final coordinator = WorkoutRecordingCoordinator(
            rawTracking: rawRemote,
            workoutRemote: _FakeWorkoutRemote(),
            processingRemote: _SpyProcessingRemote(),
            currentUserId: () => 'user-s2',
          );
          addTearDown(coordinator.dispose);

          // Buffer Workout A point 1 (T+10s, lat=10.00010).
          coordinator.bufferRawGpsPoint(
            _pos(
              origin: origin,
              offsetSec: uploadedA['offset_s'] as int,
              lat: (uploadedA['lat'] as num).toDouble(),
              lng: (uploadedA['lng'] as num).toDouble(),
            ),
            workoutId: workoutA,
          );
          await coordinator.drainLocalWrites();

          final started = Completer<void>();
          final gate = Completer<void>();
          rawRemote.nextUploadStarted = started;
          rawRemote.nextUploadGate = gate;
          coordinator.markRemoteWorkoutShellReady();

          await started.future;

          // While A's first T+10s point is in-flight, a conflicting T+10s point persists to Isar.
          await LocalDB.saveRawGpsPoint(
            _localPoint(
              workoutId: workoutA,
              origin: origin,
              offsetSec: conflictA['offset_s'] as int,
              lat: (conflictA['lat'] as num).toDouble(),
              lng: (conflictA['lng'] as num).toDouble(),
            ),
          );

          gate.complete();
          await Future<void>.delayed(const Duration(milliseconds: 50));

          final unsyncedA1 =
              await LocalDB.getUnsyncedGpsPointsForSession(workoutA);
          final unsyncedB1 =
              await LocalDB.getUnsyncedGpsPointsForSession(workoutB);
          expect(
            unsyncedA1.map((p) => p.latitude).toList(),
            equals([(conflictA['lat'] as num).toDouble()]),
            reason:
                'Conflicting same-timestamp coordinate row was not uploaded and must stay unsynced',
          );
          expect(
            unsyncedB1.length,
            equals(2),
            reason: 'Workout B rows must remain untouched by Workout A ack',
          );

          // Flush remaining A backlog -> uploads conflicting row only, B still untouched.
          final drainedA = await coordinator.flushForFinalization(workoutA);
          expect(drainedA, isTrue);
          expect(
            await LocalDB.getUnsyncedGpsPointsForSession(workoutA),
            isEmpty,
          );
          expect(
            (await LocalDB.getUnsyncedGpsPointsForSession(workoutB)).length,
            equals(2),
          );
          expect(
            rawRemote.uploadedGpsBatches
                .expand((b) => b)
                .every((p) => p.workoutId == workoutA),
            isTrue,
          );
        },
      );

      test(
        'S2-E: local insert / ack race resolves exact persisted ID without sweeping un-uploaded older rows',
        () async {
          final c = casesById['S2-E-local-insert-ack-race']!;
          final workoutId = c['workout_id'] as String;
          final older = c['preexisting_isar_point'] as Map<String, dynamic>;
          final live = c['raced_live_point'] as Map<String, dynamic>;

          // Un-uploaded older point T+5s already sits in Isar.
          await LocalDB.saveRawGpsPoint(
            _localPoint(
              workoutId: workoutId,
              origin: origin,
              offsetSec: older['offset_s'] as int,
              lat: (older['lat'] as num).toDouble(),
              lng: (older['lng'] as num).toDouble(),
            ),
          );

          final allowLocalInsert = Completer<void>();
          final uploadCompleted = Completer<void>();
          final rawRemote = _ControlledRawTrackingRemote()
            ..nextUploadCompleted = uploadCompleted;

          final coordinator = WorkoutRecordingCoordinator(
            rawTracking: rawRemote,
            workoutRemote: _FakeWorkoutRemote(),
            processingRemote: _SpyProcessingRemote(),
            currentUserId: () => 'user-s2',
            persistGps: (point) async {
              await allowLocalInsert.future;
              await LocalDB.saveRawGpsPoint(point);
            },
          );
          addTearDown(coordinator.dispose);
          coordinator.markRemoteWorkoutShellReady();

          // Buffer T+10s: its Isar insert is blocked on allowLocalInsert.
          coordinator.bufferRawGpsPoint(
            _pos(
              origin: origin,
              offsetSec: live['offset_s'] as int,
              lat: (live['lat'] as num).toDouble(),
              lng: (live['lng'] as num).toDouble(),
            ),
            workoutId: workoutId,
          );

          final flush = coordinator.flushPendingRawTracking(
            workoutId: workoutId,
            force: true,
          );

          // Let the remote upload complete while the local insert is still blocked.
          await uploadCompleted.future;
          allowLocalInsert.complete();
          await flush;

          final allAfter = await LocalDB.getPointsForSession(workoutId);
          final syncedOffsets = allAfter
              .where((p) => p.isSynced)
              .map((p) => p.timestamp.difference(origin).inSeconds)
              .toList()
            ..sort();
          final unsyncedOffsets = allAfter
              .where((p) => !p.isSynced)
              .map((p) => p.timestamp.difference(origin).inSeconds)
              .toList()
            ..sort();

          expect(
            syncedOffsets,
            equals([10]),
            reason:
                'Live point T+10s must be acknowledged by exact persisted ID once insert completes',
          );
          expect(
            unsyncedOffsets,
            equals([5]),
            reason:
                'Un-uploaded older row T+5s must stay unsynced (never swept by upToTimestamp)',
          );
        },
      );
    },
    skip: !supportsBundledIsar,
  );
}
