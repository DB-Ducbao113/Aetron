// Development component replay. Uses the actual Dart filters, never a duplicate port.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:latlong2/latlong.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/one_euro_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/kalman/tracelet_position_kalman.dart';

typedef Row = Map<String, dynamic>;
const radius = 6378137.0;
double distance(LatLng a, LatLng b) {
  final p = math.pi / 180;
  final h =
      math.pow(math.sin((b.latitude - a.latitude) * p / 2), 2) +
      math.cos(a.latitude * p) *
          math.cos(b.latitude * p) *
          math.pow(math.sin((b.longitude - a.longitude) * p / 2), 2);
  return 2 * radius * math.asin(math.sqrt(h.clamp(0, 1)));
}

double mean(Iterable<num> v) =>
    v.isEmpty ? 0 : v.fold<double>(0, (a, b) => a + b) / v.length;

class Case {
  Case(this.id, this.activity, this.reference, this.gps);
  final String id, activity;
  final Row reference;
  final List<List<dynamic>> gps;
  String get dataset => reference['dataset'] as String;
  String get group => '${reference['group'] ?? id}';
  String split = 'diagnostic_single_group';
}

// Secondary diagnostics, excluded from the registered parameter-selection utility.
Row responseDiagnostics(Map<int, LatLng> output, Map truth) {
  final times = truth.keys.map((t) => int.parse('$t')).toList()..sort();
  ({int time, LatLng point})? nearest(int target) {
    var low = 0, high = times.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (times[mid] < target) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    int? best;
    for (final index in [low - 1, low]) {
      if (index >= 0 &&
          index < times.length &&
          (best == null ||
              (times[index] - target).abs() < (best - target).abs()))
        best = times[index];
    }
    if (best == null || (best - target).abs() > 500000) return null;
    final point = truth['$best'] as List;
    return (
      time: best,
      point: LatLng((point[0] as num).toDouble(), (point[1] as num).toDouble()),
    );
  }

  final squares = List.filled(11, 0.0);
  var count = 0;
  final corners = <(int, double, double)>[];
  for (final entry in output.entries) {
    final center = nearest(entry.key),
        before = nearest(entry.key - 5000000),
        after = nearest(entry.key + 5000000);
    if (center != null &&
        before != null &&
        after != null &&
        distance(before.point, center.point) >= 5 &&
        distance(center.point, after.point) >= 5) {
      final cosine = math.cos(center.point.latitude * math.pi / 180);
      final ax = (center.point.longitude - before.point.longitude) * cosine,
          ay = center.point.latitude - before.point.latitude;
      final bx = (after.point.longitude - center.point.longitude) * cosine,
          by = after.point.latitude - center.point.latitude;
      final angle = math.acos(
        ((ax * bx + ay * by) /
                (math.sqrt(ax * ax + ay * ay) * math.sqrt(bx * bx + by * by)))
            .clamp(-1, 1),
      );
      if (angle >= math.pi / 6)
        corners.add((entry.key, angle, distance(entry.value, center.point)));
    }
    final a = nearest(entry.key - 1000000), b = nearest(entry.key + 1000000);
    if (a == null ||
        b == null ||
        b.time <= a.time ||
        distance(a.point, b.point) / (b.time - a.time) * 1e6 < 1)
      continue;
    final shifted = [
      for (var lag = -5; lag <= 5; lag++) nearest(entry.key - lag * 1000000),
    ];
    if (shifted.any((p) => p == null)) continue;
    for (var i = 0; i < shifted.length; i++)
      squares[i] += math.pow(distance(entry.value, shifted[i]!.point), 2);
    count++;
  }
  corners.sort((a, b) => b.$2.compareTo(a.$2));
  final retained = <(int, double, double)>[];
  for (final c in corners) {
    if (retained.every((p) => (p.$1 - c.$1).abs() > 5000000)) retained.add(c);
  }
  int? lag;
  if (count >= 20) {
    final indices = List.generate(11, (i) => i)
      ..sort((a, b) {
        final difference = squares[a] - squares[b];
        if (difference.abs() > 1e-9) return difference.sign.toInt();
        return (a - 5).abs().compareTo((b - 5).abs());
      });
    lag = indices.first - 5;
  }
  return {
    'trajectory_lag_seconds': lag,
    'response_observations': count,
    'derived_corner_position_rmse_m': retained.isEmpty
        ? null
        : math.sqrt(mean(retained.map((c) => c.$3 * c.$3))),
    'derived_corners': retained.length,
  };
}

