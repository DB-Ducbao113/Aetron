// SDD-02 (IGG-III) & SDD-03 (IAE) Real Benchmark on TU Wien Leica Phase-RTK + SnapperGPS 2 Cycling
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/ekf/innovation_adaptive_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'gnss_phase_selection_test.dart' as data;

const _dist = Distance(roundResult: false);
double _d(LatLng a, LatLng b) => _dist.as(LengthUnit.Meter, a, b);

double _pathLength(List<LatLng> pts) {
  var total = 0.0;
  for (int i = 1; i < pts.length; i++) {
    total += _d(pts[i - 1], pts[i]);
  }
  return total;
}

Map<String, double> _evalTrack(
  Map<int, LatLng> preds,
  Map<int, LatLng> truth,
) {
  final epochs = preds.keys.where(truth.containsKey).toList()..sort();
  final errs = <double>[];
  final predPts = <LatLng>[];
  final truePts = <LatLng>[];
  for (final e in epochs) {
    errs.add(_d(preds[e]!, truth[e]!));
    predPts.add(preds[e]!);
    truePts.add(truth[e]!);
  }
  final rmse = math.sqrt(errs.fold<double>(0, (s, x) => s + x * x) / errs.length);
  final mae = errs.fold<double>(0, (s, x) => s + x) / errs.length;
  final trueD = _pathLength(truePts);
  final predD = _pathLength(predPts);
  final distErrPct = trueD > 0 ? ((predD - trueD).abs() / trueD) * 100.0 : 0.0;
  return {
    'n': errs.length.toDouble(),
    'rmse_m': rmse,
    'mae_m': mae,
    'dist_err_pct': distErrPct,
    'pred_m': predD,
    'true_m': trueD,
  };
}

