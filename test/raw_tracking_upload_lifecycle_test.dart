import 'dart:async';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:isar/isar.dart';
import 'package:latlong2/latlong.dart';

import 'helpers/native_isar_library.dart';

class _FakeRawTrackingRemoteDataSource implements RawTrackingRemoteDataSource {
  final List<List<RawGpsPointPayload>> uploadedGpsBatches = [];
  final List<List<RawStepIntervalPayload>> uploadedStepBatches = [];
  bool shouldThrowGps = false;
  bool shouldThrowStep = false;
  int gpsSaveCalls = 0;
  int stepSaveCalls = 0;
  Completer<void>? nextStepUploadStarted;
  Completer<void>? nextStepUploadGate;
  Completer<void>? nextStepUploadCompleted;

  @override
  Future<void> saveRawGpsPoints(List<RawGpsPointPayload> points) async {
    gpsSaveCalls++;
    if (shouldThrowGps) {
      throw StateError('Simulated network timeout during raw GPS upload');
    }
    uploadedGpsBatches.add(List<RawGpsPointPayload>.from(points));
  }

  @override
  Future<void> saveRawStepIntervals(
    List<RawStepIntervalPayload> intervals,
  ) async {
    stepSaveCalls++;
    final started = nextStepUploadStarted;
    final gate = nextStepUploadGate;
    final completed = nextStepUploadCompleted;
    nextStepUploadStarted = null;
    nextStepUploadGate = null;
    nextStepUploadCompleted = null;
    if (started != null && !started.isCompleted) started.complete();
    if (gate != null) await gate.future;
    if (shouldThrowStep) {
      throw StateError('Simulated network timeout during step interval upload');
    }
    uploadedStepBatches.add(List<RawStepIntervalPayload>.from(intervals));
    if (completed != null && !completed.isCompleted) completed.complete();
  }
}

class _FakeWorkoutRemoteDataSource implements WorkoutRemoteDataSource {
  final List<String> createdShells = [];
  bool shellCreationThrows = false;
  int snapshotSaveCalls = 0;
  bool snapshotSaveThrows = false;

  @override
  Future<void> createSessionShell({
    required String id,
    required String userId,
    required String activityType,
    required String mode,
    required DateTime startedAt,
    required DateTime createdAt,
  }) async {
    if (shellCreationThrows) {
      throw StateError('Simulated error creating session shell');
    }
    createdShells.add(id);
  }

  @override
  Future<void> saveLiveRouteSnapshot({
    required String sessionId,
    required List<List<LatLng>> routeSegments,
    required bool shouldRequestRouteCorrection,
    required double? lastGpsGapDurationSec,
    required bool isGpsSignalWeak,
  }) async {
    snapshotSaveCalls++;
    if (snapshotSaveThrows) {
      throw StateError('Simulated snapshot upload failure');
    }
  }

