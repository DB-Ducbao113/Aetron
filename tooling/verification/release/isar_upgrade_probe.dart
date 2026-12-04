// Copy into test/ in both detached checkouts and run with flutter test.
import 'dart:ffi';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';

const _route = '[[{"lat":1.01,"lng":2.01},{"lat":1.02,"lng":2.02}]]';
const _pendingId = 'aetron-release-pending';
const _owner = 'aetron-release-owner';
final _time = DateTime.utc(2026, 12, 1);

LocalWorkout _workout(
  String id, {
  String owner = _owner,
  bool synced = false,
}) => LocalWorkout()
  ..sessionId = id
  ..userId = owner
  ..activityType = 'walking'
  ..startedAt = _time
  ..endedAt = _time.add(const Duration(minutes: 2))
  ..createdAt = _time
  ..durationSec = 120
  ..distanceKm = 0.12
  ..steps = 150
  ..filteredRouteJson = _route
  ..isSynced = synced;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const phase = String.fromEnvironment('AETRON_UPGRADE_PROBE');

  test(
    'transfer a synthetic workout database between release revisions',
    () async {
      expect(phase, isIn(['seed', 'verify']));
      final directory = Directory(Platform.environment['AETRON_UPGRADE_DB']!);
      final cache =
          Platform.environment['PUB_CACHE'] ??
          '${Platform.environment['HOME']}/.pub-cache';
      final lib =
          '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
      expect(File(lib).existsSync(), isTrue);
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
      addTearDown(() async {
        await Isar.getInstance()?.close();
        messenger.setMockMethodCallHandler(channel, null);
      });

      final isarFile = File('${directory.path}/default.isar');
      expect(isarFile.existsSync(), phase == 'verify');
      await Isar.initializeIsarCore(
        libraries: {Abi.macosArm64: lib, Abi.macosX64: lib},
      );
      await LocalDB.init();
      final isar = Isar.getInstance()!;
      expect(isar.directory, directory.path);

      if (phase == 'seed') {
        await LocalDB.saveSession(
          _workout('aetron-release-synced', synced: true),
        );
        await LocalDB.saveSession(_workout(_pendingId));
        await LocalDB.saveSession(
          _workout('aetron-release-other', owner: 'aetron-release-other-owner'),
        );
        await LocalDB.saveRawGpsPoint(
          LocalGPSPoint()
            ..sessionId = _pendingId
            ..timestamp = _time
            ..latitude = 1.01
            ..longitude = 2.01
            ..confidence = 'high',
        );
        await LocalDB.saveRawStepInterval(
          LocalStepInterval()
            ..sessionId = _pendingId
            ..intervalStart = _time
            ..intervalEnd = _time.add(const Duration(seconds: 10))
            ..stepsCount = 20,
        );
      }

      final rows = await LocalDB.getSessionsByUser(_owner);
      expect(
        rows.map((row) => row.sessionId),
        unorderedEquals(['aetron-release-synced', _pendingId]),
      );
      for (final row in rows) {
        expect(row.toEntity().filteredRouteJson, _route);
        expect(row.distanceKm, 0.12);
        expect(row.steps, 150);
        expect(row.isSynced, row.sessionId != _pendingId);
      }
      expect(isar.localWorkouts.countSync(), 3);
      final gps = await LocalDB.getUnsyncedGpsPointsForSession(_pendingId);
      expect(gps.single.timestamp.toUtc(), _time);
      expect(gps.single.longitude, 2.01);
      final steps = await LocalDB.getUnsyncedStepIntervalsForSession(
        _pendingId,
      );
      expect(steps.single.stepsCount, 20);
      expect(await LocalDB.getSessionIdsWithUnsyncedRawTracking(), [
        _pendingId,
      ]);
    },
  );
}
