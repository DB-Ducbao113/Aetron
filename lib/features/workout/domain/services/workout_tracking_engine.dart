import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:geolocator/geolocator.dart';
import 'trajectory_preprocessing/trajectory_sample.dart';
import 'package:latlong2/latlong.dart';

enum TrackingGpsDecisionType { skip, seedRoute, resetAnchor, acceptRoute }

class TrackingGpsDecision {
  final TrackingGpsDecisionType type;
  final LatLng livePoint;
  final LatLng? previewPoint;
  final String? skipReason;
  final double segmentMeters;
  final double rawSegmentMeters;
  final double routeSegmentMeters;
  final double candidateSpeedKmh;
  final bool shouldAddDistance;
  final bool shouldBreakRouteForDisplay;
  final double gpsGapDurationSec;
  final GpsPointOutcome outcome;
  final GpsRejectReason reason;
  final double covarianceScale;

  const TrackingGpsDecision({
    required this.type,
    required this.livePoint,
    required this.previewPoint,
    this.skipReason,
    this.segmentMeters = 0,
    this.rawSegmentMeters = 0,
    this.routeSegmentMeters = 0,
    this.candidateSpeedKmh = 0,
    this.shouldAddDistance = true,
    this.shouldBreakRouteForDisplay = false,
    this.gpsGapDurationSec = 0,
    this.outcome = GpsPointOutcome.accepted,
    this.reason = GpsRejectReason.none,
    this.covarianceScale = 1.0,
  });

  TrackingGpsDecision copyWith({
    TrackingGpsDecisionType? type,
    LatLng? livePoint,
    LatLng? previewPoint,
    String? skipReason,
    double? segmentMeters,
    double? rawSegmentMeters,
    double? routeSegmentMeters,
    double? candidateSpeedKmh,
    bool? shouldAddDistance,
    bool? shouldBreakRouteForDisplay,
    double? gpsGapDurationSec,
    GpsPointOutcome? outcome,
    GpsRejectReason? reason,
    double? covarianceScale,
  }) {
    return TrackingGpsDecision(
      type: type ?? this.type,
      livePoint: livePoint ?? this.livePoint,
      previewPoint: previewPoint ?? this.previewPoint,
      skipReason: skipReason ?? this.skipReason,
      segmentMeters: segmentMeters ?? this.segmentMeters,
      rawSegmentMeters: rawSegmentMeters ?? this.rawSegmentMeters,
      routeSegmentMeters: routeSegmentMeters ?? this.routeSegmentMeters,
      candidateSpeedKmh: candidateSpeedKmh ?? this.candidateSpeedKmh,
      shouldAddDistance: shouldAddDistance ?? this.shouldAddDistance,
      shouldBreakRouteForDisplay:
          shouldBreakRouteForDisplay ?? this.shouldBreakRouteForDisplay,
      gpsGapDurationSec: gpsGapDurationSec ?? this.gpsGapDurationSec,
      outcome: outcome ?? this.outcome,
      reason: reason ?? this.reason,
      covarianceScale: covarianceScale ?? this.covarianceScale,
    );
  }
}

class StepTrackingDecision {
  final int delta;
  final bool shouldActivateGpsFallback;

  const StepTrackingDecision({
    required this.delta,
    required this.shouldActivateGpsFallback,
  });
}

class IndoorStepContribution {
  final double addedDistanceMeters;
  final double? instantSpeedKmh;

  const IndoorStepContribution({
    required this.addedDistanceMeters,
    required this.instantSpeedKmh,
  });
}

class ActivityConsistencyAssessment {
  final bool shouldInvalidateResult;
  final String? reason;
  final double minExpectedAvgSpeedKmh;
  final double maxExpectedAvgSpeedKmh;

  const ActivityConsistencyAssessment({
    required this.shouldInvalidateResult,
    required this.reason,
    required this.minExpectedAvgSpeedKmh,
    required this.maxExpectedAvgSpeedKmh,
  });
}

class SegmentThreshold {
  final double minPaceSecPerKm;
  final double maxPaceSecPerKm;

  const SegmentThreshold({
    required this.minPaceSecPerKm,
    required this.maxPaceSecPerKm,
  });
}

class GpsWorkoutAnalysisInput {
  final List<Position> rawPositions;
  final String activityType;
  final int totalDurationSec;
  final double fallbackDistanceMeters;

  const GpsWorkoutAnalysisInput({
    required this.rawPositions,
    required this.activityType,
    required this.totalDurationSec,
    required this.fallbackDistanceMeters,
  });
}

class WorkoutTrackingEngine {
  const WorkoutTrackingEngine();

  /// Historical main baseline uses a 5s accepted-fix gap policy.
  /// NOTE: stationary fixes rejected by validation may appear as a GPS gap;
  /// baseline parity does not itself fix that distinction.
  static const double kStaleSignalGapThresholdSec = 5.0;

  bool hasStationaryDistanceEvidence({
    required Position position,
    required bool isStationaryByGps,
  }) {
    // Geolocator can surface missing speed metadata as zeros. Require a
    // reported speed uncertainty and the existing spatial stationary check.
    return isStationaryByGps &&
        position.accuracy.isFinite &&
        position.accuracy > 0 &&
        position.speed == 0 &&
        position.speedAccuracy.isFinite &&
        position.speedAccuracy > 0;
  }

  bool hasFreshStationaryDistanceEvidence({
    required DateTime? stationaryFixAt,
    required DateTime now,
  }) {
    if (stationaryFixAt == null) return false;
    final age = now.difference(stationaryFixAt);
    return !age.isNegative &&
        age.inMilliseconds < kStaleSignalGapThresholdSec * 1000;
  }

