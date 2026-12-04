import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

typedef _Bounds = ({double lower, double upper});
typedef _Score = ({double prior, double posterior});

double _normal(math.Random random) =>
    math.sqrt(-2 * math.log(1 - random.nextDouble())) *
    math.cos(2 * math.pi * random.nextDouble());

/// Piché (2016), Eqs. (1), (7), (14), (18–21).
/// The identical observation rows admit one mean update and a residual spread.
List<_Score> _picheTrack({
  required double q,
  required double r,
  required int observations,
  required math.Random random,
}) {
  var position = 0.0;
  var velocity = 10.0;
  var estimatePosition = 0.0;
  var estimateVelocity = 10.0;
  var p00 = 0.0, p01 = 0.0, p11 = 0.0;
  const measurementVariance = 1.0;
  final meanVariance = measurementVariance / observations;
  final scores = <_Score>[];
  for (var i = 0; i < 100; i++) {
    final acceleration = math.sqrt(q) * _normal(random);
    position += velocity + 0.5 * acceleration;
    velocity += acceleration;
    final measurements = List.generate(
      observations,
      (_) => position + math.sqrt(r) * _normal(random),
    );
    final mean = measurements.reduce((a, b) => a + b) / observations;
    final spread = measurements.fold<double>(
      0,
      (sum, value) => sum + (value - mean) * (value - mean),
    );
    final predicted = estimatePosition + estimateVelocity;
    final predictedPosVariance = p00 + 2 * p01 + p11 + 0.25;
    final predictedCross = p01 + p11 + 0.5;
    final predictedVelVariance = p11 + 1;
    final innovation = mean - predicted;
    final priorVariance = predictedPosVariance + meanVariance;
    final positionGain = predictedPosVariance / priorVariance;
    final velocityGain = predictedCross / priorVariance;
    estimatePosition = predicted + positionGain * innovation;
    estimateVelocity += velocityGain * innovation;
    p00 = (1 - positionGain) * predictedPosVariance;
    p01 = (1 - positionGain) * predictedCross;
    p11 = predictedVelVariance - velocityGain * predictedCross;

    final posteriorResidual = mean - estimatePosition;
    scores.add((
      prior: spread + innovation * innovation / priorVariance,
      posterior:
          spread + posteriorResidual * posteriorResidual / (p00 + meanVariance),
    ));
  }
  return scores;
}

Iterable<_Score> _windows(List<_Score> scores, int size) sync* {
  for (var end = size; end <= scores.length; end++) {
    var prior = 0.0, posterior = 0.0;
    for (var i = end - size; i < end; i++) {
      prior += scores[i].prior;
      posterior += scores[i].posterior;
    }
    yield (prior: prior, posterior: posterior);
  }
}

Map<String, double> _tails(List<_Score> scores, _Bounds bounds) {
  double percent(bool Function(_Score) predicate) =>
      100 * scores.where(predicate).length / scores.length;
  return {
    'prior_below_pct': percent((e) => e.prior < bounds.lower),
    'prior_above_pct': percent((e) => e.prior > bounds.upper),
    'posterior_below_pct': percent((e) => e.posterior < bounds.lower),
    'posterior_above_pct': percent((e) => e.posterior > bounds.upper),
  };
}

