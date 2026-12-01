import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixture = File('tooling/verification/p6/metric_lookup_controls.json');
  final rows = (jsonDecode(fixture.readAsStringSync()) as List)
      .cast<Map<String, Object?>>();
  for (final row in rows) {
    test('independent MET lookup: ${row['id']}', () {
      final speed = switch (row['speedKmh']) {
        final num kmh => kmh.toDouble(),
        'NaN' => double.nan,
        '+Infinity' => double.infinity,
        final unsupported => throw FormatException(
          'Invalid speed $unsupported',
        ),
      };
      final actual = UserProfile.compendiumDistanceMet(
        activityType: row['mode'] as String,
        speedKmh: speed,
      );
      expect(actual?.code, row['code']);
      expect(actual?.met, row['met']);
    });
  }
}
