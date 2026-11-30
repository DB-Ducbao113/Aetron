import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fitness_exercise_application/core/services/sensor/oxford_reference_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_step_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final brajdicPath = Platform.environment['AETRON_BRAJDIC_DATA'];
  final root = Directory(
    brajdicPath ?? 'tooling/data/brajdic_harle_2013/ubicomp13',
  );
  test(
    'Brajdic–Harle published traces and parameters versus Aetron step counting',
    () {
      final walkLabels = <String, (int, int)>{};
      final walkPattern = RegExp(r'^(\S+)\s+\((\d+)\s+(\d+)\)\s*$');
      for (final row in File(
        '${root.path}/groundtruth_WD.txt',
      ).readAsLinesSync()) {
        final match = walkPattern.firstMatch(row);
        if (match != null) {
          walkLabels[match[1]!] = (int.parse(match[2]!), int.parse(match[3]!));
        }
      }
      final stepLabels = <String, int>{};
      for (final row in File(
        '${root.path}/groundtruth_SC.txt',
      ).readAsLinesSync()) {
        final values = row.trim().split(RegExp(r'\s+'));
        if (values.length == 2) stepLabels[values[0]] = int.parse(values[1]);
      }
      final counts = <String, _StepErrors>{
        'brajdic_wpd': _StepErrors(),
        'brajdic_wpd_min_spacing_sensitivity': _StepErrors(),
        'brajdic_std_th_then_wpd': _StepErrors(),
        'oxford_aetron_default_detector': _StepErrors(),
        'oxford_salvi_reference_detector': _StepErrors(),
      };
      final walkErrors = <double>[];
      final participants = <String>{};
      final missingWalkLabels = <String>[];
      var scoredStepTraces = 0;
      var gatedOutsideWalk = 0;
      var aetronOutsideWalk = 0;
      final traces =
          root
              .listSync()
              .whereType<File>()
              .where(
                (file) =>
                    file.path.endsWith('.out') || file.path.endsWith('.dat'),
              )
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      for (final file in traces) {
        final name = file.uri.pathSegments.last;
        final fields = name.substring(0, name.lastIndexOf('.')).split('_');
        final experiment = fields.first;
        final key = experiment + fields.skip(4).join('_');
        final walk = walkLabels[key];
        if (walk == null) {
          missingWalkLabels.add(key);
          continue;
        }
        final samples = _readAcceleration(file);
        final (start, end) = walk;
        expect(start, lessThan(end), reason: key);
        expect(end, lessThanOrEqualTo(samples.length), reason: key);
        participants.add(experiment.split('.').first);
        final walks = _detectWalking(samples);
        var walkErrorsThisTrace = 0;
        for (var i = 0; i < walks.length; i++) {
          if (walks[i] != (i >= start && i < end)) walkErrorsThisTrace++;
        }
        walkErrors.add(100 * walkErrorsThisTrace / (end - start));
        final gated = _wpdPeaks(samples, 295000000).where((i) => walks[i]);
        gatedOutsideWalk += gated.where((i) => i < start || i >= end).length;
        final startNs = samples[start].$1;
        final endNs = end == samples.length
            ? samples.last.$1 + 1
            : samples[end].$1;
        final aetron = OxfordStepDetector();
        for (final (time, x, y, z) in samples) {
          final events = aetron.addSample(time ~/ 1000, x, y, z);
          aetronOutsideWalk += events
              .where((t) => t * 1000 < startNs || t * 1000 >= endNs)
              .length;
        }
        final truth = stepLabels[experiment];
        if (truth == null) continue;
        scoredStepTraces++;
        final walking = samples.sublist(start, end);
        counts['brajdic_wpd']!.add(_wpdPeaks(walking, 295000000).length, truth);
        counts['brajdic_wpd_min_spacing_sensitivity']!.add(
          _wpdPeaks(walking, 590000000).length,
          truth,
        );
        counts['brajdic_std_th_then_wpd']!.add(
          gated.where((i) => i >= start && i < end).length,
          truth,
        );
        final (aetronCount, salviCount) = _countOxford(walking);
        counts['oxford_aetron_default_detector']!.add(aetronCount, truth);
        counts['oxford_salvi_reference_detector']!.add(salviCount, truth);
      }
      stdout.writeln(
        jsonEncode({
          'files': traces.length,
          'walk_labels': walkLabels.length,
          'walk_traces_scored': walkErrors.length,
          'step_traces_scored': scoredStepTraces,
          'participants': participants.length,
          'files_missing_walk_labels': missingWalkLabels,
          'std_th_then_wpd_outside_labeled_walk': gatedOutsideWalk,
          'aetron_oxford_outside_labeled_walk': aetronOutsideWalk,
          'brajdic_std_th_median_error_pct': _median(walkErrors),
          for (final entry in counts.entries) entry.key: entry.value.metrics,
        }),
      );
      expect(participants, hasLength(27));
      expect(walkErrors, hasLength(131));
      expect(scoredStepTraces, 117);
    },
    tags: 'external-data',
    skip: brajdicPath == null && !root.existsSync()
        ? 'Set AETRON_BRAJDIC_DATA to the extracted Cambridge author dataset'
        : false,
  );

  final oxfordDir = Platform.environment['AETRON_OXFORD_TRACES'];
  final oxfordLabels = Platform.environment['AETRON_OXFORD_JAVA_CSV'];
  test(
    'same Brajdic–Harle WPD parameters on independent Oxford traces',
    () {
      final wpd = _StepErrors(), aetron = _StepErrors(), salvi = _StepErrors();
      final gated = _StepErrors();
      final rows = File(oxfordLabels!).readAsLinesSync().skip(1).toList();
      expect(rows, hasLength(12));
      for (final row in rows) {
        final fields = row.split(',');
        final truth = int.parse(fields[1]);
        final samples = File('$oxfordDir/${fields[0]}').readAsLinesSync().map((
          row,
        ) {
          final fields = row.split(',');
          return (
            int.parse(fields[0]),
            double.parse(fields[1]),
            double.parse(fields[2]),
            double.parse(fields[3]),
          );
        }).toList();
        final peaks = _wpdPeaks(samples, 295000000);
        final walking = _detectWalking(samples);
        final (aetronCount, salviCount) = _countOxford(samples);
        wpd.add(peaks.length, truth);
        gated.add(peaks.where((i) => walking[i]).length, truth);
        aetron.add(aetronCount, truth);
        salvi.add(salviCount, truth);
      }
      stdout.writeln(
        jsonEncode({
          'oxford_independent_traces': rows.length,
          'brajdic_wpd': wpd.metrics,
          'brajdic_std_th_then_wpd': gated.metrics,
          'oxford_aetron_default_detector': aetron.metrics,
          'oxford_salvi_reference_detector': salvi.metrics,
        }),
      );
    },
    tags: 'external-data',
    skip: oxfordDir == null || oxfordLabels == null,
  );

  test(
    'Oxford and Brajdic–Harle on the same 60 s simulated standing input',
    () {
      final rng = math.Random(7);
      final samples = <_Sample>[];
      for (var i = 0; i < 6000; i++) {
        final t = i / 100;
        var sway =
            0.15 * math.sin(2 * math.pi * 0.30 * t) +
            0.25 * math.sin(2 * math.pi * 1.90 * t) +
            (rng.nextDouble() - 0.5) * 0.12;
        if (4.0 < (t % 10.0) && (t % 10.0) < 4.6) {
          sway += 0.55 * math.sin(2 * math.pi * 1.5 * (t % 10.0));
        }
        samples.add((i * 10000000, 0.4, 2.0, 9.58 + sway));
      }
      final peaks = _wpdPeaks(samples, 295000000);
      final walking = _detectWalking(samples);
      final (aetron, salvi) = _countOxford(samples);
      expect(aetron, 0);
      expect(peaks, isNotEmpty);
      stdout.writeln(
        jsonEncode({
          'simulated_standing_seconds': 60,
          'brajdic_wpd_false_steps': peaks.length,
          'brajdic_std_th_then_wpd_false_steps': peaks
              .where((i) => walking[i])
              .length,
          'oxford_aetron_false_steps': aetron,
          'oxford_salvi_false_steps': salvi,
        }),
      );
    },
  );

  final shakeRoot = Platform.environment['AETRON_SHAKE_DATA'];
  test(
    'Brajdic–Harle on labeled stationary phone shaking',
    () {
      var trials = 0;
      var trialsWithSteps = 0;
      var steps = 0;
      final metadata = File(
        '$shakeRoot/metadata.csv',
      ).readAsLinesSync().skip(1);
      for (final line in metadata) {
        final fields = line.split(',');
        if (!const {'GTI9505', 'XT1032'}.contains(fields[3]) ||
            fields[6] != 'standing') {
          continue;
        }
        final samples = <_Sample>[];
        var lastTime = -1;
        for (final row in File(
          '$shakeRoot/acceleration/${fields.first}',
        ).readAsLinesSync()) {
          if (row.isEmpty) continue;
          final values = row.split('\t');
          final time = int.parse(values[0]) * 1000000;
          if (time <= lastTime) continue;
          lastTime = time;
          samples.add((
            time,
            double.parse(values[1]),
            double.parse(values[2]),
            double.parse(values[3]),
          ));
        }
        final walking = _detectWalking(samples);
        final detected = _wpdPeaks(
          samples,
          295000000,
        ).where((index) => walking[index]).length;
        trials++;
        steps += detected;
        if (detected > 0) trialsWithSteps++;
      }
      expect(trials, 290);
      stdout.writeln(
        jsonEncode({
          'brajdic_standing_trials': trials,
          'brajdic_standing_trials_with_steps': trialsWithSteps,
          'brajdic_standing_false_steps': steps,
        }),
      );
    },
    tags: 'external-data',
    skip: shakeRoot == null,
  );
}

