import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_preprocessor_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/kinematic_trajectory_reconstruction_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_reconstruction/trajectory_reconstruction_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'helpers/benchmark/fritsch_butland_reference.dart';

const _engine = KinematicTrajectoryReconstructionEngine();
const _distance = Distance(roundResult: false);
const _lengths = [3, 5, 10, 15];
const _methods = {
  'linear': ReconstructionMethod.linearChord,
  'fritsch_carlson': ReconstructionMethod.fritschCarlsonS2,
  'kinematic_hermite': ReconstructionMethod.monotonePchip,
};
const _arms = [
  'linear',
  'fritsch_carlson',
  'fritsch_butland',
  'kinematic_hermite',
];

typedef _Gap = ({int left, int right, String length});
typedef _Stratum = ({String length, String turn});

void main() {
  test(
    'linear chord has the analytical endpoints and affine intermediate positions',
    () {
      final points = [
        _fixturePoint(0, const LatLng(1, 2), altitude: 10),
        _fixturePoint(4500, const LatLng(5.5, 11), altitude: 19),
      ];
      final result = _engine.reconstructTrajectory(
        points: points,
        activityType: 'walking',
        method: ReconstructionMethod.linearChord,
      );
      expect(result.points.map((p) => _epoch(p.timestamp)), [
        0,
        1000,
        2000,
        3000,
        4500,
      ]);
      for (final point in result.points) {
        final elapsed = _epoch(point.timestamp) / 1000;
        expect(point.point.latitude, closeTo(1 + elapsed, 1e-12));
        expect(point.point.longitude, closeTo(2 + 2 * elapsed, 1e-12));
        expect(point.elevationMeters, closeTo(10 + 2 * elapsed, 1e-12));
      }
    },
  );

  test('all four arms share stay and recoverable-gap boundaries', () {
    const point = LatLng(1, 2);
    final knots = [
      _fixturePoint(0, point),
      _fixturePoint(2000, point),
      _fixturePoint(17000, point),
      _fixturePoint(21000, point, stay: true),
      _fixturePoint(37000, point),
      _fixturePoint(40000, point),
    ];
    final predictions = _predictions(knots, 'cycling');
    final expectedEpochs = [
      for (var s = 3; s < 17; s++) s * 1000,
      38000,
      39000,
    ];
    for (final points in predictions.values) {
      expect(points.keys, unorderedEquals(expectedEpochs));
    }
  });

  test(
    'antimeridian comparison detects the current linear and Hermite geometry',
    () {
      final knots = [
        _fixturePoint(0, const LatLng(0, 179.9999)),
        _fixturePoint(4000, const LatLng(0, -179.9999)),
      ];
      final predictions = _predictions(knots, 'cycling');
      const midpoint = LatLng(0, -180);
      for (final arm in ['fritsch_carlson', 'fritsch_butland']) {
        expect(
          _distance.distance(predictions[arm]![2000]!, midpoint),
          lessThan(1e-6),
        );
      }
      for (final arm in ['linear', 'kinematic_hermite']) {
        // This check records the existing defect. It is not an acceptance test.
        expect(predictions[arm]![2000]!.longitude, closeTo(0, 1e-9));
      }
    },
  );

  final roots = {
    'tu_wien_walking': Platform.environment['TU_WIEN_DATA'],
    'tu_wien_cycling': Platform.environment['TU_WIEN_CYCLING_DATA'],
    'pedroam_walking': Platform.environment['PEDROAM_DATA'],
  };
  test(
    'WP-06 paired smartphone reconstruction by gap duration and RTK turn',
    () {
      final results = {
        for (final entry in roots.entries)
          entry.key: _cohort(entry.key, Directory(entry.value!)),
      };
      final receipt = const JsonEncoder.withIndent('  ').convert(results);
      final output = Platform.environment['WP06_RESULT'];
      if (output != null) File(output).writeAsStringSync('$receipt\n');
      for (final entry in results.entries) {
        final summary = entry.value;
        stdout.writeln(
          '${entry.key}: ${summary['input_streams']} streams, '
          '${(summary['masked'] as Map)['all']} masked, '
          '${(summary['observed'] as Map?)?['all']} observed',
        );
      }
    },
    tags: 'external-data',
    skip: roots.values.contains(null)
        ? 'Requires TU_WIEN_DATA, TU_WIEN_CYCLING_DATA and PEDROAM_DATA'
        : false,
  );
}

