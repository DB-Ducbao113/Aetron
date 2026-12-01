import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:isar/isar.dart';

final _epoch = DateTime.utc(2026, 1, 1);

Position _fix(int seconds, {double latitude = 10}) => Position(
  latitude: latitude,
  longitude: 106,
  timestamp: _epoch.add(Duration(seconds: seconds)),
  accuracy: 4,
  altitude: 10,
  altitudeAccuracy: 1,
  heading: 90,
  headingAccuracy: 1,
  speed: 2,
  speedAccuracy: 0.5,
);

class _Transport implements RawTrackingRemoteDataSource {
  final attempts = <List<RawGpsPointPayload>>[];
  final cloudKeys = <(String, DateTime, double, double)>{};
  final entered = Completer<void>();
  final release = Completer<void>();
  bool deferFirst = false;
  bool failAfterFirstMember = false;

  static (String, DateTime, double, double) _key(RawGpsPointPayload p) =>
      (p.workoutId, p.timestamp, p.latitude, p.longitude);

  @override
  Future<void> saveRawGpsPoints(List<RawGpsPointPayload> points) async {
    attempts.add(List.of(points));
    if (attempts.length == 1) {
      entered.complete();
      if (deferFirst) await release.future;
      if (failAfterFirstMember) {
        cloudKeys.add(_key(points.first));
        throw StateError('synthetic failure after one committed member');
      }
    }
    cloudKeys.addAll(points.map(_key));
  }

  @override
  Future<void> saveRawStepIntervals(List<RawStepIntervalPayload> _) async {}

  bool has(String session, Position fix) =>
      cloudKeys.contains((session, fix.timestamp, fix.latitude, fix.longitude));
}

class _UnusedWorkoutRemote implements WorkoutRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedProcessingRemote implements WorkoutProcessingRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Scenario {
  _Scenario(this.session) {
    coordinator = _open();
  }

  final String session;
  final transport = _Transport();
  late WorkoutRecordingCoordinator coordinator;

  WorkoutRecordingCoordinator _open() {
    final instance = WorkoutRecordingCoordinator(
      rawTracking: transport,
      workoutRemote: _UnusedWorkoutRemote(),
      processingRemote: _UnusedProcessingRemote(),
      currentUserId: () => 'synthetic-owner',
    );
    instance.markRemoteWorkoutShellReady();
    addTearDown(instance.dispose);
    return instance;
  }

  void buffer(Position fix) =>
      coordinator.bufferRawGpsPoint(fix, workoutId: session);

  Future<void> flush() =>
      coordinator.flushPendingRawTracking(workoutId: session, force: true);

  Future<List<LocalGPSPoint>> rows() => LocalDB.getPointsForSession(session);

  void restartCoordinator() {
    coordinator.dispose();
    coordinator = _open();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUpAll(() async {
    final lib = Platform.environment['P6_ISAR_NATIVE_LIB'];
    expect(
      lib,
      isNotNull,
      reason: 'Set P6_ISAR_NATIVE_LIB to the host Isar binary',
    );
    await Isar.initializeIsarCore(libraries: {Abi.current(): lib!});
    temp = await Directory.systemTemp.createTemp('aetron-p6-ack-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => temp.path);
    await LocalDB.init();
    expect(Isar.getInstance()!.directory, temp.path);
  });

  tearDownAll(() async {
    await Isar.getInstance()?.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    await temp.delete(recursive: true);
  });

  test(
    'S2-01 every member of the unsorted successful batch is acknowledged',
    () async {
      final s = _Scenario('s2-unsorted');
      s.buffer(_fix(20));
      s.buffer(_fix(10));
      await s.coordinator.drainLocalWrites();
      final ids = [for (final p in await s.rows()) p.id];
      expect(ids.toSet(), hasLength(2));
      await s.flush();
      final uploaded = s.transport.attempts.single;
      expect(uploaded.map((p) => p.timestamp), [
        _fix(20).timestamp,
        _fix(10).timestamp,
      ]);
      expect(
        [
          for (final p in (await s.rows()))
            if (p.isSynced) p.id,
        ],
        ids,
        reason: 'both distinct persisted IDs were in the successful snapshot',
      );
    },
  );

  test(
    'S2-02 an older arrival during a successful upload survives coordinator restart',
    () async {
      final s = _Scenario('s2-delayed');
      final sent = _fix(20);
      final delayed = _fix(5);
      s.transport.deferFirst = true;
      s.buffer(sent);
      await s.coordinator.drainLocalWrites();
      final inflight = s.flush();
      await s.transport.entered.future;
      s.buffer(delayed);
      await s.coordinator.drainLocalWrites();
      s.transport.release.complete();
      await inflight;
      final before = await s.rows();
      expect(s.transport.has(s.session, sent), isTrue);
      expect(s.transport.has(s.session, delayed), isFalse);
      final delayedRow = before.singleWhere(
        (p) => p.timestamp.isAtSameMomentAs(delayed.timestamp),
      );
      s.restartCoordinator();
      final ready = await s.coordinator.flushForFinalization(s.session);
      expect(
        {
          'premature local ack': delayedRow.isSynced,
          'drain reported complete': ready,
          'cloud contains delayed point': s.transport.has(s.session, delayed),
        },
        {
          'premature local ack': false,
          'drain reported complete': true,
          'cloud contains delayed point': true,
        },
      );
    },
  );

  test(
    'S2-03 equal-stamp conflicting coordinates require separate acknowledgments',
    () async {
      final s = _Scenario('s2-conflict');
      final sent = _fix(20);
      final conflict = _fix(20, latitude: 10.00002);
      s.transport.deferFirst = true;
      s.buffer(sent);
      await s.coordinator.drainLocalWrites();
      final inflight = s.flush();
      await s.transport.entered.future;
      s.buffer(conflict);
      await s.coordinator.drainLocalWrites();
      final other = _Scenario('s2-other-workout');
      other.buffer(sent);
      await other.coordinator.drainLocalWrites();
      s.transport.release.complete();
      await inflight;
      final rows = {for (final p in await s.rows()) p.latitude: p.isSynced};
      expect((await other.rows()).single.isSynced, isFalse);
      expect(s.transport.has(s.session, conflict), isFalse);
      expect(rows, {sent.latitude: true, conflict.latitude: false});
    },
  );

  test(
    'S2-04 partial remote success leaves the whole unacknowledged batch retryable',
    () async {
      final s = _Scenario('s2-partial');
      s.transport.failAfterFirstMember = true;
      s.buffer(_fix(10));
      s.buffer(_fix(20));
      await s.coordinator.drainLocalWrites();
      await s.flush();
      expect(s.transport.cloudKeys, hasLength(1));
      expect(s.coordinator.pendingRawGpsPointCount, 2);
      expect((await s.rows()).map((p) => p.isSynced), [false, false]);
      expect(await s.coordinator.flushForFinalization(s.session), isTrue);
      expect(s.transport.attempts.map((batch) => batch.length), [2, 2]);
      expect(s.transport.cloudKeys, hasLength(2));
      expect((await s.rows()).map((p) => p.isSynced), [true, true]);
    },
  );
}