Row evaluate(
  Case workout,
  String algorithm,
  OneEuroParameters parameters, {
  bool includeResponse = false,
}) {
  var euro = OneEuroGpsFilter(parameters), kalman = TraceletPositionKalman();
  LatLng? previous;
  int? previousT;
  var total = 0.0, squared = 0.0, matches = 0, resets = 0, edges = 0;
  final outputs = <int, LatLng>{};
  for (final e in workout.gps) {
    final t = e[0] as int;
    final lat = (e[2] as num?)?.toDouble(), lon = (e[3] as num?)?.toDouble();
    final accuracy = (e[4] as num?)?.toDouble();
    if (lat == null ||
        lon == null ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 90 ||
        lon.abs() > 180 ||
        accuracy == null ||
        !accuracy.isFinite ||
        accuracy <= 0 ||
        accuracy > 100 ||
        (previousT != null && t <= previousT))
      continue;
    if (previousT != null && t - previousT > 5000000) {
      euro.reset();
      kalman.reset();
      previous = null;
      resets++;
    }
    final raw = LatLng(lat, lon);
    final filtered = switch (algorithm) {
      'raw' => raw,
      'tracelet_original' => kalman.update(
        point: raw,
        accuracyMeters: accuracy,
        timestampMs: t ~/ 1000,
      ),
      _ => euro.update(
        raw,
        DateTime.fromMicrosecondsSinceEpoch(t, isUtc: true),
      )!,
    };
    if (previous != null) {
      total += distance(previous, filtered);
      edges++;
    }
    previous = filtered;
    previousT = t;
    outputs[t] = filtered;
    final truth = (workout.reference['rtk'] as Map?)?['$t'];
    if (truth is List) {
      squared += math.pow(
        distance(
          filtered,
          LatLng((truth[0] as num).toDouble(), (truth[1] as num).toDouble()),
        ),
        2,
      );
      matches++;
    }
  }
  final target = (workout.reference['distance_m'] as num?)?.toDouble();
  final error = target == null || edges == 0 ? null : total - target;
  return {
    'id': workout.id,
    'activity': workout.activity,
    'dataset': workout.dataset,
    'group': workout.group,
    'split': workout.split,
    'fixes': outputs.length,
    'gap_resets': resets,
    'distance_m': total,
    'distance_available': edges > 0,
    'distance_error_m': error,
    'distance_absolute_error_m': error?.abs(),
    'distance_ape_percent': target != null && target > 0 && error != null
        ? error.abs() / target * 100
        : null,
    'position_rmse_m': matches > 0 ? math.sqrt(squared / matches) : null,
    'matched_positions': matches,
    'stationary_false_m': workout.reference['stationary'] == true && edges > 0
        ? total
        : null,
    'corner_distortion': null,
    'physical_response_latency': null,
    if (includeResponse && workout.reference['rtk'] is Map)
      ...responseDiagnostics(outputs, workout.reference['rtk'] as Map),
  };
}