Map<String, Object?> _cohort(String name, Directory root) {
  final cycling = name == 'tu_wien_cycling';
  final pedroam = name == 'pedroam_walking';
  final activity = cycling ? 'cycling' : 'walking';
  final preprocessor = TrajectoryPreprocessor.forActivity(activity);
  final files =
      root
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.uri.pathSegments.last == 'raw_gps.csv')
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  expect(files, isNotEmpty, reason: name);
  final masked = _Panel();
  final observed = pedroam ? null : _Panel();
  final groups = <String>{};
  var rawEpochs = 0;
  var phaseEpochs = 0;
  var nominalTwoSecondIntervals = 0;
  for (final file in files) {
    final parts = file.uri.pathSegments;
    final group = pedroam ? 'capture_0423_pm' : parts[parts.length - 2];
    final stream = parts.skip(parts.length - 3).take(2).join('/');
    groups.add(group);
    final raw = _rows(file).indexed.map((entry) {
      final (index, fields) = entry;
      return TrajectoryRawSample(
        index: index,
        timestamp: DateTime.fromMillisecondsSinceEpoch(
          int.parse(fields[0]),
          isUtc: true,
        ),
        point: LatLng(double.parse(fields[1]), double.parse(fields[2])),
        altitudeMeters: double.tryParse(fields[3]),
        sensorSpeedMs: double.tryParse(fields[4]),
        accuracyMeters: double.parse(fields[5]),
        sensorHeadingDeg: double.tryParse(fields[6]),
      );
    }).toList();
    final role = pedroam ? 'PedRoamRigGnssIns' : 'GNSSPhaseMeasuredRTK';
    final truth = {
      for (final fields in _rows(File.fromUri(file.uri.resolve('truth.csv'))))
        if (fields[3] == role)
          int.parse(fields[0]): LatLng(
            double.parse(fields[1]),
            double.parse(fields[2]),
          ),
    };
    rawEpochs += raw.length;
    phaseEpochs += truth.length;
    final times = raw.map((fix) => _epoch(fix.timestamp)).toList();
    final observedGaps = <_Gap>[];
    for (var i = 0; i + 1 < times.length; i++) {
      final delta = times[i + 1] - times[i];
      expect(delta, greaterThan(0), reason: stream);
      if (delta == 2000) nominalTwoSecondIntervals++;
      if (delta <= 2000) continue;
      final label = switch (delta) {
        <= 5000 => '(2,5]',
        <= 10000 => '(5,10]',
        <= 15000 => '(10,15]',
        _ => '>15',
      };
      observedGaps.add((left: times[i], right: times[i + 1], length: label));
    }
    if (observed != null && observedGaps.isNotEmpty) {
      _score(
        observed,
        observedGaps,
        raw,
        preprocessor,
        activity,
        truth,
        group,
        stream,
      );
    }
    for (final length in _lengths) {
      final period = length + 4;
      for (final phase in [0, period ~/ 2]) {
        final gaps = <_Gap>[];
        final hidden = <int>{};
        for (var i = phase; i + length < raw.length; i += period) {
          // Strict order checked above. Also verify each epoch of this block.
          if (Iterable<int>.generate(
            length + 1,
          ).any((j) => times[i + j] - times[i] != j * 1000)) {
            continue;
          }
          gaps.add((
            left: times[i],
            right: times[i + length],
            length: '$length',
          ));
          hidden.addAll(times.getRange(i + 1, i + length));
        }
        if (gaps.isEmpty) continue;
        final visible = [
          for (final fix in raw)
            if (!hidden.contains(_epoch(fix.timestamp))) fix,
        ];
        _score(
          masked,
          gaps,
          visible,
          preprocessor,
          activity,
          truth,
          group,
          stream,
        );
      }
    }
  }
  return {
    'input_streams': files.length,
    'input_groups': groups.length,
    'input_phone_epochs': rawEpochs,
    'input_reference_epochs': phaseEpochs,
    'nominal_two_second_intervals': nominalTwoSecondIntervals,
    'masked': masked.toJson([for (final length in _lengths) '$length']),
    'observed': observed?.toJson(['(2,5]', '(5,10]', '(10,15]', '>15']),
  };
}

