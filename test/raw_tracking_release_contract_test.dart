import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('release gate uses actual raw tracking serializer field names', () {
    final instant = DateTime.utc(2026, 12, 7);
    final gps = RawGpsPointPayload(
      workoutId: 'synthetic-contract',
      timestamp: instant,
      latitude: 1,
      longitude: 2,
    ).toJson();
    final steps = RawStepIntervalPayload(
      workoutId: 'synthetic-contract',
      intervalStart: instant,
      intervalEnd: instant.add(const Duration(seconds: 1)),
      stepsCount: 1,
    ).toJson();
    expect(
      gps.keys,
      unorderedEquals([
        'workout_id',
        'timestamp',
        'latitude',
        'longitude',
        'altitude',
        'speed',
        'accuracy',
        'heading',
        'device_source',
        'received_at',
        'heading_accuracy',
        'speed_accuracy',
        'altitude_accuracy',
        'is_mocked',
      ]),
    );
    expect(
      steps.keys,
      unorderedEquals([
        'workout_id',
        'interval_start',
        'interval_end',
        'steps_count',
        'device_source',
      ]),
    );
    final destination = Platform.environment['AETRON_RAW_SERIALIZER_KEYS'];
    if (destination != null && destination.isNotEmpty) {
      File(destination).writeAsStringSync(
        jsonEncode({
          'gps': gps.keys.toList()..sort(),
          'steps': steps.keys.toList()..sort(),
        }),
      );
    }
  });
}