void main() {
  test('SDD-02 & SDD-03 Benchmark on TU Wien Phase-RTK (Device Split + Full Cohort)', () {
    const base = 'tooling/data/tu_wien_scientific';

    // Device-holdout split: Pixel_7_Pro = Validation (select m), Pixel_9a = Held-Out Test
    int bestM = 10;
    double bestValRmse = double.infinity;
    for (final m in [5, 10, 15, 20]) {
      final errs = <double>[];
      for (final route in [31, 32, 33, 34, 35]) {
        final rows = data.raw('$base/Pixel_7_Pro/dataset_$route/raw_gps.csv');
        final truth = data.reference('$base/Pixel_7_Pro/dataset_$route/truth.csv');
        final f = InnovationAdaptiveKalmanFilter(
          windowSize: m,
          enableIae: true,
          enableIgg3: true,
        );
        for (final r in rows) {
          final out = f.update(
            point: r.$2,
            timestamp: DateTime.fromMillisecondsSinceEpoch(r.$1, isUtc: true),
            accuracyMeters: r.$4,
          );
          if (truth.containsKey(r.$1)) {
            errs.add(_d(out.position, truth[r.$1]!));
          }
        }
      }
      final rmse = math.sqrt(errs.fold<double>(0, (s, x) => s + x * x) / errs.length);
      if (rmse < bestValRmse) {
        bestValRmse = rmse;
        bestM = m;
      }
    }

    // Evaluate all methods on Held-Out Pixel_9a AND Full 10-trajectory cohort
    final methods = [
      'raw',
      'fixed_alpha',
      'current_aekf_nis',
      'kalman_cv_only',
      'sdd02_igg3_only',
      'sdd03_iae_only',
      'sdd02_03_igg3_iae',
    ];

    Map<String, dynamic> runCohort(List<String> devices) {
      final allErrs = {for (final k in methods) k: <double>[]};
      final sumPredD = {for (final k in methods) k: 0.0};
      var sumTrueD = 0.0;

      for (final dev in devices) {
        for (final route in [31, 32, 33, 34, 35]) {
          final rows = data.raw('$base/$dev/dataset_$route/raw_gps.csv');
          final truth = data.reference('$base/$dev/dataset_$route/truth.csv');

          for (final k in methods) {
            final preds = <int, LatLng>{};
            if (k == 'raw') {
              for (final r in rows) {
                preds[r.$1] = r.$2;
              }
            } else if (k == 'fixed_alpha') {
              LatLng? prev;
              for (final r in rows) {
                if (prev == null) {
                  prev = r.$2;
                } else {
                  prev = LatLng(
                    prev.latitude + 0.3 * (r.$2.latitude - prev.latitude),
                    prev.longitude + 0.3 * (r.$2.longitude - prev.longitude),
                  );
                }
                preds[r.$1] = prev;
              }
            } else if (k == 'current_aekf_nis') {
              final svc = GpsSmoothingService(
                algorithm: GpsFilterAlgorithm.ekf4State,
                enableGnssCorrection: true,
                enableShadowMode: false,
              );
              LatLng? prevAcc, prevSm, lastRoute;
              int? prevMs;
              for (final r in rows) {
                final dtSec = prevMs == null ? 0.0 : (r.$1 - prevMs) / 1000.0;
                final u = svc.smoothAcceptedPoint(
                  activityType: 'walking',
                  acceptedPoint: r.$2,
                  previousAcceptedPoint: prevAcc,
                  previousSmoothedPoint: prevSm,
                  lastSmoothedRoutePoint: lastRoute,
                  accuracyMeters: r.$4,
                  speedMs: r.$3,
                  timeDeltaSec: dtSec,
                  gpsGapDurationSec: dtSec > 5.0 ? dtSec : 0.0,
                  sensorHeadingDeg: r.$5,
                );
                prevAcc = r.$2;
                prevSm = u.smoothedPoint;
                if (u.shouldAppendRoutePoint) lastRoute = u.smoothedPoint;
                prevMs = r.$1;
                preds[r.$1] = u.smoothedPoint;
              }
            } else {
              final f = InnovationAdaptiveKalmanFilter(
                windowSize: bestM,
                enableIae: k == 'sdd03_iae_only' || k == 'sdd02_03_igg3_iae',
                enableIgg3: k == 'sdd02_igg3_only' || k == 'sdd02_03_igg3_iae',
              );
              for (final r in rows) {
                final out = f.update(
                  point: r.$2,
                  timestamp: DateTime.fromMillisecondsSinceEpoch(r.$1, isUtc: true),
                  accuracyMeters: r.$4,
                );
                preds[r.$1] = out.position;
              }
            }

            final res = _evalTrack(preds, truth);
            final epochs = preds.keys.where(truth.containsKey).toList()..sort();
            for (final e in epochs) {
              allErrs[k]!.add(_d(preds[e]!, truth[e]!));
            }
            sumPredD[k] = sumPredD[k]! + res['pred_m']!;
            if (k == 'raw') sumTrueD += res['true_m']!;
          }
        }
      }

      return {
        for (final k in methods)
          k: {
            'n': allErrs[k]!.length,
            'rmse_m': math.sqrt(
              allErrs[k]!.fold<double>(0, (s, x) => s + x * x) / allErrs[k]!.length,
            ),
            'mae_m':
                allErrs[k]!.fold<double>(0, (s, x) => s + x) / allErrs[k]!.length,
            'dist_err_pct': ((sumPredD[k]! - sumTrueD).abs() / sumTrueD) * 100.0,
          },
      };
    }

    final report = {
      'validation_device': 'Pixel_7_Pro',
      'selected_iae_window_m': bestM,
      'validation_rmse_m': bestValRmse,
      'held_out_pixel_9a': runCohort(['Pixel_9a']),
      'full_10_trajectories': runCohort(['Pixel_7_Pro', 'Pixel_9a']),
    };

    Directory('tooling/benchmark/results/sdd02_sdd03_20261127')
        .createSync(recursive: true);
    File(
      'tooling/benchmark/results/sdd02_sdd03_20261127/tu_wien_igg3_iae_results.json',
    ).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(report)}\n');
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(report));
    expect((report['full_10_trajectories'] as Map)['raw']['n'], greaterThan(2000));
  });
}