void _score(
  _Panel panel,
  List<_Gap> gaps,
  List<TrajectoryRawSample> visible,
  ITrajectoryPreprocessor preprocessor,
  String activity,
  Map<int, LatLng> truth,
  String group,
  String stream,
) {
  final inputs = preprocessor
      .processBatch(visible)
      .processedPoints
      .where((point) => point.isAccepted)
      .toList();
  final indices = {
    for (final (index, point) in inputs.indexed) _epoch(point.timestamp): index,
  };
  final predictions = _predictions(inputs, activity);
  for (final gap in gaps) {
    final reference = {
      for (var t = gap.left + 1000; t < gap.right; t += 1000) t: ?truth[t],
    };
    final left = indices[gap.left];
    final right = indices[gap.right];
    final knotsPreserved = left != null && right != null && right == left + 1;
    final stratum = (length: gap.length, turn: _turn(gap, truth));
    final errors = <List<double>>[];
    final severe = gap.right - gap.left > 15000;
    final stay =
        knotsPreserved &&
        (inputs[left].isStayPoint || inputs[right].isStayPoint);
    if (knotsPreserved) {
      final produced = !severe && !stay;
      final steps = (gap.right - gap.left) ~/ 1000;
      for (var s = 1; s <= steps && gap.left + s * 1000 < gap.right; s++) {
        final t = gap.left + s * 1000;
        final shouldEmit = produced && s < steps;
        expect(predictions['linear']!.containsKey(t), shouldEmit);
        if (!shouldEmit || !reference.containsKey(t)) continue;
        errors.add([
          for (final arm in _arms)
            _distance.distance(predictions[arm]![t]!, reference[t]!),
        ]);
      }
    }
    final status = switch ((knotsPreserved, severe, stay, errors.isEmpty)) {
      (false, _, _, _) => 'knot_rejected',
      (_, true, _, _) => 'blackout',
      (_, _, true, _) => 'stay',
      (_, _, _, true) => 'no_scored_truth',
      _ => 'scored',
    };
    panel.add(stratum, status, reference.length, errors, group, stream);
  }
}

String _turn(_Gap gap, Map<int, LatLng> truth) {
  if ((gap.right - gap.left) % 1000 != 0) return 'unclassified';
  for (var t = gap.left; t <= gap.right; t += 1000) {
    if (!truth.containsKey(t)) return 'unclassified';
  }
  final start = truth[gap.left]!;
  final middle = truth[gap.left + ((gap.right - gap.left) ~/ 2000) * 1000]!;
  final end = truth[gap.right]!;
  if (start == middle || middle == end) return 'unclassified';
  final delta =
      _distance.bearing(middle, end) - _distance.bearing(start, middle);
  final angle = ((delta + 540) % 360 - 180).abs();
  return angle < 30 ? '<30' : (angle < 60 ? '30-<60' : '>=60');
}

Map<String, Map<int, LatLng>> _predictions(
  List<ProcessedTrajectoryPoint> points,
  String activity,
) {
  final result = {
    for (final entry in _methods.entries)
      entry.key: {
        for (final p
            in _engine
                .reconstructTrajectory(
                  points: points,
                  activityType: activity,
                  method: entry.value,
                )
                .points)
          if (p.isInterpolated) _epoch(p.timestamp): p.point,
      },
  };
  final linear = result['linear']!;
  final butland = <int, LatLng>{};
  for (var start = 0; start < points.length;) {
    var end = start + 1;
    while (end < points.length) {
      final before = points[end - 1];
      final after = points[end];
      final dt = _epoch(after.timestamp) - _epoch(before.timestamp);
      if (dt <= 0 || dt > 15000 || before.isStayPoint || after.isStayPoint) {
        break;
      }
      end++;
    }
    if (end - start >= 2) {
      final first = _epoch(points[start].timestamp);
      final segment = points.getRange(start, end);
      final times = [
        for (final p in segment) (_epoch(p.timestamp) - first) / 1000,
      ];
      final lat = [for (final p in segment) p.latitude];
      final lon = <double>[points[start].longitude];
      for (var i = start + 1; i < end; i++) {
        final delta = points[i].longitude - points[i - 1].longitude;
        lon.add(lon.last + (delta + 540) % 360 - 180);
      }
      final dy = fritschButlandDerivatives(times, lat).derivatives;
      final dx = fritschButlandDerivatives(times, lon).derivatives;
      for (var i = 0; i + 1 < times.length; i++) {
        final left = _epoch(points[start + i].timestamp);
        final right = _epoch(points[start + i + 1].timestamp);
        final width = times[i + 1] - times[i];
        for (var t = left + 1000; t < right; t += 1000) {
          if (!linear.containsKey(t)) continue;
          final elapsed = (t - left) / 1000;
          double interpolate(List<double> values, List<double> slopes) =>
              fritschButlandInterval(
                leftValue: values[i],
                rightValue: values[i + 1],
                leftDerivative: slopes[i],
                rightDerivative: slopes[i + 1],
                width: width,
                elapsed: elapsed,
              );
          butland[t] = LatLng(
            interpolate(lat, dy),
            (interpolate(lon, dx) + 540) % 360 - 180,
          );
        }
      }
    }
    start = end;
  }
  result['fritsch_butland'] = butland;
  for (final points in result.values) {
    expect(points.keys, unorderedEquals(linear.keys));
  }
  return result;
}

