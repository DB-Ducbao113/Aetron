import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';

import '../../../test/helpers/native_isar_library.dart';

void main() {
  test('read copied synthetic simulator Isar with actual engine', () async {
    final directory = Platform.environment['AETRON_QA_ISAR_DIR']!;
    final output = Platform.environment['AETRON_QA_ISAR_OUTPUT']!;
    await initializeBundledIsar();
    final isar = await Isar.open(
      [LocalWorkoutSchema, LocalGPSPointSchema, LocalStepIntervalSchema],
      directory: directory,
      inspector: false,
    );
    try {
      final workouts = await isar.localWorkouts.where().findAll();
      final gps = await isar.localGPSPoints.where().findAll();
      final steps = await isar.localStepIntervals.where().findAll();
      final ids = workouts.map((w) => w.sessionId).toSet();
      expect(ids.length, workouts.length, reason: 'no duplicate session UUID');
      final rawOutput = Platform.environment['AETRON_QA_ISAR_RAW_OUTPUT'];
      if (rawOutput != null) {
        File(rawOutput).writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert({
            'workout_ids': ids.toList()..sort(),
            'gps_by_session': {
              for (final id in gps.map((p) => p.sessionId).toSet())
                id: gps.where((p) => p.sessionId == id).length,
            },
            'steps_by_session': {
              for (final id in steps.map((p) => p.sessionId).toSet())
                id: steps.where((p) => p.sessionId == id).length,
            },
          }),
        );
      }
      for (final w in workouts) {
        expect(w.distanceKm, isNonNegative);
        expect(w.distanceKm.isFinite, isTrue);
        expect(w.movingTimeSec, inInclusiveRange(0, w.durationSec));
      }
      File(output).writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert([
          for (final w in workouts)
            {
              'id': w.sessionId,
              'owner': w.userId,
              'activity': w.activityType,
              'distance_km': w.distanceKm,
              'duration_sec': w.durationSec,
              'moving_time_sec': w.movingTimeSec,
              'steps': w.steps,
              'avg_speed_kmh': w.avgSpeedKmh,
              'calories_kcal': w.caloriesKcal,
              'synced': w.isSynced,
              'raw_gps_rows': gps
                  .where((p) => p.sessionId == w.sessionId)
                  .length,
              'unsynced_gps_rows': gps
                  .where((p) => p.sessionId == w.sessionId && !p.isSynced)
                  .length,
              'raw_step_rows': steps
                  .where((p) => p.sessionId == w.sessionId)
                  .length,
              'audit': jsonDecode(w.routeMatchMetricsJson),
            },
        ]),
      );
    } finally {
      await isar.close();
    }
  }, skip: Platform.environment['AETRON_QA_ISAR_DIR'] == null);
}
