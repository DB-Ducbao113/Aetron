import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/cadence_calculator_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/forest_oak_step_detector.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Sample = (int us, double x, double y, double z, int steps);

void main() {
  final root = Platform.environment['AETRON_OXFORD_DATA'];
  final runtimeOnly =
      Platform.environment['AETRON_CADENCE_RUNTIME_ONLY'] == 'true';
  test('paired causal spectral and current Walking cadence on Oxford', () {
    final files =
        Directory('$root/validation')
            .listSync()
            .whereType<File>()
            .where(
              (f) =>
                  f.uri.pathSegments.last.startsWith('user') &&
                  f.path.endsWith('.csv'),
            )
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    expect(files, hasLength(12));
    final rows = [
      for (final file in files) _score(file, runtimeOnly: runtimeOnly),
    ];
    final result = {
      'core_motion':
          'unavailable: no independent native cadence packets in Oxford',
      'protocol':
          'one-second causal endpoints with trailing six-second step-count truth',
      'records': rows,
    };
    final output = Platform.environment['AETRON_PAIRED_CADENCE_OUTPUT'];
    if (output != null) File(output).writeAsStringSync(jsonEncode(result));
    // ignore: avoid_print
    print(jsonEncode(result));
  }, skip: root == null);
}

Map<String, Object> _score(File file, {required bool runtimeOnly}) {
  int? firstNs;
  final samples = <_Sample>[];
  for (final line in file.readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final fields = line.split(',');
    final ns = int.parse(fields[0]);
    firstNs ??= ns;
    samples.add((
      (ns - firstNs) ~/ 1000,
      double.parse(fields[1]),
      double.parse(fields[2]),
      double.parse(fields[3]),
      int.parse(fields[5]),
    ));
  }

  final detector = ForestOakStepDetector();
  final window = CadenceCalculatorService();
  final oak = CadenceCalculatorService();
  final scores = {
    'oak': _Errors(),
    'oak_window': _Errors(),
    if (!runtimeOnly) 'spectral': _Errors(),
    if (!runtimeOnly) 'oak_gated_spectral': _Errors(),
  };
  final origin = DateTime.utc(2026);
  var next = 0;
  var referenceStart = 0;
  var count = 0;
  for (var us = 0; us <= samples.last.$1; us += 1000000) {
    while (next < samples.length && samples[next].$1 <= us) {
      final (time, x, y, z, _) = samples[next++];
      count += detector.addSample(time, x, y, z);
    }
    final timestamp = origin.add(Duration(microseconds: us));
    final withScalar = oak.computeInstantCadence(
      activeSteps: count,
      timestamp: timestamp,
      nativeCadenceStepsPerSec: detector.cadence,
    );
    final withoutScalar = window.computeInstantCadence(
      activeSteps: count,
      timestamp: timestamp,
    );
    if (us < 6000000) continue;
    final start = us - 6000000;
    while (referenceStart + 1 < next &&
        samples[referenceStart + 1].$1 <= start) {
      referenceStart++;
    }
    final truth = 10 * (samples[next - 1].$5 - samples[referenceStart].$5);
    scores['oak']!.add(truth, withScalar);
    scores['oak_window']!.add(truth, withoutScalar);
    if (runtimeOnly) continue;
    final spectrum = _spectral(samples, referenceStart, next, start);
    scores['spectral']!.add(truth, spectrum);
    scores['oak_gated_spectral']!.add(
      truth,
      withScalar > 0 && spectrum != null && spectrum > 0
          ? spectrum
          : withScalar,
    );
  }
  return {
    'record': file.uri.pathSegments.last,
    for (final entry in scores.entries) entry.key: entry.value.toJson(),
  };
}

int? _spectral(List<_Sample> data, int first, int end, int startUs) {
  final samples = <(double, double, double)>[];
  var i = first;
  for (var j = 0; j < 60; j++) {
    final time = startUs + j * 100000;
    while (i + 1 < end && data[i + 1].$1 <= time) {
      i++;
    }
    if (i + 1 >= end) return null;
    final a = data[i];
    final b = data[i + 1];
    final gap = b.$1 - a.$1;
    if (gap <= 0 || gap > 250000) return null;
    final t = (time - a.$1) / gap;
    samples.add((
      a.$2 + t * (b.$2 - a.$2),
      a.$3 + t * (b.$3 - a.$3),
      a.$4 + t * (b.$4 - a.$4),
    ));
  }
  final mean = samples.fold((
    0.0,
    0.0,
    0.0,
  ), (sum, s) => (sum.$1 + s.$1 / 60, sum.$2 + s.$2 / 60, sum.$3 + s.$3 / 60));
  var strongest = 0.0;
  var bestHz = 0.0;
  for (var bin = 12; bin <= 60; bin++) {
    var reX = 0.0, reY = 0.0, reZ = 0.0;
    var imX = 0.0, imY = 0.0, imZ = 0.0;
    for (var index = 0; index < 60; index++) {
      final (x, y, z) = samples[index];
      final (c, s) = _basis[bin - 12][index];
      reX += (x - mean.$1) * c;
      reY += (y - mean.$2) * c;
      reZ += (z - mean.$3) * c;
      imX += (x - mean.$1) * s;
      imY += (y - mean.$2) * s;
      imZ += (z - mean.$3) * s;
    }
    final power =
        reX * reX + reY * reY + reZ * reZ + imX * imX + imY * imY + imZ * imZ;
    if (power > strongest) {
      strongest = power;
      bestHz = bin / 20;
    }
  }
  return strongest < 1e-10 ? 0 : (bestHz * (bestHz < 1.4 ? 120 : 60)).round();
}

final _basis = [
  for (var bin = 12; bin <= 60; bin++)
    [
      for (var i = 0; i < 60; i++)
        (
          math.cos(2 * math.pi * bin * i / 200) * _hann[i],
          math.sin(2 * math.pi * bin * i / 200) * _hann[i],
        ),
    ],
];
final _hann = [
  for (var i = 0; i < 60; i++) .5 - .5 * math.cos(2 * math.pi * i / 59),
];

class _Errors {
  var offered = 0, covered = 0, absError = 0, zero = 0, raisedOnZero = 0;
  var positiveSpmOnZero = 0;
  void add(int truth, int? predicted) {
    offered++;
    if (truth == 0) zero++;
    if (predicted == null) return;
    covered++;
    absError += (predicted - truth).abs();
    if (truth == 0 && predicted > 0) {
      raisedOnZero++;
      positiveSpmOnZero += predicted;
    }
  }

  Map<String, int> toJson() => {
    'offered': offered,
    'covered': covered,
    'abs_error': absError,
    'zero': zero,
    'raised_on_zero': raisedOnZero,
    'positive_spm_on_zero': positiveSpmOnZero,
  };
}
