import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/oxford_reference_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/xu_running_step_detector.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/benchmark/xu_fixed_table_stream.dart';

// Table 5: labeled steps and authors' reported accuracy.
const _constrained = [
  [(186, 100.0), (150, 100.0), (170, 98.8), (191, 99.5), (196, 99.5)],
  [(210, 99.5), (199, 99.0), (150, 100.0), (180, 98.9), (235, 100.0)],
  [(240, 98.3), (343, 99.1), (230, 99.1), (183, 98.9), (284, 99.3)],
  [(94, 98.9), (80, 98.8), (107, 97.2), (114, 100.0), (114, 97.4)],
  [(72, 98.6), (108, 96.3), (96, 100.0), (132, 97.7), (131, 100.0)],
];

const _unconstrained = [
  [(241, 100.0), (240, 97.5), (240, 98.8), (184, 99.5), (240, 99.2)],
  [(160, 98.8), (180, 98.3), (171, 100.0), (195, 98.9), (182, 98.9)],
  [(260, 98.1), (210, 98.6), (240, 97.9), (240, 98.8), (240, 97.1)],
  [(194, 97.9), (212, 99.5), (235, 100.0), (260, 96.9), (209, 99.0)],
  [(161, 98.1), (170, 97.1), (214, 96.7), (192, 95.3), (237, 97.9)],
];

void main() {
  final streaming = Platform.environment['AETRON_XU_STREAMING_G04'] == 'true';
  final fixedGrid =
      Platform.environment['AETRON_XU_FIXED_GRID_DIAGNOSTIC'] == 'true';
  if (fixedGrid) {
    test('Fixed Xu input-grid stationary control, seed 42', () {
      final rng = math.Random(42);
      final samples = <_Sample>[];
      // Same waveform as the pinned stationary-noise regression.
      for (var i = 0; i < 3000; i++) {
        final u1 = rng.nextDouble().clamp(1e-7, 1.0);
        final u2 = rng.nextDouble();
        final noise =
            0.05 *
            math.sqrt(-2.0 * math.log(u1)) *
            math.cos(2.0 * math.pi * u2);
        samples.add((i * 20000, 0.0, 0.0, 9.80665 + noise));
      }
      final observed = _detectPublishedSteps(samples);
      final regular = _detectPublishedSteps(samples, fixedGrid: true);
      expect(
        regular,
        observed,
        reason: 'Fixture already lies on the 50 Hz grid',
      );
      stdout.writeln(jsonEncode({'stationary_control_steps': regular}));
    });
  }
  for (final (condition, variable, reference) in [
    ('constrained', 'AETRON_XU_DATA', _constrained),
    ('unconstrained', 'AETRON_XU_UNCONSTRAINED_DATA', _unconstrained),
  ]) {
    final dataset = Platform.environment[variable];
    test(
      'Xu Sections 2–3 on all 25 $condition author traces',
      () {
        final files = <int, File>{};
        final idPattern = RegExp(r'^\d+');
        for (final file in Directory(dataset!).listSync().whereType<File>()) {
          final id = idPattern.stringMatch(file.uri.pathSegments.last);
          if (id != null && file.path.endsWith('.txt')) {
            files[int.parse(id)] = file;
          }
        }
        expect(files.keys.toSet(), {for (var id = 1; id <= 25; id++) id});
        final mixed = condition == 'unconstrained';
        final groups = <Map<String, Object>>[];
        for (var g = 0; g < reference.length; g++) {
          final rows = <Map<String, num>>[];
          for (var i = 0; i < reference[g].length; i++) {
            final id = g * 5 + i + 1;
            final (tableTruth, author) = reference[g][i];
            // The unconstrained workbook lists 180, Table 5 lists 171.
            final truth = mixed && id == 8 ? 180 : tableTruth;
            final samples = _readSamples(files[id]!);
            final oxford = OxfordReferenceStepDetector();
            final xu = XuRunningStepDetector();
            final stream = streaming ? XuFixedTableStream() : null;
            var streamingStock = 0, streamingFixed = 0;
            var walking = 0, running = 0;
            for (final (t, x, y, z) in samples) {
              if (mixed || g != 2) {
                walking += oxford.addSample(t * 1000, x, y, z);
              }
              if (mixed || g == 2 || stream != null) {
                final stock = xu.addSample(t, x, y, z).length;
                if (mixed || g == 2) running += stock;
                if (stream != null) {
                  streamingStock += stock;
                  streamingFixed += stream.addSample(t, x, y, z).length;
                }
              }
            }
            final offline = _detectPublishedSteps(samples);
            final app = g == 2 ? running : walking;
            rows.add({
              'id': id,
              'reference_steps': truth,
              'table5_reference_steps': tableTruth,
              'paper_offline_steps': offline,
              if (stream != null) ...{
                'streaming_stock_steps': streamingStock,
                'streaming_fixed_table_steps': streamingFixed,
              },
              if (fixedGrid)
                'offline_fixed_50hz_steps': _detectPublishedSteps(
                  samples,
                  fixedGrid: true,
                ),
              'author_accuracy_pct': author,
              'offline_accuracy_pct': _accuracy(offline, truth),
              'offline_table5_accuracy_pct': _accuracy(offline, tableTruth),
              if (mixed) ...{
                'aetron_walking_steps': walking,
                'aetron_walking_accuracy_pct': _accuracy(walking, truth),
                'aetron_running_steps': running,
                'aetron_running_accuracy_pct': _accuracy(running, truth),
              } else ...{
                'aetron_detector_steps': app,
                'aetron_accuracy_pct': _accuracy(app, truth),
              },
            });
          }
          groups.add({
            'condition': condition,
            'published_group': g + 1,
            'truth_steps': rows.fold<num>(
              0,
              (sum, r) => sum + r['reference_steps']!,
            ),
            for (final precision in [
              'author',
              'offline',
              'offline_table5',
              if (mixed) ...['aetron_walking', 'aetron_running'] else 'aetron',
            ])
              '${precision}_mean_accuracy_pct':
                  rows.fold<double>(
                    0,
                    (sum, r) => sum + r['${precision}_accuracy_pct']!,
                  ) /
                  rows.length,
            'records': rows,
          });
        }
        stdout.writeln(jsonEncode(groups));
      },
      tags: 'external-data',
      skip: dataset == null
          ? 'Set $variable to the corresponding author checkout'
          : false,
    );
  }
}

