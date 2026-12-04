import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/services/sensor/oxford_reference_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/xu_running_step_detector.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test/helpers/benchmark/xu_fixed_table_stream.dart';

void main() {
  final root = Platform.environment['AETRON_SHAKE_DATA'];
  final trialOutput = Platform.environment['AETRON_SHAKE_TRIAL_OUTPUT'];
  final diagnosticsOutput = Platform.environment['AETRON_SHAKE_DIAGNOSTICS'];
  final streaming = Platform.environment['AETRON_XU_STREAMING_G04'] == 'true';

  test('Replay labeled hand shaking through Aetron step detectors', () {
    final metadata = File('$root/metadata.csv').readAsLinesSync().skip(1);
    final counts = <String, Map<String, int>>{};
    final trials = <String, Map<String, int>>{};
    final diagnostics = <String, Map<String, int>>{};
    final start = DateTime.utc(2026);
    for (final line in metadata) {
      final fields = line.split(',');
      if (!const {'GTI9505', 'XT1032'}.contains(fields[3])) continue;
      final totals = counts.putIfAbsent(
        fields[6],
        () => {
          'trials': 0,
          'oxford_reference_trials_with_steps': 0,
          'oxford_trials_with_steps': 0,
          'oxford_gate_trials_with_steps': 0,
          'xu_trials_with_steps': 0,
          'xu_gate_trials_with_steps': 0,
        },
      );
      final oxford = OxfordStepDetector();
      final oxfordReference = OxfordReferenceStepDetector();
      final xu = XuRunningStepDetector();
      final stream = streaming ? XuFixedTableStream() : null;
      final oxfordGate = StepMotionGate();
      final xuGate = StepMotionGate();
      var oxfordSteps = 0;
      var oxfordReferenceSteps = 0;
      var xuSteps = 0;
      var streamingFixed = 0;
      var gatedWalkingSteps = 0;
      var gatedRunningSteps = 0;
      int? firstTimeMs;
      var lastTimeMs = -1;
      final samples = File('$root/acceleration/${fields[0]}').readAsLinesSync();
      for (final sample in samples) {
        if (sample.isEmpty) continue;
        final values = sample.split('\t');
        final timeMs = int.parse(values[0]);
        if (timeMs <= lastTimeMs) continue;
        lastTimeMs = timeMs;
        firstTimeMs ??= timeMs;
        final elapsed = Duration(milliseconds: timeMs - firstTimeMs);
        final x = double.parse(values[1]);
        final y = double.parse(values[2]);
        final z = double.parse(values[3]);
        final walking = oxford
            .addSample(elapsed.inMicroseconds, x, y, z)
            .length;
        final running = xu.addSample(elapsed.inMicroseconds, x, y, z).length;
        oxfordReferenceSteps += oxfordReference.addSample(
          elapsed.inMicroseconds * 1000,
          x,
          y,
          z,
        );
        oxfordSteps += walking;
        xuSteps += running;
        if (stream != null) {
          streamingFixed += stream
              .addSample(elapsed.inMicroseconds, x, y, z)
              .length;
        }
        gatedWalkingSteps += oxfordGate
            .evaluate(
              rawDelta: walking,
              now: start.add(elapsed),
              isOutdoorGpsStationaryLocked: false,
            )
            .acceptedDelta;
        gatedRunningSteps += xuGate
            .evaluate(
              rawDelta: running,
              now: start.add(elapsed),
              isOutdoorGpsStationaryLocked: false,
            )
            .acceptedDelta;
      }
      totals.update('trials', (n) => n + 1);
      if (oxfordReferenceSteps > 0) {
        totals.update('oxford_reference_trials_with_steps', (n) => n + 1);
      }
      if (oxfordSteps > 0)
        totals.update('oxford_trials_with_steps', (n) => n + 1);
      if (xuSteps > 0) totals.update('xu_trials_with_steps', (n) => n + 1);
      if (gatedWalkingSteps > 0) {
        totals.update('oxford_gate_trials_with_steps', (n) => n + 1);
      }
      if (gatedRunningSteps > 0) {
        totals.update('xu_gate_trials_with_steps', (n) => n + 1);
      }
      if (trialOutput != null) {
        trials[fields.first] = {'oxford': oxfordReferenceSteps, 'xu': xuSteps};
      }
      if (diagnosticsOutput != null) {
        expect(firstTimeMs, isNotNull);
        expect(lastTimeMs, greaterThan(firstTimeMs!));
        diagnostics[fields.first] = {
          'duration_ms': lastTimeMs - firstTimeMs,
          'oxford_reference': oxfordReferenceSteps,
          'oxford': oxfordSteps,
          'oxford_gate': gatedWalkingSteps,
          'xu': xuSteps,
          'xu_gate': gatedRunningSteps,
          if (stream != null) 'xu_streaming_fixed_table': streamingFixed,
        };
      }
    }
    expect(counts.values.map((totals) => totals['trials']), [290, 290]);
    if (trialOutput != null)
      File(trialOutput).writeAsStringSync(jsonEncode(trials));
    if (diagnosticsOutput != null) {
      File(diagnosticsOutput).writeAsStringSync(jsonEncode(diagnostics));
    }
    print(jsonEncode(counts));
  }, skip: root == null);
}
