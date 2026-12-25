// Formative sensitivity of the selected Caramaschi family, not a system replay.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:latlong2/latlong.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/selected_outdoor_filters.dart';
import 'calibrate_gps.dart' as existing;

typedef Row = Map<String, dynamic>;

// Half/double the reported standard uncertainty: a bounded engineering
// sensitivity test. Published Q is fixed; R and initial position P scale by s².
const scales = [0.5, 1.0, 2.0];

Row evaluate(existing.Case c, double scale) {
  final filter = CaramaschiWalkingFilter();
  LatLng? previous;
  int? previousTime;
  var meters = 0.0, fixes = 0, breaks = 0, matched = 0, squared = 0.0;
  final outputs = <int, LatLng>{};
  for (final e in c.gps) {
    final t = e[0] as int;
    final lat = (e[2] as num?)?.toDouble();
    final lon = (e[3] as num?)?.toDouble();
    final accuracy = (e[4] as num?)?.toDouble();
    // Eligibility uses ORIGINAL accuracy and is invariant across candidates.
    if (lat == null ||
        lon == null ||
        accuracy == null ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 90 ||
        lon.abs() > 180 ||
        !accuracy.isFinite ||
        accuracy <= 0 ||
        accuracy > 100 ||
        (previousTime != null && t <= previousTime)) {
      continue;
    }
    final gap = previousTime != null && t - previousTime > 5000000;
    if (gap) {
      filter.reset();
      previous = null;
      breaks++;
    }
    final dt = previousTime == null ? 1.0 : (t - previousTime) / 1e6;
    final point = filter.update(LatLng(lat, lon), accuracy * scale, dt);
    if (previous != null) meters += existing.distance(previous, point);
    previous = point;
    previousTime = t;
    fixes++;
    outputs[t] = point;
    final truth = (c.reference['rtk'] as Map?)?['$t'];
    if (truth is List) {
      squared += math.pow(
        existing.distance(
          point,
          LatLng((truth[0] as num).toDouble(), (truth[1] as num).toDouble()),
        ),
        2,
      );
      matched++;
    }
  }
  final reference = (c.reference['distance_m'] as num?)?.toDouble();
  final error = fixes > 1 && reference != null ? meters - reference : null;
  return {
    'id': c.id,
    'dataset': c.dataset,
    'group': c.group,
    'split': c.split,
    'tier': c.reference['tier'],
    'fixes': fixes,
    'breaks': breaks,
    'status': fixes > 1 ? 'EVALUATED' : 'UNAVAILABLE',
    'distance_m': fixes > 1 ? meters : null,
    'distance_error_m': error,
    'distance_absolute_error_m': error?.abs(),
    'distance_ape_percent': error != null && reference! > 0
        ? 100 * error.abs() / reference
        : null,
    'position_rmse_m': matched > 0 ? math.sqrt(squared / matched) : null,
    'matched_positions': matched,
    'stationary_false_m': c.dataset == 'Hervanta' && fixes > 1 ? meters : null,
    ...existing.responseDiagnostics(outputs, c.reference['rtk'] as Map? ?? {}),
  };
}

bool noRegression(Row candidate, Row baseline) {
  for (final dataset in baseline.keys) {
    for (final key in [
      'distance_absolute_error_m',
      'position_rmse_m',
      'derived_corner_position_rmse_m',
      'stationary_false_m',
    ]) {
      final b = baseline[dataset][key] as num?;
      final c = candidate[dataset]?[key] as num?;
      if (b != null && (c == null || c > b + 1e-9)) return false;
    }
  }
  return true;
}

