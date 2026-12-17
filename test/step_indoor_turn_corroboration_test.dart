import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime at(int ms) =>
    DateTime.utc(2026, 12, 15).add(Duration(milliseconds: ms));

// Owner 2026-12-15: trust native counts; only flatness, rate and GPS veto.
// Synthetic mechanism checks, not the missing IMU recording of field session 40119eba.
void feed(
  StepMotionGate gate,
  int from,
  int to, {
  double hz = 97 / 60,
  String shape = 'turn',
  bool jitter = false,
}) {
  final random = math.Random(8301 + from);
  for (var ms = from, i = 0; ms <= to; i++) {
    final t = ms / 1000;
    final phase = shape == 'turn' && ms >= 1750 ? math.pi : 0.0;
    final value = switch (shape) {
      'quiet' => .001,
      'noise' => .001 + random.nextDouble() * .001,
      'random' => random.nextDouble() * 2,
      'trend' => .1 + .05 * t,
      'burst' when ms >= 1700 => .001,
      _ =>
        .12 +
            .08 * math.sin(2 * math.pi * hz * t + phase) +
            (shape == 'handling'
                ? .2 * math.exp(-math.pow((t - 1.75) / .35, 2))
                : 0),
    };
    gate.observe((
      kind: MotionSensorKind.acceleration,
      timestamp: at(ms),
      magnitude: value,
    ));
    gate.observe((
      kind: MotionSensorKind.rotation,
      timestamp: at(ms),
      magnitude: shape == 'random' ? random.nextDouble() * 2 : .001,
    ));
    ms += jitter ? [40, 45, 90, 55, 40, 80, 50][i % 7] : 50;
  }
}

void conserved(StepMotionGate gate, int native) {
  expect(gate.acceptedSteps + gate.rejectedSteps + gate.uncertainSteps, native);
  final reasons = gate.validationSnapshot['step_reason_totals'] as Map;
  for (final entry in {
    'accepted': gate.acceptedSteps,
    'rejected': gate.rejectedSteps,
    'uncertain': gate.uncertainSteps,
  }.entries) {
    expect(
      (reasons[entry.key] as Map).values.fold<int>(0, (s, n) => s + n as int),
      entry.value,
    );
  }
}