void main() {
  test('Piché tracking simulations reproduce NIS mismatch trends', () {
    const one = (lower: 0.001, upper: 5.024);
    const five = (lower: 0.831, upper: 12.832);
    // Piché's Table 2 prose pairs df=5 with these numerical bounds.
    // Keep them as reported and also evaluate the actual df=5 quantiles.
    const windowAsPrinted = (lower: 3.25, upper: 20.48);
    const trials = 500;
    final results = <String, Object>{};
    for (final (q, r) in [
      (1.0, 1.0),
      (10.0, 1.0),
      (1.0, 10.0),
      (0.1, 1.0),
      (1.0, 0.1),
    ]) {
      final random = math.Random(2571);
      final single = <_Score>[];
      final fiveWindows = <_Score>[], tenWindows = <_Score>[];
      final fiveAtOnce = <_Score>[];
      for (var i = 0; i < trials; i++) {
        final track = _picheTrack(q: q, r: r, observations: 1, random: random);
        single.addAll(track);
        fiveWindows.addAll(_windows(track, 5));
        tenWindows.addAll(_windows(track, 10));
        fiveAtOnce.addAll(
          _picheTrack(q: q, r: r, observations: 5, random: random),
        );
      }
      expect(single.every((e) => e.posterior <= e.prior + 1e-10), isTrue);
      final table1 = _tails(single, one);
      final table2 = _tails(fiveWindows, windowAsPrinted);
      final table2ActualDf = _tails(fiveWindows, five);
      final table2TenWithPrintedBounds = _tails(tenWindows, windowAsPrinted);
      final table3 = _tails(fiveAtOnce, five);
      if (q == 1 && r == 1) {
        expect(table1['prior_above_pct'], closeTo(2.5, 0.4));
        expect(table2ActualDf['prior_above_pct'], closeTo(2.5, 0.6));
        expect(
          table2TenWithPrintedBounds['prior_above_pct'],
          closeTo(2.5, 0.6),
        );
        expect(
          table2TenWithPrintedBounds['prior_below_pct'],
          closeTo(2.5, 0.6),
        );
        expect(table3['prior_below_pct'], closeTo(2.5, 0.4));
      }
      if (q == 10 || r == 10) {
        expect(
          table2['prior_above_pct'],
          greaterThan(table1['prior_above_pct']!),
        );
      }
      results['q=$q r=$r'] = {
        'table1': table1,
        'table2_as_printed': table2,
        'table2_df5': table2ActualDf,
        'table2_ten_samples_with_printed_bounds': table2TenWithPrintedBounds,
        'table3': table3,
      };
    }
    // Printed as machine-readable evidence when run with --reporter expanded.
    stdout.writeln(
      jsonEncode({'trials_per_scenario': trials, 'piche': results}),
    );
  });

  test('Aetron NIS agrees with Piché Eq. 7 on correlated 2D innovations', () {
    final engine = AdaptiveGnssCorrectionEngine();
    const origin = LatLng(0, 0);
    const metersToDegrees = 180 / (math.pi * 6378137);
    final random = math.Random(2571);
    var twoSidedLow = 0, twoSidedHigh = 0, aboveNominal = 0, aboveCritical = 0;
    const samples = 20000;
    for (var i = 0; i < samples; i++) {
      final zEast = _normal(random);
      final zNorth = _normal(random);
      // Cholesky factor of S = [[13, 2], [2, 8]].
      final east = math.sqrt(13) * zEast;
      final north = 2 / math.sqrt(13) * zEast + math.sqrt(8 - 4 / 13) * zNorth;
      final latitude = north * metersToDegrees;
      final result = engine.correctMeasurement(
        measurementPoint: LatLng(
          latitude,
          east * metersToDegrees / math.cos(latitude * math.pi / 360),
        ),
        reportedAccuracyMeters: 2,
        timeDeltaSec: 1,
        reportedSpeedMs: 5,
        reportedHeadingDeg: null,
        predictedPosition: origin,
        predictedHeadingDeg: null,
        predictedPosVariance: 9,
        predictedPosVarianceEast: 9,
        predictedPosVarianceNorth: 4,
        predictedPosCovarianceEN: 2,
        activityType: 'cycling',
      );
      final expected = zEast * zEast + zNorth * zNorth;
      final nis = result.mahalanobisDistanceSq;
      expect(nis, closeTo(expected, 1e-10));
      if (nis < -2 * math.log(0.975)) twoSidedLow++;
      if (nis > -2 * math.log(0.025)) twoSidedHigh++;
      if (nis > engine.gammaNominal) aboveNominal++;
      if (nis > engine.gammaCritical) aboveCritical++;
    }
    stdout.writeln(
      jsonEncode({
        'samples': samples,
        'piche_two_sided_low': twoSidedLow,
        'piche_two_sided_high': twoSidedHigh,
        'aetron_above_nominal': aboveNominal,
        'aetron_above_critical': aboveCritical,
      }),
    );
  });
}