typedef _Sample = (int, double, double, double);
typedef _Peak = ({int time, double height, int separation});

List<_Sample> _readSamples(File file) {
  final samples = <_Sample>[];
  int? origin;
  for (final line in file.readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final values = line.trim().split(RegExp(r'\s+')).map(double.parse).toList();
    if ((values.length != 4 && values.length != 5) ||
        values.any((v) => !v.isFinite)) {
      throw FormatException('Malformed acceleration row in ${file.path}');
    }
    // In unconstrained trace 3 the only extra column is the acceleration norm.
    if (values.length == 5) {
      final ax = values[1], ay = values[2], az = values[3];
      final norm = math.sqrt(ax * ax + ay * ay + az * az);
      if ((norm - values[4]).abs() > 1e-6) {
        throw FormatException('Unexpected extra column in ${file.path}');
      }
    }
    final t = (values[0] * 1000000).round();
    origin ??= t;
    final elapsed = t - origin;
    if (samples.isNotEmpty && elapsed <= samples.last.$1) continue;
    samples.add((elapsed, values[1], values[2], values[3]));
  }
  return samples;
}

double _accuracy(int count, int truth) =>
    100 * (1 - (count - truth).abs() / truth);

List<double> _resampleMagnitude(
  List<int> times,
  List<double> values,
  List<int> grid,
) {
  var left = 0;
  final output = <double>[];
  for (final t in grid) {
    while (times[left + 1] < t) {
      left++;
    }
    if (t == times[left + 1]) {
      output.add(values[left + 1]);
    } else if (t == times[left]) {
      output.add(values[left]);
    } else {
      final fraction = (t - times[left]) / (times[left + 1] - times[left]);
      output.add(values[left] + fraction * (values[left + 1] - values[left]));
    }
  }
  return output;
}

