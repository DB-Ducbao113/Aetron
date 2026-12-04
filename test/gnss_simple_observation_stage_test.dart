import 'dart:convert';
import 'dart:io';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import '../tooling/benchmark/gnss_phase_selection_test.dart' as data;
import '../tooling/benchmark/gnss_p01_p02_active_replay_test.dart' as run;

void main() {
  for (final mode in ['walking', 'cycling']) {
    final folder =
        Platform.environment[mode == 'walking'
            ? 'TU_WIEN_DATA'
            : 'TU_WIEN_CYCLING_DATA'];
    test(
      'raw observation and existing estimation on common $mode support',
      () {
        final inputs =
            Directory(folder!)
                .listSync(recursive: true)
                .whereType<File>()
                .where((file) => file.uri.pathSegments.last == 'raw_gps.csv')
                .toList()
              ..sort((a, b) => a.path.compareTo(b.path));
        final errors = <String, List<double>>{
          'all_raw': [],
          'admitted_identity': [],
          'admitted_runtime': [],
          'admitted_gnss_with_hold': [],
          'raw_excluded': [],
        };
        final rows = <Map<String, Object?>>[];
        final existingAlgorithm = GpsSmoothingService.forActivity(
          mode,
        ).algorithm;
        for (final path in inputs) {
          final raw = data.raw(path.path);
          final references = data.reference('${path.parent.path}/truth.csv');
          final existing = run.replay(
            raw,
            p01: true,
            p02: true,
            course: false,
            activityType: mode,
            algorithm: existingAlgorithm,
          );
          final acceptedGnss = run.replay(
            raw,
            p01: true,
            p02: true,
            course: false,
            activityType: mode,
            algorithm: GpsFilterAlgorithm.acceptedGnss,
          );
          expect(
            existing.acceptedMeasurements.keys,
            acceptedGnss.acceptedMeasurements.keys,
          );
          final perRoute = <String, List<double>>{
            for (final arm in errors.keys) arm: [],
          };
          for (final (time, position, _, _, _) in raw) {
            final reference = references[time];
            if (reference == null) continue;
            final rawError = data.d(position, reference);
            perRoute['all_raw']!.add(rawError);
            if (!existing.acceptedMeasurements.containsKey(time)) {
              perRoute['raw_excluded']!.add(rawError);
              continue;
            }
            perRoute['admitted_identity']!.add(rawError);
            perRoute['admitted_runtime']!.add(
              data.d(existing.positions[time]!, reference),
            );
            perRoute['admitted_gnss_with_hold']!.add(
              data.d(acceptedGnss.positions[time]!, reference),
            );
          }
          for (final arm in perRoute.keys) {
            errors[arm]!.addAll(perRoute[arm]!);
          }
          rows.add({
            'route': path.parent.path.substring(folder.length + 1),
            'n_raw': raw.length,
            'n_admitted': existing.accepted,
            'estimator': existingAlgorithm.name,
            'metrics': stats(perRoute),
          });
        }
        expect(rows, hasLength(10));
        final report = {'mode': mode, 'total': stats(errors), 'routes': rows};
        final output = Platform.environment['REPLAY_OUTPUT'];
        if (output != null) {
          File('$output/wp0304_${mode}.json').writeAsStringSync(
            const JsonEncoder.withIndent('  ').convert(report),
          );
        }
        stdout.writeln(jsonEncode(report['total']));
      },
      tags: ['external-data'],
      skip: folder == null,
    );
  }
}

Map<String, Map<String, double>?> stats(Map<String, List<double>> values) => {
  for (final entry in values.entries)
    entry.key: entry.value.isEmpty ? null : data.stats(entry.value),
};
