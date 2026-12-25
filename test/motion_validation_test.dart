import 'dart:math' as math;
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';

// Owner 2026-12-15: hardware counts need no Dart rhythm; flatness/GPS/rate still veto.
// Synthetic observations, not phone captures or measured anti-shake accuracy.
List<MotionSensorObservation> observations(String kind, double hz) {
  final random = math.Random(42);
  final start = DateTime.utc(2026);
  return [
    for (var i = 0; i <= 350; i++) ...[
      (
        kind: MotionSensorKind.acceleration,
        timestamp: start.add(Duration(milliseconds: i * 20)),
        magnitude: kind == 'irregular'
            ? random.nextDouble() * 4
            : kind == 'tap'
            ? (i == 100 ? 4.0 : 0.0)
            : kind == 'rotation'
            ? 0.0
            : 2 + math.sin(2 * math.pi * hz * i / 50),
      ),
      (
        kind: MotionSensorKind.rotation,
        timestamp: start.add(Duration(milliseconds: i * 20)),
        magnitude: kind == 'irregular'
            ? random.nextDouble() * 5
            : kind == 'rotating_walk'
            ? random.nextDouble() * 9
            : 0.0,
      ),
      (
        kind: MotionSensorKind.magneticField,
        timestamp: start.add(Duration(milliseconds: i * 20)),
        magnitude: 45.0,
      ),
    ],
  ];
}

