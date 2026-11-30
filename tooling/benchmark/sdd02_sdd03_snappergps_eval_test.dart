// SDD-02 (IGG-III) & SDD-03 (IAE) Stress Test on Oxford SnapperGPS 2 Cycling (12 recordings, RTK ground truth)
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/ekf/innovation_adaptive_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

const _dist = Distance(roundResult: false);
double _d(LatLng a, LatLng b) => _dist.as(LengthUnit.Meter, a, b);
int _epoch(int ms) => (ms / 1000).round();

LatLng? _point(Map row) {
  final a = row['latitude'], b = row['longitude'];
  if (a is! num || b is! num || !a.isFinite || !b.isFinite || a.abs() > 90 || b.abs() > 180) {
    return null;
  }
  return LatLng(a.toDouble(), b.toDouble());
}

Map<int, LatLng> _truthBySecond(List<dynamic> rows, DateTime day) {
  final result = <int, LatLng>{};
  final ambiguous = <int>{};
  for (final item in rows) {
    final r = item as Map;
    final p = _point(r);
    if (p == null) continue;
    final t = DateTime.parse('${day.toIso8601String().substring(0, 10)}T${r['time']}Z');
    final e = _epoch(t.millisecondsSinceEpoch);
    if (result.containsKey(e)) ambiguous.add(e);
    result[e] = p;
  }
  result.removeWhere((k, _) => ambiguous.contains(k));
  return result;
}

Map<int, int> _matchTimes(Iterable<int> times, Map<int, LatLng> truth) {
  final result = <int, int>{};
  for (final ms in times) {
    final e = _epoch(ms);
    if (!truth.containsKey(e)) continue;
    final old = result[e];
    if (old == null || (ms - e * 1000).abs() < (old - e * 1000).abs()) {
      result[e] = ms;
    }
  }
  return result;
}

void main() {
  test('SDD-02 & SDD-03 IGG-III + IAE on SnapperGPS 2 Cycling (12 recordings)', () {
    const root = 'tooling/data/snappergps_cycling_20261119';
    final methods = [
      'raw',
      'fixed_alpha',
      'current_aekf_nis',
      'sdd02_igg3_only',
      'sdd03_iae_only',
      'sdd02_03_igg3_iae',
    ];
    final errs = {for (final k in methods) k: <double>[]};
    final predDist = {for (final k in methods) k: 0.0};
    var trueDist = 0.0;
    var totalMatched = 0;

    for (var i = 0; i < 12; i++) {
      final id = 'c${i.toString().padLeft(2, '0')}';
      final source =
          jsonDecode(File('$root/fixes/$id.json').readAsStringSync()) as List;
      final gt =
          jsonDecode(File('$root/ground-truth/$id.json').readAsStringSync())
              as List;
      final day = DateTime.parse(source.first['datetime'] as String).toUtc();
      final truth = _truthBySecond(gt, day);

      final byTime = <int, (int, LatLng, double)>{};
      for (final item in source) {
        final r = item as Map;
        final p = _point(r), conf = r['confidence'];
        if (p == null || conf is! num || !conf.isFinite || conf <= 0) continue;
        final t = DateTime.parse(r['datetime'] as String).millisecondsSinceEpoch;
        byTime.putIfAbsent(t, () => (t, p, conf.toDouble()));
      }
      final rows = byTime.values.toList()..sort((a, b) => a.$1.compareTo(b.$1));
      final rawMap = {for (final r in rows) r.$1: r.$2};
      final matches = _matchTimes(rawMap.keys, truth);
      final epochs = matches.keys.toList()..sort();
      totalMatched += epochs.length;

      for (int j = 1; j < epochs.length; j++) {
        trueDist += _d(truth[epochs[j - 1]]!, truth[epochs[j]]!);
      }

      for (final k in methods) {
        final preds = <int, LatLng>{};
        if (k == 'raw') {
          preds.addAll(rawMap);
        } else if (k == 'fixed_alpha') {
          LatLng? prev;
          for (final r in rows) {
            prev = prev == null
                ? r.$2
                : LatLng(
                    prev.latitude + 0.3 * (r.$2.latitude - prev.latitude),
                    prev.longitude + 0.3 * (r.$2.longitude - prev.longitude),
                  );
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
              activityType: 'cycling',
              acceptedPoint: r.$2,
              previousAcceptedPoint: prevAcc,
              previousSmoothedPoint: prevSm,
              lastSmoothedRoutePoint: lastRoute,
              accuracyMeters: r.$3,
              speedMs: -1.0,
              timeDeltaSec: dtSec,
              gpsGapDurationSec: dtSec > 5.0 ? dtSec : 0.0,
            );
            prevAcc = r.$2;
            prevSm = u.smoothedPoint;
            if (u.shouldAppendRoutePoint) lastRoute = u.smoothedPoint;
            prevMs = r.$1;
            preds[r.$1] = u.smoothedPoint;
          }
        } else {
          final f = InnovationAdaptiveKalmanFilter(
            windowSize: 10,
            enableIae: k == 'sdd03_iae_only' || k == 'sdd02_03_igg3_iae',
            enableIgg3: k == 'sdd02_igg3_only' || k == 'sdd02_03_igg3_iae',
            processAccelStd: 2.0,
          );
          for (final r in rows) {
            final out = f.update(
              point: r.$2,
              timestamp: DateTime.fromMillisecondsSinceEpoch(r.$1, isUtc: true),
              accuracyMeters: r.$3,
            );
            preds[r.$1] = out.position;
          }
        }

        LatLng? prevPt;
        for (final e in epochs) {
          final ms = matches[e]!;
          final pt = preds[ms];
          if (pt == null) continue;
          errs[k]!.add(_d(pt, truth[e]!));
          if (prevPt != null) {
            predDist[k] = predDist[k]! + _d(prevPt, pt);
          }
          prevPt = pt;
        }
      }
    }

    Map<String, dynamic> summarize(String k) {
      final list = errs[k]!;
      final sorted = [...list]..sort();
      final rmse = math.sqrt(list.fold<double>(0, (s, x) => s + x * x) / list.length);
      final mae = list.fold<double>(0, (s, x) => s + x) / list.length;
      final med = sorted[sorted.length ~/ 2];
      final p95 = sorted[(0.95 * sorted.length).ceil() - 1];
      final distErrPct = trueDist > 0 ? ((predDist[k]! - trueDist).abs() / trueDist) * 100.0 : 0.0;
      return {
        'n': list.length,
        'rmse_m': rmse,
        'mae_m': mae,
        'median_m': med,
        'p95_m': p95,
        'dist_err_pct': distErrPct,
      };
    }

    final report = {
      'dataset': 'Oxford SnapperGPS 2 Cycling (12 recordings, RTK u-blox ZED-F9P reference)',
      'total_matched_epochs': totalMatched,
      'results': {for (final k in methods) k: summarize(k)},
    };

    Directory('tooling/benchmark/results/sdd02_sdd03_20261127')
        .createSync(recursive: true);
    File(
      'tooling/benchmark/results/sdd02_sdd03_20261127/snappergps_cycling_igg3_iae_results.json',
    ).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(report)}\n');
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(report));
    expect(totalMatched, greaterThan(15000));
  });
}
