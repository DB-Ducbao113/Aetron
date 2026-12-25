import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_preprocessor_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test(
    'resume and source recovery cannot bypass a trajectory admission kinematic rejection',
    () {
      final preprocessor = TrajectoryPreprocessor.forActivity(
        'Walking',
      ).createStreamingSession(enableQualityGate: false);
      final origin = DateTime.utc(2026, 12, 7);
      TrajectoryRawSample sample(int second, double latitude) =>
          TrajectoryRawSample(
            index: second,
            timestamp: origin.add(Duration(seconds: second)),
            point: LatLng(latitude, 106),
            accuracyMeters: 3,
            sensorSpeedMs: 1.4,
          );
      preprocessor.processSample(sample(0, 10));
      final spike = preprocessor.processSample(sample(1, 10.0005));
      expect(spike.isAccepted, isFalse);
      final decision = const WorkoutTrackingEngine()
          .resolveTrajectoryPreprocessingDecision(
            legacyDecision: TrackingGpsDecision(
              type: TrackingGpsDecisionType.resetAnchor,
              livePoint: spike.point,
              previewPoint: spike.point,
              outcome: GpsPointOutcome.accepted,
            ),
            processedSample: spike,
            livePoint: spike.point,
            pendingGapDurationSec: 0,
          );
      expect(decision.type, TrackingGpsDecisionType.skip);
      expect(decision.reason, GpsRejectReason.gpsSpeedHardSpike);

      final recovery = preprocessor.processSample(sample(10, 10.0005));
      expect(recovery.isAccepted, isTrue);
      expect(recovery.isGapRecovery, isTrue);
      final anchor = const WorkoutTrackingEngine()
          .resolveTrajectoryPreprocessingDecision(
            legacyDecision: TrackingGpsDecision(
              type: TrackingGpsDecisionType.resetAnchor,
              livePoint: recovery.point,
              previewPoint: recovery.point,
              outcome: GpsPointOutcome.accepted,
            ),
            processedSample: recovery,
            livePoint: recovery.point,
            pendingGapDurationSec: 9,
          );
      expect(anchor.type, TrackingGpsDecisionType.resetAnchor);
      expect(anchor.shouldAddDistance, isFalse);
    },
  );
}