void main() {
  final start = DateTime.utc(2026);
  final end = start.add(const Duration(seconds: 7));
  for (final scenario in [
    ('stationary shaking', 'irregular', 1.8, false, MotionDecision.accepted),
    (
      'rhythmic shaking with stationary GPS',
      'gait',
      1.8,
      true,
      MotionDecision.rejected, // Confirmed stationary GPS veto.
    ),
    ('phone rotation', 'rotation', 1.8, false, MotionDecision.rejected),
    ('screen tapping', 'tap', 1.8, false, MotionDecision.accepted),
    ('slow walking', 'gait', 0.65, false, MotionDecision.accepted),
    ('normal walking', 'gait', 1.8, false, MotionDecision.accepted),
    ('running', 'gait', 3.0, false, MotionDecision.accepted),
    ('treadmill', 'gait', 2.0, false, MotionDecision.accepted),
    (
      'walking while rotating',
      'rotating_walk',
      1.8,
      false,
      MotionDecision.accepted,
    ),
  ]) {
    test('identical-observation native comparison: ${scenario.$1}', () {
      final raw = observations(scenario.$2, scenario.$3);
      final gate = StepMotionGate();
      final watch = Stopwatch()..start();
      for (final sample in raw) {
        gate.observe(sample);
      }
      final result = gate.validateInterval(
        steps: 12,
        start: start,
        end: end,
        receivedAt: end,
        stationaryGps: scenario.$4,
      );
      watch.stop();
      expect(result.decision, scenario.$5);
      expect(raw.length, 1053); // Input remains unchanged.
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
      if (result.decision != MotionDecision.rejected) {
        ledger.credit(
          DistanceSource.motion,
          startUs: 0,
          endUs: 7000000,
          meters: 8.4,
          receivedAtUs: 7000000,
          supported: result.decision == MotionDecision.accepted,
        );
      }
      expect(
        ledger.distanceMeters,
        scenario.$5 == MotionDecision.rejected ? 0 : 8.4,
      );
      final accepted = gate.acceptedSteps;
      final genuine = scenario.$5 == MotionDecision.accepted;
      debugPrint(
        'SYNTHETIC ${scenario.$1}: native_steps=12 validated_steps=$accepted '
        'false_accepted_steps=${genuine ? 0 : accepted} '
        'false_credited_m=${genuine ? 0 : ledger.distanceMeters} '
        'retention=${genuine ? accepted / 12 : 'n/a'} '
        'processing_us=${watch.elapsedMicroseconds}',
      );
    });
  }
  test(
    'missing IMU trusts native counts; a later capture never revives GPS rejects',
    () {
      final gate = StepMotionGate();
      expect(
        gate
            .validateInterval(steps: 8, start: start, end: end, receivedAt: end)
            .decision,
        MotionDecision.accepted,
      );
      expect(gate.uncertainSteps, 0);
      for (final sample in observations('gait', 1.8)) {
        gate.observe(sample);
      }
      expect(
        gate
            .validateInterval(
              steps: 12,
              start: start,
              end: end,
              receivedAt: end,
              stationaryGps: true,
            )
            .decision,
        MotionDecision.rejected,
      );
      expect(
        gate
            .validateInterval(
              steps: 12,
              start: start,
              end: end,
              receivedAt: end,
            )
            .decision,
        MotionDecision.accepted,
      );
      expect(gate.acceptedSteps, 20);
      expect(gate.rejectedSteps, 12);
      expect(gate.uncertainSteps, 0);
      expect(gate.supportedCadenceSpm, closeTo(20 * 60 / 14, 1e-9));
      gate.clearObservationWindow(); // pause/resume or source switch
      expect(
        gate
            .validateInterval(
              steps: 2,
              start: end,
              end: end.add(const Duration(seconds: 1)),
              receivedAt: end.add(const Duration(seconds: 1)),
            )
            .decision,
        MotionDecision.accepted,
      );
    },
  );
  test(
    'delayed batch uses capture support, not receipt motion; missing IMU does not withhold native counts',
    () {
      final gate = StepMotionGate();
      for (final sample in observations('gait', 1.8)) {
        gate.observe(sample);
      }
      expect(
        gate
            .validateInterval(
              steps: 12,
              start: start,
              end: end,
              receivedAt: end.add(const Duration(seconds: 10)),
            )
            .decision,
        MotionDecision.accepted,
      );
      expect(
        gate
            .validateInterval(
              steps: 24,
              start: start.subtract(const Duration(seconds: 7)),
              end: end,
              receivedAt: end,
            )
            .decision,
        MotionDecision.accepted,
      );
    },
  );
  test(
    'rejected GPS and gaps cannot be bridged; max uses accepted individual speeds',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 0,
          endUs: 1000000,
          meters: 1,
          receivedAtUs: 1000000,
        ),
        isTrue,
      );
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 1000000,
          endUs: 2000000,
          meters: 100,
          receivedAtUs: 2000000,
        ),
        isFalse,
      );
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 1000000,
          endUs: 3000000,
          meters: 2,
          receivedAtUs: 3000000,
        ),
        isFalse,
      );
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 2000000,
          endUs: 3000000,
          meters: 2,
          receivedAtUs: 3000000,
        ),
        isTrue,
      );
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 3000000,
          endUs: 4000000,
          meters: 1,
          receivedAtUs: 4000000,
        ),
        isTrue,
      );
      expect(ledger.maxValidatedSpeedMs, 2);
      expect(ledger.distanceMeters, 4);
      expect(ledger.verificationFor(4000), 'partial');
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 4000000,
          endUs: 11000000,
          meters: 1,
          receivedAtUs: 11000000,
        ),
        isFalse,
      );
      expect(ledger.distanceMeters, 4);
    },
  );
  test(
    'native rejection consumes distance baseline before genuine walking',
    () {
      final authority = NativeStepDistanceAuthority();
      WorkoutStepUpdate update(int second, int steps, double meters) =>
          WorkoutStepUpdate(
            totalSessionSteps: steps,
            activeSessionSteps: steps,
            deltaSteps: 1,
            currentCadenceSpm: 120,
            avgCadenceSpm: 120,
            timestamp: start.add(Duration(seconds: second)),
            capturedAt: start.add(Duration(seconds: second)),
            isPaused: false,
            source: StepSensorSource.iosCoreMotion,
            nativeDistanceStartedAt: start.add(Duration(seconds: second - 1)),
            nativeDistanceDeltaMeters: meters,
          );
      double? accept(WorkoutStepUpdate u) => authority.accept(
        u,
        lane: 'step_fallback',
        activityType: 'walking',
        active: true,
        receivedAt: u.timestamp,
      );
      expect(accept(update(0, 0, 0)), isNull);
      // Production discards the rejected batch and resets authority.
      authority.reset();
      expect(accept(update(2, 20, 14)), isNull);
      expect(accept(update(3, 22, 1.4)), 1.4);
      authority.resume(start.add(const Duration(seconds: 5)));
      expect(accept(update(6, 30, 20)), isNull);
      expect(accept(update(7, 32, 1.4)), 1.4);
    },
  );
  test(
    'finalization persists accepted metrics and downgrades one rejected spike to partial',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      ledger.credit(
        DistanceSource.gps,
        startUs: 0,
        endUs: 1000000,
        meters: 1,
        receivedAtUs: 1000000,
      );
      ledger.rejectThrough(2000000);
      final result = const WorkoutSessionFinalizer().finalize(
        state: WorkoutSessionState(
          status: RecordingState.stopping,
          startedAt: start,
          trackingMode: 'outdoor',
          sessionId: '11111111-1111-4111-8111-111111111111',
          activityType: 'walking',
          durationSeconds: 2,
          distanceMeters: 1,
          gpsDistanceMeters: 1,
          stepCount: 15,
        ),
        userId: 'synthetic-owner',
        finishedAt: start.add(const Duration(seconds: 2)),
        caloriesBurned: 0,
        fallbackStrideLengthMeters: 0.7,
        trackingEngine: const WorkoutTrackingEngine(),
        rawGpsPositions: [],
        filteredRouteSegments: [],
        enableTrajectoryPreprocessing: false,
        enableTrajectoryReconstruction: false,
        distanceLedger: ledger,
        motionValidation: {
          'accepted_steps': 2,
          'uncertain_steps': 3,
          'rejected_steps': 10,
          'supported_cadence_spm': 120.0,
        },
      );
      expect(result.session.steps, 2);
      expect(result.session.distanceKm, 0.001);
      expect(result.gpsAnalysis.validityFlag, WorkoutValidityFlag.partial);
      final audit = jsonDecode(result.session.routeMatchMetricsJson) as Map;
      expect(audit['measurement_verification'], 'partial');
      expect(audit['max_validated_speed_kmh'], 3.6);
      expect(audit['motion_validation']['uncertain_steps'], 3);
      expect(audit['adaptive_tracking']['steps'], 2);
    },
  );
  test('rejection watermarks apply only to the distance owner', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
    ledger.rejectThrough(1000000, offered: DistanceSource.gps);
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 0,
        endUs: 2000000,
        meters: 2,
        receivedAtUs: 2000000,
      ),
      isTrue,
    );
    ledger.updateSources(
      atUs: 2000000,
      gpsAvailable: true,
      motionAvailable: false,
    );
    ledger.rejectThrough(3000000, offered: DistanceSource.motion);
    expect(
      ledger.credit(
        DistanceSource.gps,
        startUs: 2000000,
        endUs: 4000000,
        meters: 2,
        receivedAtUs: 4000000,
      ),
      isTrue,
    );
    expect(ledger.distanceMeters, 4);
    expect(ledger.rejectedIntervals, 0);
  });
  test(
    'later GPS never duplicates accepted native steps or revives rejected steps',
    () {
      final gate = StepMotionGate();
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      final capture = start.add(const Duration(seconds: 2));
      gate.validateInterval(
        steps: 3,
        start: start,
        end: capture,
        receivedAt: capture,
      );
      gate.validateInterval(
        steps: 2,
        start: start,
        end: capture,
        receivedAt: capture,
        stationaryGps: true,
      );
      bool supports(DateTime a, DateTime b) => ledger.supportsGpsMovement(
        a.difference(start).inMicroseconds,
        b.difference(start).inMicroseconds,
      );
      ledger.credit(
        DistanceSource.gps,
        startUs: 0,
        endUs: 1000000,
        meters: 1,
        receivedAtUs: 1000000,
      );
      gate.reconcileGpsSupport(supports);
      expect(gate.acceptedSteps, 3);
      ledger.credit(
        DistanceSource.gps,
        startUs: 1000000,
        endUs: 2000000,
        meters: 1,
        receivedAtUs: 2000000,
      );
      gate.reconcileGpsSupport(supports);
      expect(gate.acceptedSteps, 3);
      expect(gate.uncertainSteps, 0);
      expect(gate.rejectedSteps, 2);
      gate.reconcileGpsSupport(supports);
      expect(gate.acceptedSteps, 3);
    },
  );
  test(
    'non-multiple delayed capture windows do not require pre-batch history',
    () {
      final gate = StepMotionGate();
      for (final sample in observations('gait', 1.8)) {
        gate.observe(sample);
      }
      final later = start.add(const Duration(seconds: 10));
      for (final sample in observations('gait', 1.8)) {
        gate.observe((
          kind: sample.kind,
          magnitude: sample.magnitude,
          timestamp: sample.timestamp.add(const Duration(seconds: 7)),
        ));
      }
      expect(
        gate
            .validateInterval(
              steps: 18,
              start: start,
              end: later,
              receivedAt: later.add(const Duration(seconds: 5)),
            )
            .decision,
        MotionDecision.accepted,
      );
    },
  );
  test(
    'identical rhythmic shaking and treadmill inputs remain indistinguishable without GPS',
    () {
      final raw = observations('gait', 1.8);
      final treadmill = StepMotionGate(), matchedShake = StepMotionGate();
      for (final sample in raw) {
        treadmill.observe(sample);
        matchedShake.observe(sample);
      }
      final a = treadmill.validateInterval(
        steps: 12,
        start: start,
        end: end,
        receivedAt: end,
      );
      final b = matchedShake.validateInterval(
        steps: 12,
        start: start,
        end: end,
        receivedAt: end,
      );
      expect(a.decision, b.decision);
      // This gate checks measurement consistency, not physical authenticity.
      expect(matchedShake.acceptedSteps, 12);
      debugPrint(
        'SYNTHETIC LIMITATION matched no-GPS rhythmic shake: false accepted steps=12; '
        'a waveform identical to treadmill motion cannot be separated by these observations',
      );
    },
  );
  test(
    'continuous raw GPS can support a longer retained interval without bridging a raw gap',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'walking');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 0,
          endUs: 6000000,
          meters: 6,
          receivedAtUs: 6000000,
          continuousCapture: true,
        ),
        isTrue,
      );
      expect(
        ledger.credit(
          DistanceSource.gps,
          startUs: 6000000,
          endUs: 12000000,
          meters: 6,
          receivedAtUs: 12000000,
        ),
        isFalse,
      );
      expect(ledger.distanceMeters, 6);
    },
  );
  test('unsupported plausible native speed does not validate locomotion', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'walking');
    ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
    expect(
      ledger.credit(
        DistanceSource.motion,
        startUs: 0,
        endUs: 1000000,
        meters: 1,
        receivedAtUs: 1000000,
        supported: false,
      ),
      isTrue,
    );
    expect(ledger.maxValidatedSpeedMs, isNull);
    expect(ledger.verificationFor(1000), 'unverified');
  });
}