  @override
  Future<void> saveSession(WorkoutSession session) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeWorkoutProcessingRemoteDataSource
    implements WorkoutProcessingRemoteDataSource {
  @override
  Future<String?> enqueueDeterministicJob({
    required String workoutId,
    required Map<String, dynamic> payload,
  }) async => 'job-123';

  @override
  Future<String?> enqueueRouteCorrectionJob({
    required String workoutId,
    required Map<String, dynamic> payload,
  }) async => 'job-456';

  @override
  Future<void> insertLog({
    required String workoutId,
    String? jobId,
    required String eventType,
    required String message,
    required Map<String, dynamic> payload,
    String logLevel = 'info',
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Position _createPosition({
  required double latitude,
  required double longitude,
  required DateTime timestamp,
  double accuracy = 4.0,
  double speed = 5.0,
}) {
  return Position(
    latitude: latitude,
    longitude: longitude,
    timestamp: timestamp,
    accuracy: accuracy,
    altitude: 10.0,
    altitudeAccuracy: 1.0,
    heading: 90.0,
    headingAccuracy: 1.0,
    speed: speed,
    speedAccuracy: 0.5,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeRawTrackingRemoteDataSource fakeRawTracking;
  late _FakeWorkoutRemoteDataSource fakeWorkoutRemote;
  late _FakeWorkoutProcessingRemoteDataSource fakeProcessingRemote;
  late WorkoutRecordingCoordinator coordinator;
  late bool failLocalGps;
  late int durableGpsCount;
  late DateTime snapshotNow;

  setUp(() {
    failLocalGps = false;
    durableGpsCount = 0;
    snapshotNow = DateTime.utc(2026, 1, 1);
    fakeRawTracking = _FakeRawTrackingRemoteDataSource();
    fakeWorkoutRemote = _FakeWorkoutRemoteDataSource();
    fakeProcessingRemote = _FakeWorkoutProcessingRemoteDataSource();
    coordinator = WorkoutRecordingCoordinator(
      rawTracking: fakeRawTracking,
      workoutRemote: fakeWorkoutRemote,
      processingRemote: fakeProcessingRemote,
      currentUserId: () => 'test-user-uuid',
      snapshotClock: () => snapshotNow,
      persistGps: (_) async {
        if (failLocalGps) throw StateError('Injected disk write failure');
        durableGpsCount++;
      },
      persistStep: (_) async {},
    );
  });

  tearDown(() {
    coordinator.dispose();
  });

  test(
    'raw GPS retains device receipt and quality metadata across retry',
    () async {
      final capturedAt = DateTime.utc(2025, 12, 31, 23, 59, 58);
      final receivedAt = snapshotNow;
      await coordinator.createRemoteWorkoutShell(
        sessionId: 'raw-metadata',
        startedAt: capturedAt,
        activityType: 'walking',
        mode: 'outdoor',
      );
      final position = Position(
        latitude: 10,
        longitude: 106,
        timestamp: capturedAt,
        accuracy: -1,
        altitude: 12,
        altitudeAccuracy: 2,
        heading: -1,
        headingAccuracy: 4,
        speed: -1,
        speedAccuracy: 0.5,
        isMocked: true,
      );
      coordinator.bufferRawGpsPoint(position, workoutId: 'raw-metadata');
      fakeRawTracking.shouldThrowGps = true;
      await coordinator.flushPendingRawTracking(
        workoutId: 'raw-metadata',
        force: true,
      );
      expect(coordinator.pendingRawGpsPointCount, 1);
      snapshotNow = snapshotNow.add(const Duration(minutes: 10));
      fakeRawTracking.shouldThrowGps = false;
      await coordinator.flushPendingRawTracking(
        workoutId: 'raw-metadata',
        force: true,
      );
      final json = fakeRawTracking.uploadedGpsBatches.single.single.toJson();
      expect(json['timestamp'], capturedAt.toIso8601String());
      expect(json['received_at'], receivedAt.toIso8601String());
      expect(json['heading_accuracy'], 4);
      expect(json['speed_accuracy'], 0.5);
      expect(json['altitude_accuracy'], 2);
      expect(json['is_mocked'], true);
      expect(json['speed'], -1);
      expect(json['heading'], -1);
      expect(json['accuracy'], -1);
      expect(coordinator.pendingRawGpsPointCount, 0);
    },
  );

  test('live route uploads are capped to 30 seconds even on failure', () async {
    await coordinator.createRemoteWorkoutShell(
      sessionId: 'snapshot-test',
      startedAt: snapshotNow,
      activityType: 'walking',
      mode: 'outdoor',
    );
    fakeWorkoutRemote.snapshotSaveThrows = true;
    void queueSnapshot() => coordinator.queueLiveRouteSnapshot(
      workoutId: 'snapshot-test',
      routeSegments: const [
        [LatLng(10, 106), LatLng(10.001, 106.001)],
      ],
      lastGpsGapDurationSec: 0,
      isGpsSignalWeak: false,
    );
    queueSnapshot();
    await Future<void>.delayed(Duration.zero);
    expect(fakeWorkoutRemote.snapshotSaveCalls, 1);
    snapshotNow = snapshotNow.add(const Duration(seconds: 5));
    for (var i = 0; i < 20; i++) {
      queueSnapshot();
      await coordinator.syncLiveRouteSnapshot(force: false);
    }
    expect(fakeWorkoutRemote.snapshotSaveCalls, 1);
    snapshotNow = snapshotNow.add(const Duration(seconds: 25));
    fakeWorkoutRemote.snapshotSaveThrows = false;
    queueSnapshot();
    await Future<void>.delayed(Duration.zero);
    expect(fakeWorkoutRemote.snapshotSaveCalls, 2);
    snapshotNow = snapshotNow.add(const Duration(seconds: 5));
    queueSnapshot();
    await Future<void>.delayed(Duration.zero);
    expect(fakeWorkoutRemote.snapshotSaveCalls, 2);
  });

  group('Raw tracking upload lifecycle and persistence resilience', () {
    test(
      'failed local writes block final save and are retried without loss',
      () async {
        failLocalGps = true;
        coordinator.bufferRawGpsPoint(
          _createPosition(
            latitude: 10.77,
            longitude: 106.69,
            timestamp: DateTime.utc(2026),
          ),
          workoutId: 'local-retry',
        );
        await expectLater(coordinator.drainLocalWrites(), throwsStateError);
        expect(durableGpsCount, 0);
        expect(coordinator.hasLocalStorageError, isTrue);
        failLocalGps = false;
        await coordinator.drainLocalWrites();
        expect(durableGpsCount, 1);
        expect(coordinator.hasLocalStorageError, isFalse);
        await coordinator.drainLocalWrites();
        expect(durableGpsCount, 1);
      },
    );
    test(
      'delayed shell creation holds buffered points in RAM and flushes on ready',
      () async {
        const sessionId = 'session-delayed-shell';
        final baseTime = DateTime.utc(2026, 4, 15, 8, 0, 0);

        // Buffer 5 points while remote shell is NOT ready
        for (var i = 0; i < 5; i++) {
          coordinator.bufferRawGpsPoint(
            _createPosition(
              latitude: 10.77 + i * 0.001,
              longitude: 106.69 + i * 0.001,
              timestamp: baseTime.add(Duration(seconds: i)),
            ),
            workoutId: sessionId,
          );
        }

        expect(coordinator.pendingRawGpsPointCount, equals(5));
        expect(fakeRawTracking.uploadedGpsBatches, isEmpty);

        // Explicit flush without shell ready does not upload
        await coordinator.flushPendingRawTracking(
          workoutId: sessionId,
          force: false,
        );
        expect(fakeRawTracking.uploadedGpsBatches, isEmpty);
        expect(coordinator.pendingRawGpsPointCount, equals(5));

        // Now remote shell becomes ready
        coordinator.markRemoteWorkoutShellReady();
        // Allow the unawaited flush inside markRemoteWorkoutShellReady to run
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(fakeRawTracking.uploadedGpsBatches.length, equals(1));
        expect(fakeRawTracking.uploadedGpsBatches.first.length, equals(5));
        expect(coordinator.pendingRawGpsPointCount, equals(0));
      },
    );

    test(
      'network upload failure retains buffered points without dropping data',
      () async {
        const sessionId = 'session-network-failure';
        final baseTime = DateTime.utc(2026, 4, 15, 8, 10, 0);

        coordinator.markRemoteWorkoutShellReady();
        fakeRawTracking.shouldThrowGps = true;

        for (var i = 0; i < 4; i++) {
          coordinator.bufferRawGpsPoint(
            _createPosition(
              latitude: 10.77 + i * 0.001,
              longitude: 106.69 + i * 0.001,
              timestamp: baseTime.add(Duration(seconds: i)),
            ),
            workoutId: sessionId,
          );
        }

        expect(coordinator.pendingRawGpsPointCount, equals(4));

        // Attempt flush - fails due to simulated network failure
        await coordinator.flushPendingRawTracking(
          workoutId: sessionId,
          force: true,
        );

        expect(fakeRawTracking.gpsSaveCalls, equals(1));
        expect(fakeRawTracking.uploadedGpsBatches, isEmpty);
        // Points MUST be retained in pending buffer!
        expect(coordinator.pendingRawGpsPointCount, equals(4));

        // Network recovers
        fakeRawTracking.shouldThrowGps = false;

        // Retry flush
        await coordinator.flushPendingRawTracking(
          workoutId: sessionId,
          force: true,
        );

        expect(fakeRawTracking.gpsSaveCalls, equals(2));
        expect(fakeRawTracking.uploadedGpsBatches.length, equals(1));
        expect(fakeRawTracking.uploadedGpsBatches.first.length, equals(4));
        expect(coordinator.pendingRawGpsPointCount, equals(0));
      },
    );

    test(
      'threshold auto-flush flushes batch of 24 points automatically',
      () async {
        const sessionId = 'session-threshold-flush';
        final baseTime = DateTime.utc(2026, 4, 15, 8, 20, 0);

        coordinator.markRemoteWorkoutShellReady();

        // Buffer 23 points (threshold is 24)
        for (var i = 0; i < 23; i++) {
          coordinator.bufferRawGpsPoint(
            _createPosition(
              latitude: 10.77 + i * 0.0001,
              longitude: 106.69 + i * 0.0001,
              timestamp: baseTime.add(Duration(seconds: i)),
            ),
            workoutId: sessionId,
          );
        }

        // No auto-flush yet
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(coordinator.pendingRawGpsPointCount, equals(23));
        expect(fakeRawTracking.uploadedGpsBatches, isEmpty);

        // Buffer the 24th point -> triggers auto-flush
        coordinator.bufferRawGpsPoint(
          _createPosition(
            latitude: 10.7724,
            longitude: 106.6924,
            timestamp: baseTime.add(const Duration(seconds: 24)),
          ),
          workoutId: sessionId,
        );

        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(fakeRawTracking.uploadedGpsBatches.length, equals(1));
        expect(fakeRawTracking.uploadedGpsBatches.first.length, equals(24));
        expect(coordinator.pendingRawGpsPointCount, equals(0));
      },
    );

    test(
      'step interval buffering and failure retry mirrors GPS point resilience',
      () async {
        const sessionId = 'session-step-intervals';
        final baseTime = DateTime.utc(2026, 4, 15, 8, 30, 0);

        coordinator.markRemoteWorkoutShellReady();
        fakeRawTracking.shouldThrowStep = true;

        coordinator.bufferRawStepInterval(
          15,
          startedAt: baseTime,
          workoutId: sessionId,
          observationTime: baseTime.add(const Duration(seconds: 8)),
          deviceSource: 'forestOak',
        );
        coordinator.bufferRawStepInterval(
          22,
          startedAt: baseTime.add(const Duration(seconds: 10)),
          workoutId: sessionId,
          observationTime: baseTime.add(const Duration(seconds: 20)),
          deviceSource: 'iosCoreMotion',
        );

        expect(coordinator.pendingRawStepIntervalCount, equals(2));

        // Attempt forced flush with network error
        await coordinator.flushPendingRawTracking(
          workoutId: sessionId,
          force: true,
        );
        expect(fakeRawTracking.stepSaveCalls, equals(1));
        expect(fakeRawTracking.uploadedStepBatches, isEmpty);
        expect(coordinator.pendingRawStepIntervalCount, equals(2));

        // Recover and retry
        fakeRawTracking.shouldThrowStep = false;
        await coordinator.flushPendingRawTracking(
          workoutId: sessionId,
          force: true,
        );

        expect(fakeRawTracking.stepSaveCalls, equals(2));
        expect(fakeRawTracking.uploadedStepBatches.length, equals(1));
        expect(fakeRawTracking.uploadedStepBatches.first.length, equals(2));
        final uploaded = fakeRawTracking.uploadedStepBatches.single;
        expect(uploaded.map((e) => e.deviceSource), [
          'forestOak',
          'iosCoreMotion',
        ]);
        expect(
          uploaded.first.intervalEnd,
          baseTime.add(const Duration(seconds: 8)),
        );
        expect(uploaded.last.intervalStart, uploaded.first.intervalEnd);
        expect(
          uploaded.last.intervalEnd,
          baseTime.add(const Duration(seconds: 20)),
        );
        expect(coordinator.pendingRawStepIntervalCount, equals(0));
      },
    );

    test(
      'forced flush flushes remaining sub-threshold points at workout completion',
      () async {
        const sessionId = 'session-finish-flush';
        final baseTime = DateTime.utc(2026, 4, 15, 8, 40, 0);

        coordinator.markRemoteWorkoutShellReady();

        // Buffer only 3 points (well below threshold 24)
        for (var i = 0; i < 3; i++) {
          coordinator.bufferRawGpsPoint(
            _createPosition(
              latitude: 10.77 + i * 0.001,
              longitude: 106.69 + i * 0.001,
              timestamp: baseTime.add(Duration(seconds: i)),
            ),
            workoutId: sessionId,
          );
        }

        expect(coordinator.pendingRawGpsPointCount, equals(3));
        expect(fakeRawTracking.uploadedGpsBatches, isEmpty);

        // Emulate workout finalization: await forced flush
        await coordinator.flushPendingRawTracking(
          workoutId: sessionId,
          force: true,
        );

        expect(fakeRawTracking.uploadedGpsBatches.length, equals(1));
        expect(fakeRawTracking.uploadedGpsBatches.first.length, equals(3));
        expect(coordinator.pendingRawGpsPointCount, equals(0));

        // Disposal after flush cleanly terminates without error
        coordinator.dispose();
        expect(coordinator.pendingRawGpsPointCount, equals(0));
      },
    );

    test(
      'simultaneous forced flush calls serialize cleanly without double-flushing',
      () async {
        const sessionId = 'session-concurrent-flush';
        final baseTime = DateTime.utc(2026, 4, 15, 8, 50, 0);

        coordinator.markRemoteWorkoutShellReady();

        for (var i = 0; i < 6; i++) {
          coordinator.bufferRawGpsPoint(
            _createPosition(
              latitude: 10.77 + i * 0.001,
              longitude: 106.69 + i * 0.001,
              timestamp: baseTime.add(Duration(seconds: i)),
            ),
            workoutId: sessionId,
          );
        }

        expect(coordinator.pendingRawGpsPointCount, equals(6));

        // Launch 3 simultaneous flushPendingRawTracking calls
        await Future.wait([
          coordinator.flushPendingRawTracking(
            workoutId: sessionId,
            force: true,
          ),
          coordinator.flushPendingRawTracking(
            workoutId: sessionId,
            force: true,
          ),
          coordinator.flushPendingRawTracking(
            workoutId: sessionId,
            force: true,
          ),
        ]);

        // Exactly 1 upload batch occurred, remaining calls safely observed buffer drained
        expect(fakeRawTracking.uploadedGpsBatches.length, equals(1));
        expect(fakeRawTracking.uploadedGpsBatches.first.length, equals(6));
        expect(coordinator.pendingRawGpsPointCount, equals(0));
      },
    );

    test('owner switch blocks uploads from the former recording', () async {
      var currentOwner = 'owner-a';
      final guarded = WorkoutRecordingCoordinator(
        rawTracking: fakeRawTracking,
        workoutRemote: fakeWorkoutRemote,
        processingRemote: fakeProcessingRemote,
        currentUserId: () => currentOwner,
        persistGps: (_) async {},
        persistStep: (_) async {},
      );
      addTearDown(guarded.dispose);
      guarded.markRemoteWorkoutShellReady();
      guarded.bufferRawGpsPoint(
        _createPosition(
          latitude: 10,
          longitude: 106,
          timestamp: DateTime.utc(2026, 4, 15),
        ),
        workoutId: 'recording-a',
      );

      currentOwner = 'owner-b';
      await guarded.flushPendingRawTracking(
        workoutId: 'recording-a',
        force: true,
      );
      expect(fakeRawTracking.uploadedGpsBatches, isEmpty);
      expect(guarded.pendingRawGpsPointCount, 1);

      currentOwner = 'owner-a';
      await guarded.flushPendingRawTracking(
        workoutId: 'recording-a',
        force: true,
      );
      expect(
        fakeRawTracking.uploadedGpsBatches.single.single.workoutId,
        'recording-a',
      );
      expect(guarded.pendingRawGpsPointCount, 0);
    });
  });

  group('Exact local step interval acknowledgments (isolated Isar)', () {
    late Directory tempDir;
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    const workoutA = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    const workoutB = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
    final origin = DateTime.utc(2026, 4, 15, 9);

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('aetron-step-ack-');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
      await initializeBundledIsar();
      await LocalDB.init();
    });

    setUp(() async {
      final isar = Isar.getInstance()!;
      await isar.writeTxn(() async => isar.clear());
    });

    tearDownAll(() async {
      await Isar.getInstance()?.close();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      await tempDir.delete(recursive: true);
    });

    LocalStepInterval localStep({
      required String sessionId,
      required int start,
      required int end,
      required int count,
    }) => LocalStepInterval()
      ..sessionId = sessionId
      ..intervalStart = origin.add(Duration(seconds: start))
      ..intervalEnd = origin.add(Duration(seconds: end))
      ..stepsCount = count
      ..deviceSource = 'native_steps';

    WorkoutRecordingCoordinator durableCoordinator({
      Future<void> Function(LocalStepInterval)? persistStep,
      Future<void> Function(LocalGPSPoint)? persistGps,
    }) {
      final result = WorkoutRecordingCoordinator(
        rawTracking: fakeRawTracking,
        workoutRemote: fakeWorkoutRemote,
        processingRemote: fakeProcessingRemote,
        currentUserId: () => 'test-user-uuid',
        persistStep: persistStep,
        persistGps: persistGps,
      );
      addTearDown(result.dispose);
      result.markRemoteWorkoutShellReady();
      return result;
    }

    test(
      'uploaded step ID leaves older and same-end rows unacknowledged',
      () async {
        final older = localStep(
          sessionId: workoutA,
          start: 5,
          end: 10,
          count: 11,
        );
        final foreign = localStep(
          sessionId: workoutB,
          start: 0,
          end: 10,
          count: 13,
        );
        await LocalDB.saveRawStepInterval(older);
        await LocalDB.saveRawStepInterval(foreign);

        final recording = durableCoordinator();
        recording.bufferRawStepInterval(
          7,
          startedAt: origin,
          workoutId: workoutA,
          observationTime: origin.add(const Duration(seconds: 10)),
        );
        await recording.flushPendingRawTracking(
          workoutId: workoutA,
          force: true,
        );

        expect(fakeRawTracking.uploadedStepBatches.length, 1);
        expect(fakeRawTracking.uploadedStepBatches.single.single.stepsCount, 7);
        final unsyncedA = await LocalDB.getUnsyncedStepIntervalsForSession(
          workoutA,
        );
        final unsyncedB = await LocalDB.getUnsyncedStepIntervalsForSession(
          workoutB,
        );
        expect(unsyncedA.map((interval) => interval.id), [older.id]);
        expect(unsyncedB.map((interval) => interval.id), [foreign.id]);

        await recording.flushPendingRawTracking(
          workoutId: workoutA,
          force: true,
        );
        expect(fakeRawTracking.uploadedStepBatches.length, 2);
        expect(fakeRawTracking.uploadedStepBatches.last.single.stepsCount, 11);
        expect(
          await LocalDB.getUnsyncedStepIntervalsForSession(workoutA),
          isEmpty,
        );
        expect(
          (await LocalDB.getUnsyncedStepIntervalsForSession(
            workoutB,
          )).single.id,
          foreign.id,
        );
      },
    );

    test(
      'remote step upload waits for durable local insert before sending',
      () async {
        final older = localStep(
          sessionId: workoutA,
          start: 1,
          end: 5,
          count: 4,
        );
        await LocalDB.saveRawStepInterval(older);
        final insertGate = Completer<void>();
        final uploadCompleted = Completer<void>();
        fakeRawTracking.nextStepUploadCompleted = uploadCompleted;
        final recording = durableCoordinator(
          persistStep: (interval) async {
            await insertGate.future;
            await LocalDB.saveRawStepInterval(interval);
          },
        );
        recording.bufferRawStepInterval(
          8,
          startedAt: origin,
          workoutId: workoutA,
          observationTime: origin.add(const Duration(seconds: 10)),
        );
        final flush = recording.flushPendingRawTracking(
          workoutId: workoutA,
          force: true,
        );
        await Future<void>.delayed(Duration.zero);
        expect(uploadCompleted.isCompleted, isFalse);
        expect(
          (await LocalDB.getUnsyncedStepIntervalsForSession(
            workoutA,
          )).map((interval) => interval.id),
          [older.id],
        );
        insertGate.complete();
        await flush;
        expect(uploadCompleted.isCompleted, isTrue);
        expect(
          (await LocalDB.getUnsyncedStepIntervalsForSession(
            workoutA,
          )).map((interval) => interval.id),
          [older.id],
        );
        expect(recording.pendingRawStepIntervalCount, 0);
      },
    );

    test(
      'failed local GPS and step writes remain in memory without remote upload',
      () async {
        var persistFails = true;
        final recording = durableCoordinator(
          persistGps: (point) async {
            if (persistFails) throw StateError('disk unavailable');
            await LocalDB.saveRawGpsPoint(point);
          },
          persistStep: (interval) async {
            if (persistFails) throw StateError('disk unavailable');
            await LocalDB.saveRawStepInterval(interval);
          },
        );
        recording.bufferRawGpsPoint(
          _createPosition(latitude: 10, longitude: 106, timestamp: origin),
          workoutId: workoutA,
        );
        recording.bufferRawStepInterval(
          5,
          startedAt: origin,
          workoutId: workoutA,
          observationTime: origin.add(const Duration(seconds: 3)),
        );
        await recording.flushPendingRawTracking(
          workoutId: workoutA,
          force: true,
        );
        expect(recording.pendingRawGpsPointCount, 1);
        expect(recording.pendingRawStepIntervalCount, 1);
        expect(recording.hasLocalStorageError, isTrue);

        persistFails = false;
        await recording.drainLocalWrites();
        await recording.flushPendingRawTracking(
          workoutId: workoutA,
          force: true,
        );
        expect(recording.pendingRawGpsPointCount, 0);
        expect(recording.pendingRawStepIntervalCount, 0);
        expect(await LocalDB.getUnsyncedGpsPointsForSession(workoutA), isEmpty);
        expect(
          await LocalDB.getUnsyncedStepIntervalsForSession(workoutA),
          isEmpty,
        );
      },
    );

    test(
      'reset during in-flight step upload cannot acknowledge next workout',
      () async {
        final started = Completer<void>();
        final uploadGate = Completer<void>();
        fakeRawTracking.nextStepUploadStarted = started;
        fakeRawTracking.nextStepUploadGate = uploadGate;
        final recording = durableCoordinator();
        recording.bufferRawStepInterval(
          6,
          startedAt: origin,
          workoutId: workoutA,
          observationTime: origin.add(const Duration(seconds: 6)),
        );
        await recording.drainLocalWrites();

        final firstFlush = recording.flushPendingRawTracking(
          workoutId: workoutA,
          force: true,
        );
        await started.future;
        recording.reset();
        recording.markRemoteWorkoutShellReady();
        recording.bufferRawStepInterval(
          9,
          startedAt: origin,
          workoutId: workoutB,
          observationTime: origin.add(const Duration(seconds: 9)),
        );
        await recording.drainLocalWrites();
        uploadGate.complete();
        await firstFlush;

        expect(recording.pendingRawStepIntervalCount, 1);
        expect(
          (await LocalDB.getUnsyncedStepIntervalsForSession(workoutA)).length,
          1,
        );
        await recording.flushPendingRawTracking(
          workoutId: workoutB,
          force: true,
        );
        expect(recording.pendingRawStepIntervalCount, 0);
        expect(
          await LocalDB.getUnsyncedStepIntervalsForSession(workoutB),
          isEmpty,
        );
        expect(
          (await LocalDB.getUnsyncedStepIntervalsForSession(workoutA)).length,
          1,
        );
        expect(
          fakeRawTracking.uploadedStepBatches
              .expand((batch) => batch)
              .map((interval) => interval.workoutId),
          [workoutA, workoutB],
        );
      },
    );

    test(
      'concurrent forced steps backlog flushes upload one exact batch',
      () async {
        await LocalDB.saveRawStepInterval(
          localStep(sessionId: workoutA, start: 0, end: 10, count: 5),
        );
        final started = Completer<void>();
        final gate = Completer<void>();
        fakeRawTracking.nextStepUploadStarted = started;
        fakeRawTracking.nextStepUploadGate = gate;
        final recording = durableCoordinator();

        final first = recording.flushPendingRawTracking(
          workoutId: workoutA,
          force: true,
        );
        await started.future;
        final second = recording.flushPendingRawTracking(
          workoutId: workoutA,
          force: true,
        );
        gate.complete();
        await Future.wait([first, second]);

        expect(fakeRawTracking.uploadedStepBatches.length, 1);
        expect(
          await LocalDB.getUnsyncedStepIntervalsForSession(workoutA),
          isEmpty,
        );
      },
    );
  });
}