  /// Suppress drift-sized chords without declaring a stationary time interval.
  /// Apply the Pedrelli et al. supplement A.3 geometric speed threshold only
  /// to sparse admitted anchors, when the ordinary raw stream has no blackout.
  bool shouldSuppressUnresolvedGpsEdge({
    required Position position,
    required double rawSegmentMeters,
    required double captureDeltaSec,
    required bool isStationaryByGps,
  }) {
    if (!captureDeltaSec.isFinite ||
        captureDeltaSec <= kStaleSignalGapThresholdSec ||
        !rawSegmentMeters.isFinite ||
        rawSegmentMeters < 0 ||
        rawSegmentMeters / captureDeltaSec >= 0.3) {
      return false;
    }
    if (position.speed.isFinite && position.speed > 0) return false;
    final hasReportedZero =
        position.speed == 0 &&
        position.speedAccuracy.isFinite &&
        position.speedAccuracy > 0;
    return hasReportedZero || isStationaryByGps;
  }

  TrackingGpsDecision resolveTrajectoryPreprocessingDecision({
    required TrackingGpsDecision legacyDecision,
    required ProcessedTrajectoryPoint processedSample,
    required LatLng livePoint,
    required double pendingGapDurationSec,
  }) {
    // 1. First fix / route seeding
    if (legacyDecision.type == TrackingGpsDecisionType.seedRoute) {
      if (!processedSample.isAccepted) {
        return TrackingGpsDecision(
          type: TrackingGpsDecisionType.skip,
          livePoint: livePoint,
          previewPoint: legacyDecision.previewPoint,
          outcome: GpsPointOutcome.softRejected,
          reason: GpsRejectReason.waitingForBetterFirstFix,
          skipReason:
              'preprocessor_rejected_first_fix: ${processedSample.qualityFlags}',
        );
      }
      return legacyDecision;
    }

    // A lifecycle/source boundary cannot authorize a rejected trajectory fix.
    // Only a suitable observation can establish the next distance anchor.
    if (legacyDecision.type == TrackingGpsDecisionType.resetAnchor &&
        processedSample.isAccepted) {
      return legacyDecision.copyWith(shouldAddDistance: false);
    }

    // Respect hard/soft safety rejection before considering an outage anchor.
    if (legacyDecision.type == TrackingGpsDecisionType.skip) {
      return legacyDecision;
    }

    // 3. Outage / Signal Gap recovery
    final isOutageGap =
        (processedSample.isAccepted &&
            processedSample.isGapRecovery &&
            pendingGapDurationSec > 5.0) ||
        (processedSample.isAccepted &&
            legacyDecision.type == TrackingGpsDecisionType.acceptRoute &&
            legacyDecision.outcome == GpsPointOutcome.signalGap);
    if (isOutageGap) {
      final gapDuration = math.max(
        pendingGapDurationSec,
        processedSample.timeDeltaSec,
      );
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.acceptRoute,
        livePoint: livePoint,
        previewPoint: legacyDecision.previewPoint,
        segmentMeters: 0,
        rawSegmentMeters: legacyDecision.rawSegmentMeters,
        routeSegmentMeters: legacyDecision.routeSegmentMeters,
        candidateSpeedKmh: 0,
        shouldAddDistance: false,
        shouldBreakRouteForDisplay: true,
        gpsGapDurationSec: gapDuration,
        outcome: GpsPointOutcome.signalGap,
        reason: GpsRejectReason.staleSignalGap,
      );
    }

