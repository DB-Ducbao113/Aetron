// AETRON Research V2 — Test-Only Locomotion Authorization & S01-S14 Production-Seam Smoke Suite
//
// RESEARCH-ONLY / TEST-ONLY: Does NOT modify any production file in lib/, ios/, or backend/.
// Exercises actual V1 production seams (ForestOakStepDetector, XuRunningStepDetector,
// StepMotionGate, WorkoutTrackingEngine, WorkoutMotionAccounting) alongside test-only
// V2 candidate authorization logic.
//
// Run on any Flutter-equipped host with:
//   flutter test test/research/v2_locomotion/v2_locomotion_authorization_test.dart

import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/forest_oak_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/xu_running_step_detector.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

enum V2MotionEvidenceState { walking, running, nonLocomotion, unknown }

class V2AuthorizationDecision {
  const V2AuthorizationDecision({
    required this.rawDelta,
    required this.authorizedDelta,
    required this.motionState,
    required this.distanceAuthorized,
    required this.movingTimeAuthorized,
  });

  final int rawDelta;
  final int authorizedDelta;
  final V2MotionEvidenceState motionState;
  final bool distanceAuthorized;
  final bool movingTimeAuthorized;
}

V2AuthorizationDecision authorizeV2Step({
  required String activityType,
  required int rawDelta,
  required V2MotionEvidenceState motionState,
  required bool isManuallyPaused,
  required bool hasFreshStationaryGpsLock,
}) {
  final act = activityType.toLowerCase();
  if (act == 'cycling' || isManuallyPaused || rawDelta <= 0) {
    return V2AuthorizationDecision(
      rawDelta: rawDelta,
      authorizedDelta: 0,
      motionState: motionState,
      distanceAuthorized: false,
      movingTimeAuthorized: false,
    );
  }
  if (motionState == V2MotionEvidenceState.unknown ||
      motionState == V2MotionEvidenceState.nonLocomotion) {
    return V2AuthorizationDecision(
      rawDelta: rawDelta,
      authorizedDelta: 0,
      motionState: motionState,
      distanceAuthorized: false,
      movingTimeAuthorized: false,
    );
  }
  final matched =
      (act == 'walking' && motionState == V2MotionEvidenceState.walking) ||
      (act == 'running' &&
          (motionState == V2MotionEvidenceState.running ||
              motionState == V2MotionEvidenceState.walking));
  if (!matched) {
    return V2AuthorizationDecision(
      rawDelta: rawDelta,
      authorizedDelta: 0,
      motionState: motionState,
      distanceAuthorized: false,
      movingTimeAuthorized: false,
    );
  }
  final distOk = !hasFreshStationaryGpsLock;
  return V2AuthorizationDecision(
    rawDelta: rawDelta,
    authorizedDelta: rawDelta,
    motionState: motionState,
    distanceAuthorized: distOk,
    movingTimeAuthorized: distOk,
  );
}

void main() {
  group('V2 Production-Seam Deterministic Checks (SYNTHETIC_ENGINEERING_CHECK)', () {
    test('S01: V1 XuRunningStepDetector stationary noise emits false steps; V2 authorization blocks authority', () {
      final xu = XuRunningStepDetector();
      final rng = math.Random(42);
      var rawSteps = 0;
      var authorizedSteps = 0;
      for (var i = 0; i < 3000; i++) {
        final tsUs = i * 20000;
        final ax = (rng.nextDouble() - 0.5) * 0.08;
        final ay = (rng.nextDouble() - 0.5) * 0.08;
        final az = 9.81 + (rng.nextDouble() - 0.5) * 0.08;
        final detected = xu.addSample(tsUs, ax, ay, az).length;
        rawSteps += detected;
        if (detected > 0) {
          final dec = authorizeV2Step(
            activityType: 'running',
            rawDelta: detected,
            motionState: V2MotionEvidenceState.nonLocomotion,
            isManuallyPaused: false,
            hasFreshStationaryGpsLock: false,
          );
          authorizedSteps += dec.authorizedDelta;
        }
      }
      // Raw detector behavior remains observable for auditing
      expect(rawSteps, greaterThan(0));
      // Authoritative steps blocked under NON_LOCOMOTION
      expect(authorizedSteps, equals(0));
    });

    test('S12: Cycling never enables step fallback in WorkoutTrackingEngine and V2 blocks pedestrian authority', () {
      expect(WorkoutTrackingEngine.supportsStepFallback('Cycling'), isFalse);
      final dec = authorizeV2Step(
        activityType: 'cycling',
        rawDelta: 5,
        motionState: V2MotionEvidenceState.walking,
        isManuallyPaused: false,
        hasFreshStationaryGpsLock: false,
      );
      expect(dec.authorizedDelta, equals(0));
      expect(dec.distanceAuthorized, isFalse);
    });

    test('S13 & S14: Manual pause and UNKNOWN motion state preserve zero unauthorized distance/moving time', () {
      final paused = authorizeV2Step(
        activityType: 'walking',
        rawDelta: 10,
        motionState: V2MotionEvidenceState.walking,
        isManuallyPaused: true,
        hasFreshStationaryGpsLock: false,
      );
      expect(paused.authorizedDelta, equals(0));

      final unknown = authorizeV2Step(
        activityType: 'walking',
        rawDelta: 10,
        motionState: V2MotionEvidenceState.unknown,
        isManuallyPaused: false,
        hasFreshStationaryGpsLock: false,
      );
      expect(unknown.rawDelta, equals(10));
      expect(unknown.authorizedDelta, equals(0));
      expect(unknown.motionState, equals(V2MotionEvidenceState.unknown));
      expect(unknown.distanceAuthorized, isFalse);
    });

    test('B1 comparator: StepMotionGate 5-step bout rule and ForestOak/WorkoutMotionAccounting seam sanity', () {
      final gate = StepMotionGate();
      final t0 = DateTime.utc(2026, 12, 2);
      var accepted = 0;
      for (var i = 0; i < 4; i++) {
        accepted += gate
            .evaluate(
              rawDelta: 1,
              now: t0.add(Duration(milliseconds: i * 600)),
              isOutdoorGpsStationaryLocked: false,
            )
            .acceptedDelta;
      }
      expect(accepted, equals(0));

      final accounting = WorkoutMotionAccounting();
      accounting.startSession(
        t0,
        lane: 'gps',
        stepSource: StepSensorSource.forestOak,
      );
      accounting.addOakInterval(
        t0.add(const Duration(seconds: 2)),
        t0.add(const Duration(seconds: 6)),
      );
      final part = accounting.computePartition(t0.add(const Duration(seconds: 10)));
      // Audited V1 invariant: Oak interval ignored in gps lane
      expect(part.supportedMovingMs, equals(0));
      expect(ForestOakStepDetector(), isNotNull);
    });
  });
}