typedef _Sample = (int, double, double, double);

(int, int) _countOxford(List<_Sample> samples) {
  final aetron = OxfordStepDetector();
  final salvi = OxfordReferenceStepDetector();
  var aetronCount = 0;
  var salviCount = 0;
  for (final (t, x, y, z) in samples) {
    final relativeNs = t - samples.first.$1;
    aetronCount += aetron.addSample(relativeNs ~/ 1000, x, y, z).length;
    salviCount += salvi.addSample(relativeNs, x, y, z);
  }
  return (aetronCount, salviCount);
}

List<_Sample> _readAcceleration(File file) {
  if (file.path.endsWith('.dat')) {
    return [
      for (final row in file.readAsLinesSync())
        if (row.trim().split(RegExp(r'\s+')) case [
          final time,
          '1',
          final x,
          final y,
          final z,
        ])
          (int.parse(time), double.parse(x), double.parse(y), double.parse(z)),
    ];
  }
  final bytes = ByteData.sublistView(file.readAsBytesSync());
  expect(bytes.lengthInBytes % 21, 0, reason: file.path);
  return [
    for (var i = 0; i < bytes.lengthInBytes; i += 21)
      if (bytes.getUint8(i + 8) == 1)
        (
          bytes.getInt64(i),
          bytes.getFloat32(i + 9),
          bytes.getFloat32(i + 13),
          bytes.getFloat32(i + 17),
        ),
  ];
}

