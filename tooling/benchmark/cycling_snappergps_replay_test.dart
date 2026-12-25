// Oxford SnapperGPS 2 author data; external position-level Cycling stress test.
// No RTK coordinates, speed or heading enter a tracking algorithm.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_preprocessor_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/kinematic_trajectory_reconstruction_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/trajectory_reconstruction_models.dart';
import 'gnss_p01_p02_active_replay_test.dart' as active;
import 'gnss_phase_selection_test.dart' as data;

int epoch(int ms) => (ms / 1000).round();

LatLng? point(Map row) {
  final a = row['latitude'], b = row['longitude'];
  if (a is! num ||
      b is! num ||
      !a.isFinite ||
      !b.isFinite ||
      a.abs() > 90 ||
      b.abs() > 180) {
    return null;
  }
  return LatLng(a.toDouble(), b.toDouble());
}

Map<String, dynamic> stats(List<double> values) {
  if (values.isEmpty) return {'n': 0};
  final sorted = [...values]..sort();
  final middle = sorted.length ~/ 2;
  return {
    ...data.stats(values),
    'median_m': sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle - 1] + sorted[middle]) / 2,
    'p95_m': sorted[(.95 * sorted.length).ceil() - 1],
  };
}

Map<int, LatLng> truthBySecond(List<dynamic> rows, DateTime day) {
  final result = <int, LatLng>{};
  final ambiguous = <int>{};
  for (final item in rows) {
    final r = item as Map;
    final p = point(r);
    if (p == null) continue;
    final t = DateTime.parse(
      '${day.toIso8601String().substring(0, 10)}T${r['time']}Z',
    );
    final e = epoch(t.millisecondsSinceEpoch);
    // All recordings stay within one UTC date. Remove repeated reference
    // timestamps rather than invent interpolated/missing positions.
    if (result.containsKey(e)) ambiguous.add(e);
    result[e] = p;
  }
  result.removeWhere((key, _) => ambiguous.contains(key));
  return result;
}

Map<int, int> matchTimes(Iterable<int> times, Map<int, LatLng> truth) {
  final result = <int, int>{};
  for (final ms in times) {
    final e = epoch(ms);
    if (!truth.containsKey(e)) continue;
    final old = result[e];
    if (old == null || (ms - e * 1000).abs() < (old - e * 1000).abs()) {
      result[e] = ms;
    }
  }
  return result;
}

