import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/one_euro_filter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('full parameter port agrees with pinned author Python outputs', () {
    final fixture = jsonDecode(
      File('test/fixtures/adaptive_one_euro_author.json').readAsStringSync(),
    );
    for (final row in fixture['vectors']) {
      final filter = OneEuroFilter(
        frequency: (row['frequency'] as num).toDouble(),
        parameters: OneEuroParameters(
          minCutoff: (row['min_cutoff'] as num).toDouble(),
          beta: (row['beta'] as num).toDouble(),
          dCutoff: (row['d_cutoff'] as num).toDouble(),
        ),
      );
      for (final sample in row['samples']) {
        expect(
          filter.update(
            (sample[1] as num).toDouble(),
            (sample[0] as num).toDouble(),
          ),
          closeTo(sample[2] as num, 1e-12),
        );
      }
    }
  });

  test(
    'GPS adapter rejects unordered input without mutation and resets across gaps',
    () {
      final filter = OneEuroGpsFilter(const OneEuroParameters());
      final control = OneEuroGpsFilter(const OneEuroParameters());
      final t0 = DateTime.utc(2026, 12, 5);
      for (final candidate in [filter, control]) {
        expect(
          candidate.update(const LatLng(0, 179.99), t0),
          const LatLng(0, 179.99),
        );
        candidate.update(
          const LatLng(0.001, -179.99),
          t0.add(const Duration(seconds: 1)),
        );
      }
      expect(filter.update(const LatLng(0, 0), t0), isNull);
      expect(
        filter.update(const LatLng(0, 0), t0.add(const Duration(seconds: 1))),
        isNull,
      );
      final next = filter.update(
        const LatLng(0.002, -179.98),
        t0.add(const Duration(seconds: 2)),
      )!;
      final expected = control.update(
        const LatLng(0.002, -179.98),
        t0.add(const Duration(seconds: 2)),
      )!;
      expect(next.latitude, expected.latitude);
      expect(next.longitude, expected.longitude);
      expect(next.longitude.abs(), greaterThan(179));
      filter.reset();
      expect(filter.update(const LatLng(10, 106), t0), const LatLng(10, 106));
    },
  );

  test(
    'scalar validates parameters and preserves state on invalid samples',
    () {
      expect(
        () => OneEuroFilter(parameters: const OneEuroParameters(minCutoff: 0)),
        throwsArgumentError,
      );
      expect(
        () => OneEuroFilter(parameters: const OneEuroParameters(beta: -1)),
        throwsArgumentError,
      );
      final filter = OneEuroFilter();
      expect(filter.update(1, 1), 1);
      expect(() => filter.update(double.nan, 2), throwsArgumentError);
      expect(() => filter.update(5, 1), throwsArgumentError);
      expect(filter.update(2, 2), closeTo(1.862697438301587, 1e-12));
    },
  );
}
