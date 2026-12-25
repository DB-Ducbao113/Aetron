import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'helpers/motion_audit/replay.dart';
import 'motion_gate_refinement_test.dart' show evaluationPolicy;

void main() {
  test('monotonic ramp cannot confirm native counts or credit distance', () {
    final ramp = syntheticTraces().firstWhere(
      (t) => t.name == 'monotonic_non_gait_ramp',
    );
    final result = replay(
      ramp,
      Ablation.allSensors,
      experimentalPolicy: evaluationPolicy(),
    );
    expect(result['accepted_steps'], 0);
    expect(result['rejected_steps'], 12);
    expect(result['false_credited_m'], 0);
  });

  for (final shape in [
    'constant',
    'rising',
    'falling',
    'curved',
    'irregular',
  ]) {
    test('$shape has no repeated gait variation', () {
      final random = math.Random(42);
      final gate = StepMotionGate(experimentalPolicy: evaluationPolicy());
      for (var i = 0; i <= 70; i++) {
        final a = switch (shape) {
          'constant' => 2.0,
          'rising' => 2 + i * .03,
          'falling' => 5 - i * .03,
          'curved' => 2 + i * i * .001,
          _ => random.nextDouble() * 4,
        };
        for (final kind in MotionSensorKind.values) {
          gate.observe((
            kind: kind,
            timestamp: at(i * 50000),
            magnitude: switch (kind) {
              MotionSensorKind.acceleration => a,
              MotionSensorKind.rotation => 0.0,
              MotionSensorKind.magneticField => 45.0,
            },
          ));
        }
      }
      final result = gate.validateInterval(
        steps: 6,
        start: at(0),
        end: at(3500000),
        receivedAt: at(3500000),
      );
      expect(result.decision, MotionDecision.rejected);
      expect(gate.latestFeatures!.accelerationRhythm, lessThan(.5));
    });
  }

  for (final hz in [.65, 1.8, 2.0, 3.0]) {
    for (final slope in [-.2, 0.0, .2]) {
      test('gait at $hz Hz survives trend $slope', () {
        final gate = StepMotionGate(experimentalPolicy: evaluationPolicy());
        for (var i = 0; i <= 70; i++) {
          final t = i * .05;
          for (final kind in MotionSensorKind.values) {
            gate.observe((
              kind: kind,
              timestamp: at(i * 50000),
              magnitude: switch (kind) {
                MotionSensorKind.acceleration =>
                  2 + slope * t + math.sin(2 * math.pi * hz * t),
                MotionSensorKind.rotation => 0.0,
                MotionSensorKind.magneticField => 45.0,
              },
            ));
          }
        }
        expect(
          gate
              .validateInterval(
                steps: (3.5 * hz).floor(),
                start: at(0),
                end: at(3500000),
                receivedAt: at(3500000),
              )
              .decision,
          MotionDecision.accepted,
        );
      });
    }
  }
}