void main() {
  test('all 12 Oxford cycling recordings, RTK reference and common masks', () {
    final root =
        Platform.environment['SNAPPER_CYCLING_DATA'] ??
        'tooling/data/snappergps_cycling_20261119';
    final provenance = jsonDecode(
      File('$root/provenance.json').readAsStringSync(),
    );
    final output = <String, dynamic>{
      'source_doi': '10.5287/ora-xq5b8xva7',
      'source_commit': provenance['commit'],
      'activity': 'cycling',
      'scope':
          'Non-smartphone snapshot GNSS position fixes, no speed/course. Published 50% confidence radius used as accuracy proxy; sensitivity uses Gaussian radial 68%/50% conversion. Nearest unique RTK UTC second, <=500 ms, duplicate reference seconds excluded. Held last estimate on rejects; unseeded epochs reported separately. No ground truth inputs. Shared runtime services, not whole app distance.',
      'source_rows': 0,
    };
    for (final variant in ['reported_radius', 'gaussian_68_proxy']) {
      final scale = variant == 'reported_radius'
          ? 1.0
          : math.sqrt(math.log(1 - .68) / math.log(.5));
      final allRaw = <double>[];
      final errs = <String, List<double>>{
        for (final k in ['raw', 'legacy_ekf', 'p01_ekf', 'p01_p02']) k: [],
      };
      final distErrs = <String, List<double>>{for (final k in errs.keys) k: []};
      final own = <String, List<double>>{for (final k in errs.keys) k: []};
      final gapErrs = <String, List<double>>{'linear': [], 'pchip': []};
      final sessions = <Map<String, dynamic>>[];
      var totalSource = 0,
          totalValid = 0,
          totalMatched = 0,
          totalCommon = 0,
          totalAccepted = 0,
          totalMasked = 0;
      for (var i = 0; i < 12; i++) {
        final id = 'c${i.toString().padLeft(2, '0')}';
        final source =
            jsonDecode(File('$root/fixes/$id.json').readAsStringSync()) as List;
        final gt =
            jsonDecode(File('$root/ground-truth/$id.json').readAsStringSync())
                as List;
        totalSource += source.length;
        final day = DateTime.parse(source.first['datetime'] as String).toUtc();
        expect(
          source.every(
            (r) =>
                DateTime.parse(r['datetime'] as String).toUtc().day == day.day,
          ),
          true,
        );
        final truth = truthBySecond(gt, day);
        final byTime = <int, data.Fix>{};
        for (final item in source) {
          final r = item as Map;
          final p = point(r), conf = r['confidence'];
          if (p == null || conf is! num || !conf.isFinite || conf <= 0) {
            continue;
          }
          final t = DateTime.parse(
            r['datetime'] as String,
          ).millisecondsSinceEpoch;
          // Unknown sensor speed sentinel, no synthetic speed from noisy positions.
          byTime.putIfAbsent(
            t,
            () => (t, p, -1.0, conf.toDouble() * scale, null),
          );
        }
        final rows = byTime.values.toList()
          ..sort((a, b) => a.$1.compareTo(b.$1));
        totalValid += rows.length;
        final raw = {for (final r in rows) r.$1: r.$2};
        final matches = matchTimes(raw.keys, truth);
        totalMatched += matches.length;
        allRaw.addAll(
          matches.entries.map((e) => data.d(raw[e.value]!, truth[e.key]!)),
        );
        final replays = {
          'legacy_ekf': active.replay(
            rows,
            admission: false,
            enableCorrection: false,
            course: false,
            activityType: 'cycling',
          ),
          'p01_ekf': active.replay(
            rows,
            admission: true,
            enableCorrection: false,
            course: false,
            activityType: 'cycling',
          ),
          'p01_p02': active.replay(
            rows,
            admission: true,
            enableCorrection: true,
            course: false,
            activityType: 'cycling',
          ),
        };
        totalAccepted += replays['p01_p02']!.accepted;
        final positions = {
          'raw': raw,
          for (final e in replays.entries) e.key: e.value.positions,
        };
        final common =
            matches.keys
                .where(
                  (e) =>
                      positions.values.every((p) => p.containsKey(matches[e])),
                )
                .toList()
              ..sort();
        totalCommon += common.length;
        final per = <String, dynamic>{};
        for (final e in positions.entries) {
          final available = matches.keys
              .where((t) => e.value.containsKey(matches[t]))
              .toList();
          own[e.key]!.addAll(
            available.map((t) => data.d(e.value[matches[t]]!, truth[t]!)),
          );
          final errors = common
              .map((t) => data.d(e.value[matches[t]]!, truth[t]!))
              .toList();
          errs[e.key]!.addAll(errors);
          var td = 0.0, pd = 0.0;
          for (var j = 1; j < common.length; j++) {
            final t = common[j], prev = common[j - 1];
            if (t - prev != 1) continue;
            td += data.d(truth[prev]!, truth[t]!);
            pd += data.d(e.value[matches[prev]]!, e.value[matches[t]]!);
          }
          if (td > 0) distErrs[e.key]!.add((pd - td).abs() / td * 100);
          per[e.key] = {
            ...stats(errors),
            'matched_output': available.length,
            'adjacent_reference_m': td,
            'adjacent_estimate_m': pd,
            'adjacent_distance_error_pct': td > 0
                ? (pd - td).abs() / td * 100
                : null,
            if (replays.containsKey(e.key)) ...{
              'accepted': replays[e.key]!.accepted,
              'p01_extra_rejects': replays[e.key]!.preprocessedRejected,
              'route_breaks': replays[e.key]!.breaks,
            },
          };
        }
        // Mask by estimated UTC second on a fixed stride, not reference labels.
        // Preserve original sample timestamps; only evaluate inserted points at
        // source epochs intentionally withheld, never an observed endpoint.
        final kept = rows.where((r) => epoch(r.$1) % 5 == 0).toList();
        final keptEpochs = kept.map((r) => epoch(r.$1)).toSet();
        final masked = matches.keys
            .where((t) => !keptEpochs.contains(t))
            .toSet();
        totalMasked += masked.length;
        final batch = TrajectoryPreprocessor.forActivity('cycling')
            .processBatch([
              for (var j = 0; j < kept.length; j++) data.sample(kept[j], j),
            ]);
        final reconstruction = {
          for (final method in ReconstructionMethod.values)
            method: const KinematicTrajectoryReconstructionEngine()
                .reconstructTrajectory(
                  points: batch.processedPoints,
                  activityType: 'cycling',
                  method: method,
                ),
        };
        final predictions = <String, Map<int, LatLng>>{};
        for (final method in reconstruction.entries) {
          final inserted = {
            for (final p in method.value.points.where((p) => p.isInterpolated))
              p.timestamp.millisecondsSinceEpoch: p.point,
          };
          final m = matchTimes(inserted.keys, truth);
          predictions[method.key == ReconstructionMethod.linearChord
              ? 'linear'
              : 'pchip'] = {
            for (final e in m.entries.where((e) => masked.contains(e.key)))
              e.key: inserted[e.value]!,
          };
        }
        final gapTimes = masked
            .where((t) => predictions.values.every((p) => p.containsKey(t)))
            .toList();
        final gapPer = <String, dynamic>{};
        for (final e in predictions.entries) {
          final es = gapTimes
              .map((t) => data.d(e.value[t]!, truth[t]!))
              .toList();
          gapErrs[e.key]!.addAll(es);
          gapPer[e.key] = stats(es);
        }
        sessions.add({
          'id': id,
          'source_rows': source.length,
          'valid_unique_fixes': rows.length,
          'unique_reference_seconds': truth.length,
          'matched': matches.length,
          'common': common.length,
          'models': per,
          'masked_reference_epochs': masked.length,
          'reconstruction': gapPer,
          'sparse_retained_input': kept.length,
          'sparse_p01_accepted': batch.processedPoints
              .where((p) => p.isAccepted)
              .length,
        });
      }
      expect(totalSource, 27237);
      expect(totalMatched, greaterThan(0));
      output['source_rows'] = totalSource;
      output[variant] = {
        'accuracy_proxy_scale': scale,
        'valid_unique_fixes': totalValid,
        'raw_matched': totalMatched,
        'common_matched': totalCommon,
        'accepted_p01_p02': totalAccepted,
        'raw_all_matched': stats(allRaw),
        'models': {
          for (final k in errs.keys)
            k: {
              ...stats(errs[k]!),
              'own_matched': own[k]!.length,
              'own_mask': stats(own[k]!),
              'mean_adjacent_distance_error_pct': distErrs[k]!.isEmpty
                  ? null
                  : distErrs[k]!.reduce((a, b) => a + b) / distErrs[k]!.length,
              'distance_sessions': distErrs[k]!.length,
            },
        },
        'masked_reference_epochs': totalMasked,
        'reconstruction': {for (final k in gapErrs.keys) k: stats(gapErrs[k]!)},
        'sessions': sessions,
      };
    }
    final file = File(
      'tooling/benchmark/results/cycling_snappergps_20261119/manifest.json',
    );
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(output)}\n',
    );
    for (final variant in ['reported_radius', 'gaussian_68_proxy']) {
      stdout.writeln(
        jsonEncode({
          variant: Map<String, dynamic>.from(output[variant] as Map)
            ..remove('sessions'),
        }),
      );
    }
  });
}