void main() {
  for (final captureMs in [500, 1000, 1500]) {
    test('native $captureMs ms startup is accepted before later walking', () {
      final gate = StepMotionGate();
      feed(gate, 0, captureMs, shape: 'random');
      gate.validateInterval(
        steps: 1,
        start: at(0),
        end: at(captureMs),
        receivedAt: at(captureMs),
      );
      feed(gate, captureMs + 50, 3500, shape: 'gait');
      gate.reconcileGpsSupport((_, _) => false, now: at(3500));
      expect(gate.acceptedSteps, 1);
      conserved(gate, 1);
    });
  }
  test(
    'observed native batch timing with synthetic jittered 97 spm corridor gait retains all native counts',
    () {
      // Counts/durations from the read-only field archive; IMU and latency are synthetic.
      const counts = [
        11,
        4,
        4,
        4,
        6,
        4,
        4,
        4,
        4,
        4,
        5,
        4,
        4,
        4,
        4,
        5,
        4,
        4,
        4,
        4,
        4,
        4,
        4,
        4,
        3,
      ];
      final gate = StepMotionGate();
      var startUs = 0, nextMs = 0, sample = 0;
      for (var batch = 0; batch < counts.length; batch++) {
        final endUs = batch == 24
            ? 78092279
            : 3933279 + (batch * 2557143).round();
        final receiptUs = endUs + 2560000;
        while (nextMs * 1000 <= receiptUs) {
          final t = nextMs / 1000;
          final turn = (t / 6).floor();
          final turnPulse = .2 * math.exp(-math.pow((t - turn * 6) / .35, 2));
          gate.observe((
            kind: MotionSensorKind.acceleration,
            timestamp: at(nextMs),
            magnitude:
                .12 +
                .08 * math.sin(2 * math.pi * 97 / 60 * t + turn * math.pi) +
                turnPulse,
          ));
          gate.observe((
            kind: MotionSensorKind.rotation,
            timestamp: at(nextMs),
            magnitude: .001 + turnPulse,
          ));
          nextMs += [40, 45, 90, 55, 40, 80, 50][sample++ % 7];
        }
        gate.validateInterval(
          steps: counts[batch],
          start: at(0).add(Duration(microseconds: startUs)),
          end: at(0).add(Duration(microseconds: endUs)),
          receivedAt: at(0).add(Duration(microseconds: receiptUs)),
        );
        gate.reconcileGpsSupport(
          (_, _) => false,
          now: at(0).add(Duration(microseconds: receiptUs)),
        );
        startUs = endUs;
      }
      expect(counts.reduce((a, b) => a + b), 110);
      expect(gate.acceptedSteps, 110, reason: '${gate.validationSnapshot}');
      conserved(gate, 110);
    },
  );

  test('hardware counts survive erratic handheld IMU across 100 windows', () {
    final random = math.Random(64331);
    for (var window = 0; window < 100; window++) {
      final gate = StepMotionGate();
      for (var ms = 0; ms <= 3500; ms += 50) {
        for (final kind in [
          MotionSensorKind.acceleration,
          MotionSensorKind.rotation,
        ]) {
          gate.observe((
            kind: kind,
            timestamp: at(ms),
            magnitude: random.nextDouble() * 3,
          ));
        }
      }
      gate.validateInterval(
        steps: 5,
        start: at(0),
        end: at(3500),
        receivedAt: at(6060),
      );
      expect(gate.acceptedSteps, 5, reason: 'window $window');
      conserved(gate, 5);
    }
  });

  test(
    'damped handheld gait survives a room-turn phase change without gyro swing',
    () {
      final gate = StepMotionGate();
      feed(gate, 0, 3500, hz: 80 / 60);
      final result = gate.validateInterval(
        steps: 5,
        start: at(0),
        end: at(3500),
        receivedAt: at(6060),
      );
      expect(result.decision, MotionDecision.accepted);
      expect(gate.lastAcceptedStepTime, at(3500));
      conserved(gate, 5);
    },
  );

  test('short first CoreMotion batch is accepted before full acquisition', () {
    final gate = StepMotionGate();
    feed(gate, 0, 2550, hz: 80 / 60);
    gate.validateInterval(
      steps: 4,
      start: at(0),
      end: at(2560),
      receivedAt: at(2560),
    );
    expect(gate.acceptedSteps, 4);
    feed(gate, 2600, 3500, hz: 80 / 60);
    gate.reconcileGpsSupport((_, _) => false, now: at(3500));
    expect(gate.acceptedSteps, 4);
    expect(gate.lastAcceptedStepTime, at(2560));
    gate.reconcileGpsSupport((_, _) => false, now: at(6000));
    conserved(gate, 4);
  });

  test('97 spm handheld gait survives a smooth turn-handling acceleration', () {
    final gate = StepMotionGate();
    feed(gate, 0, 3500, shape: 'handling');
    expect(
      gate
          .validateInterval(
            steps: 5,
            start: at(0),
            end: at(3500),
            receivedAt: at(6060),
          )
          .decision,
      MotionDecision.accepted,
    );
    conserved(gate, 5);
  });

  for (final hz in [1.0, 80 / 60, 97 / 60, 110 / 60, 2.5, 3.5]) {
    test('capture jitter preserves damped gait at $hz Hz', () {
      final gate = StepMotionGate();
      feed(gate, 0, 3500, hz: hz, shape: 'gait', jitter: true);
      final result = gate.validateInterval(
        steps: (hz * 3.5).floor(),
        start: at(0),
        end: at(3500),
        receivedAt: at(6060),
      );
      expect(result.decision, MotionDecision.accepted);
      conserved(gate, (hz * 3.5).floor());
    });
  }

  for (final shape in ['quiet', 'noise', 'random', 'trend', 'burst']) {
    test('flatness-only native sanity check for $shape', () {
      final gate = StepMotionGate();
      feed(gate, 0, 3500, shape: shape);
      final result = gate.validateInterval(
        steps: 5,
        start: at(0),
        end: at(3500),
        receivedAt: at(6060),
      );
      expect(
        result.decision,
        shape == 'quiet' ? MotionDecision.rejected : MotionDecision.accepted,
      );
      feed(gate, 3550, 7000, shape: 'gait');
      gate.reconcileGpsSupport((_, _) => false, now: at(7000));
      expect(gate.acceptedSteps, shape == 'quiet' ? 0 : 5);
      conserved(gate, 5);
    });
  }

  test('turn support cannot bypass impossible native rate', () {
    final gate = StepMotionGate();
    feed(gate, 0, 3500);
    gate.validateInterval(
      steps: 16,
      start: at(0),
      end: at(3500),
      receivedAt: at(6060),
    );
    gate.reconcileGpsSupport((_, _) => true, now: at(6500));
    expect(gate.rejectedSteps, 16);
    expect(gate.acceptedSteps, 0);
    conserved(gate, 16);
  });
}
