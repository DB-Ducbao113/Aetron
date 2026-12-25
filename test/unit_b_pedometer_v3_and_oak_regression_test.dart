import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';

void main() {
  final start = DateTime.utc(2026);
  final end = start.add(const Duration(seconds: 2));
  test('native steps do not wait for IMU rhythm', () {
    final gate = StepMotionGate();
    expect(
      gate
          .validateInterval(steps: 4, start: start, end: end, receivedAt: end)
          .decision,
      MotionDecision.accepted,
    );
  });
  test('confirmed stationary GPS takes precedence over movement hint', () {
    final gate = StepMotionGate();
    expect(
      gate
          .validateInterval(
            steps: 4,
            start: start,
            end: end,
            receivedAt: end,
            stationaryGps: true,
            gpsMovement: true,
          )
          .decision,
      MotionDecision.rejected,
    );
  });
  test('native rate and flat table remain rejected', () {
    final gate = StepMotionGate();
    expect(
      gate
          .validateInterval(steps: 10, start: start, end: end, receivedAt: end)
          .decision,
      MotionDecision.rejected,
    );
    for (var i = 0; i < 3; i++) {
      gate.observe((
        kind: MotionSensorKind.acceleration,
        timestamp: start.add(Duration(milliseconds: i * 100)),
        magnitude: 1.0,
      ));
    }
    expect(
      gate
          .validateInterval(steps: 4, start: start, end: end, receivedAt: end)
          .decision,
      MotionDecision.rejected,
    );
  });
}
