import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import 'package:flutter_test/flutter_test.dart';
import '../tooling/verification/adaptive_tracking/calibrate_gps.dart'
    as calibration;
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/one_euro_filter.dart';

void main() {
  test('component scorer uses Haversine and never joins a GPS blackout', () {
    final c = calibration.Case(
      'a',
      'walking',
      {'dataset': 'synthetic', 'group': 'g', 'distance_m': 100},
      [
        [0, 'gps', 0.0, 0.0, 5.0],
        [1000000, 'gps', 0.0, .001, 5.0],
        [10000000, 'gps', 1.0, 1.0, 5.0],
      ],
    );
    final m = calibration.evaluate(c, 'raw', const OneEuroParameters());
    expect(m['distance_m'], closeTo(6378137 * math.pi / 180 * .001, 1e-8));
    expect(m['gap_resets'], 1);
  });
  test(
    'absence of a measured edge cannot produce a distance accuracy result',
    () {
      final c = calibration.Case(
        'a',
        'walking',
        {'dataset': 'synthetic', 'distance_m': 100},
        [
          [0, 'gps', 0.0, 0.0, 5.0],
          [10000000, 'gps', 1.0, 1.0, 5.0],
        ],
      );
      final m = calibration.evaluate(c, 'raw', const OneEuroParameters());
      expect(m['distance_error_m'], isNull);
      expect(m['distance_available'], false);
    },
  );
  test(
    'physical groups receive equal weight despite unequal device copies',
    () {
      final m = calibration.aggregate([
        for (final (group, error) in [('a', 10.0), ('a', 10.0), ('b', 30.0)])
          {
            'dataset': 'synthetic',
            'group': group,
            'distance_absolute_error_m': error,
          },
      ]);
      expect(m['synthetic']['distance_absolute_error_m'], 20);
      expect(m['synthetic']['position_rmse_m'], isNull);
    },
  );
  test('Running GPS without an independent distance label stays N/A', () {
    final c = calibration.Case(
      'a',
      'running',
      {'dataset': 'synthetic'},
      [
        [0, 'gps', 0.0, 0.0, 5.0],
        [1000000, 'gps', 0.0, .001, 5.0],
      ],
    );
    final m = calibration.evaluate(
      c,
      'one_euro_author',
      const OneEuroParameters(),
    );
    expect(m['fixes'], 2);
    expect(m['distance_error_m'], isNull);
  });
  test(
    'secondary trajectory diagnostic identifies a known two-second response lag',
    () {
      final truth = <String, List<double>>{}, output = <int, LatLng>{};
      for (var second = 0; second <= 40; second++) {
        truth['${second * 1000000}'] = [0, second * .00002];
        if (second >= 2) {
          output[second * 1000000] = LatLng(0, (second - 2) * .00002);
        }
      }
      final m = calibration.responseDiagnostics(output, truth);
      expect(m['trajectory_lag_seconds'], 2);
      expect(m['derived_corner_position_rmse_m'], isNull);
    },
  );
}