double _magnitude(_Sample sample) {
  final (_, x, y, z) = sample;
  return math.sqrt(x * x + y * y + z * z);
}

List<double> _centeredMoment(
  List<_Sample> samples,
  List<double> values,
  int halfWindowNs,
) {
  final result = <double>[];
  var left = 0;
  var right = 0;
  var sum = 0.0;
  for (final (time, _, _, _) in samples) {
    while (right < samples.length && samples[right].$1 <= time + halfWindowNs) {
      sum += values[right++];
    }
    while (samples[left].$1 < time - halfWindowNs) {
      sum -= values[left++];
    }
    result.add(sum / (right - left));
  }
  return result;
}

List<bool> _detectWalking(List<_Sample> samples) {
  final magnitudes = samples.map(_magnitude).toList();
  final means = _centeredMoment(samples, magnitudes, 400000000);
  final meanSquares = _centeredMoment(
    samples,
    magnitudes.map((value) => value * value).toList(),
    400000000,
  );
  return [
    for (var i = 0; i < samples.length; i++)
      meanSquares[i] - means[i] * means[i] > 0.6 * 0.6,
  ];
}

List<int> _wpdPeaks(List<_Sample> samples, int radiusNs) {
  // Table 4 uses a 0.31 s moving mean and a 0.59 s peak search window.
  // Also measure the interpretation of 0.59 s as minimum peak separation.
  final signal = _centeredMoment(
    samples,
    samples.map(_magnitude).toList(),
    155000000,
  );
  final peaks = <int>[
    for (var i = 1; i + 1 < signal.length; i++)
      if (signal[i] >= signal[i - 1] && signal[i] > signal[i + 1]) i,
  ];
  final selected = <int>[];
  var left = 0;
  for (final candidate in peaks) {
    final time = samples[candidate].$1;
    while (samples[peaks[left]].$1 < time - radiusNs) {
      left++;
    }
    var strongest = true;
    for (var j = left; j < peaks.length; j++) {
      final neighbor = peaks[j];
      if (samples[neighbor].$1 > time + radiusNs) break;
      if (signal[neighbor] > signal[candidate] ||
          (signal[neighbor] == signal[candidate] && neighbor < candidate)) {
        strongest = false;
        break;
      }
    }
    if (strongest) selected.add(candidate);
  }
  return selected;
}

double _median(List<double> values) {
  final sorted = [...values]..sort();
  return (sorted[(sorted.length - 1) ~/ 2] + sorted[sorted.length ~/ 2]) / 2;
}

class _StepErrors {
  final _relativeErrors = <double>[];
  final _signedErrors = <double>[];
  int _estimated = 0;
  int _truth = 0;
  int _absoluteError = 0;

  void add(int estimated, int truth) {
    final error = estimated - truth;
    _signedErrors.add(100 * error / truth);
    _relativeErrors.add(100 * error.abs() / truth);
    _estimated += estimated;
    _truth += truth;
    _absoluteError += error.abs();
  }

  Map<String, num> get metrics => {
    'estimated': _estimated,
    'truth': _truth,
    'median_signed_error_pct': _median(_signedErrors),
    'median_absolute_error_pct': _median(_relativeErrors),
    'weighted_absolute_error_pct': 100 * _absoluteError / _truth,
  };
}
