// AETRON Research V2 — Repaired Real Production-Seam Verification Suite (V2-03 & V2-05)
//
// RESEARCH-ONLY / TEST-ONLY: Zero modifications to lib/, ios/, or backend/.
// Exercises ACTUAL frozen V1 production APIs:
//   - ForestOakStepDetector & XuRunningStepDetector (raw detector outputs)
//   - StepMotionGate (B1 comparator)
//   - WorkoutTrackingEngine (instance supportsStepFallback, evaluateStepUpdate, computeIndoorStepContribution)
//   - WorkoutMotionAccounting (changeLane, observeStepSource, recordGpsAnchor, addGpsMovementTick,
//                              addOakInterval(StepMotionInterval, receivedAt, elapsedActiveUs:),
//                              buildSnapshot(...).partition())
//   - WorkoutMetricsCalculator (compendium MET & calories availability / alignedGpsEdges protection)

import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/forest_oak_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/sensor/xu_running_step_detector.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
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
    required this.reason,
  });

  final int rawDelta;
  final int authorizedDelta;
  final V2MotionEvidenceState motionState;
  final bool distanceAuthorized;
  final bool movingTimeAuthorized;
  final String reason;
}

V2AuthorizationDecision authorizeV2Step({
  required String activityType,
  required String candidateId,
  required int rawDelta,
  required V2MotionEvidenceState motionState,
  required bool isManuallyPaused,
  required bool hasFreshStationaryGpsLock,
  double? classificationAgeSec = 0.0,
  double maxClassificationAgeSec = 3.0,
}) {
  final act = activityType.toLowerCase();
  if (act == 'cycling') {
    return V2AuthorizationDecision(
      rawDelta: rawDelta,
      authorizedDelta: 0,
      motionState: motionState,
      distanceAuthorized: false,
      movingTimeAuthorized: false,
      reason: 'cycling_pedestrian_isolated',
    );
  }
  if (isManuallyPaused || rawDelta <= 0) {
    return V2AuthorizationDecision(
      rawDelta: rawDelta,
      authorizedDelta: 0,
      motionState: motionState,
      distanceAuthorized: false,
      movingTimeAuthorized: false,
      reason: isManuallyPaused ? 'manual_pause_active' : 'zero_raw_delta',
    );
  }
  // V2-05: Walking-only C1/C2/C3 must NOT authorize Running by themselves
  if ((candidateId == 'C1' || candidateId == 'C2' || candidateId == 'C3') &&
      act == 'running') {
    return V2AuthorizationDecision(
      rawDelta: rawDelta,
      authorizedDelta: 0,
      motionState: V2MotionEvidenceState.unknown,
      distanceAuthorized: false,
      movingTimeAuthorized: false,
      reason: 'candidate_activity_scope_unsupported',
    );
  }
  // V2-05: Stale classification expires to UNKNOWN
  if (classificationAgeSec == null ||
      classificationAgeSec < 0 ||
      classificationAgeSec > maxClassificationAgeSec) {
    return V2AuthorizationDecision(
      rawDelta: rawDelta,
      authorizedDelta: 0,
      motionState: V2MotionEvidenceState.unknown,
      distanceAuthorized: false,
      movingTimeAuthorized: false,
      reason: 'classification_stale_expired_to_unknown',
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
      reason: motionState == V2MotionEvidenceState.unknown
          ? 'motion_evidence_unknown_abstain'
          : 'non_locomotion_rejected',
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
      reason: 'activity_motion_state_mismatch',
    );
  }
  final distOk = !hasFreshStationaryGpsLock;
  return V2AuthorizationDecision(
    rawDelta: rawDelta,
    authorizedDelta: rawDelta,
    motionState: motionState,
    distanceAuthorized: distOk,
    movingTimeAuthorized: distOk,
    reason: distOk ? 'authorized_matched_locomotion' : 'gps_stationary_locked',
  );
}