Future<void> main(List<String> args) async {
  if (args.length != 2) throw ArgumentError('INPUT_ROOT OUTPUT_JSON');
  final root = args[0];
  final manifestFile = File(p.join(root, 'input_manifest.json'));
  final manifest = jsonDecode(await manifestFile.readAsString()) as Map;
  final input = File(p.join(root, 'walking.jsonl'));
  final references = File(p.join(root, 'walking-reference.json'));
  final inputHash = (await sha256.bind(input.openRead()).first).toString();
  final referenceHash = (await sha256.bind(references.openRead()).first)
      .toString();
  if (inputHash != manifest['walking']['input_sha256'] ||
      referenceHash != manifest['walking']['reference_sha256']) {
    throw StateError('Development input/reference SHA mismatch');
  }
  final refs = jsonDecode(await references.readAsString()) as Map;
  final cases = <existing.Case>[];
  await for (final line
      in input
          .openRead()
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
    final row = jsonDecode(line) as Row;
    final id = row['id'] as String;
    if (id.startsWith('masked/')) continue;
    final ref = Map<String, dynamic>.from(refs[id] as Map);
    if (!['Caramaschi', 'TuWienWalk', 'Hervanta'].contains(ref['dataset'])) {
      continue;
    }
    final gps = (row['events'] as List)
        .where((e) => e[1] == 'gps')
        .map((e) => List<dynamic>.from(e as List))
        .toList();
    cases.add(existing.Case(id, 'walking', ref, gps));
  }
  for (final dataset in cases.map((c) => c.dataset).toSet()) {
    final groups =
        cases
            .where((c) => c.dataset == dataset)
            .map((c) => c.group)
            .toSet()
            .toList()
          ..sort();
    if (groups.length < 2) continue;
    final boundary = math.max(1, (groups.length * 2 / 3).floor());
    for (final c in cases.where((c) => c.dataset == dataset)) {
      c.split = groups.indexOf(c.group) < boundary ? 'fit' : 'validation';
    }
  }
  final outcomes = <Row>[];
  for (final scale in scales) {
    final rows = cases.map((c) => evaluate(c, scale)).toList();
    Row aggregate(String split) =>
        existing.aggregate(rows.where((r) => r['split'] == split).toList());
    outcomes.add({
      'reported_accuracy_std_scale': scale,
      'fit': aggregate('fit'),
      'validation': aggregate('validation'),
      'stationary_diagnostic': aggregate('diagnostic_single_group'),
      'attempted_recordings': rows.length,
      'evaluated_recordings': rows
          .where((r) => r['status'] == 'EVALUATED')
          .length,
      'fixes': rows.fold<int>(0, (n, r) => n + (r['fixes'] as int)),
      'rows': rows,
    });
    stdout.writeln('accuracy scale $scale complete');
  }
  final baseline = outcomes.singleWhere(
    (o) => o['reported_accuracy_std_scale'] == 1.0,
  );
  for (final o in outcomes) {
    // Rank the equal-dataset relative MAE on FIT only; validation is a guard.
    o['fit_relative_mae'] = existing.mean([
      for (final dataset in ['Caramaschi', 'TuWienWalk'])
        (o['fit'][dataset]['distance_absolute_error_m'] as num) /
            (baseline['fit'][dataset]['distance_absolute_error_m'] as num),
    ]);
    final sameCoverage =
        o['evaluated_recordings'] == baseline['evaluated_recordings'] &&
        o['fixes'] == baseline['fixes'];
    final guards =
        sameCoverage &&
        noRegression(o['fit'], baseline['fit']) &&
        noRegression(o['validation'], baseline['validation']) &&
        noRegression(
          o['stationary_diagnostic'],
          baseline['stationary_diagnostic'],
        );
    o['coverage_equal_to_baseline'] = sameCoverage;
    o['all_endpoint_guards_pass'] = guards;
  }
  final eligible =
      outcomes.where((o) => o['all_endpoint_guards_pass'] == true).toList()
        ..sort((a, b) {
          final score = (a['fit_relative_mae'] as double).compareTo(
            b['fit_relative_mae'] as double,
          );
          return score != 0
              ? score
              : ((a['reported_accuracy_std_scale'] as double) - 1)
                    .abs()
                    .compareTo(
                      ((b['reported_accuracy_std_scale'] as double) - 1).abs(),
                    );
        });
  final selected = eligible.first;
  final source = File(
    'lib/features/workout/domain/services/adaptive/selected_outdoor_filters.dart',
  );
  final report = {
    'schema_version': 1,
    'designation': 'EXPOSED_DEVELOPMENT',
    'scope': 'actual_selected_filter_component_not_full_runtime',
    'source_sha256': sha256.convert(await source.readAsBytes()).toString(),
    'runtime_commit': (await Process.run('git', [
      'rev-parse',
      'HEAD',
    ])).stdout.toString().trim(),
    'tool_sha256': sha256
        .convert(await File(Platform.script.toFilePath()).readAsBytes())
        .toString(),
    'shared_evaluator_sha256': sha256
        .convert(
          await File(
            'tooling/verification/adaptive_tracking/calibrate_gps.dart',
          ).readAsBytes(),
        )
        .toString(),
    'input_sha256': inputHash,
    'reference_sha256': referenceHash,
    'grid_std_scales': scales,
    'baseline_std_scale': 1.0,
    'objective':
        'fit equal dataset relative distance MAE; no loss of coverage or any available distance/position/corner/stationary endpoint on fit or development validation',
    'split':
        'sorted participant/acquisition groups; first floor(2N/3) fit; remainder development validation; single-group stationary diagnostic only',
    'membership': [
      for (final c in cases)
        {
          'id': c.id,
          'dataset': c.dataset,
          'group': c.group,
          'split': c.split,
          'tier': c.reference['tier'],
        },
    ],
    'results': outcomes,
    'selected_std_scale': selected['reported_accuracy_std_scale'],
    'runtime_modified': false,
    'limitations': [
      'Exposed component data; not independent validation or final runtime distance.',
      'Original accuracy <=100m, valid coordinates, monotonic time; >5s gaps reset all arms equally.',
      'No Record admission/ownership, native acquisition, storage, worker or app lifecycle in this component study.',
      'Q stays published; R and P0 position use scaled uncertainty together; no parameter is attributed to the paper.',
      'Running distance/speed tuning lacks independent reference on SHL/FitRec; NOT_SUPPORTED.',
      'TU Wien device views share physical acquisition groups; source-level participant metadata unavailable.',
    ],
  };
  await File(
    args[1],
  ).writeAsString('${const JsonEncoder.withIndent('  ').convert(report)}\n');
  stdout.writeln(
    'selected std scale: ${selected['reported_accuracy_std_scale']}',
  );
}
