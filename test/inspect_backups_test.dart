import 'dart:ffi';
import 'dart:io';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (Platform.isMacOS) {
      final pubCacheLib = File(
        '${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib',
      );
      if (pubCacheLib.existsSync()) {
        await Isar.initializeIsarCore(
          libraries: {
            Abi.macosArm64: pubCacheLib.path,
            Abi.macosX64: pubCacheLib.path,
          },
        );
      }
    }
  });


  test('Inspect a synthetic Isar backup with workout, GPS and step records',
      () async {
    // All IDs, locations and timestamps below are authored for this test.
    const first = 'synthetic-workout-a';
    const second = 'synthetic-workout-b';
    final start = DateTime.utc(2000, 1, 1);
    final root = Directory.systemTemp.createTempSync('synthetic_isar_backup_');
    final source = Directory(p.join(root.path, 'source'))..createSync();
    final backup = Directory(p.join(root.path, 'backup'))..createSync();
    final inspection = Directory(p.join(root.path, 'inspection'))..createSync();
    const schemas = [
      LocalWorkoutSchema,
      LocalGPSPointSchema,
      LocalStepIntervalSchema,
    ];

    LocalWorkout workout(String session) => LocalWorkout()
      ..sessionId = session
      ..userId = 'synthetic-user'
      ..activityType = 'Walking'
      ..startedAt = start
      ..endedAt = start.add(const Duration(seconds: 10))
      ..createdAt = start;

    LocalGPSPoint point(String session, int second) => LocalGPSPoint()
      ..sessionId = session
      ..timestamp = start.add(Duration(seconds: second))
      ..latitude = 1.0
      ..longitude = 1.0
      ..confidence = 'synthetic';

    LocalStepInterval interval(String session, int count) => LocalStepInterval()
      ..sessionId = session
      ..intervalStart = start
      ..intervalEnd = start.add(const Duration(seconds: 5))
      ..stepsCount = count
      ..deviceSource = 'synthetic';

    try {
      final created = await Isar.open(
        schemas, directory: source.path, name: 'default', inspector: false,
      );
      try {
        await created.writeTxn(() async {
          await created.localWorkouts.putAll([workout(first), workout(second)]);
          await created.localGPSPoints.putAll([
            point(first, 0), point(first, 1), point(second, 2),
          ]);
          await created.localStepIntervals.putAll([
            interval(first, 4), interval(second, 7),
          ]);
        });
      } finally {
        await created.close();
      }

      File(p.join(source.path, 'default.isar'))
          .copySync(p.join(backup.path, 'synthetic.bak'));
      final files = backup.listSync().whereType<File>().where(
        (file) => file.path.endsWith('.isar') || file.path.endsWith('.bak'),
      ).toList();
      expect(files.length, 1);

      final foundWorkouts = <String>{};
      final gpsCounts = <String, int>{};
      final stepCounts = <String, int>{};
      for (final file in files) {
        file.copySync(p.join(inspection.path, 'default.isar'));
        final isar = await Isar.open(
          schemas, directory: inspection.path, name: 'default', inspector: false,
        );
        try {
          final workouts = await isar.localWorkouts.where().findAll();
          final gpsPoints = await isar.localGPSPoints.where().findAll();
          final steps = await isar.localStepIntervals.where().findAll();
          foundWorkouts.addAll(workouts.map((w) => w.sessionId));
          for (final point in gpsPoints) {
            gpsCounts.update(point.sessionId, (count) => count + 1,
                ifAbsent: () => 1);
          }
          for (final step in steps) {
            stepCounts.update(step.sessionId, (count) => count + step.stepsCount,
                ifAbsent: () => step.stepsCount);
          }
        } finally {
          await isar.close();
        }
      }

      expect(foundWorkouts, {first, second});
      expect(gpsCounts, {first: 2, second: 1});
      expect(stepCounts, {first: 4, second: 7});
    } finally {
      root.deleteSync(recursive: true);
    }
  }, tags: 'external-data');
}
