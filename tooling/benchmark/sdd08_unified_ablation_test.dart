// SDD-08 replay on TU Wien Pixel 9a with masked 10-second GNSS gaps.
// This dataset has no synchronized steps. The nominal pace comparison uses
// one frozen walking speed and does not read speed from masked fixes.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/estimation/state_estimator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/estimation/unified_bayesian_estimator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'gnss_phase_selection_test.dart' as data;

const _dist = Distance(roundResult: false);
double _d(LatLng a, LatLng b) => _dist.as(LengthUnit.Meter, a, b);

void main() {
  test('SDD-08: hold, constant velocity and nominal walking pace on Pixel 9a', () {
    const base = 'tooling/data/tu_wien_scientific/Pixel_9a';
    final noPdrGapErrs = <double>[];
    final cvGapErrs = <double>[];
    final nominalPaceGapErrs = <double>[];

    for (final route in [31, 32, 33, 34, 35]) {
      final rows = data.raw('$base/dataset_$route/raw_gps.csv');
      final truth = data.reference('$base/dataset_$route/truth.csv');

      final estNoPdr = UnifiedBayesianEstimator(enablePdrFusion: false);
      final estCoasting = UnifiedBayesianEstimator(enablePdrFusion: false);
      final estWithPdr = UnifiedBayesianEstimator(enablePdrFusion: true);

      // Mask 10-second GNSS outage every 60 epochs (indices 40..49, 100..109, ...)
      for (int i = 0; i < rows.length; i++) {
        final r = rows[i];
        final ts = DateTime.fromMillisecondsSinceEpoch(r.$1, isUtc: true);
        final inGap = (i % 60) >= 40 && (i % 60) < 50 && i >= 40;

        if (!inGap) {
          final obs = GnssObs(
            point: r.$2,
            timestamp: ts,
            accuracyMeters: r.$4,
            speedMs: r.$3,
          );
          estNoPdr.updateGnss(obs);
          estCoasting.updateGnss(obs);
          estWithPdr.updateGnss(obs);
        } else {
          // Only the timestamp comes from the masked sample.
          estCoasting.predict(ts);
          estWithPdr.updatePdr(
            PdrObs(
              timestamp: ts,
              stepLengthMeters: 0.72,
              cadenceSpm: (1.35 / 0.72) * 60.0,
            ),
          );
          if (truth.containsKey(r.$1) &&
              estNoPdr.estimate != null &&
              estCoasting.estimate != null &&
              estWithPdr.estimate != null) {
            noPdrGapErrs.add(_d(estNoPdr.estimate!.position, truth[r.$1]!));
            cvGapErrs.add(_d(estCoasting.estimate!.position, truth[r.$1]!));
            nominalPaceGapErrs.add(
              _d(estWithPdr.estimate!.position, truth[r.$1]!),
            );
          }
        }
      }
    }

    double rmse(List<double> e) =>
        math.sqrt(e.fold<double>(0, (s, x) => s + x * x) / e.length);
    double mae(List<double> e) => e.fold<double>(0, (s, x) => s + x) / e.length;

    final report = {
      'dataset':
          'TU Wien Pixel_9a (routes 31..35), artificial 10s GNSS gaps every 60s',
      'data_gap_disclosure':
          'TU Wien lacks synchronized steps. Nominal walking pace is fixed at 1.35 m/s; masked GNSS positions, speed and heading are withheld.',
      'gap_epochs_evaluated': noPdrGapErrs.length,
      'gnss_hold_only': {
        'rmse_m': rmse(noPdrGapErrs),
        'mae_m': mae(noPdrGapErrs),
      },
      'gnss_constant_velocity': {
        'rmse_m': rmse(cvGapErrs),
        'mae_m': mae(cvGapErrs),
      },
      'nominal_walking_pace': {
        'rmse_m': rmse(nominalPaceGapErrs),
        'mae_m': mae(nominalPaceGapErrs),
      },
    };

    Directory(
      'tooling/benchmark/results/sdd08_20261127',
    ).createSync(recursive: true);
    File(
      'tooling/benchmark/results/sdd08_20261127/unified_ablation_results.json',
    ).writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(report)}\n',
    );
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(report));

    expect(noPdrGapErrs.length, greaterThan(100));
    expect(cvGapErrs, hasLength(noPdrGapErrs.length));
    expect(nominalPaceGapErrs, hasLength(noPdrGapErrs.length));
  });
}
