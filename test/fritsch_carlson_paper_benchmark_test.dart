import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_preprocessor_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/fritsch_carlson_spline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/kinematic_trajectory_reconstruction_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/trajectory_reconstruction_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'helpers/benchmark/fritsch_butland_reference.dart';

/// Fritsch & Carlson (1980), Section 4 and Fig. 4d. Three-point derivative
/// initialization followed by the radius-three region S2. Knots share one
/// derivative between adjacent intervals.
List<double> _derivatives(List<double> time, List<double> y) {
  final h = [for (var i = 0; i < time.length - 1; i++) time[i + 1] - time[i]];
  final slope = [for (var i = 0; i < h.length; i++) (y[i + 1] - y[i]) / h[i]];
  if (h.length == 1) return [slope.single, slope.single];
  final d = List<double>.filled(y.length, 0);
  double endpoint(int a, int b) =>
      ((2 * h[a] + h[b]) * slope[a] - h[a] * slope[b]) / (h[a] + h[b]);
  d[0] = endpoint(0, 1);
  d[d.length - 1] = endpoint(h.length - 1, h.length - 2);
  for (var i = 1; i < d.length - 1; i++) {
    d[i] = (h[i] * slope[i - 1] + h[i - 1] * slope[i]) / (h[i] + h[i - 1]);
  }
  for (var i = 0; i < h.length; i++) {
    if (slope[i] == 0 || d[i] * slope[i] < 0) d[i] = 0;
    if (slope[i] == 0 || d[i + 1] * slope[i] < 0) d[i + 1] = 0;
  }
  for (var i = 0; i < h.length; i++) {
    if (slope[i] == 0) continue;
    final alpha = d[i] / slope[i], beta = d[i + 1] / slope[i];
    final radius = math.sqrt(alpha * alpha + beta * beta);
    if (radius <= 3) continue;
    d[i] *= 3 / radius;
    d[i + 1] *= 3 / radius;
  }
  return d;
}

double _interpolate(
  double a,
  double b,
  double da,
  double db,
  double h,
  double u,
) {
  final u2 = u * u, u3 = u2 * u;
  final blend = 3 * u2 - 2 * u3;
  return (1 - blend) * a +
      blend * b +
      h * ((u3 - 2 * u2 + u) * da + (u3 - u2) * db);
}

