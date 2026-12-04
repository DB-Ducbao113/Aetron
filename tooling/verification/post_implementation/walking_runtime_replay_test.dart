import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

const _boutUs = 10000000;
final _origin = DateTime.utc(2026);

void main() {
  final input = Platform.environment['AETRON_WALKING_PAIRED_INPUT'];
  final output = Platform.environment['AETRON_WALKING_PAIRED_OUTPUT'];
  test(
    'paired actual Walking adapter replay',
    () async {
      final results = <Map<String, Object?>>[];
      await for (final line in File(
        input!,
      ).openRead().transform(utf8.decoder).transform(const LineSplitter())) {
        final record = jsonDecode(line) as Map<String, dynamic>;
        if (record['dataset'] == 'citius_development') continue;
        results.add(await _replay(record));
      }
      expect(
        results.where((r) => r['dataset'] == 'shake_standing'),
        hasLength(290),
      );
      expect(
        results.where((r) => r['dataset'] == 'shake_sitting'),
        hasLength(290),
      );
      expect(results.expand((r) => r['measured_bouts'] as List), hasLength(52));
      File(output!).writeAsStringSync(jsonEncode(results));
    },
    skip: input == null || output == null,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

Future<Map<String, Object?>> _replay(Map<String, dynamic> row) async {
  final raw = StreamController<AccelerometerEvent>(sync: true);
  final os = MockStepSensorAdapter();
  final adapter = ResearchWalkingStepSensorAdapter(
    fallback: os,
    rawStream: () => raw.stream,
  );
  final completedBouts = <int>[];
  final publicationLagsUs = <int>[];
  var finalSteps = 0;
  var boutSteps = 0;
  var positiveReports = 0;
  final subscription = adapter.sampleStream.listen((sample) {
    expect(sample.source, StepSensorSource.forestOak);
    final delta = sample.rawSteps - finalSteps;
    finalSteps = sample.rawSteps;
    boutSteps += delta;
    if (delta > 0) positiveReports++;
    for (final interval in sample.motionIntervals) {
      final lag = sample.capturedAt!.difference(interval.end).inMicroseconds;
      expect(lag, isNonNegative);
      publicationLagsUs.add(lag);
    }
  });
  var elapsed = 0;
  var nextBoutLastSample = 9900000;
  var hasGap = false;
  try {
    final started = adapter.startStream();
    await Future<void>.delayed(Duration.zero);
    for (final item in row['samples'] as List) {
      final values = (item as List).cast<num>();
      final captureUs = values[0].toInt();
      hasGap |= captureUs - elapsed > OxfordStepDetector.maxGapUs;
      elapsed = captureUs;
      raw.add(
        AccelerometerEvent(
          values[1].toDouble(),
          values[2].toDouble(),
          values[3].toDouble(),
          _origin.add(Duration(microseconds: captureUs)),
        ),
      );
      if (!hasGap && captureUs > nextBoutLastSample) {
        completedBouts.add(boutSteps);
        boutSteps = 0;
        nextBoutLastSample += _boutUs;
      }
    }
    await started;
    adapter.flushWalkingBout();
    expect(os.isStreaming, isFalse);
  } finally {
    await adapter.stopStream();
    await subscription.cancel();
    await raw.close();
    adapter.dispose();
    os.dispose();
  }

  final reference = row['reference'] as Map<String, dynamic>?;
  final measuredBouts = <Map<String, int>>[];
  if (reference != null && !hasGap) {
    final peaks = (reference['peaks'] as List).cast<int>();
    final changes = reference['binary_changes'] as List;
    final ends = (reference['walking_end_us'] as List).cast<int>();
    final refStart = reference['from_us'] as int;
    final refEnd = reference['until_us'] as int;
    for (var i = 0; i < completedBouts.length; i++) {
      final start = i * _boutUs;
      final end = start + _boutUs;
      if (start < refStart || end > refEnd || end > elapsed) continue;
      if (changes.lastWhere((s) => s[0] <= start)[1] != 1 ||
          ends.any((s) => start < s && s < end)) {
        continue;
      }
      final count = peaks.where((s) => start <= s && s < end).length;
      if (count > 0) {
        measuredBouts.add({
          'start_us': start,
          'truth_steps': count,
          'steps': completedBouts[i],
        });
      }
    }
  }
  return {
    'id': row['id'],
    'dataset': row['dataset'],
    'elapsed_us': elapsed,
    'steps': finalSteps,
    'positive_reports': positiveReports,
    'measured_bouts': measuredBouts,
    'support_end_to_report_us': publicationLagsUs,
  };
}
