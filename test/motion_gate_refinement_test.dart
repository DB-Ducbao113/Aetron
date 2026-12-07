import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'helpers/motion_audit/replay.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';

// Predeclared exploratory noise budgets, NOT published/calibrated thresholds.
ExperimentalMotionPolicy evaluationPolicy({bool magnetic = true}) =>
    ExperimentalMotionPolicy(
      minAccelerationMeanMs2: .35,
      quietGyroVarianceRad2S2: 1,
      quietMagneticVarianceUt2: 1,
      useMagnetometer: magnetic,
    );

StepMotionGate populated(
  String shape, {
  bool varyingField = false,
  int seconds = 7,
  bool magnetic = true,
}) {
  final gate = StepMotionGate(
    experimentalPolicy: evaluationPolicy(magnetic: magnetic),
  );
  for (final sample in signals(
    shape,
    seconds: seconds,
    varyingField: varyingField,
  )) {
    gate.observe(sample.observation);
  }
  return gate;
}

void main() {
  test(
    'overflowing derived features remain unreliable rather than accepting motion',
    () {
      final gate = StepMotionGate(experimentalPolicy: evaluationPolicy());
      for (var i = 0; i <= 70; i++) {
        for (final kind in MotionSensorKind.values) {
          gate.observe((
            kind: kind,
            timestamp: at(i * 50000),
            magnitude: kind == MotionSensorKind.acceleration ? 1e308 : 0.0,
          ));
        }
      }
      expect(
        gate
            .validateInterval(
              steps: 6,
              start: at(0),
              end: at(3500000),
              receivedAt: at(3500000),
            )
            .decision,
        MotionDecision.uncertain,
      );
      expect(gate.latestFeatures!.accelerationMeanMs2, isNull);
    },
  );

  test('Eq 6 population statistics match a hand-calculated window', () {
    final gate = StepMotionGate(experimentalPolicy: evaluationPolicy());
    // 71 equally spaced observations, alternating 1/3 (mean141/71),
    // rotation2/4 and magnetic50/52. Variance =4*(36/71)*(35/71).
    for (var i = 0; i <= 70; i++) {
      for (final kind in MotionSensorKind.values) {
        final base = switch (kind) {
          MotionSensorKind.acceleration => 1.0,
          MotionSensorKind.rotation => 2.0,
          MotionSensorKind.magneticField => 50.0,
        };
        gate.observe((
          kind: kind,
          timestamp: at(i * 50000),
          magnitude: base + (i.isOdd ? 2 : 0),
        ));
      }
    }
    gate.validateInterval(
      steps: 6,
      start: at(0),
      end: at(3500000),
      receivedAt: at(3500000),
    );
    expect(gate.latestFeatures!.accelerationMeanMs2, closeTo(141 / 71, 1e-12));
    expect(
      gate.latestFeatures!.gyroVarianceRad2S2,
      closeTo(4 * 36 * 35 / (71 * 71), 1e-12),
    );
    expect(
      gate.latestFeatures!.magneticVarianceUt2,
      closeTo(4 * 36 * 35 / (71 * 71), 1e-12),
    );
  });
  test('indivisible delayed batches with mixed gait remain uncertain', () {
    final trace = syntheticTraces().firstWhere(
      (t) => t.name == 'shaking_then_walking',
    );
    final mixed = Trace('mixed_delayed', trace.samples, [
      const NativeBatch(14000000, 14000000, 24, 16.8, genuine: true),
    ]);
    final result = replay(
      mixed,
      Ablation.allSensors,
      experimentalPolicy: evaluationPolicy(),
    );
    expect(result['accepted_steps'], 0);
    expect(result['rejected_steps'], 0);
    expect(result['uncertain_steps'], 24);
    expect(result['genuine_credited_m'], 0);
  });
  test('unsupported future and missing capture reports are accounted once', () {
    final gate = StepMotionGate(experimentalPolicy: evaluationPolicy());
    for (var i = 0; i < 2; i++) {
      gate.validateInterval(
        steps: 2,
        start: at(0),
        end: at(2000000),
        receivedAt: at(1000000),
      );
      gate.validateInterval(
        steps: 2,
        start: null,
        end: at(1000000),
        receivedAt: at(1000000),
      );
    }
    expect(gate.uncertainSteps, 4);
    expect(gate.pendingSteps, 0);
    gate.resolvePending(at(4000000), gpsSupports: (_, _) => true);
    expect(gate.acceptedSteps, 0);
  });

  test(
    'experimental policy computes all three Eq 6 features with missing distinct from zero',
    () {
      final gate = populated('gait');
      gate.validateInterval(
        steps: 12,
        start: at(0),
        end: at(7000000),
        receivedAt: at(7000000),
      );
      expect(gate.latestFeatures, isNotNull);
      expect(gate.latestFeatures!.accelerationMeanMs2, greaterThan(.35));
      expect(gate.latestFeatures!.gyroVarianceRad2S2, 0);
      expect(gate.latestFeatures!.magneticVarianceUt2, 0);
      final absent = StepMotionGate(experimentalPolicy: evaluationPolicy());
      for (final sample in signals(
        'gait',
      ).where((s) => s.kind != MotionSensorKind.magneticField)) {
        absent.observe(sample.observation);
      }
      absent.validateInterval(
        steps: 12,
        start: at(0),
        end: at(7000000),
        receivedAt: at(7000000),
      );
      expect(absent.latestFeatures!.magneticVarianceUt2, isNull);
    },
  );
  test(
    'magnetic variation resolves a rotation conflict but is not mandatory for walking',
    () {
      for (final magnetic in [false, true]) {
        final gate = populated(
          'rotating_walk',
          varyingField: true,
          seconds: 4,
          magnetic: magnetic,
        );
        expect(
          gate
              .validateInterval(
                steps: 6,
                start: at(0),
                end: at(3500000),
                receivedAt: at(3500000),
              )
              .decision,
          magnetic ? MotionDecision.accepted : MotionDecision.uncertain,
        );
      }
      final quietField = populated('rotating_walk', seconds: 4);
      expect(
        quietField
            .validateInterval(
              steps: 6,
              start: at(0),
              end: at(3500000),
              receivedAt: at(3500000),
            )
            .decision,
        MotionDecision.uncertain,
      );
      final treadmill = populated('gait');
      expect(
        treadmill
            .validateInterval(
              steps: 12,
              start: at(0),
              end: at(7000000),
              receivedAt: at(7000000),
            )
            .decision,
        MotionDecision.accepted,
      );
    },
  );
  test(
    'startup observations resolve once without recovering duplicate or overlapping increments',
    () {
      final gate = StepMotionGate(experimentalPolicy: evaluationPolicy());
      final samples = signals('gait');
      var next = 0;
      for (var second = 1; second <= 4; second++) {
        while (next < samples.length && samples[next].us <= second * 1000000) {
          gate.observe(samples[next++].observation);
        }
        gate.validateInterval(
          steps: 2,
          start: at((second - 1) * 1000000),
          end: at(second * 1000000),
          receivedAt: at(second * 1000000),
        );
        expect(gate.acceptedSteps, second < 4 ? 0 : 8);
      }
      expect(gate.pendingSteps, 0);
      expect(gate.uncertainSteps, 0);
      gate.validateInterval(
        steps: 2,
        start: at(3000000),
        end: at(4000000),
        receivedAt: at(5000000),
      );
      gate.validateInterval(
        steps: 4,
        start: at(0),
        end: at(5000000),
        receivedAt: at(5000000),
      );
      gate.resolvePending(at(6000000), gpsSupports: (_, _) => true);
      expect(gate.acceptedSteps, 8);
      expect(gate.lastAcceptedStepTime, at(4000000));
    },
  );
  test(
    'rejected increments never return and paused/expired pending increments cannot resolve',
    () {
      final gate = StepMotionGate(experimentalPolicy: evaluationPolicy());
      gate.validateInterval(
        steps: 2,
        start: at(0),
        end: at(1000000),
        receivedAt: at(1000000),
        stationaryGps: true,
      );
      gate.validateInterval(
        steps: 2,
        start: at(1000000),
        end: at(2000000),
        receivedAt: at(2000000),
      );
      gate.clearObservationWindow();
      gate.resolvePending(at(4000000), gpsSupports: (_, _) => true);
      expect(gate.acceptedSteps, 0);
      expect(gate.rejectedSteps, 2);
      expect(gate.uncertainSteps, 2);
      gate.validateInterval(
        steps: 1,
        start: at(5000000),
        end: at(6000000),
        receivedAt: at(6000000),
      );
      gate.resolvePending(at(37000000), gpsSupports: (_, _) => true);
      expect(gate.acceptedSteps, 0);
      expect(gate.pendingSteps, 0);
      expect(gate.uncertainSteps, 3);
    },
  );
  test(
    'uncertain native metres are held, then credited once from original capture support',
    () {
      final gate = populated('gait');
      final authority = NativeStepDistanceAuthority();
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
      WorkoutStepUpdate update(int second, int steps, double? metres) =>
          WorkoutStepUpdate(
            totalSessionSteps: steps,
            activeSessionSteps: steps,
            deltaSteps: 2,
            currentCadenceSpm: 120,
            avgCadenceSpm: 120,
            timestamp: at(second * 1000000),
            capturedAt: at(second * 1000000),
            isPaused: false,
            source: StepSensorSource.iosCoreMotion,
            nativeDistanceDeltaMeters: metres,
            nativeDistanceStartedAt: second == 0
                ? null
                : at((second - 1) * 1000000),
          );
      double? accept(WorkoutStepUpdate u) => authority.accept(
        u,
        lane: 'step_fallback',
        activityType: 'walking',
        active: true,
        receivedAt: u.timestamp,
      );
      accept(update(0, 0, null));
      gate.validateInterval(
        steps: 2,
        start: at(0),
        end: at(1000000),
        receivedAt: at(1000000),
      );
      final metres = accept(update(1, 2, 1.4))!;
      authority.deferDistance(
        capture: at(1000000),
        start: authority.acceptedStart!,
        end: at(1000000),
        meters: metres,
        generation: ledger.generation,
      );
      expect(
        authority.drainValidated(
          gate: gate,
          ledger: ledger,
          origin: at(0),
          receivedAt: at(1000000),
        ),
        isEmpty,
      );
      expect(ledger.distanceMeters, 0);
      gate.resolvePending(at(4000000));
      final credits = authority.drainValidated(
        gate: gate,
        ledger: ledger,
        origin: at(0),
        receivedAt: at(4000000),
      );
      expect(credits.single.meters, 1.4);
      expect(credits.single.nativeDistance, isTrue);
      expect(ledger.distanceMeters, 1.4);
      expect(
        authority.drainValidated(
          gate: gate,
          ledger: ledger,
          origin: at(0),
          receivedAt: at(4000000),
        ),
        isEmpty,
      );
    },
  );
  test(
    'pending distance cannot cross a source generation or pause boundary',
    () {
      final gate = populated('gait');
      final authority = NativeStepDistanceAuthority();
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
      gate.validateInterval(
        steps: 2,
        start: at(0),
        end: at(1000000),
        receivedAt: at(1000000),
      );
      authority.deferDistance(
        capture: at(1000000),
        start: at(0),
        end: at(1000000),
        meters: 1.4,
        generation: ledger.generation,
      );
      ledger.updateSources(
        atUs: 2000000,
        gpsAvailable: true,
        motionAvailable: false,
      );
      gate.resolvePending(at(4000000));
      expect(
        authority.drainValidated(
          gate: gate,
          ledger: ledger,
          origin: at(0),
          receivedAt: at(4000000),
        ),
        isEmpty,
      );
      expect(ledger.distanceMeters, 0);
      authority.deferDistance(
        capture: at(5000000),
        start: at(4000000),
        end: at(5000000),
        meters: 1.4,
        generation: ledger.generation,
      );
      authority.resume(at(6000000));
      expect(authority.pendingDistanceCount, 0);
    },
  );
}
