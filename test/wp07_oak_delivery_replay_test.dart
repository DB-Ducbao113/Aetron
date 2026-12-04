import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/forest_oak_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  test('a duplicate Oak timestamp cannot change the interpolation anchor', () {
    final detector = ForestOakStepDetector();
    for (var i = 0; i <= 9; i++) {
      detector.addSample(i * 100000, 0, 0, 9.80665);
    }
    detector.addSample(900000, 0, 0, 19.6133);
    detector.addSample(1000000, 0, 0, 9.80665);
    expect(detector.activityEpoch, (endUs: 1000000, isQuiet: true));
  });

  test('forcing the 10 s boundary loses a continuous active burst', () {
    final detector = ForestOakStepDetector();
    var steps = 0;
    for (var i = 0; i <= 1500; i++) {
      final t = i / 100;
      final movement = t >= 8 && t < 12
          ? 0.25 * math.sin(2 * math.pi * 1.8 * (t - 8))
          : 0.0;
      steps += detector.addSample(i * 10000, 0, 0, 9.80665 * (1 + movement));
    }
    // Unmodified Forest on this complete signal counts 7 (sum 7.4).
    expect(steps + detector.finishBout(), 0);
  });

  final input = Platform.environment['AETRON_OAK_FIXTURE'];
  final output = Platform.environment['AETRON_WP07_DELIVERY'];
  test(
    'WP-07 actual Oak adapter count, capture-time publication and host cost',
    () async {
      final cohorts = <String, int>{};
      // Pinned Forest Python results for the five half-step totals that
      // previously fell below the midpoint in Dart's floating-point sum.
      const halfStepCases = {303: 60, 341: 57, 431: 139, 444: 1105, 497: 162};
      final sink = File(output!).openWrite();
      var index = 0;
      final fixture = File(
        input!,
      ).openRead().transform(utf8.decoder).transform(const LineSplitter());
      try {
        await for (final line in fixture) {
          final row = jsonDecode(line) as Map<String, dynamic>;
          final cohort = row['dataset'] as String;
          cohorts.update(cohort, (count) => count + 1, ifAbsent: () => 1);
          final measured = await _measure(index, cohort, row);
          sink.writeln(jsonEncode(measured));
          if (halfStepCases[index] case final expected?) {
            expect(measured['core'], expected, reason: 'Frozen trial $index');
          }
          index++;
        }
      } finally {
        await sink.close();
      }
      expect(cohorts, {
        'oxford': 12,
        'cambridge': 117,
        'pedeval': 90,
        'shake': 290,
      });
    },
    skip: input == null || output == null
        ? 'Requires the frozen P0 fixture and receipt path'
        : false,
    tags: 'external-data',
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

Future<Map<String, Object?>> _measure(
  int index,
  String cohort,
  Map<String, dynamic> row,
) async {
  final origin = DateTime.utc(2026);
  final controller = StreamController<AccelerometerEvent>(sync: true);
  final fallback = MockStepSensorAdapter();
  final adapter = ResearchWalkingStepSensorAdapter(
    fallback: fallback,
    rawStream: () => controller.stream,
  );
  final core = ForestOakStepDetector();
  final liveSupportLag = <int>[];
  final terminalSupportLag = <int>[];
  final positiveCallbackUs = <int>[];
  int? firstLivePositiveUs;
  int? firstPositiveUs;
  var finalCount = 0;
  var phaseIsTerminal = false;
  var callbacks = 0;
  var totalCallbackUs = 0;
  var peakCallbackUs = 0;
  var priorCallbackCount = 0;
  var endUs = 0;
  var previousElapsedUs = 0;
  var callbacksOverCaptureInterval = 0;
  int? firstUs;
  final subscription = adapter.sampleStream.listen((sample) {
    expect(sample.source, StepSensorSource.forestOak);
    expect(sample.rawSteps, greaterThanOrEqualTo(finalCount));
    final capture = sample.capturedAt!;
    final publication = capture.difference(origin).inMicroseconds;
    if (sample.rawSteps > finalCount) {
      firstPositiveUs ??= publication;
      if (!phaseIsTerminal) firstLivePositiveUs ??= publication;
    }
    finalCount = sample.rawSteps;
    final lag = phaseIsTerminal ? terminalSupportLag : liveSupportLag;
    for (final interval in sample.motionIntervals) {
      expect(interval.start.isBefore(interval.end), isTrue);
      expect(interval.end.isAfter(capture), isFalse);
      lag.add(capture.difference(interval.end).inMicroseconds);
    }
  });
  final stopwatch = Stopwatch();
  var coreSteps = 0;
  var flushUs = 0;
  try {
    final startup = adapter.startStream();
    await Future<void>.delayed(Duration.zero);
    for (final sample in row['samples'] as List) {
      final values = (sample as List).cast<num>();
      final timeUs = values[0].toInt();
      if (callbacks > 0 && previousElapsedUs > timeUs - endUs) {
        callbacksOverCaptureInterval++;
      }
      endUs = timeUs;
      firstUs ??= endUs;
      final x = values[1].toDouble();
      final y = values[2].toDouble();
      final z = values[3].toDouble();
      coreSteps += core.addSample(endUs, x, y, z);
      final event = AccelerometerEvent(
        x,
        y,
        z,
        origin.add(Duration(microseconds: endUs)),
      );
      stopwatch
        ..reset()
        ..start();
      controller.add(event);
      stopwatch.stop();
      final elapsed = stopwatch.elapsedMicroseconds;
      previousElapsedUs = elapsed;
      callbacks++;
      totalCallbackUs += elapsed;
      if (elapsed > peakCallbackUs) peakCallbackUs = elapsed;
      if (finalCount > priorCallbackCount) positiveCallbackUs.add(elapsed);
      priorCallbackCount = finalCount;
    }
    await startup;
    coreSteps += core.finishBout();
    phaseIsTerminal = true;
    stopwatch
      ..reset()
      ..start();
    adapter.flushWalkingBout();
    stopwatch.stop();
    flushUs = stopwatch.elapsedMicroseconds;
    expect(fallback.isStreaming, isFalse);
  } finally {
    await adapter.stopStream();
    await subscription.cancel();
    await controller.close();
    adapter.dispose();
    fallback.dispose();
  }
  return {
    'index': index,
    'cohort': cohort,
    'truth': row['truth'],
    'core': coreSteps,
    'adapter': finalCount,
    'duration_us': endUs - firstUs!,
    'sample_callbacks': callbacks,
    'callback_total_us': totalCallbackUs,
    'callback_max_us': peakCallbackUs,
    'callbacks_over_capture_interval': callbacksOverCaptureInterval,
    'positive_callback_us': positiveCallbackUs,
    'flush_us': flushUs,
    'first_live_positive_since_start_us': firstLivePositiveUs == null
        ? null
        : firstLivePositiveUs! - firstUs,
    'first_positive_since_start_us': firstPositiveUs == null
        ? null
        : firstPositiveUs! - firstUs,
    'live_support_lag_us': liveSupportLag,
    'terminal_support_lag_us': terminalSupportLag,
  };
}