int _detectPublishedSteps(List<_Sample> samples, {bool fixedGrid = false}) {
  const second = 1000000;
  const spectrumLength = 256;
  final sourceTimes = [for (final (time, _, _, _) in samples) time];
  final sourceMagnitude = [
    for (final (_, x, y, z) in samples) math.sqrt(x * x + y * y + z * z),
  ];
  final times = fixedGrid
      ? [for (var t = sourceTimes.first; t <= sourceTimes.last; t += 20000) t]
      : sourceTimes;
  final magnitude = fixedGrid
      ? _resampleMagnitude(sourceTimes, sourceMagnitude, times)
      : sourceMagnitude;
  final rate = (times.length - 1) * second / (times.last - times.first);
  final cutoff = 5 / rate;
  final fir = [
    for (var j = -5; j <= 5; j++)
      (j == 0
              ? 2 * cutoff
              : math.sin(2 * math.pi * cutoff * j) / (math.pi * j)) *
          (0.54 + 0.46 * math.cos(2 * math.pi * j / 10)),
  ];
  final firSum = fir.reduce((a, b) => a + b);
  // Center the two filters on the same timestamp. At either edge, repeat
  // the nearest sample. The article does not specify boundary padding.
  List<double> smooth(List<double> weights, double weightSum) {
    final half = weights.length ~/ 2;
    return List.generate(magnitude.length, (i) {
      var sum = 0.0;
      for (var j = 0; j < weights.length; j++) {
        sum +=
            magnitude[(i + j - half).clamp(0, magnitude.length - 1)] *
            weights[j];
      }
      return sum / weightSum;
    });
  }

  final filtered = smooth(fir, firSum);
  final averaged = smooth(List.filled(15, 1.0), 15);
  final peaks = <_Peak>[];
  var windowEnd = 1;
  var spectrumStart = 0;
  var fftUpdateAt = times[spectrumLength - 1];
  double? frequency;
  for (var start = 1; start + 1 < times.length;) {
    final t = times[start];
    while (windowEnd + 1 < times.length && times[windowEnd] < t + second) {
      windowEnd++;
    }
    if (t >= fftUpdateAt) {
      while (spectrumStart + spectrumLength < times.length &&
          times[spectrumStart + spectrumLength] <= t) {
        spectrumStart++;
      }
      frequency = _dominantFrequency(
        filtered,
        spectrumStart,
        spectrumLength,
        rate,
      );
      fftUpdateAt += second;
    }
    if (frequency != null && frequency > 3.5) {
      start += 2;
      continue;
    }
    // Table 1 running thresholds are the fallback before the initial FFT.
    final hz = frequency ?? 1.8;
    final separation = hz < 1.8 ? 333000 : 286000;
    var threshold = hz < 1.6
        ? 10.6
        : hz < 1.8
        ? 11.0
        : 11.6;
    for (var i = start; i < windowEnd; i++) {
      if (_isPeak(averaged, i)) threshold = math.min(threshold, averaged[i]);
    }
    int? lastPeak;
    for (var i = start; i < windowEnd; i++) {
      if (filtered[i] > threshold && _isPeak(filtered, i)) {
        peaks.add((
          time: times[i],
          height: filtered[i],
          separation: separation,
        ));
        lastPeak = i;
      }
    }
    start = lastPeak == null ? start + 2 : lastPeak + 1;
  }
  // Section 3.2 compares close candidates across window boundaries too.
  _Peak? pending;
  var confirmed = 0;
  for (final peak in peaks) {
    if (pending == null ||
        peak.time - pending.time >
            math.max(peak.separation, pending.separation)) {
      if (pending != null) confirmed++;
      pending = peak;
    } else if (peak.height > pending.height) {
      pending = peak;
    }
  }
  return confirmed + (pending == null ? 0 : 1);
}

bool _isPeak(List<double> x, int i) => x[i] > x[i - 1] && x[i] >= x[i + 1];

// Direct DFT yields the same frequency-bin magnitudes as FFT.
double _dominantFrequency(
  List<double> signal,
  int start,
  int length,
  double rate,
) {
  var winningBin = 1;
  var highestEnergy = -1.0;
  for (var bin = 1; bin <= length ~/ 2; bin++) {
    final angle = 2 * math.pi * bin / length;
    var real = 0.0, imaginary = 0.0;
    for (var i = 0; i < length; i++) {
      real += signal[start + i] * math.cos(i * angle);
      imaginary += signal[start + i] * math.sin(i * angle);
    }
    final energy = real * real + imaginary * imaginary;
    if (energy > highestEnergy) {
      highestEnergy = energy;
      winningBin = bin;
    }
  }
  return winningBin * rate / length;
}