Row aggregate(List<Row> rows) {
  final result = <String, dynamic>{};
  for (final dataset in rows.map((r) => r['dataset'] as String).toSet()) {
    final subset = rows.where((r) => r['dataset'] == dataset).toList();
    // Correlated device/windows have equal weight within a physical group.
    final groups = subset.map((r) => r['group'] as String).toSet();
    final metrics = <String, dynamic>{
      'workouts': subset.length,
      'groups': groups.length,
      for (final key in [
        'matched_positions',
        'response_observations',
        'derived_corners',
      ])
        key: subset.fold<int>(0, (n, r) => n + (r[key] as int? ?? 0)),
    };
    for (final key in [
      'distance_absolute_error_m',
      'distance_ape_percent',
      'distance_error_m',
      'position_rmse_m',
      'stationary_false_m',
      'trajectory_lag_seconds',
      'derived_corner_position_rmse_m',
    ]) {
      final values = <double>[];
      for (final group in groups) {
        final offered = subset
            .where((r) => r['group'] == group && r[key] != null)
            .map((r) => r[key] as num);
        if (offered.isNotEmpty) values.add(mean(offered));
      }
      metrics[key] = values.isEmpty ? null : mean(values);
    }
    result[dataset] = metrics;
  }
  return result;
}

Future<void> main(List<String> args) async {
  if (args.length != 2)
    throw ArgumentError('calibrate_gps.dart INPUT_ROOT OUTPUT_JSON');
  final root = Directory(args[0]);
  final manifest =
      jsonDecode(
            await File(p.join(root.path, 'input_manifest.json')).readAsString(),
          )
          as Row;
  final workouts = <Case>[], provenance = <String, dynamic>{};
  for (final activity in ['walking', 'running', 'cycling']) {
    final input = File(p.join(root.path, '$activity.jsonl')),
        refFile = File(p.join(root.path, '$activity-reference.json'));
    final inputHash = (await sha256.bind(input.openRead()).first).toString();
    final refHash = (await sha256.bind(refFile.openRead()).first).toString();
    if (inputHash != manifest[activity]['input_sha256'] ||
        refHash != manifest[activity]['reference_sha256'])
      throw StateError('Source SHA mismatch: $activity');
    final refs = jsonDecode(await refFile.readAsString()) as Row;
    provenance[activity] = {
      'input_sha256': inputHash,
      'reference_sha256': refHash,
    };
    await for (final line
        in input
            .openRead()
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      final row = jsonDecode(line) as Row, id = row['id'] as String;
      if (id.startsWith('masked/')) continue;
      final reference = Map<String, dynamic>.from(refs[id] as Map);
      final gps = (row['events'] as List)
          .where((e) => e[1] == 'gps')
          .map((e) => List<dynamic>.from(e as List))
          .toList();
      if (gps.isNotEmpty) workouts.add(Case(id, activity, reference, gps));
    }
  }
  for (final dataset in workouts.map((c) => c.dataset).toSet()) {
    final subset = workouts.where((c) => c.dataset == dataset).toList();
    final groups = subset.map((c) => c.group).toSet().toList()..sort();
    if (groups.length < 2) continue;
    final boundary = math.max(1, (groups.length * 2 / 3).floor());
    for (final c in subset)
      c.split = groups.indexOf(c.group) < boundary ? 'fit' : 'validation';
  }
  final grid = <OneEuroParameters>[
    for (final min in [.05, .1, .25, .5, 1.0, 2.0])
      for (final beta in [0.0, .001, .01, .1, 1.0])
        for (final d in [.5, 1.0, 2.0])
          OneEuroParameters(minCutoff: min, beta: beta, dCutoff: d),
  ];
  final outcomes = <Row>[];
  final eligible = workouts
      .where((c) => c.reference['distance_m'] is num)
      .toList();
  for (final entry in [
    'raw',
    'tracelet_original',
    'one_euro_author',
    for (var i = 0; i < grid.length; i++) 'grid_$i',
  ]) {
    final parameters = entry.startsWith('grid_')
        ? grid[int.parse(entry.substring(5))]
        : const OneEuroParameters();
    final rows = eligible.map((c) => evaluate(c, entry, parameters)).toList();
    outcomes.add({
      'algorithm': entry,
      'parameters': entry == 'raw' || entry == 'tracelet_original'
          ? null
          : parameters.toJson(),
      'fit': aggregate(rows.where((r) => r['split'] == 'fit').toList()),
      'validation': aggregate(
        rows.where((r) => r['split'] == 'validation').toList(),
      ),
      'diagnostic_single_group': aggregate(
        rows.where((r) => r['split'] == 'diagnostic_single_group').toList(),
      ),
    });
    stdout.writeln('$entry complete');
  }
  // Endpoint ranks are unitless selection utilities, never accuracy scores.
  final rankSum = <String, double>{
    for (final o in outcomes) o['algorithm'] as String: 0,
  };
  var endpoints = 0;
  final datasets = (outcomes.first['validation'] as Row).keys;
  for (final dataset in datasets) {
    final perEndpoint = <Map<String, double>>[];
    for (final key in [
      'distance_absolute_error_m',
      'distance_ape_percent',
      'position_rmse_m',
      'stationary_false_m',
    ]) {
      if (outcomes.first['validation'][dataset][key] == null) continue;
      final sorted =
          outcomes
              .map(
                (o) => MapEntry(
                  o['algorithm'] as String,
                  (o['validation'][dataset][key] as num).toDouble(),
                ),
              )
              .toList()
            ..sort((a, b) => a.value.compareTo(b.value));
      final ranks = <String, double>{};
      for (var start = 0; start < sorted.length;) {
        var end = start + 1;
        while (end < sorted.length &&
            (sorted[end].value - sorted[start].value).abs() < 1e-9)
          end++;
        for (var i = start; i < end; i++)
          ranks[sorted[i].key] = (start + end - 1) / 2 + 1;
        start = end;
      }
      perEndpoint.add(ranks);
    }
    if (perEndpoint.isEmpty) continue;
    for (final name in rankSum.keys)
      rankSum[name] = rankSum[name]! + mean(perEndpoint.map((r) => r[name]!));
    endpoints++;
  }
  for (final o in outcomes)
    o['validation_equal_dataset_rank'] = rankSum[o['algorithm']]! / endpoints;
  double deviation(Row o) {
    final p = o['parameters'] as Row;
    return math.log((p['min_cutoff'] as num).toDouble()).abs() +
        (p['beta'] as num).toDouble() +
        math.log((p['d_cutoff'] as num).toDouble()).abs();
  }

  final candidates = outcomes.where((o) => o['parameters'] != null).toList()
    ..sort((a, b) {
      final rank = (a['validation_equal_dataset_rank'] as double).compareTo(
        b['validation_equal_dataset_rank'] as double,
      );
      if (rank != 0) return rank;
      final defaults = deviation(a).compareTo(deviation(b));
      if (defaults != 0) return defaults;
      if (a['algorithm'] == 'one_euro_author') return -1;
      if (b['algorithm'] == 'one_euro_author') return 1;
      return (a['algorithm'] as String).compareTo(b['algorithm'] as String);
    });
  final best = candidates.first,
      author = outcomes.firstWhere((o) => o['algorithm'] == 'one_euro_author');
  var improvements = 0;
  for (final dataset in datasets) {
    final b = best['validation'][dataset]['distance_absolute_error_m'] as num?;
    final a =
        author['validation'][dataset]['distance_absolute_error_m'] as num?;
    if (a != null && b != null && b < a) improvements++;
  }
  final selected = improvements >= 2 ? best : author;
  final selectedParams = selected['parameters'] as Row;
  final behavior = <Row>[];
  for (final activity in ['walking', 'running', 'cycling']) {
    final subset = workouts.where((c) => c.activity == activity).toList();
    final p = OneEuroParameters(
      minCutoff: (selectedParams['min_cutoff'] as num).toDouble(),
      beta: (selectedParams['beta'] as num).toDouble(),
      dCutoff: (selectedParams['d_cutoff'] as num).toDouble(),
    );
    final rows = subset.map((c) => evaluate(c, 'selected', p)).toList();
    behavior.add({
      'activity': activity,
      'workouts': rows.length,
      'fixes': rows.fold<int>(0, (n, r) => n + (r['fixes'] as int)),
      'accuracy_ground_truth_workouts': rows
          .where((r) => r['distance_error_m'] != null)
          .length,
      'aggregate_exposed_development': aggregate(rows),
    });
  }
  final neighbors = <Row>[];
  for (final key in selectedParams.keys) {
    final axis = switch (key) {
      'min_cutoff' => [.05, .1, .25, .5, 1.0, 2.0],
      'beta' => [0.0, .001, .01, .1, 1.0],
      _ => [.5, 1.0, 2.0],
    };
    final index = axis.indexOf(selectedParams[key]);
    for (final next in [index - 1, index + 1]) {
      if (next < 0 || next >= axis.length) continue;
      final parameters = {...selectedParams, key: axis[next]};
      final match = outcomes.firstWhere(
        (o) =>
            o['parameters'] is Map &&
            parameters.keys.every((k) => o['parameters'][k] == parameters[k]),
      );
      neighbors.add({'changed_parameter': key, ...match});
    }
  }
  final response = <String, dynamic>{};
  for (final algorithm in [
    'raw',
    'tracelet_original',
    'one_euro_author',
    'selected',
  ]) {
    final parameters = algorithm == 'selected'
        ? OneEuroParameters(
            minCutoff: (selectedParams['min_cutoff'] as num).toDouble(),
            beta: (selectedParams['beta'] as num).toDouble(),
            dCutoff: (selectedParams['d_cutoff'] as num).toDouble(),
          )
        : const OneEuroParameters();
    final rows = eligible
        .where((c) => c.reference['rtk'] is Map)
        .map((c) => evaluate(c, algorithm, parameters, includeResponse: true))
        .toList();
    response[algorithm] = {
      'validation': aggregate(
        rows.where((r) => r['split'] == 'validation').toList(),
      ),
      'diagnostic_single_group': aggregate(
        rows.where((r) => r['split'] == 'diagnostic_single_group').toList(),
      ),
    };
  }
  final report = {
    'schema_version': 1,
    'scope':
        'exposed_development_component_calibration_not_independent_system_benchmark',
    'provenance': provenance,
    'membership': [
      for (final c in workouts)
        {
          'id': c.id,
          'activity': c.activity,
          'dataset': c.dataset,
          'group': c.group,
          'split': c.split,
        },
    ],
    'one_euro_source': '3e2b68b692be3465444057698819ac258ddcdc71',
    'author_parameters': const OneEuroParameters().toJson(),
    'grid_configurations': grid.length,
    'common_input_policy':
        'ordered finite coordinates; observed accuracy in (0,100] m; reset gaps >5s, no gap chord; shared R=6378137 m',
    'selection':
        'mean endpoint rank within dataset, then equal dataset ranks; grouped development validation; require distance MAE improvement over author on >=2 datasets',
    'tie_break':
        'closest to author defaults in logarithmic cutoff space, nonnegative beta deviation; identical beta=0 derivative settings prefer d_cutoff=1',
    'best_grid': best,
    'selected': selected,
    'datasets_improved_distance_mae_over_author': improvements,
    'sensitivity_neighbors': neighbors,
    'results': outcomes,
    'activity_behavior': behavior,
    'secondary_response_diagnostics_excluded_from_selection': response,
    'limitations': [
      'not actual Record causal replay or final system evaluation',
      'GPS input only; no native/source-switch truth',
      'Running distance accuracy unavailable without independent reference',
      'corners derived from RTK; phase lag is coarse, alignment-dependent and not sensor-to-screen latency; no surveyed corner radius/doorway annotations',
      'single-group sources diagnostic only; masked variants excluded',
      'no final holdout access or parameter fitting on independent tests',
    ],
  };
  await File(
    args[1],
  ).writeAsString('${const JsonEncoder.withIndent('  ').convert(report)}\n');
  stdout.writeln('selected ${selected['algorithm']} ${selected['parameters']}');
}
