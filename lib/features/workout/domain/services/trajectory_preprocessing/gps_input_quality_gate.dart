import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import 'kinematic_limits.dart';
import 'mobile_gvio_quality_gate.dart';
import 'trajectory_outlier_detector.dart';
import 'trajectory_sample.dart';

/// Optional robust weighting with the production trajectory detector as fallback.
/// Preserves raw observations; never synthesizes position measurements.
class GpsInputQualityGate {
  final KinematicLimits limits;
  final bool enableQualityGate;
  final bool enableShadowMode;
  final MobileGvioQualityGate _mGvioGate;
  final TrajectoryOutlierDetector _outlierDetector;

  GpsInputQualityGate({
    required this.limits,
    bool? enableQualityGate,
    bool? enableShadowMode,
  }) : enableQualityGate = enableQualityGate ?? kEnableGpsQualityGate,
       enableShadowMode = enableShadowMode ?? kEnableGpsQualityGateShadowMode,
       _mGvioGate = MobileGvioQualityGate(limits: limits),
       _outlierDetector = TrajectoryOutlierDetector(limits: limits);

  factory GpsInputQualityGate.forActivity(
    String activityType, {
    bool? enableQualityGate,
    bool? enableShadowMode,
  }) {
    final limits = KinematicLimits.forActivity(activityType);
    return GpsInputQualityGate(
      limits: limits,
      enableQualityGate: enableQualityGate,
      enableShadowMode: enableShadowMode,
    );
  }

  /// Evaluates an incoming streaming GPS sample.
  GpsQualityGateDecision evaluateSample({
    required TrajectoryRawSample candidate,
    required TrajectoryRawSample? previousRawSample,
    required ProcessedTrajectoryPoint? previousAcceptedPoint,
    required ProcessedTrajectoryPoint? twoPointsAgoAccepted,
    required LatLng? kinematicPredictedPoint,
    required double? previousSpeedMs,
    required double? rawTimeSincePreviousSampleSec,
  }) {
    // Optional Mobile-GVIO robust weighting.
    // Only invoke when the quality gate or shadow comparison is active.
    final GpsQualityGateDecision? gateDecision =
        (enableQualityGate || enableShadowMode)
        ? _mGvioGate.evaluatePoint(
            candidate: candidate,
            previousSample: previousRawSample,
            kinematicPredictedPoint: kinematicPredictedPoint,
            previousSpeedMs: previousSpeedMs,
          )
        : null;

    // Preserve the production detector for fallback and shadow comparison.
    final outlierResult = _outlierDetector.evaluateStreamingPoint(
      candidate: candidate,
      previousAcceptedPoint: previousAcceptedPoint,
      twoPointsAgoAccepted: twoPointsAgoAccepted,
      rawTimeSincePreviousSampleSec: rawTimeSincePreviousSampleSec,
    );

    // Report disagreements only.
    if (enableShadowMode && gateDecision != null) {
      final outlierStatus = outlierResult.isAccepted
          ? (outlierResult.isGapRecovery
                ? GpsQualityStatus.segmentBreak
                : GpsQualityStatus.accept)
          : GpsQualityStatus.reject;

      if (outlierStatus != gateDecision.status) {
        if (kDebugMode) {
          debugPrint(
            '[GPS-GATE-SHADOW] Fix #${candidate.index}: '
            'Outlier=${outlierStatus.name} vs Gate=${gateDecision.status.name} '
            '(CovScale: ${gateDecision.covarianceScale.toStringAsFixed(2)}, '
            'AccSpike: ${gateDecision.impliedAccelerationMs2.toStringAsFixed(2)} m/s2)',
          );
        }
      }
    }

    // Disabled gate preserves the production detector result.
    if (!enableQualityGate) {
      if (!outlierResult.isAccepted) {
        return GpsQualityGateDecision(
          rawSample: candidate,
          status: GpsQualityStatus.reject,
          covarianceScale: double.infinity,
          qualityFlags: outlierResult.qualityFlags,
          impliedSpeedMs: outlierResult.impliedSpeedMs,
          impliedAccelerationMs2: outlierResult.impliedAccelerationMs2,
          innovationMeters: 0.0,
          segmentDistanceMeters: outlierResult.segmentDistanceMeters,
          timeDeltaSec: outlierResult.timeDeltaSec,
          forwardBearingDeg: outlierResult.forwardBearingDeg,
          isGapRecovery: false,
        );
      }

      if (outlierResult.isGapRecovery) {
        return GpsQualityGateDecision(
          rawSample: candidate,
          status: GpsQualityStatus.segmentBreak,
          covarianceScale: 1.0,
          qualityFlags: outlierResult.qualityFlags,
          impliedSpeedMs: outlierResult.impliedSpeedMs,
          impliedAccelerationMs2: outlierResult.impliedAccelerationMs2,
          innovationMeters: 0.0,
          segmentDistanceMeters: outlierResult.segmentDistanceMeters,
          timeDeltaSec: outlierResult.timeDeltaSec,
          forwardBearingDeg: outlierResult.forwardBearingDeg,
          isGapRecovery: true,
        );
      }

      return GpsQualityGateDecision(
        rawSample: candidate,
        status: GpsQualityStatus.accept,
        covarianceScale: 1.0,
        qualityFlags: outlierResult.qualityFlags,
        impliedSpeedMs: outlierResult.impliedSpeedMs,
        impliedAccelerationMs2: outlierResult.impliedAccelerationMs2,
        innovationMeters: 0.0,
        segmentDistanceMeters: outlierResult.segmentDistanceMeters,
        timeDeltaSec: outlierResult.timeDeltaSec,
        forwardBearingDeg: outlierResult.forwardBearingDeg,
        isGapRecovery: false,
      );
    }

    // 5. Enhanced Gate Active
    return gateDecision!;
  }
}