    // 5. Kinematic & accuracy outliers flagged by Preprocessor
    if (!processedSample.isAccepted) {
      final GpsRejectReason reason;
      final GpsPointOutcome outcome;
      if (processedSample.qualityFlags.contains(
        TrajectoryQualityFlag.lowAccuracy,
      )) {
        reason = GpsRejectReason.lowAccuracy;
        outcome = GpsPointOutcome.softRejected;
      } else if (processedSample.qualityFlags.contains(
        TrajectoryQualityFlag.speedSpike,
      )) {
        reason = GpsRejectReason.gpsSpeedHardSpike;
        outcome = GpsPointOutcome.hardRejected;
      } else if (processedSample.qualityFlags.contains(
        TrajectoryQualityFlag.accelerationSpike,
      )) {
        reason = GpsRejectReason.impliedSpeedHardSpike;
        outcome = GpsPointOutcome.hardRejected;
      } else if (processedSample.qualityFlags.contains(
        TrajectoryQualityFlag.headingSpike,
      )) {
        reason = GpsRejectReason.headingSpike;
        outcome = GpsPointOutcome.hardRejected;
      } else {
        reason = GpsRejectReason.tinySegment;
        outcome = GpsPointOutcome.softRejected;
      }
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.skip,
        livePoint: livePoint,
        previewPoint: legacyDecision.previewPoint,
        skipReason: 'preprocessor_outlier: ${processedSample.qualityFlags}',
        segmentMeters: legacyDecision.segmentMeters,
        rawSegmentMeters: legacyDecision.rawSegmentMeters,
        routeSegmentMeters: legacyDecision.routeSegmentMeters,
        outcome: outcome,
        reason: reason,
      );
    }

    // 6. Stationary stay point drift suppression
    if (processedSample.isStayPoint) {
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.skip,
        livePoint: livePoint,
        previewPoint: legacyDecision.previewPoint,
        skipReason: 'preprocessor_stay_point_dwell',
        segmentMeters: legacyDecision.segmentMeters,
        rawSegmentMeters: legacyDecision.rawSegmentMeters,
        routeSegmentMeters: legacyDecision.routeSegmentMeters,
        outcome: GpsPointOutcome.softRejected,
        reason: GpsRejectReason.tinySegment,
      );
    }

    // 7. Clean accepted sample
    if (processedSample.covarianceScale != 1.0) {
      return legacyDecision.copyWith(
        covarianceScale: processedSample.covarianceScale,
      );
    }
    return legacyDecision;
  }

  TrackingGpsDecision evaluateGpsUpdate({
    required Position position,
    required String activityType,
    required List<LatLng> routePoints,
    required LatLng? currentLatLng,
    required LatLng? distanceAnchorPoint,
    required DateTime? lastAcceptedPositionTime,
    // Real raw-signal interruption duration. Null keeps legacy callers' behavior.
    // The live recorder passes 0 when raw GPS is flowing, even if validation
    // has not accepted a moving point for a long stationary interval.
    double? rawGpsGapDurationSec,
    required bool shouldResetAnchorOnResume,
    bool wasGpsSignalWeak = false,
    bool debugLocationMode = false,
    bool? usesSpeedDistance,
  }) {
    final livePoint = LatLng(position.latitude, position.longitude);
    // An unavailable/non-finite platform accuracy is not a usable covariance.
    // Reject before route seeding, Haversine, or Kalman state mutation so a
    // malformed fix cannot crash Record or add unsupported distance.
    if (!position.latitude.isFinite ||
        !position.longitude.isFinite ||
        position.latitude.abs() > 90 ||
        position.longitude.abs() > 180 ||
        !position.accuracy.isFinite ||
        position.accuracy <= 0 ||
        !position.speed.isFinite) {
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.skip,
        livePoint: livePoint,
        previewPoint: currentLatLng,
        skipReason: 'invalid_sensor_measurement',
        shouldAddDistance: false,
        outcome: GpsPointOutcome.hardRejected,
        reason: GpsRejectReason.lowAccuracy,
      );
    }
    // Lißner & Huber §3.3 causal quality subset. No offline Gaussian
    // window or future observation is used by the mobile engine.
    if (activityType.toLowerCase() == 'cycling' &&
        (position.accuracy > 50 || position.speed > 25)) {
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.skip,
        livePoint: livePoint,
        previewPoint: currentLatLng,
        skipReason: 'bicycle_quality_limit',
        outcome: GpsPointOutcome.hardRejected,
        reason: position.accuracy > 50
            ? GpsRejectReason.lowAccuracy
            : GpsRejectReason.gpsSpeedHardSpike,
      );
    }
    final previewAccuracy = debugLocationMode
        ? 100.0
        : getPreviewAccuracy(activityType);
    final allowPreviewUpdate = position.accuracy <= previewAccuracy * 3.0;
    final previewPoint = allowPreviewUpdate ? livePoint : currentLatLng;
    final maxAccuracy = debugLocationMode
        ? 100.0
        : getMaxRouteAccuracy(activityType);

    // Sensor safety applies before the first seed as well as during recovery.
    // An impossible starter must not authorize GPS or initialize Running IIR.
    final maxSpeedMs = getHardGpsSpikeSpeedMs();
    if (position.speed > maxSpeedMs) {
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.skip,
        livePoint: livePoint,
        previewPoint: previewPoint,
        skipReason: 'gps_speed_hard_spike=${position.speed}m/s > $maxSpeedMs',
        outcome: GpsPointOutcome.hardRejected,
        reason: GpsRejectReason.gpsSpeedHardSpike,
      );
    }

    if (routePoints.isEmpty) {
      final initialFixAccuracy = getInitialFixAccuracy(activityType);
      if (position.accuracy > initialFixAccuracy) {
        return TrackingGpsDecision(
          type: TrackingGpsDecisionType.skip,
          livePoint: livePoint,
          previewPoint: previewPoint,
          skipReason:
              'waiting_for_better_first_fix acc=${position.accuracy.toStringAsFixed(1)}m > ${initialFixAccuracy.toStringAsFixed(1)}m',
          outcome: GpsPointOutcome.softRejected,
          reason: GpsRejectReason.waitingForBetterFirstFix,
        );
      }
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.seedRoute,
        livePoint: livePoint,
        previewPoint: livePoint,
        outcome: GpsPointOutcome.accepted,
      );
    }

    final minSegmentMeters = debugLocationMode
        ? 0.25
        : getMinSegmentMeters(activityType);
    final lastPoint = routePoints.last;
    final rawDistanceAnchor = distanceAnchorPoint ?? lastPoint;
    final rawSegmentMeters = Geolocator.distanceBetween(
      rawDistanceAnchor.latitude,
      rawDistanceAnchor.longitude,
      livePoint.latitude,
      livePoint.longitude,
    );
    final routeSegmentMeters = Geolocator.distanceBetween(
      lastPoint.latitude,
      lastPoint.longitude,
      livePoint.latitude,
      livePoint.longitude,
    );
    final segmentMeters = rawSegmentMeters;

    if (position.accuracy > maxAccuracy) {
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.skip,
        livePoint: livePoint,
        previewPoint: previewPoint,
        skipReason:
            'accuracy=${position.accuracy.toStringAsFixed(2)}m > $maxAccuracy',
        segmentMeters: segmentMeters,
        rawSegmentMeters: rawSegmentMeters,
        routeSegmentMeters: routeSegmentMeters,
        outcome: GpsPointOutcome.softRejected,
        reason: GpsRejectReason.lowAccuracy,
      );
    }

    if (shouldResetAnchorOnResume) {
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.resetAnchor,
        livePoint: livePoint,
        previewPoint: livePoint,
        outcome: GpsPointOutcome.accepted,
      );
    }

    final previousAcceptedTime = lastAcceptedPositionTime;
    final timeDeltaSec = previousAcceptedTime == null
        ? 0.0
        : position.timestamp.difference(previousAcceptedTime).inMilliseconds /
              1000.0;
    // Accepted-fix age alone is NOT a signal outage: stationary/filtered fixes
    // can keep the raw stream healthy. Actual blackout is based on raw fixes.
    final signalGapSec = rawGpsGapDurationSec ?? timeDeltaSec;
    if (signalGapSec > kStaleSignalGapThresholdSec) {
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.acceptRoute,
        livePoint: livePoint,
        previewPoint: previewPoint,
        segmentMeters: 0,
        rawSegmentMeters: rawSegmentMeters,
        routeSegmentMeters: routeSegmentMeters,
        candidateSpeedKmh: 0,
        shouldAddDistance: false,
        shouldBreakRouteForDisplay: true,
        gpsGapDurationSec: signalGapSec,
        outcome: GpsPointOutcome.signalGap,
        reason: GpsRejectReason.staleSignalGap,
      );
    }

    final activeUsesSpeedDistance =
        usesSpeedDistance ?? (activityType.toLowerCase() == 'running');
    final hasRunningSpeed =
        activeUsesSpeedDistance &&
        activityType.toLowerCase() == 'running' &&
        position.speed >= 0;
    if (segmentMeters < minSegmentMeters && !hasRunningSpeed) {
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.skip,
        livePoint: livePoint,
        previewPoint: previewPoint,
        skipReason:
            'segment=${segmentMeters.toStringAsFixed(2)}m < $minSegmentMeters',
        segmentMeters: segmentMeters,
        rawSegmentMeters: rawSegmentMeters,
        routeSegmentMeters: routeSegmentMeters,
        outcome: GpsPointOutcome.softRejected,
        reason: GpsRejectReason.tinySegment,
      );
    }

    if (!debugLocationMode &&
        _shouldBreakLiveRouteForDisplay(
          activityType: activityType,
          accuracyMeters: position.accuracy,
          timeDeltaSec: timeDeltaSec,
          routeSegmentMeters: routeSegmentMeters,
          wasGpsSignalWeak: wasGpsSignalWeak,
        )) {
      return TrackingGpsDecision(
        type: TrackingGpsDecisionType.acceptRoute,
        livePoint: livePoint,
        previewPoint: previewPoint,
        segmentMeters: 0,
        rawSegmentMeters: rawSegmentMeters,
        routeSegmentMeters: routeSegmentMeters,
        candidateSpeedKmh: 0,
        shouldAddDistance: false,
        shouldBreakRouteForDisplay: true,
        gpsGapDurationSec: timeDeltaSec,
        outcome: GpsPointOutcome.signalGap,
        reason: GpsRejectReason.staleSignalGap,
      );
    }

    if (timeDeltaSec > 0) {
      final impliedSpeed = segmentMeters / timeDeltaSec;
      if (impliedSpeed > maxSpeedMs * 1.2) {
        return TrackingGpsDecision(
          type: TrackingGpsDecisionType.skip,
          livePoint: livePoint,
          previewPoint: previewPoint,
          skipReason:
              'implied_speed_hard_spike=${impliedSpeed.toStringAsFixed(2)}m/s',
          segmentMeters: segmentMeters,
          rawSegmentMeters: rawSegmentMeters,
          routeSegmentMeters: routeSegmentMeters,
          outcome: GpsPointOutcome.hardRejected,
          reason: GpsRejectReason.impliedSpeedHardSpike,
        );
      }
    }

    final canUseBearingFilter = routePoints.length >= 2 && !hasRunningSpeed;
    if (canUseBearingFilter) {
      final previousBearing = computeBearing(
        routePoints[routePoints.length - 2],
        lastPoint,
      );
      final currentBearing = computeBearing(lastPoint, livePoint);
      final delta = bearingDelta(previousBearing, currentBearing);
      // A precise short Walking/Running turn can be real movement when
      // displacement rather than speed drives distance. This uncertainty
      // envelope is an engineering heuristic, not a statistical guarantee.
      final activityLower = activityType.toLowerCase();
      final precisePedestrianTurn =
          (activityLower == 'walking' ||
              (activityLower == 'running' && !activeUsesSpeedDistance)) &&
          rawSegmentMeters > 2 * position.accuracy;
      final cyclingBearingResolved =
          activityLower != 'cycling' ||
          (rawSegmentMeters > 2 * position.accuracy &&
              Geolocator.distanceBetween(
                    routePoints[routePoints.length - 2].latitude,
                    routePoints[routePoints.length - 2].longitude,
                    lastPoint.latitude,
                    lastPoint.longitude,
                  ) >
                  2 * position.accuracy);
      if (delta > 120.0 &&
          rawSegmentMeters < 20.0 &&
          !precisePedestrianTurn &&
          cyclingBearingResolved) {
        return TrackingGpsDecision(
          type: TrackingGpsDecisionType.skip,
          livePoint: livePoint,
          previewPoint: previewPoint,
          skipReason: 'bearing_delta=${delta.toStringAsFixed(1)}deg',
          segmentMeters: segmentMeters,
          rawSegmentMeters: rawSegmentMeters,
          routeSegmentMeters: routeSegmentMeters,
          outcome: GpsPointOutcome.hardRejected,
          reason: GpsRejectReason.headingSpike,
        );
      }
    }

    final sensorSpeedKmh = position.speed > 0
        ? position.speed.clamp(0.0, 50.0) * 3.6
        : 0.0;
    final segmentSpeedKmh = timeDeltaSec > 0
        ? (segmentMeters / timeDeltaSec) * 3.6
        : sensorSpeedKmh;
    final candidateSpeedKmh = hasRunningSpeed
        ? sensorSpeedKmh
        : segmentSpeedKmh > 0
        ? segmentSpeedKmh
        : sensorSpeedKmh;

    return TrackingGpsDecision(
      type: TrackingGpsDecisionType.acceptRoute,
      livePoint: livePoint,
      previewPoint: previewPoint,
      segmentMeters: segmentMeters,
      rawSegmentMeters: rawSegmentMeters,
      routeSegmentMeters: routeSegmentMeters,
      candidateSpeedKmh: candidateSpeedKmh,
      outcome: GpsPointOutcome.accepted,
    );
  }

  bool _shouldBreakLiveRouteForDisplay({
    required String activityType,
    required double accuracyMeters,
    required double timeDeltaSec,
    required double routeSegmentMeters,
    required bool wasGpsSignalWeak,
  }) {
    if (routeSegmentMeters <= 0) return false;

    final normalized = activityType.toLowerCase();
    final jumpMeters = _liveRecoveryJumpMeters(normalized);
    final weakAccuracy = _weakLiveAccuracyMeters(normalized);
    final plausibleSpeedMs = _plausibleLiveSpeedMs(normalized);
    final impliedSpeedMs = timeDeltaSec > 0
        ? routeSegmentMeters / timeDeltaSec
        : 0.0;

    if (accuracyMeters >= weakAccuracy && routeSegmentMeters >= jumpMeters) {
      return true;
    }
    if (timeDeltaSec > 0 &&
        routeSegmentMeters >= jumpMeters &&
        impliedSpeedMs > plausibleSpeedMs) {
      return true;
    }
    if (wasGpsSignalWeak &&
        routeSegmentMeters >= jumpMeters * 0.65 &&
        impliedSpeedMs > plausibleSpeedMs) {
      return true;
    }
    return false;
  }

  double _liveRecoveryJumpMeters(String activityType) {
    switch (activityType) {
      case 'cycling':
        return 70.0;
      case 'running':
        return 34.0;
      case 'walking':
        return 24.0;
      default:
        return 30.0;
    }
  }

  double _weakLiveAccuracyMeters(String activityType) {
    switch (activityType) {
      case 'cycling':
        return 28.0;
      case 'running':
        return 32.0;
      case 'walking':
        return 34.0;
      default:
        return 30.0;
    }
  }

  double _plausibleLiveSpeedMs(String activityType) {
    switch (activityType) {
      case 'cycling':
        return 15.0;
      case 'running':
        return 7.0;
      case 'walking':
        return 3.2;
      default:
        return 6.0;
    }
  }

  StepTrackingDecision evaluateStepUpdate({
    required int sessionSteps,
    required int currentStepCount,
    required String activityType,
    required bool requiresGpsTracking,
    required bool gpsFallbackActive,
    required String recordingSource,
    required DateTime? lastAcceptedPositionTime,
    required DateTime now,
  }) {
    final delta = sessionSteps - currentStepCount;
    if (delta <= 0) {
      return const StepTrackingDecision(
        delta: 0,
        shouldActivateGpsFallback: false,
      );
    }

    final secondsSinceGps = lastAcceptedPositionTime == null
        ? 999
        : now.difference(lastAcceptedPositionTime).inSeconds;
    final shouldActivateGpsFallback =
        requiresGpsTracking &&
        supportsStepFallback(activityType) &&
        !gpsFallbackActive &&
        recordingSource == 'gps' &&
        sessionSteps >= 8 &&
        secondsSinceGps >= 12;

    return StepTrackingDecision(
      delta: delta,
      shouldActivateGpsFallback: shouldActivateGpsFallback,
    );
  }

  /// Step counts are a valid distance fallback only for activities whose
  /// distance model is based on strides. Cycling must remain GPS-based: a
  /// noisy pedalling/phone-motion step count must never switch it to indoor
  /// fallback and falsely expire movement support.
  bool supportsStepFallback(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'running':
      case 'walking':
        return true;
      default:
        return false;
    }
  }

  IndoorStepContribution computeIndoorStepContribution({
    required int stepDelta,
    required double strideLengthMeters,
    required DateTime now,
    required DateTime? lastStepTime,
  }) {
    final addedDistanceMeters = stepDelta * strideLengthMeters;
    double? instantSpeedKmh;
    if (lastStepTime != null) {
      final secondsSinceLastStep =
          now.difference(lastStepTime).inMilliseconds / 1000.0;
      if (secondsSinceLastStep > 0) {
        instantSpeedKmh = (addedDistanceMeters / secondsSinceLastStep) * 3.6;
      }
    }
    return IndoorStepContribution(
      addedDistanceMeters: addedDistanceMeters,
      instantSpeedKmh: instantSpeedKmh,
    );
  }

  bool isMoving(double speedKmh, String activityType) {
    return speedKmh >= getMinMovingSpeedKmh(activityType);
  }

  ActivityConsistencyAssessment assessActivityConsistency({
    required String activityType,
    required double avgSpeedKmh,
    required double distanceKm,
    required int durationSec,
  }) {
    final normalizedActivity = activityType.toLowerCase();
    final minExpectedAvgSpeedKmh = getMinExpectedAverageSpeedKmh(
      normalizedActivity,
    );
    final maxExpectedAvgSpeedKmh = getMaxExpectedAverageSpeedKmh(
      normalizedActivity,
    );

    // Ignore very short/noisy sessions and let backend decide later.
    if (durationSec < 180 || distanceKm < 0.2 || avgSpeedKmh <= 0) {
      return ActivityConsistencyAssessment(
        shouldInvalidateResult: false,
        reason: null,
        minExpectedAvgSpeedKmh: minExpectedAvgSpeedKmh,
        maxExpectedAvgSpeedKmh: maxExpectedAvgSpeedKmh,
      );
    }

    if (avgSpeedKmh < minExpectedAvgSpeedKmh) {
      return ActivityConsistencyAssessment(
        shouldInvalidateResult: true,
        reason: 'avg_speed_too_low_for_$normalizedActivity',
        minExpectedAvgSpeedKmh: minExpectedAvgSpeedKmh,
        maxExpectedAvgSpeedKmh: maxExpectedAvgSpeedKmh,
      );
    }

    if (avgSpeedKmh > maxExpectedAvgSpeedKmh) {
      return ActivityConsistencyAssessment(
        shouldInvalidateResult: true,
        reason: 'avg_speed_too_high_for_$normalizedActivity',
        minExpectedAvgSpeedKmh: minExpectedAvgSpeedKmh,
        maxExpectedAvgSpeedKmh: maxExpectedAvgSpeedKmh,
      );
    }

    return ActivityConsistencyAssessment(
      shouldInvalidateResult: false,
      reason: null,
      minExpectedAvgSpeedKmh: minExpectedAvgSpeedKmh,
      maxExpectedAvgSpeedKmh: maxExpectedAvgSpeedKmh,
    );
  }

  double getMinMovingSpeedKmh(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'walking':
        return 0.10;
      case 'cycling':
        return 0.4;
      case 'running':
      default:
        return 0.20;
    }
  }

  double getHardGpsSpikeSpeedMs() {
    return 80.0;
  }

  double getMinExpectedAverageSpeedKmh(String activityType) {
    switch (activityType) {
      case 'walking':
        return 1.5;
      case 'cycling':
        return 8.0;
      case 'running':
        return 5.5;
      default:
        return 0.0;
    }
  }

  double getMaxExpectedAverageSpeedKmh(String activityType) {
    switch (activityType) {
      case 'walking':
        return 9.0;
      case 'cycling':
        return 45.0;
      case 'running':
        return 24.0;
      default:
        return 60.0;
    }
  }

  double getMinSegmentMeters(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'walking':
        return 0.35;
      case 'cycling':
        return 1.5;
      case 'running':
        return 0.30;
      default:
        return 0.30;
    }
  }

  double getMaxRouteAccuracy(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'cycling':
        return 32.0;
      case 'running':
        return 42.0;
      case 'walking':
        return 50.0;
      default:
        return 35.0;
    }
  }

  double getInitialFixAccuracy(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'cycling':
        return 20.0;
      case 'walking':
        return 18.0;
      case 'running':
      default:
        return 16.0;
    }
  }

  double getPreviewAccuracy(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'cycling':
        return 35.0;
      case 'running':
        return 45.0;
      case 'walking':
        return 60.0;
      default:
        return 45.0;
    }
  }

  double computeBearing(LatLng from, LatLng to) {
    final lat1 = from.latitude * math.pi / 180.0;
    final lat2 = to.latitude * math.pi / 180.0;
    final dLng = (to.longitude - from.longitude) * math.pi / 180.0;
    final y = math.sin(dLng) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
    final bearing = math.atan2(y, x) * 180.0 / math.pi;
    return (bearing + 360.0) % 360.0;
  }

  double bearingDelta(double a, double b) {
    final delta = (a - b).abs();
    return delta > 180 ? 360 - delta : delta;
  }

  String confidenceForAccuracy(double? accuracy) {
    if (accuracy == null || accuracy.isNaN || accuracy.isInfinite) {
      return 'low';
    }
    if (accuracy <= 10.0) return 'high';
    if (accuracy <= 30.0) return 'medium';
    return 'low';
  }

  WorkoutGpsAnalysis analyzeGpsWorkout(GpsWorkoutAnalysisInput input) {
    // Diagnose true GPS outages BEFORE filtering: dropped spikes and tiny fixes
    // must not be reclassified as an unavailable raw sensor stream.
    final rawSorted = List<Position>.from(input.rawPositions)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final rawSignalGaps = <({DateTime end, double durationSec})>[];
    for (var i = 1; i < rawSorted.length; i++) {
      final dt =
          rawSorted[i].timestamp
              .difference(rawSorted[i - 1].timestamp)
              .inMilliseconds /
          1000.0;
      if (dt > kStaleSignalGapThresholdSec) {
        rawSignalGaps.add((end: rawSorted[i].timestamp, durationSec: dt));
      }
    }

    final filtered = _filterRawPositions(input.rawPositions);
    if (filtered.length < 2) {
      final fallbackKm = (input.fallbackDistanceMeters / 1000).clamp(
        0.0,
        double.infinity,
      );
      return WorkoutGpsAnalysis(
        totalDistanceKm: fallbackKm,
        validDistanceKm: fallbackKm,
        effectivePaceSecPerKm: fallbackKm > 0
            ? input.totalDurationSec / fallbackKm
            : null,
      );
    }

    final thresholds = _segmentThresholdFor(input.activityType);
    final flaggedSegments = <WorkoutFlaggedSegment>[];
    var totalDistanceM = 0.0;
    var validDistanceM = 0.0;
    var suspiciousDistanceM = 0.0;
    var invalidDistanceM = 0.0;
    var restDurationSec = 0.0;
    final gpsGapCount = rawSignalGaps.length;
    final gpsGapDurationSec = rawSignalGaps.fold<double>(
      0.0,
      (sum, gap) => sum + gap.durationSec,
    );

    var segmentStartIndex = 0;
    var segmentDistanceM = 0.0;
    var segmentAccuracySum = filtered.first.accuracy;
    var segmentPointCount = 1;
    var stationaryDurationSec = 0.0;

    for (var i = 1; i < filtered.length; i++) {
      final prev = filtered[i - 1];
      final curr = filtered[i];
      final deltaSec =
          curr.timestamp.difference(prev.timestamp).inMilliseconds / 1000.0;
      if (deltaSec <= 0) {
        continue;
      }

      // A long interval between retained fixes is not necessarily an outage.
      // Break only if the original raw stream actually stopped in this span.
      final crossedRawOutage = rawSignalGaps.any(
        (gap) =>
            gap.end.isAfter(prev.timestamp) && !gap.end.isAfter(curr.timestamp),
      );
      if (crossedRawOutage) {
        _finalizeSegment(
          filtered: filtered,
          startIndex: segmentStartIndex,
          endIndex: i - 1,
          distanceM: segmentDistanceM,
          accuracySum: segmentAccuracySum,
          pointCount: segmentPointCount,
          thresholds: thresholds,
          flaggedSegments: flaggedSegments,
          onValid: (value) => validDistanceM += value,
          onSuspicious: (value) => suspiciousDistanceM += value,
          onInvalid: (value) => invalidDistanceM += value,
          onTotal: (value) => totalDistanceM += value,
        );
        segmentStartIndex = i;
        segmentDistanceM = 0;
        segmentAccuracySum = curr.accuracy;
        segmentPointCount = 1;
        stationaryDurationSec = 0;
        continue;
      }

      final distanceM = Geolocator.distanceBetween(
        prev.latitude,
        prev.longitude,
        curr.latitude,
        curr.longitude,
      );

      if (distanceM < 1.0 || (distanceM / deltaSec) < 0.3) {
        stationaryDurationSec += deltaSec;
      } else {
        if (stationaryDurationSec >= 60.0) {
          restDurationSec += stationaryDurationSec;
        }
        stationaryDurationSec = 0;
      }

      segmentDistanceM += distanceM;
      segmentAccuracySum += curr.accuracy;
      segmentPointCount += 1;

      final segmentDurationSec =
          filtered[i].timestamp
              .difference(filtered[segmentStartIndex].timestamp)
              .inMilliseconds /
          1000.0;
      final shouldCloseByDistance = segmentDistanceM >= 100.0;
      final shouldCloseByTime =
          segmentDurationSec >= 30.0 && segmentDistanceM > 0.0;
      if (!shouldCloseByDistance && !shouldCloseByTime) {
        continue;
      }

      _finalizeSegment(
        filtered: filtered,
        startIndex: segmentStartIndex,
        endIndex: i,
        distanceM: segmentDistanceM,
        accuracySum: segmentAccuracySum,
        pointCount: segmentPointCount,
        thresholds: thresholds,
        flaggedSegments: flaggedSegments,
        onValid: (value) => validDistanceM += value,
        onSuspicious: (value) => suspiciousDistanceM += value,
        onInvalid: (value) => invalidDistanceM += value,
        onTotal: (value) => totalDistanceM += value,
      );
      segmentStartIndex = i;
      segmentDistanceM = 0;
      segmentAccuracySum = curr.accuracy;
      segmentPointCount = 1;
    }

    if (stationaryDurationSec >= 60.0) {
      restDurationSec += stationaryDurationSec;
    }

    _finalizeSegment(
      filtered: filtered,
      startIndex: segmentStartIndex,
      endIndex: filtered.length - 1,
      distanceM: segmentDistanceM,
      accuracySum: segmentAccuracySum,
      pointCount: segmentPointCount,
      thresholds: thresholds,
      flaggedSegments: flaggedSegments,
      onValid: (value) => validDistanceM += value,
      onSuspicious: (value) => suspiciousDistanceM += value,
      onInvalid: (value) => invalidDistanceM += value,
      onTotal: (value) => totalDistanceM += value,
    );

    final normalizedTotalDistanceM = totalDistanceM > 0
        ? totalDistanceM
        : input.fallbackDistanceMeters;
    final suspiciousRatio = normalizedTotalDistanceM <= 0
        ? 0.0
        : suspiciousDistanceM / normalizedTotalDistanceM;
    final segmentValidityFlag = suspiciousRatio > 0.30
        ? WorkoutValidityFlag.unverified
        : suspiciousRatio > 0.10
        ? WorkoutValidityFlag.partial
        : WorkoutValidityFlag.verified;
    final gpsGapRatio = input.totalDurationSec <= 0
        ? 0.0
        : gpsGapDurationSec / input.totalDurationSec;
    final gpsGapValidityFlag = _validityForGpsGaps(
      gapDurationSec: gpsGapDurationSec,
      gapRatio: gpsGapRatio,
    );
    final validityFlag = _leastReliableValidity(
      segmentValidityFlag,
      gpsGapValidityFlag,
    );
    final effectivePaceSecPerKm = validDistanceM > 0
        ? input.totalDurationSec / (validDistanceM / 1000.0)
        : null;

    return WorkoutGpsAnalysis(
      totalDistanceKm: normalizedTotalDistanceM / 1000.0,
      validDistanceKm: validDistanceM / 1000.0,
      suspiciousDistanceKm: suspiciousDistanceM / 1000.0,
      invalidDistanceKm: invalidDistanceM / 1000.0,
      restDurationSec: restDurationSec.round(),
      gpsGapCount: gpsGapCount,
      gpsGapDurationSec: gpsGapDurationSec.round(),
      effectivePaceSecPerKm: effectivePaceSecPerKm,
      suspiciousRatio: suspiciousRatio,
      validityFlag: validityFlag,
      flaggedSegments: flaggedSegments,
    );
  }

  WorkoutValidityFlag _validityForGpsGaps({
    required double gapDurationSec,
    required double gapRatio,
  }) {
    // Short, isolated losses are normal outdoors. A session with more than a
    // third of its duration missing GPS, or a sustained three-minute outage,
    // cannot truthfully be reported as a verified route.
    if (gapRatio >= 0.35 || gapDurationSec >= 180.0) {
      return WorkoutValidityFlag.unverified;
    }
    if (gapRatio >= 0.12 || gapDurationSec >= 45.0) {
      return WorkoutValidityFlag.partial;
    }
    return WorkoutValidityFlag.verified;
  }

  WorkoutValidityFlag _leastReliableValidity(
    WorkoutValidityFlag left,
    WorkoutValidityFlag right,
  ) {
    if (left == WorkoutValidityFlag.unverified ||
        right == WorkoutValidityFlag.unverified) {
      return WorkoutValidityFlag.unverified;
    }
    if (left == WorkoutValidityFlag.partial ||
        right == WorkoutValidityFlag.partial) {
      return WorkoutValidityFlag.partial;
    }
    return WorkoutValidityFlag.verified;
  }

  SegmentThreshold _segmentThresholdFor(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'walking':
        return const SegmentThreshold(
          minPaceSecPerKm: 300,
          maxPaceSecPerKm: 1800,
        );
      case 'cycling':
        return const SegmentThreshold(
          minPaceSecPerKm: 45,
          // Traffic, climbs and dwell have no physically invalid slow pace.
          maxPaceSecPerKm: double.infinity,
        );
      case 'hiking':
        return const SegmentThreshold(
          minPaceSecPerKm: 240,
          maxPaceSecPerKm: 2400,
        );
      case 'running':
      default:
        return const SegmentThreshold(
          minPaceSecPerKm: 150,
          maxPaceSecPerKm: 720,
        );
    }
  }

  List<Position> _filterRawPositions(List<Position> positions) {
    if (positions.length < 2) return List<Position>.from(positions);
    final sorted = List<Position>.from(positions)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final kept = <Position>[sorted.first];

    for (var i = 1; i < sorted.length; i++) {
      final prev = kept.last;
      final curr = sorted[i];
      final dtSec =
          curr.timestamp.difference(prev.timestamp).inMilliseconds / 1000.0;
      if (dtSec <= 0) continue;

      final distanceM = Geolocator.distanceBetween(
        prev.latitude,
        prev.longitude,
        curr.latitude,
        curr.longitude,
      );
      final impliedSpeedMs = distanceM / dtSec;
      if (distanceM > 500.0 && dtSec < 2.0) {
        continue;
      }
      if (impliedSpeedMs > 80.0 || (curr.speed > 0 && curr.speed > 80.0)) {
        continue;
      }
      kept.add(curr);
    }

    if (kept.length < 3) return kept;

    final result = <Position>[kept.first];
    for (var i = 1; i < kept.length - 1; i++) {
      final prev = result.last;
      final curr = kept[i];
      final next = kept[i + 1];
      final distancePrevCurr = Geolocator.distanceBetween(
        prev.latitude,
        prev.longitude,
        curr.latitude,
        curr.longitude,
      );
      final delta = bearingDelta(
        computeBearing(
          LatLng(prev.latitude, prev.longitude),
          LatLng(curr.latitude, curr.longitude),
        ),
        computeBearing(
          LatLng(curr.latitude, curr.longitude),
          LatLng(next.latitude, next.longitude),
        ),
      );
      final distanceCurrNext = Geolocator.distanceBetween(
        curr.latitude,
        curr.longitude,
        next.latitude,
        next.longitude,
      );
      if (delta > 120.0 &&
          distancePrevCurr < 20.0 &&
          distancePrevCurr > prev.accuracy + curr.accuracy &&
          distanceCurrNext > curr.accuracy + next.accuracy) {
        continue;
      }
      result.add(curr);
    }
    result.add(kept.last);
    return result;
  }

  void _finalizeSegment({
    required List<Position> filtered,
    required int startIndex,
    required int endIndex,
    required double distanceM,
    required double accuracySum,
    required int pointCount,
    required SegmentThreshold thresholds,
    required List<WorkoutFlaggedSegment> flaggedSegments,
    required void Function(double value) onValid,
    required void Function(double value) onSuspicious,
    required void Function(double value) onInvalid,
    required void Function(double value) onTotal,
  }) {
    if (endIndex <= startIndex || distanceM <= 0) {
      return;
    }

    final start = filtered[startIndex];
    final end = filtered[endIndex];
    final durationSec =
        end.timestamp.difference(start.timestamp).inMilliseconds / 1000.0;
    if (durationSec <= 0) {
      return;
    }

    final avgAccuracy = pointCount <= 0 ? 999.0 : accuracySum / pointCount;
    final paceSecPerKm = durationSec / (distanceM / 1000.0);
    final avgSpeedMs = distanceM / durationSec;
    // Pace needs at least two seconds and displacement beyond endpoint noise.
    // This is analysis support policy; raw points and canonical metres persist.
    final paceSupported =
        durationSec >= 2 && distanceM > start.accuracy + end.accuracy;

    WorkoutSegmentStatus status;
    String reason;
    if (avgAccuracy > 50.0) {
      status = WorkoutSegmentStatus.invalid;
      reason = 'low_gps_accuracy';
    } else if (paceSupported && paceSecPerKm < thresholds.minPaceSecPerKm) {
      status = WorkoutSegmentStatus.suspicious;
      reason = 'pace_too_fast';
    } else if (paceSupported && paceSecPerKm > thresholds.maxPaceSecPerKm) {
      status = WorkoutSegmentStatus.invalid;
      reason = 'pace_too_slow';
    } else {
      status = WorkoutSegmentStatus.valid;
      reason = 'valid';
    }

    onTotal(distanceM);
    switch (status) {
      case WorkoutSegmentStatus.valid:
        onValid(distanceM);
        break;
      case WorkoutSegmentStatus.suspicious:
        onSuspicious(distanceM);
        flaggedSegments.add(
          WorkoutFlaggedSegment(
            startTimestamp: start.timestamp.toUtc(),
            endTimestamp: end.timestamp.toUtc(),
            distanceM: distanceM,
            durationSec: durationSec,
            paceSecPerKm: paceSecPerKm,
            avgSpeedMs: avgSpeedMs,
            avgAccuracy: avgAccuracy,
            status: status,
            reason: reason,
          ),
        );
        break;
      case WorkoutSegmentStatus.invalid:
        onInvalid(distanceM);
        flaggedSegments.add(
          WorkoutFlaggedSegment(
            startTimestamp: start.timestamp.toUtc(),
            endTimestamp: end.timestamp.toUtc(),
            distanceM: distanceM,
            durationSec: durationSec,
            paceSecPerKm: paceSecPerKm,
            avgSpeedMs: avgSpeedMs,
            avgAccuracy: avgAccuracy,
            status: status,
            reason: reason,
          ),
        );
        break;
    }
  }
}
