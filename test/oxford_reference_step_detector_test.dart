import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_reference_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  test('restarts the reference detector with no prior samples', () {
    final detector = OxfordReferenceStepDetector();
    int count() {
      var count = 0;
      for (var i = 0; i < 300; i++) {
        count += detector.addSample(i * 10000000, 0, 0, 9.81);
      }
      return count;
    }

    expect(count(), 0);
    detector.reset();
    expect(count(), 0);
  });

  final traceDir = Platform.environment['AETRON_OXFORD_TRACES'];
  final javaCsv = Platform.environment['AETRON_OXFORD_JAVA_CSV'];
  test(
    'matches the original Oxford Java implementation on every author trace',
    () {
      final rows = File(javaCsv!).readAsLinesSync().skip(1).toList();
      expect(rows, hasLength(12));
      for (final row in rows) {
        final fields = row.split(',');
        final detector = OxfordReferenceStepDetector();
        var count = 0;
        final trace = File(p.join(traceDir!, fields[0]));
        for (final line in trace.readAsLinesSync()) {
          final sample = line.split(',');
          count += detector.addSample(
            int.parse(sample[0]),
            double.parse(sample[1]),
            double.parse(sample[2]),
            double.parse(sample[3]),
          );
        }
        expect(count, int.parse(fields[3]), reason: fields[0]);
      }
    },
    tags: ['external-data'],
    skip: traceDir == null || javaCsv == null
        ? 'Set AETRON_OXFORD_TRACES and AETRON_OXFORD_JAVA_CSV'
        : false,
  );

  test(
    'real walking adapter on all 12 Oxford phone-validation recordings',
    () async {
      final files =
          Directory(traceDir!)
              .listSync()
              .whereType<File>()
              .where((file) => file.path.endsWith('.csv'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      expect(files, hasLength(12));
      final counts = <Map<String, Object>>[];
      final accuracies = <String, List<double>>{
        'oxford_phone_recorded': [],
        'aetron_default': [],
        'aetron_historical': [],
      };
      for (final file in files) {
        final rows = file
            .readAsLinesSync()
            .map((line) => line.split(','))
            .toList();
        final truth = int.parse(rows.last[5]) - int.parse(rows.first[5]);
        final outputs = {
          'oxford_phone_recorded':
              int.parse(rows.last[4]) - int.parse(rows.first[4]),
          'aetron_default': await _replayAdapter(rows),
          'aetron_historical': await _replayAdapter(rows, useReference: false),
        };
        for (final entry in outputs.entries) {
          accuracies[entry.key]!.add(1 - (entry.value - truth).abs() / truth);
        }
        counts.add({'file': p.basename(file.path), 'truth': truth, ...outputs});
      }
      stdout.writeln(
        jsonEncode({
          'recordings': counts,
          'scores': accuracies.map((key, values) {
            final mean = values.reduce((a, b) => a + b) / values.length;
            final squareSum = values.fold<double>(
              0,
              (total, y) => total + (mean - y) * (mean - y),
            );
            return MapEntry(key, {
              'mean_accuracy_pct': mean * 100,
              'sample_sd_pct': math.sqrt(squareSum / (values.length - 1)) * 100,
            });
          }),
        }),
      );
    },
    tags: ['external-data'],
    skip: traceDir == null ? 'Set AETRON_OXFORD_TRACES' : false,
  );
}

Future<int> _replayAdapter(
  List<List<String>> rows, {
  bool? useReference,
}) async {
  final raw = StreamController<AccelerometerEvent>(sync: true);
  final os = MockStepSensorAdapter();
  final adapter = useReference == null
      ? ResearchWalkingStepSensorAdapter(
          fallback: os,
          rawStream: () => raw.stream,
        )
      : ResearchWalkingStepSensorAdapter(
          fallback: os,
          rawStream: () => raw.stream,
          useOxfordReference: useReference,
        );
  var counted = 0;
  final samples = adapter.sampleStream.listen(
    (sample) => counted = sample.rawSteps,
  );
  try {
    final started = adapter.startStream();
    await Future<void>.delayed(Duration.zero);
    for (final row in rows) {
      raw.add(
        AccelerometerEvent(
          double.parse(row[1]),
          double.parse(row[2]),
          double.parse(row[3]),
          DateTime.fromMicrosecondsSinceEpoch(
            int.parse(row[0]) ~/ 1000,
            isUtc: true,
          ),
        ),
      );
    }
    await started;
    expect(os.isStreaming, isFalse);
    return counted;
  } finally {
    await adapter.stopStream();
    await samples.cancel();
    await raw.close();
    adapter.dispose();
    os.dispose();
  }
}