void main() {
  test('Fritsch–Carlson Figure 4d data has a flat start and no overshoot', () {
    const time = <double>[0, 2, 3, 5, 6, 8, 9, 11, 12, 14, 15];
    const y = <double>[10, 10, 10, 10, 10, 10, 10.5, 15, 50, 60, 85];
    final d = _derivatives(time, y);
    final production = FritschCarlsonSpline(time, y);
    expect(d.take(6), everyElement(0));
    for (var i = 0; i < time.length - 1; i++) {
      var last = y[i];
      for (var j = 1; j <= 100; j++) {
        final value = _interpolate(
          y[i],
          y[i + 1],
          d[i],
          d[i + 1],
          time[i + 1] - time[i],
          j / 100,
        );
        expect(value, inInclusiveRange(last - 1e-10, y[i + 1] + 1e-10));
        expect(production.evaluateInterval(i, j / 100), closeTo(value, 1e-10));
        last = value;
      }
    }
  });

  test('Fritsch DPCHQ3 agrees with all nine author slopes', () {
    const knots = [-2.2, -1.2, -1.0, -0.5, -0.01, 0.5, 1.0, 2.0, 2.2];
    const author = [
      0.0,
      0.380027352,
      0.717253009,
      0.582014161,
      0.0,
      -0.568208031,
      -0.513501618,
      -0.0777910977,
      -0.00245611117,
    ];
    final result = fritschButlandDerivatives(knots, [
      for (final x in knots) math.exp(-x * x),
    ]);
    expect(result.directionChanges, 1);
    var maxRelativeError = 0.0;
    for (var i = 0; i < author.length; i++) {
      final actual = result.derivatives[i];
      if (author[i] == 0) {
        expect(actual, 0);
      } else {
        final relativeError = ((actual - author[i]) / author[i]).abs();
        expect(relativeError, lessThanOrEqualTo(1e-7));
        maxRelativeError = math.max(maxRelativeError, relativeError);
      }
    }
    stdout.writeln('DPCHQ3 max relative slope error: $maxRelativeError');
  });

  test('DCHFEV agrees with the DFDTRU cubic and two knots use secants', () {
    double cubic(double x) => x * (x + 1) * (x - 2);
    double derivative(double x) => (x + 1) * (x - 2) + x * (2 * x - 1);
    const epsilon = 2.220446049250313e-16;
    var maxRelativeError = 0.0;
    for (final (a, b) in [(-1.5, 2.5), (2e-10, 3e-10), (1.0, 1e8)]) {
      final h = b - a;
      final tolerance = 4 * epsilon * math.max(math.sqrt(h), 1);
      final errorFloor = math.max(
        math.min(cubic(a).abs(), cubic(b).abs()),
        1e-10,
      );
      for (var step = 0; step <= 4; step++) {
        final elapsed = h * (step / 4);
        final expected = cubic(a + elapsed);
        final actual = fritschButlandInterval(
          leftValue: cubic(a),
          rightValue: cubic(b),
          leftDerivative: derivative(a),
          rightDerivative: derivative(b),
          width: h,
          elapsed: elapsed,
        );
        final relativeError =
            (actual - expected).abs() / math.max(expected.abs(), errorFloor);
        expect(relativeError, lessThanOrEqualTo(tolerance));
        maxRelativeError = math.max(maxRelativeError, relativeError);
      }
    }
    const times = [1.0, 3.0];
    final two = fritschButlandDerivatives(times, [5, 1]);
    expect(two.derivatives, [-2, -2]);
    expect(
      () => fritschButlandDerivatives([1, 1], [1, 2]),
      throwsArgumentError,
    );
    stdout.writeln(
      'DFDTRU max floored relative cubic error: $maxRelativeError',
    );
  });

  final roots = {
    'walking': Platform.environment['TU_WIEN_DATA'],
    'cycling': Platform.environment['TU_WIEN_CYCLING_DATA'],
  };
  for (final MapEntry(key: activity, value: root) in roots.entries) {
    test(
      'TU Wien $activity shared masked epochs versus Fritsch–Carlson',
      () {
        const engine = KinematicTrajectoryReconstructionEngine();
        const distance = Distance(roundResult: false);
        final errors = <String, List<double>>{
          'fritsch_carlson_s2': [],
          'fritsch_butland_author': [],
          for (final method in ReconstructionMethod.values) method.name: [],
        };
        final files =
            Directory(root!)
                .listSync(recursive: true)
                .whereType<File>()
                .where((file) => file.uri.pathSegments.last == 'raw_gps.csv')
                .toList()
              ..sort((a, b) => a.path.compareTo(b.path));
        var tracksWithSupport = 0;
        for (final file in files) {
          final dir = file.parent.path;
          final fixes = file.readAsLinesSync();
          final sparse = <TrajectoryRawSample>[];
          for (var i = 1; i < fixes.length; i += 5) {
            final f = fixes[i].split(',');
            sparse.add(
              TrajectoryRawSample(
                index: i - 1,
                timestamp: DateTime.fromMillisecondsSinceEpoch(
                  int.parse(f[0]),
                  isUtc: true,
                ),
                point: LatLng(double.parse(f[1]), double.parse(f[2])),
                sensorSpeedMs: double.parse(f[4]),
                accuracyMeters: double.parse(f[5]),
                sensorHeadingDeg: double.tryParse(f[6]),
              ),
            );
          }
          final truth = <int, LatLng>{
            for (final f in File(
              '$dir/truth.csv',
            ).readAsLinesSync().skip(1).map((l) => l.split(',')))
              if (f[3] == 'GNSSPhaseMeasuredRTK')
                int.parse(f[0]): LatLng(double.parse(f[1]), double.parse(f[2])),
          };
          final batch = TrajectoryPreprocessor.forActivity(
            activity,
          ).processBatch(sparse);
          final byMethod = {
            for (final method in ReconstructionMethod.values)
              method.name: {
                for (final p
                    in engine
                        .reconstructTrajectory(
                          points: batch.processedPoints,
                          activityType: activity,
                          method: method,
                        )
                        .points)
                  if (p.isInterpolated)
                    p.timestamp.millisecondsSinceEpoch: p.point,
              },
          };
          final knots = batch.processedPoints
              .where((p) => p.isAccepted)
              .toList();
          final observedTimes = <int>{};
          for (var start = 0; start < knots.length;) {
            var end = start + 1;
            while (end < knots.length) {
              final dt = knots[end].timestamp
                  .difference(knots[end - 1].timestamp)
                  .inMilliseconds;
              if (dt <= 0 ||
                  dt > 15000 ||
                  knots[end].isStayPoint ||
                  knots[end - 1].isStayPoint) {
                break;
              }
              end++;
            }
            final section = knots.sublist(start, end);
            start = end;
            if (section.length < 2) continue;
            final ms = section
                .map((p) => p.timestamp.millisecondsSinceEpoch)
                .toList();
            final seconds = ms.map((t) => (t - ms.first) / 1000).toList();
            final lat = section.map((p) => p.latitude).toList();
            final lng = section.map((p) => p.longitude).toList();
            final dLat = _derivatives(seconds, lat),
                dLng = _derivatives(seconds, lng);
            final butlandLat = fritschButlandDerivatives(
              seconds,
              lat,
            ).derivatives;
            final butlandLng = fritschButlandDerivatives(
              seconds,
              lng,
            ).derivatives;
            for (var i = 0; i < ms.length - 1; i++) {
              final spanMs = ms[i + 1] - ms[i];
              final h = spanMs / 1000;
              for (var t = ms[i] + 1000; t < ms[i + 1]; t += 1000) {
                final expected = truth[t];
                if (expected == null ||
                    byMethod.values.any((map) => !map.containsKey(t))) {
                  continue;
                }
                expect(observedTimes.add(t), isTrue);
                final u = (t - ms[i]) / spanMs;
                final reference = LatLng(
                  _interpolate(lat[i], lat[i + 1], dLat[i], dLat[i + 1], h, u),
                  _interpolate(lng[i], lng[i + 1], dLng[i], dLng[i + 1], h, u),
                );
                final integrated =
                    byMethod[ReconstructionMethod.fritschCarlsonS2.name]![t]!;
                expect(distance(integrated, reference), lessThan(1e-5));
                errors['fritsch_carlson_s2']!.add(
                  distance(expected, reference),
                );
                final elapsed = (t - ms[i]) / 1000;
                final butland = LatLng(
                  fritschButlandInterval(
                    leftValue: lat[i],
                    rightValue: lat[i + 1],
                    leftDerivative: butlandLat[i],
                    rightDerivative: butlandLat[i + 1],
                    width: h,
                    elapsed: elapsed,
                  ),
                  fritschButlandInterval(
                    leftValue: lng[i],
                    rightValue: lng[i + 1],
                    leftDerivative: butlandLng[i],
                    rightDerivative: butlandLng[i + 1],
                    width: h,
                    elapsed: elapsed,
                  ),
                );
                errors['fritsch_butland_author']!.add(
                  distance(expected, butland),
                );
                for (final e in byMethod.entries) {
                  errors[e.key]!.add(distance(expected, e.value[t]!));
                }
              }
            }
          }
          if (observedTimes.isNotEmpty) tracksWithSupport++;
        }
        expect(errors.values.first, isNotEmpty);
        stdout.writeln(
          jsonEncode({
            'tracks_offered': files.length,
            'tracks_with_support': tracksWithSupport,
            for (final e in errors.entries)
              e.key: {
                'n': e.value.length,
                'mae_m': e.value.reduce((a, b) => a + b) / e.value.length,
                'rmse_m': math.sqrt(
                  e.value.fold<double>(0, (sum, x) => sum + x * x) /
                      e.value.length,
                ),
              },
          }),
        );
      },
      tags: ['external-data'],
      skip: root == null ? 'Set the TU Wien $activity data path' : false,
    );
  }
}
