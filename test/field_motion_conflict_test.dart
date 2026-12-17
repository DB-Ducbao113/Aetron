import 'package:flutter_test/flutter_test.dart';
import 'motion_validation_test.dart' show observations;
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';

// Owner 2026-12-15: native trust; stationary GPS is a terminal veto.
void main() {
  final t = DateTime.utc(2026);
  DateTime at(int ms) => t.add(Duration(milliseconds: ms));
  test('aligned movement competes with stale stationary GPS evidence', () {
    final gate = StepMotionGate();
    final result = gate.validateInterval(
      steps: 4,
      start: at(0),
      end: at(3000),
      receivedAt: at(3000),
      stationaryGps: true,
      gpsMovement: true,
    );
    expect(result.decision, MotionDecision.accepted);
  });
  test('gait evidence is ignored when stationary GPS flag is set', () {
    final gate = StepMotionGate();
    for (final sample in observations('gait', 1.8)) {
      gate.observe(sample);
    }
    final result = gate.validateInterval(
      steps: 12,
      start: at(0),
      end: at(7000),
      receivedAt: at(7000),
      stationaryGps: true,
    );
    expect(result.decision, MotionDecision.rejected);
  });
  test('impossible interval stays rejected even with GPS movement', () {
    final gate = StepMotionGate();
    expect(
      gate
          .validateInterval(
            steps: 20,
            start: at(0),
            end: at(1000),
            receivedAt: at(1000),
            gpsMovement: true,
          )
          .decision,
      MotionDecision.rejected,
    );
  });
  test('missing capture support remains uncertain', () {
    final gate = StepMotionGate();
    expect(
      gate
          .validateInterval(
            steps: 2,
            start: null,
            end: at(1000),
            receivedAt: at(1000),
          )
          .decision,
      MotionDecision.uncertain,
    );
  });
  test('phase offset with continuous timer ticks supports complete edges', () {
    final a = WorkoutMotionAccounting();
    a.changeLane('gps', at(0), elapsedActiveUs: 0);
    a.recordGpsAnchor(
      at(250),
      at(250),
      elapsedActiveUs: 250000,
      canSupportMotion: true,
    );
    for (var i = 1; i <= 3; i++) {
      a.addGpsMovementTick(at(i * 1000), elapsedActiveUs: i * 1000000);
      a.recordGpsAnchor(
        at(i * 1000 + 250),
        at(i * 1000 + 250),
        elapsedActiveUs: i * 1000000 + 250000,
        distanceMeters: 1,
        canSupportMotion: true,
      );
    }
    a.addGpsMovementTick(at(4000), elapsedActiveUs: 4000000);
    final s = a.buildSnapshot(elapsedActiveUs: 4000000, manualPausedUs: 0);
    expect(s.partialGpsEnergySupport?.distanceMeters, 3);
    expect(s.partialGpsEnergySupport?.movingMs, 3000);
  });
  test('phase offset with timer jitter has no wholly covered edges', () {
    final a = WorkoutMotionAccounting();
    a.changeLane('gps', at(0), elapsedActiveUs: 0);
    a.recordGpsAnchor(
      at(250),
      at(250),
      elapsedActiveUs: 250000,
      canSupportMotion: true,
    );
    for (var i = 1; i <= 4; i++) {
      final tick = i * 1020;
      a.addGpsMovementTick(at(tick), elapsedActiveUs: tick * 1000);
      if (i <= 3) {
        final fix = i * 1000 + 250;
        a.recordGpsAnchor(
          at(fix),
          at(fix),
          elapsedActiveUs: fix * 1000,
          distanceMeters: 1,
          canSupportMotion: true,
        );
      }
    }
    final s = a.buildSnapshot(elapsedActiveUs: 4080000, manualPausedUs: 0);
    expect(s.partialGpsEnergySupport, isNull);
  });
  test('reason totals conserve counts through reconciliation and reset', () {
    final gate = StepMotionGate();
    gate.validateInterval(
      steps: 3,
      start: at(0),
      end: at(2000),
      receivedAt: at(2000),
    );
    gate.validateInterval(
      steps: 9,
      start: at(2000),
      end: at(3000),
      receivedAt: at(3000),
    );
    gate.validateInterval(
      steps: 2,
      start: at(3000),
      end: at(4000),
      receivedAt: at(4000),
      gpsMovement: true,
    );
    Map totals() => gate.validationSnapshot['step_reason_totals'] as Map;
    expect(totals()['accepted']['acceleration_rhythm'], 3);
    expect(totals()['rejected']['implausible_interval_speed'], 9);
    expect(totals()['accepted']['gps_displacement'], 2);
    gate.reconcileGpsSupport((start, end) => true);
    gate.reconcileGpsSupport((start, end) => true);
    expect(totals()['uncertain'], isEmpty);
    expect(totals()['accepted']['gps_displacement'], 2);
    expect(gate.acceptedSteps + gate.rejectedSteps + gate.uncertainSteps, 14);
    gate.reset();
    expect(totals()['accepted'], isEmpty);
    expect(totals()['rejected'], isEmpty);
    expect(totals()['uncertain'], isEmpty);
  });
  test('closed epoch cannot duplicate already accepted native counts', () {
    final gate = StepMotionGate();
    gate.validateInterval(
      steps: 3,
      start: at(0),
      end: at(2000),
      receivedAt: at(2000),
    );
    gate.clearObservationWindow();
    gate.reconcileGpsSupport((start, end) => true);
    expect(gate.acceptedSteps, 3);
    expect(gate.uncertainSteps, 0);
  });
}
