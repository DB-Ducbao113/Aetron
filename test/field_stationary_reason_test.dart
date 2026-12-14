import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'motion_validation_test.dart' show observations;

void main() {
  final start = DateTime.utc(2026);
  final end = start.add(const Duration(seconds: 7));
  for (final mode in ['absent', 'partial', 'non-gait']) {
    test(
      'stationary with $mode sensor evidence reports the supported reason',
      () {
        final gate = StepMotionGate();
        if (mode != 'absent') {
          for (final sample in observations('irregular', 1.8)) {
            if (mode == 'non-gait' ||
                sample.kind == MotionSensorKind.acceleration) {
              gate.observe(sample);
            }
          }
        }
        final result = gate.validateInterval(
          steps: 2,
          start: start,
          end: end,
          receivedAt: end,
          stationaryGps: true,
        );
        final expected = mode == 'non-gait'
            ? 'non_gait_acceleration_and_rotation'
            : 'stationary_without_aligned_motion';
        expect(result.decision, MotionDecision.rejected);
        expect(result.reason, expected);
        final totals = gate.validationSnapshot['step_reason_totals'] as Map;
        expect((totals['rejected'] as Map)[expected], 2);
      },
    );
  }
}