class _Panel {
  final _all = _Cell();
  final _byLength = <String, _Cell>{};
  final _byTurn = <String, _Cell>{};
  final _byStratum = <String, _Cell>{};
  final _byGroup = <String, _Cell>{};

  void add(
    _Stratum stratum,
    String status,
    int referenceEpochs,
    List<List<double>> errors,
    String group,
    String stream,
  ) {
    final turn = stratum.turn;
    final length = stratum.length;
    for (final cell in [
      _all,
      _byLength.putIfAbsent(length, _Cell.new),
      _byTurn.putIfAbsent(turn, _Cell.new),
      _byStratum.putIfAbsent('$length / $turn', _Cell.new),
      _byGroup.putIfAbsent(group, _Cell.new),
    ]) {
      cell.add(status, referenceEpochs, errors, group, stream);
    }
  }

  Map<String, Object> toJson(List<String> lengths) {
    const turns = ['<30', '30-<60', '>=60', 'unclassified'];
    return {
      'all': _all.toJson(),
      'by_length': {
        for (final k in lengths) k: (_byLength[k] ?? _Cell()).toJson(),
      },
      'by_turn': {for (final k in turns) k: (_byTurn[k] ?? _Cell()).toJson()},
      'by_length_and_turn': {
        for (final k in _byStratum.keys.toList()..sort())
          k: _byStratum[k]!.toJson(),
      },
      'by_group': {
        for (final k in _byGroup.keys.toList()..sort())
          k: _byGroup[k]!.toJson(),
      },
    };
  }
}

class _Cell {
  final _status = <String, int>{};
  final _groups = <String>{};
  final _streams = <String>{};
  final _errors = [for (final _ in _arms) <double>[]];
  var _referenceEpochs = 0;

  void add(
    String status,
    int referenceEpochs,
    List<List<double>> errors,
    String group,
    String stream,
  ) {
    _status.update(status, (count) => count + 1, ifAbsent: () => 1);
    _referenceEpochs += referenceEpochs;
    if (errors.isEmpty) return;
    _groups.add(group);
    _streams.add(stream);
    for (final epoch in errors) {
      for (var i = 0; i < _arms.length; i++) {
        _errors[i].add(epoch[i]);
      }
    }
  }

  Map<String, Object> toJson() => {
    'gaps': _status.values.fold<int>(0, (a, b) => a + b),
    'status': _status,
    'reference_epochs_before_gate': _referenceEpochs,
    'scored_epochs': _errors.first.length,
    'scored_groups': _groups.length,
    'scored_streams': _streams.length,
    'errors_m': {
      if (_errors.first.isNotEmpty)
        for (var i = 0; i < _arms.length; i++) _arms[i]: _metrics(_errors[i]),
    },
  };
}

Map<String, double> _metrics(List<double> values) {
  final ordered = values.toList()..sort();
  return {
    'mae': values.reduce((a, b) => a + b) / values.length,
    'rmse': math.sqrt(
      values.fold(0.0, (sum, value) => sum + value * value) / values.length,
    ),
    'p95': ordered[(0.95 * values.length).ceil() - 1],
  };
}

Iterable<List<String>> _rows(File file) =>
    file.readAsLinesSync().skip(1).map((row) => row.split(','));

int _epoch(DateTime time) => time.millisecondsSinceEpoch;

ProcessedTrajectoryPoint _fixturePoint(
  int ms,
  LatLng point, {
  double? altitude,
  bool stay = false,
}) => ProcessedTrajectoryPoint(
  rawSample: TrajectoryRawSample(
    index: ms,
    timestamp: DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
    point: point,
    altitudeMeters: altitude,
    accuracyMeters: 1,
  ),
  qualityFlags: {if (stay) TrajectoryQualityFlag.stayPoint},
  segmentDistanceMeters: 0,
  timeDeltaSec: 0,
  impliedSpeedMs: 0,
  impliedAccelerationMs2: 0,
  isAccepted: true,
);
