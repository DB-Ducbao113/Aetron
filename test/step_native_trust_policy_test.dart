import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';

DateTime at(int us) =>
    DateTime.utc(2026, 12, 15).add(Duration(microseconds: us));
void conserve(StepMotionGate gate, int total) {
  expect(gate.acceptedSteps + gate.rejectedSteps + gate.uncertainSteps, total);
  final reasons = gate.validationSnapshot['step_reason_totals'] as Map;
  for (final e in {
    'accepted': gate.acceptedSteps,
    'rejected': gate.rejectedSteps,
    'uncertain': gate.uncertainSteps,
  }.entries) {
    expect(
      (reasons[e.key] as Map).values.fold<int>(0, (sum, n) => sum + (n as int)),
      e.value,
    );
  }
}

void main() {
  // Original count/duration pairs only; no archived IMU is available.
  // Owner 2026-12-15: native counts do not require a Dart rhythm classifier.
  const v1 = <(int, int)>[
    (11, 3933279),
    (4, 2557000),
    (4, 2557000),
    (4, 2557000),
    (6, 2557000),
    (4, 2557000),
    (4, 2558000),
    (4, 2557000),
    (4, 2557000),
    (4, 2557000),
    (5, 2557000),
    (4, 2557000),
    (4, 2558000),
    (4, 2557000),
    (4, 2557000),
    (5, 2557000),
    (4, 2558000),
    (4, 2557000),
    (4, 2557000),
    (4, 2557000),
    (4, 2557000),
    (4, 2558000),
    (4, 2557000),
    (4, 2557000),
    (3, 15344000),
  ];
  const v2 = <(int, int)>[
    (2, 435477),
    (2, 2556000),
    (5, 2557000),
    (5, 2557000),
    (3, 2557000),
    (6, 2556000),
    (2, 2557000),
    (5, 2557000),
    (4, 2557000),
    (5, 2556000),
    (4, 2557000),
    (4, 2557000),
    (4, 2557000),
    (4, 2557000),
    (5, 2557000),
    (4, 2557000),
    (4, 2557000),
    (5, 2556000),
    (4, 2557000),
    (4, 2557000),
    (4, 2557000),
    (5, 2557000),
    (4, 2557000),
    (4, 2557000),
    (5, 2557000),
    (2, 5114000),
  ];
  for (final mode in ['missing', 'sparse', 'low_correlation', 'room_turn']) {
    for (final field in ['v1', 'v2']) {
      test('$field original batch timings trust hardware with $mode IMU', () {
        final gate = StepMotionGate();
        final random = math.Random(51);
        var start = 0, native = 0;
        for (final (steps, duration) in field == 'v1' ? v1 : v2) {
          final end = start + duration;
          if (mode != 'missing') {
            for (
              var us = start;
              us <= end;
              us += mode == 'sparse' ? 1500000 : 50000
            ) {
              gate.observe((
                kind: MotionSensorKind.acceleration,
                timestamp: at(us),
                magnitude: mode == 'room_turn'
                    ? 1 + .2 * math.sin(us / 100000) + random.nextDouble()
                    : random.nextDouble(),
              ));
            }
          }
          final result = gate.validateInterval(
            steps: steps,
            start: at(start),
            end: at(end),
            receivedAt: at(end + 2560000),
          );
          expect(
            result.decision,
            steps * 1000000 / duration > 4.5
                ? MotionDecision.rejected
                : MotionDecision.accepted,
          );
          // Compatibility reason preserves Record moving/calorie support.
          if (result.decision == MotionDecision.accepted) {
            expect(result.reason, 'acceleration_rhythm');
          }
          native += steps;
          conserve(gate, native);
          start = end;
        }
        expect(gate.acceptedSteps, field == 'v1' ? 110 : 103);
        expect(gate.rejectedSteps, field == 'v1' ? 0 : 2);
        expect(gate.uncertainSteps, 0);
      });
    }
  }
  test('rate boundary is exact and rejected counts never revive', () {
    final gate = StepMotionGate();
    expect(
      gate
          .validateInterval(
            steps: 9,
            start: at(0),
            end: at(2000000),
            receivedAt: at(2000000),
          )
          .decision,
      MotionDecision.accepted,
    );
    final result = gate.validateInterval(
      steps: 9,
      start: at(2000000),
      end: at(3999999),
      receivedAt: at(4000000),
      gpsMovement: true,
    );
    expect(result.decision, MotionDecision.rejected);
    expect(result.reason, 'implausible_interval_speed');
    gate.reconcileGpsSupport((_, _) => true, now: at(5000000));
    expect(gate.acceptedSteps, 9);
    conserve(gate, 18);
  });
  for (final value in [0.0, .001, 9.81]) {
    test('flat table $value rejects synthetic native counts', () {
      final gate = StepMotionGate();
      for (var us = 0; us <= 2000000; us += 50000) {
        gate.observe((
          kind: MotionSensorKind.acceleration,
          timestamp: at(us),
          magnitude: value,
        ));
      }
      final result = gate.validateInterval(
        steps: 4,
        start: at(0),
        end: at(2000000),
        receivedAt: at(2000000),
      );
      expect(result.decision, MotionDecision.rejected);
      expect(result.reason, 'stationary_without_motion');
      gate.reconcileGpsSupport((_, _) => true, now: at(3500000));
      expect(gate.acceptedSteps, 0);
      conserve(gate, 4);
    });
  }
  test(
    'a single dynamic sample is sparse unknown rather than flat evidence',
    () {
      final gate = StepMotionGate();
      gate.observe((
        kind: MotionSensorKind.acceleration,
        timestamp: at(500000),
        magnitude: 2,
      ));
      expect(
        gate
            .validateInterval(
              steps: 4,
              start: at(0),
              end: at(2000000),
              receivedAt: at(2000000),
            )
            .decision,
        MotionDecision.accepted,
      );
    },
  );
  test('out-of-capture stillness does not veto a later indoor batch', () {
    final gate = StepMotionGate();
    for (var us = 0; us <= 1000000; us += 50000) {
      gate.observe((
        kind: MotionSensorKind.acceleration,
        timestamp: at(us),
        magnitude: 0,
      ));
    }
    expect(
      gate
          .validateInterval(
            steps: 4,
            start: at(2000000),
            end: at(4000000),
            receivedAt: at(4000000),
          )
          .decision,
      MotionDecision.accepted,
    );
  });
  test('confirmed stationary GPS rejects even with dynamic handheld IMU', () {
    final gate = StepMotionGate();
    for (var us = 0; us <= 2000000; us += 50000) {
      gate.observe((
        kind: MotionSensorKind.acceleration,
        timestamp: at(us),
        magnitude: 2 + math.sin(us / 100000),
      ));
    }
    final result = gate.validateInterval(
      steps: 4,
      start: at(0),
      end: at(2000000),
      receivedAt: at(2000000),
      stationaryGps: true,
    );
    expect(result.decision, MotionDecision.rejected);
    expect(result.reason, 'stationary_gps_conflict');
    conserve(gate, 4);
  });
  test('missing, reversed and future capture timelines remain uncertain', () {
    final gate = StepMotionGate();
    for (final (start, end, receipt) in <(DateTime?, DateTime, DateTime)>[
      (null, at(1000000), at(1000000)),
      (at(2000000), at(1000000), at(1000000)),
      (at(2000000), at(3000000), at(2500000)),
    ]) {
      final result = gate.validateInterval(
        steps: 1,
        start: start,
        end: end,
        receivedAt: receipt,
        gpsMovement: true,
      );
      expect(result.decision, MotionDecision.uncertain);
      expect(result.reason, 'missing_capture_support');
    }
    gate.reconcileGpsSupport((_, _) => true, now: at(4000000));
    expect(gate.acceptedSteps, 0);
    conserve(gate, 3);
  });
}
