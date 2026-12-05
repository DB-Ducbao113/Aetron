import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import '../tooling/benchmark/gnss_phase_selection_test.dart' as data;
import '../tooling/benchmark/gnss_p01_p02_active_replay_test.dart' as run;
import 'helpers/benchmark/one_euro_display_comparator.dart';

Map<String, Object?> stats(List<double> x) {
  if (x.isEmpty) return {'n': 0};
  final sorted = [...x]..sort();
  return {
    'n': x.length,
    'mae_m': x.reduce((a, b) => a + b) / x.length,
    'rmse_m': math.sqrt(x.fold(0.0, (s, e) => s + e * e) / x.length),
    'p95_m': sorted[(.95 * sorted.length).ceil() - 1],
    'max_m': sorted.last,
  };
}

void main() {
  test('fixed defaults reproduce pinned author Python vectors', () {
    final fixture = jsonDecode(
      File('test/fixtures/one_euro_author_defaults.json').readAsStringSync(),
    );
    for (final v in fixture['vectors']) {
      final f = OneEuroDefaultComparator((v['frequency'] as num).toDouble());
      for (final row in v['values']) {
        expect(
          f.update((row[1] as num).toDouble(), (row[0] as num).toDouble()),
          closeTo((row[2] as num).toDouble(), 1e-12),
        );
      }
    }
  });
  test(
    'point adapter unwraps repeated dateline crossing and resets to identity',
    () {
      final f = OneEuroMarkerComparator();
      for (final (t, lon) in [
        (0.0, 179.9),
        (1.0, -179.9),
        (2.0, -179.8),
        (3.0, 179.9),
        (4.0, 179.8),
      ]) {
        final p = f.update(0, lon, t, reset: t == 0);
        expect(p.$2.abs(), greaterThan(179));
      }
      expect(f.update(12, 24, 4, reset: true), (12.0, 24.0));
    },
  );
  final registered = Platform.environment['B2_REGISTERED_CYCLING'];
  test(
    'B2 actual registered native and masked Cycling component marker support',
    () {
      final cases = jsonDecode(File(registered!).readAsStringSync()) as List;
      final totals = <String, Map<String, List<double>>>{};
      final routes = <Map<String, Object?>>[];
      for (final c in cases) {
        final rows = <data.Fix>[
          for (final e in c['gps'])
            (
              (e[0] as num).toInt() ~/ 1000,
              LatLng((e[2] as num).toDouble(), (e[3] as num).toDouble()),
              (e[5] as num?)?.toDouble() ?? -1,
              (e[4] as num).toDouble(),
              (e[7] as num?)?.toDouble(),
            ),
        ];
        final truth = <int, LatLng>{
          for (final e in (c['rtk'] as Map).entries)
            int.parse(e.key) ~/ 1000: LatLng(
              (e.value[0] as num).toDouble(),
              (e.value[1] as num).toDouble(),
            ),
        };
        final baseline = run.replay(
          rows,
          p01: true,
          p02: true,
          course: false,
          activityType: 'cycling',
          algorithm: GpsFilterAlgorithm.acceptedGnss,
        );
        final filter = OneEuroMarkerComparator();
        LatLng? previous;
        final predictions = <int, LatLng>{};
        final seenTimes = <int>{};
        for (final row in rows) {
          if (!seenTimes.add(row.$1)) continue;
          final measurement = baseline.acceptedMeasurements[row.$1];
          if (measurement != null) {
            final point = baseline.positions[row.$1]!;
            final pair = filter.update(
              point.latitude,
              point.longitude,
              row.$1 / 1000,
              reset: measurement.reset,
            );
            previous = LatLng(pair.$1, pair.$2);
          }
          if (previous != null) predictions[row.$1] = previous;
        }
        expect(predictions.keys, baseline.positions.keys);
        final errors = {
          for (final k in [
            'accepted',
            'one_euro',
            'accepted_turn_proxy',
            'one_euro_turn_proxy',
          ])
            k: <double>[],
        };
        final matched =
            truth.keys.where((t) => baseline.positions.containsKey(t)).toList()
              ..sort();
        for (var i = 0; i < matched.length; i++) {
          final t = matched[i];
          errors['accepted']!.add(data.d(baseline.positions[t]!, truth[t]!));
          errors['one_euro']!.add(data.d(predictions[t]!, truth[t]!));
          if (i > 0 && i + 1 < matched.length) {
            final angle =
                (const Distance().bearing(truth[matched[i - 1]]!, truth[t]!) -
                        const Distance().bearing(
                          truth[t]!,
                          truth[matched[i + 1]]!,
                        ))
                    .abs();
            if (math.min(angle, 360 - angle) >= 60) {
              errors['accepted_turn_proxy']!.add(errors['accepted']!.last);
              errors['one_euro_turn_proxy']!.add(errors['one_euro']!.last);
            }
          }
        }
        final tier = c['tier'] as String;
        final total = totals.putIfAbsent(
          tier,
          () => {for (final k in errors.keys) k: <double>[]},
        );
        for (final k in errors.keys) {
          total[k]!.addAll(errors[k]!);
        }
        routes.add({
          'id': c['id'],
          'tier': tier,
          'raw': rows.length,
          'rtk_offered': truth.length,
          'matched_marker': matched.length,
          'admitted': baseline.accepted,
          'metrics': {for (final k in errors.keys) k: stats(errors[k]!)},
        });
      }
      expect(cases, hasLength(28));
      expect(
        {
          for (final t in [
            'phase_native',
            'phase_masked',
            'phase_code_native',
            'phase_code_masked',
          ])
            t: routes.where((r) => r['tier'] == t).length,
        },
        {
          'phase_native': 4,
          'phase_masked': 4,
          'phase_code_native': 10,
          'phase_code_masked': 10,
        },
      );
      expect(totals.values.every((v) => v['accepted']!.isNotEmpty), isTrue);
      final report = {
        'scope':
            'Actual frozen registered Cycling GPS events; component replay of admission and held marker (not full Record); same UTC-ms matched support, rejected epochs retained as marker holds, no source masks changed. Native metadata other than speed/heading/accuracy are not injected in this component.',
        'tiers': {
          for (final t in totals.keys)
            t: {for (final k in totals[t]!.keys) k: stats(totals[t]![k]!)},
        },
        'routes': routes,
      };
      final output = Platform.environment['REPLAY_OUTPUT'];
      if (output != null) {
        File(
          '$output/b2_registered_cycling.json',
        ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
      }
    },
    tags: ['external-data'],
    skip: registered == null,
  );
  for (final mode in ['walking', 'cycling']) {
    final folder =
        Platform.environment[mode == 'walking'
            ? 'TU_WIEN_DATA'
            : 'TU_WIEN_CYCLING_DATA'];
    test(
      'B2 fixed-default display comparison on all matched $mode marker epochs',
      () {
        final files =
            Directory(folder!)
                .listSync(recursive: true)
                .whereType<File>()
                .where((f) => f.uri.pathSegments.last == 'raw_gps.csv')
                .toList()
              ..sort((a, b) => a.path.compareTo(b.path));
        expect(files.length, 10);
        final errors = {
          for (final k in ['accepted', 'one_euro']) k: <double>[],
        };
        final routes = <Map<String, Object?>>[];
        var offered = 0, admitted = 0, resets = 0;
        final elapsed = Stopwatch();
        for (final file in files) {
          final rows = data.raw(file.path),
              truth = data.reference('${file.parent.path}/truth.csv');
          final baseline = run.replay(
            rows,
            p01: true,
            p02: true,
            course: false,
            activityType: mode,
            algorithm: GpsFilterAlgorithm.acceptedGnss,
          );
          final filter = OneEuroMarkerComparator();
          LatLng? previous;
          final per = {for (final k in errors.keys) k: <double>[]};
          var resetError = 0.0, matched = 0;
          // Candidate is explicitly a post-filter of current accepted-GNSS marker
          // epochs, updated only on admitted fixes; rejected epochs hold state.
          // Existing route admission/marker hold precede this source scalar filter.
          final seenTimes = <int>{};
          for (final row in rows) {
            if (!seenTimes.add(row.$1)) continue;
            final t = row.$1;
            final measurement = baseline.acceptedMeasurements[t];
            if (measurement != null) {
              if (measurement.reset) resets++;
              final point = baseline.positions[t]!;
              elapsed.start();
              final filteredPair = filter.update(
                point.latitude,
                point.longitude,
                t / 1000,
                reset: measurement.reset,
              );
              final filtered = LatLng(filteredPair.$1, filteredPair.$2);
              elapsed.stop();
              previous = filtered;
              if (measurement.reset) {
                resetError = math.max(resetError, data.d(point, filtered));
              }
              admitted++;
            }
            final reference = truth[t];
            if (reference == null) continue;
            offered++;
            if (measurement == null) continue;
            per['accepted']!.add(data.d(baseline.positions[t]!, reference));
            per['one_euro']!.add(data.d(previous!, reference));
            matched++;
          }
          expect(per['accepted']!.length, per['one_euro']!.length);
          expect(resetError, lessThan(1e-7));
          for (final k in errors.keys) {
            errors[k]!.addAll(per[k]!);
          }
          routes.add({
            'route': file.parent.path.substring(folder.length + 1),
            'raw': rows.length,
            'accepted': baseline.accepted,
            'matched': matched,
            'route_appended': baseline.displaySegments.fold<int>(
              0,
              (n, s) => n + s.length,
            ),
            'canonical_control_m': baseline.liveDistanceMeters,
            'reset_identity_error_m': resetError,
            'metrics': {for (final k in per.keys) k: stats(per[k]!)},
          });
        }
        expect(errors['accepted'], isNotEmpty);
        final report = {
          'mode': mode,
          'pipeline':
              'Current admitted acceptedGnss marker -> per-axis source-default lowpass; full held/rejected epochs not scored as accepted; existing append contract unchanged and candidate route adoption not claimed.',
          'offered_rtk': offered,
          'admitted_all': admitted,
          'matched_metrics': {
            for (final k in errors.keys) k: stats(errors[k]!),
          },
          'resets': resets,
          'scalar_pair_total_us': elapsed.elapsedMicroseconds,
          'scalar_pair_us_per_admitted': elapsed.elapsedMicroseconds / admitted,
          'routes': routes,
        };
        final output = Platform.environment['REPLAY_OUTPUT'];
        if (output != null) {
          File('$output/b2_$mode.json').writeAsStringSync(
            const JsonEncoder.withIndent('  ').convert(report),
          );
        }
        // ignore: avoid_print
        print(jsonEncode(report));
      },
      tags: ['external-data'],
      skip: folder == null,
    );
  }
}