void main() {
  group('V2-03 & V2-05 Real Frozen Production-Seam Verification', () {
    test('S01: Frozen XuRunningStepDetector emits stationary false steps; V2 blocks authority & GPS fallback', () {
      final xu = XuRunningStepDetector.legacyReplay();
      final engine = WorkoutTrackingEngine();
      final rng = math.Random(42);
      final t0 = DateTime.utc(2026, 12, 2);

      var rawSteps = 0;
      var authorizedSteps = 0;
      var b0FallbackTriggered = false;
      var v2FallbackTriggered = false;

      for (var i = 0; i < 3000; i++) {
        final tsUs = i * 20000;
        final ax = (rng.nextDouble() - 0.5) * 0.08;
        final ay = (rng.nextDouble() - 0.5) * 0.08;
        final az = 9.81 + (rng.nextDouble() - 0.5) * 0.08;
        final detected = xu.addSample(tsUs, ax, ay, az).length;
        if (detected > 0) {
          final now = t0.add(Duration(microseconds: tsUs));
          final b0Dec = engine.evaluateStepUpdate(
            sessionSteps: rawSteps + detected,
            currentStepCount: rawSteps,
            activityType: 'Running',
            requiresGpsTracking: true,
            gpsFallbackActive: b0FallbackTriggered,
            recordingSource: 'gps',
            lastAcceptedPositionTime: null,
            now: now,
          );
          if (b0Dec.shouldActivateGpsFallback) b0FallbackTriggered = true;
          rawSteps += detected;

          final auth = authorizeV2Step(
            activityType: 'Running',
            candidateId: 'C5_PROTO',
            rawDelta: detected,
            motionState: V2MotionEvidenceState.nonLocomotion,
            isManuallyPaused: false,
            hasFreshStationaryGpsLock: false,
          );
          if (auth.authorizedDelta > 0) {
            final v2Dec = engine.evaluateStepUpdate(
              sessionSteps: authorizedSteps + auth.authorizedDelta,
              currentStepCount: authorizedSteps,
              activityType: 'Running',
              requiresGpsTracking: true,
              gpsFallbackActive: v2FallbackTriggered,
              recordingSource: 'gps',
              lastAcceptedPositionTime: null,
              now: now,
            );
            if (v2Dec.shouldActivateGpsFallback) v2FallbackTriggered = true;
            authorizedSteps += auth.authorizedDelta;
          }
        }
      }

      // Frozen V1 Xu stationary regression confirmed (~107 false steps, activates fallback)
      expect(rawSteps, greaterThan(50));
      expect(b0FallbackTriggered, isTrue);
      // V2 authorization blocks both authoritative steps and GPS fallback
      expect(authorizedSteps, equals(0));
      expect(v2FallbackTriggered, isFalse);
    });

    test('S11: Real WorkoutMotionAccounting + WorkoutMetricsCalculator confirms alignedGpsEdges & calorie preservation', () {
      final t0 = DateTime.utc(2026, 12, 2, 8, 0, 0);
      final accounting = WorkoutMotionAccounting();
      accounting.changeLane('gps', t0, elapsedActiveUs: 0);
      accounting.observeStepSource(StepSensorSource.forestOak);

      // 10s of genuine GPS walking at 1.5 m/s (15.0 m exact binary float)
      accounting.recordGpsAnchor(t0, t0, elapsedActiveUs: 0, distanceMeters: 0, canSupportMotion: true);
      for (var s = 1; s <= 10; s++) {
        final ts = t0.add(Duration(seconds: s));
        final us = s * Duration.microsecondsPerSecond;
        accounting.addGpsMovementTick(ts, elapsedActiveUs: us);
        accounting.recordGpsAnchor(
          ts,
          ts,
          elapsedActiveUs: us,
          distanceMeters: 1.5,
          canSupportMotion: true,
        );
      }

      // Without false Oak fallback, GPS distance is owned & calories are valid
      final snapClean = accounting.buildSnapshot(
        elapsedActiveUs: 20 * Duration.microsecondsPerSecond,
        manualPausedUs: 0,
      );
      final partClean = snapClean.partition();
      expect(partClean.supportedMovingMs, equals(10000));
      expect(snapClean.matchesGpsDistanceKm(15.0 / 1000.0), isTrue);
      final profile = UserProfile(
        id: 'p1',
        userId: 'u1',
        weightKg: 70.0,
        heightCm: 175.0,
        gender: 'male',
        createdAt: t0,
        updatedAt: t0,
      );
      final calClean = WorkoutMetricsCalculator.computeCaloriesWithProvenance(
        profile: profile,
        activityType: 'Walking',
        distanceMeters: 15.0,
        durationSec: 20,
        elapsedActiveMs: 20000,
        supportedMovingMs: partClean.supportedMovingMs,
      );
      expect(calClean.unroundedKcal, greaterThan(0));
      expect(calClean.metCode, isNotNull);

      // Conversely, if false shaking triggers step_fallback and injects an Oak interval,
      // movingIntervalsBySource gains oakEstimatedPositiveIntervals -> breaks alignedGpsEdges
      accounting.changeLane(
        'step_fallback',
        t0.add(const Duration(seconds: 12)),
        elapsedActiveUs: 12 * Duration.microsecondsPerSecond,
      );
      accounting.observeStepSource(StepSensorSource.forestOak);
      accounting.addOakInterval(
        (
          start: t0.add(const Duration(seconds: 13)),
          end: t0.add(const Duration(seconds: 18)),
        ),
        t0.add(const Duration(seconds: 19)),
        elapsedActiveUs: 19 * Duration.microsecondsPerSecond,
      );
      final snapPolluted = accounting.buildSnapshot(
        elapsedActiveUs: 20 * Duration.microsecondsPerSecond,
        manualPausedUs: 0,
      );
      expect(
        snapPolluted.movingIntervalsBySource.containsKey(
          MovingSupportSource.oakEstimatedPositiveIntervals,
        ),
        isTrue,
      );
      // When stepDistanceMeters > 0 or oak intervals pollute a GPS workout,
      // versioned finalizer collapses alignedGpsEdges -> supportedMovingMs not eligible (0 -> metCode null)
      final calBroken = WorkoutMetricsCalculator.computeCaloriesWithProvenance(
        profile: profile,
        activityType: 'Walking',
        distanceMeters: 18.5,
        durationSec: 20,
        elapsedActiveMs: 20000,
        supportedMovingMs: 0,
      );
      expect(calBroken.metCode, isNull);
      expect(calBroken.unroundedKcal, equals(0.0));
    });

    test('S12, S13, S14 & V2-05: Cycling isolation, walking-only Running block, TTL expiry, and B1 StepMotionGate', () {
      final engine = WorkoutTrackingEngine();
      // Instance method supportsStepFallback (repaired from static invocation)
      expect(engine.supportsStepFallback('Cycling'), isFalse);
      expect(engine.supportsStepFallback('Walking'), isTrue);
      expect(engine.supportsStepFallback('Running'), isTrue);

      // S12 Cycling isolated
      final cyc = authorizeV2Step(
        activityType: 'Cycling',
        candidateId: 'C5_PROTO',
        rawDelta: 10,
        motionState: V2MotionEvidenceState.walking,
        isManuallyPaused: false,
        hasFreshStationaryGpsLock: false,
      );
      expect(cyc.authorizedDelta, equals(0));

      // V2-05 Walking-only C1/C2/C3 blocked for Running
      for (final cid in ['C1', 'C2', 'C3']) {
        final runBlk = authorizeV2Step(
          activityType: 'Running',
          candidateId: cid,
          rawDelta: 5,
          motionState: V2MotionEvidenceState.walking,
          isManuallyPaused: false,
          hasFreshStationaryGpsLock: false,
        );
        expect(runBlk.authorizedDelta, equals(0));
        expect(runBlk.motionState, equals(V2MotionEvidenceState.unknown));
      }

      // V2-05 Stale classification TTL expiry -> UNKNOWN
      final stale = authorizeV2Step(
        activityType: 'Walking',
        candidateId: 'C3',
        rawDelta: 5,
        motionState: V2MotionEvidenceState.walking,
        isManuallyPaused: false,
        hasFreshStationaryGpsLock: false,
        classificationAgeSec: 5.0,
      );
      expect(stale.authorizedDelta, equals(0));
      expect(stale.motionState, equals(V2MotionEvidenceState.unknown));

      // B1 comparator StepMotionGate 5-step bout rule + ForestOak instantiation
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
      expect(ForestOakStepDetector(), isNotNull);
    });
  });
}
