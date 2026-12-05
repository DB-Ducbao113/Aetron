import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/gnss_correction_models.dart';

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/extended_kalman_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/innovation_adaptive_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/gnss_correction_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/kalman/tracelet_position_kalman.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/one_euro_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/caramaschi_walking_kalman.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:latlong2/latlong.dart';

const Distance _gpsDistance = Distance();
const Distance _preciseGpsDistance = Distance(roundResult: false);

class GpsSmoothingUpdate {
  final LatLng smoothedPoint;
  final bool shouldAppendRoutePoint;
  final bool isStationary;
  final GpsConfidence confidence;

  const GpsSmoothingUpdate({
    required this.smoothedPoint,
    required this.shouldAppendRoutePoint,
    required this.isStationary,
    required this.confidence,
  });
}

/// Filter algorithm selection for GPS trajectory smoothing.
enum GpsFilterAlgorithm {
  /// Standard 4-State Extended Kalman Filter (State: [px, py, v, theta]).
  ekf4State,

  /// Original Fixed Alpha with turn-boost filter (Historical baseline).
  fixedAlpha,

  /// Accepted GNSS coordinates with the shared stationary marker hold.
  acceptedGnss,

  /// Cartesian constant-velocity Kalman filter with fixed observation model.
  cartesianCv,

  /// Tracelet's pinned causal CV Kalman reference (original noise configuration).
  traceletCv,

  /// Official One Euro Python equations with metre-axis development calibration.
  oneEuro,

  /// Caramaschi et al. (2024) independent 1D position/velocity filters.
  caramaschiWalkingCv,
}

class GpsSmoothingService {
  final GpsFilterAlgorithm algorithm;
  final ExtendedKalmanFilter _ekf;
  final IGnssCorrectionEngine? _gnssCorrectionEngine;
  final bool enableGnssCorrection;
  final bool enableShadowMode;
  late final _cartesian = InnovationAdaptiveKalmanFilter(
    enableIae: false,
    enableIgg3: false,
  );
  final _traceletCv = TraceletPositionKalman();
  final _oneEuro = OneEuroGpsFilter(aetronOneEuroParameters);
  final _walkingKalman = CaramaschiWalkingKalman();
  DateTime _walkingKalmanTime = _cartesianOrigin;
  DateTime _oneEuroTime = _cartesianOrigin;
  bool _oneEuroAnchored = false;
  int _traceletTimestampMs = 0;
  static final _cartesianOrigin = DateTime.fromMillisecondsSinceEpoch(
    0,
    isUtc: true,
  );
  DateTime _cartesianTime = _cartesianOrigin;

  /// Duration after which a GPS absence is treated as a major blackout gap.
  static const double kGpsGapThresholdSec = 5.0;

  GpsSmoothingService({
    ExtendedKalmanFilter? ekf,
    GpsFilterAlgorithm? algorithm,
    IGnssCorrectionEngine? gnssCorrectionEngine,
    bool? enableGnssCorrection,
    bool? enableShadowMode,
  }) : algorithm =
           algorithm ??
           (kGpsFilterAlgoConfig.toLowerCase() == 'fixedalpha'
               ? GpsFilterAlgorithm.fixedAlpha
               : GpsFilterAlgorithm.ekf4State),
       enableGnssCorrection = enableGnssCorrection ?? kEnableGnssCorrection,
       enableShadowMode = enableShadowMode ?? kEnableGnssCorrectionShadowMode,
       _gnssCorrectionEngine =
           gnssCorrectionEngine ??
           ((enableGnssCorrection ?? kEnableGnssCorrection) ||
                   (enableShadowMode ?? kEnableGnssCorrectionShadowMode)
               ? AdaptiveGnssCorrectionEngine()
               : null),
       _ekf =
           ekf ??
           ExtendedKalmanFilter(
             processPosStd: 0.6,
             processSpeedStd: 1.2,
             processHeadingStd: 0.5,
             gnssCorrectionEngine:
                 gnssCorrectionEngine ??
                 ((enableGnssCorrection ?? kEnableGnssCorrection) ||
                         (enableShadowMode ?? kEnableGnssCorrectionShadowMode)
                     ? AdaptiveGnssCorrectionEngine()
                     : null),
             enableGnssCorrection:
                 enableGnssCorrection ?? kEnableGnssCorrection,
             enableShadowMode:
                 enableShadowMode ?? kEnableGnssCorrectionShadowMode,
           );

  /// The owner policy selects the published 1D Kalman for Walking. Running
  /// smooths GNSS *speed* independently with RunningSpeedIir, and Cycling
  /// keeps the accepted GNSS geometry for causal Haversine distance. Neither
  /// mode may integrate velocity into an invented geographic route.
  factory GpsSmoothingService.forActivity(String activityType) {
    if (!kReleaseMode && const bool.hasEnvironment('FLOWFIT_GPS_FILTER_ALGO')) {
      return GpsSmoothingService();
    }
    return GpsSmoothingService(
      algorithm: activityType.toLowerCase() == 'walking'
          ? GpsFilterAlgorithm.caramaschiWalkingCv
          : GpsFilterAlgorithm.acceptedGnss,
      enableGnssCorrection: false,
      enableShadowMode: false,
    );
  }

  /// Human-readable identifier of the active smoothing algorithm.
  String get algorithmName => switch (algorithm) {
    GpsFilterAlgorithm.ekf4State =>
      enableGnssCorrection ? 'aekf_4state' : 'ekf_4state',
    GpsFilterAlgorithm.fixedAlpha => 'fixed_alpha',
    GpsFilterAlgorithm.acceptedGnss => 'accepted_gnss',
    GpsFilterAlgorithm.cartesianCv => 'cartesian_cv',
    GpsFilterAlgorithm.traceletCv => 'tracelet_cv_kalman_0f392370',
    GpsFilterAlgorithm.oneEuro => 'one_euro_m025_b0_d1',
    GpsFilterAlgorithm.caramaschiWalkingCv => 'caramaschi_2024_1d_cv_q36_12_4',
  };

  /// Resets filter state (e.g. at workout start, mode flip, or after long GPS blackout)
  void reset() {
    if (algorithm == GpsFilterAlgorithm.caramaschiWalkingCv) {
      _walkingKalman.reset();
      _walkingKalmanTime = _cartesianOrigin;
      return;
    }
    if (algorithm == GpsFilterAlgorithm.oneEuro) {
      _oneEuro.reset();
      _oneEuroTime = _cartesianOrigin;
      _oneEuroAnchored = false;
      return;
    }
    if (algorithm == GpsFilterAlgorithm.traceletCv) {
      _traceletCv.reset();
      _traceletTimestampMs = 0;
      return;
    }
    if (algorithm == GpsFilterAlgorithm.cartesianCv) {
      _cartesian.reset();
      _cartesianTime = _cartesianOrigin;
      return;
    }
    _ekf.reset();
    _gnssCorrectionEngine?.reset();
  }

  GpsSmoothingUpdate smoothAcceptedPoint({
    required String activityType,
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required LatLng? previousSmoothedPoint,
    required LatLng? lastSmoothedRoutePoint,
    required double accuracyMeters,
    required double speedMs,
    required double timeDeltaSec,
    required double gpsGapDurationSec,
    double? sensorHeadingDeg,
    bool resetAnchor = false,
  }) {
    final researchMotion =
        algorithm != GpsFilterAlgorithm.fixedAlpha && enableGnssCorrection;
    final confidence = _confidenceFor(
      accuracyMeters: accuracyMeters,
      speedMs: speedMs,
      timeDeltaSec: timeDeltaSec,
      gpsGapDurationSec: gpsGapDurationSec,
    );
    final acceptedDelta = previousAcceptedPoint == null
        ? 0.0
        : (researchMotion ? _preciseGpsDistance : _gpsDistance).distance(
            previousAcceptedPoint,
            acceptedPoint,
          );
    final isStationary =
        previousAcceptedPoint != null &&
        gpsGapDurationSec <= 0 &&
        acceptedDelta <= _stationaryRadiusMeters(activityType) &&
        (researchMotion
            ? (speedMs.isFinite && speedMs >= 0
                  ? speedMs <= 0.8
                  : timeDeltaSec > 0 && acceptedDelta / timeDeltaSec <= 0.8)
            : (speedMs <= 0.8 || timeDeltaSec >= 1.0));

    final smoothedPoint = _smoothPoint(
      acceptedPoint: acceptedPoint,
      previousAcceptedPoint: previousAcceptedPoint,
      previousSmoothedPoint: previousSmoothedPoint,
      confidence: confidence,
      activityType: activityType,
      isStationary: isStationary,
      acceptedDelta: acceptedDelta,
      accuracyMeters: accuracyMeters,
      speedMs: speedMs,
      timeDeltaSec: timeDeltaSec,
      gpsGapDurationSec: gpsGapDurationSec,
      sensorHeadingDeg: sensorHeadingDeg,
      resetAnchor: resetAnchor,
      researchMotion: researchMotion,
    );

    final appendThreshold = _minAppendDistanceMeters(activityType);
    final routeDelta = lastSmoothedRoutePoint == null
        ? double.infinity
        : _gpsDistance.distance(lastSmoothedRoutePoint, smoothedPoint);
    final shouldAppendRoutePoint =
        algorithm == GpsFilterAlgorithm.oneEuro ||
        algorithm == GpsFilterAlgorithm.caramaschiWalkingCv ||
        resetAnchor ||
        gpsGapDurationSec > kGpsGapThresholdSec ||
        lastSmoothedRoutePoint == null ||
        (!isStationary &&
            routeDelta >= appendThreshold &&
            confidence != GpsConfidence.low);

    return GpsSmoothingUpdate(
      smoothedPoint: smoothedPoint,
      shouldAppendRoutePoint: shouldAppendRoutePoint,
      isStationary: isStationary,
      confidence: confidence,
    );
  }

  GpsConfidence _confidenceFor({
    required double accuracyMeters,
    required double speedMs,
    required double timeDeltaSec,
    required double gpsGapDurationSec,
  }) {
    if (gpsGapDurationSec > kGpsGapThresholdSec || accuracyMeters > 30.0) {
      return GpsConfidence.low;
    }
    if (accuracyMeters > 15.0 || timeDeltaSec > 2.5 || speedMs <= 0.4) {
      return GpsConfidence.medium;
    }
    return GpsConfidence.high;
  }

  LatLng _smoothPoint({
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required LatLng? previousSmoothedPoint,
    required GpsConfidence confidence,
    required String activityType,
    required bool isStationary,
    required double acceptedDelta,
    required double accuracyMeters,
    required double speedMs,
    required double timeDeltaSec,
    required double gpsGapDurationSec,
    required double? sensorHeadingDeg,
    required bool resetAnchor,
    required bool researchMotion,
  }) {
    final validHeading =
        sensorHeadingDeg != null &&
            sensorHeadingDeg.isFinite &&
            sensorHeadingDeg >= 0 &&
            sensorHeadingDeg < 360
        ? sensorHeadingDeg
        : null;
    if (resetAnchor ||
        previousSmoothedPoint == null ||
        gpsGapDurationSec > kGpsGapThresholdSec) {
      if (algorithm == GpsFilterAlgorithm.caramaschiWalkingCv) {
        reset();
        _walkingKalman.update(
          position: acceptedPoint,
          capturedAt: _walkingKalmanTime,
          reportedAccuracyMeters: accuracyMeters,
        );
      } else if (algorithm == GpsFilterAlgorithm.oneEuro) {
        reset();
        _oneEuro.update(acceptedPoint, _oneEuroTime);
        _oneEuroAnchored = true;
      } else if (algorithm == GpsFilterAlgorithm.traceletCv) {
        reset();
        _traceletCv.update(
          point: acceptedPoint,
          timestampMs: _traceletTimestampMs,
          accuracyMeters: accuracyMeters,
        );
      } else if (algorithm == GpsFilterAlgorithm.cartesianCv) {
        reset();
        _cartesian.update(
          point: acceptedPoint,
          timestamp: _cartesianTime,
          accuracyMeters: accuracyMeters,
        );
      } else if (algorithm != GpsFilterAlgorithm.acceptedGnss) {
        _ekf.reset();
        _ekf.init(
          initialPoint: acceptedPoint,
          initialAccuracyMeters: accuracyMeters,
          initialSpeedMs: speedMs.isFinite && speedMs >= 0 ? speedMs : 0,
          initialHeadingDeg: researchMotion ? validHeading : null,
        );
      }
      return acceptedPoint;
    }

    if (algorithm == GpsFilterAlgorithm.caramaschiWalkingCv) {
      if (!timeDeltaSec.isFinite || timeDeltaSec <= 0) {
        return previousSmoothedPoint;
      }
      _walkingKalmanTime = _walkingKalmanTime.add(
        Duration(microseconds: (timeDeltaSec * 1e6).round()),
      );
      return _walkingKalman.update(
            position: acceptedPoint,
            capturedAt: _walkingKalmanTime,
            reportedAccuracyMeters: accuracyMeters,
          ) ??
          previousSmoothedPoint;
    }

    if (algorithm == GpsFilterAlgorithm.oneEuro) {
      if (!timeDeltaSec.isFinite || timeDeltaSec <= 0) {
        return previousSmoothedPoint;
      }
      if (!_oneEuroAnchored) {
        _oneEuro.update(
          previousAcceptedPoint ?? previousSmoothedPoint,
          _oneEuroTime,
        );
        _oneEuroAnchored = true;
      }
      _oneEuroTime = _oneEuroTime.add(
        Duration(microseconds: (timeDeltaSec * 1e6).round()),
      );
      return _oneEuro.update(acceptedPoint, _oneEuroTime) ??
          previousSmoothedPoint;
    }

    if (algorithm == GpsFilterAlgorithm.traceletCv) {
      // Preserve reference filtering with the actual interval between fixes.
      // No previously tuned EKF/AEKF or fixed-alpha coefficients enter here.
      _traceletTimestampMs += (timeDeltaSec * 1000).round();
      return _traceletCv.update(
        point: acceptedPoint,
        accuracyMeters: accuracyMeters,
        timestampMs: _traceletTimestampMs,
      );
    }

    final freezeMarker =
        isStationary && acceptedDelta < _stationaryFreezeMeters(activityType);
    if (freezeMarker && !researchMotion) {
      return previousSmoothedPoint;
    }

    if (algorithm == GpsFilterAlgorithm.acceptedGnss) {
      return freezeMarker ? previousSmoothedPoint : acceptedPoint;
    }
    if (algorithm == GpsFilterAlgorithm.cartesianCv) {
      _cartesianTime = _cartesianTime.add(
        Duration(microseconds: (timeDeltaSec * 1e6).round()),
      );
      final estimate = _cartesian.update(
        point: acceptedPoint,
        timestamp: _cartesianTime,
        accuracyMeters: accuracyMeters,
      );
      return freezeMarker ? previousSmoothedPoint : estimate.position;
    }

    if (algorithm == GpsFilterAlgorithm.fixedAlpha) {
      return _smoothPointFixedAlpha(
        acceptedPoint: acceptedPoint,
        previousAcceptedPoint: previousAcceptedPoint,
        previousSmoothedPoint: previousSmoothedPoint,
        confidence: confidence,
        acceptedDelta: acceptedDelta,
      );
    }

    // Default: 4-State Extended Kalman Filter (EKF) Core
    final estimate = _smoothPointEkf(
      acceptedPoint: acceptedPoint,
      previousAcceptedPoint: previousAcceptedPoint,
      accuracyMeters: accuracyMeters,
      speedMs: speedMs,
      timeDeltaSec: timeDeltaSec,
      activityType: activityType,
      sensorHeadingDeg: researchMotion ? validHeading : null,
      researchMotion: researchMotion,
      acceptedDelta: acceptedDelta,
    );
    // Update filter time even while freezing the stationary display marker.
    return freezeMarker ? previousSmoothedPoint : estimate;
  }

  LatLng _smoothPointEkf({
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required double accuracyMeters,
    required double speedMs,
    required double timeDeltaSec,
    required String activityType,
    required double? sensorHeadingDeg,
    required bool researchMotion,
    required double acceptedDelta,
  }) {
    // Noisy coordinate-derived heading is unreliable over short displacements.
    final headingDeg =
        sensorHeadingDeg ??
        (previousAcceptedPoint != null &&
                (!researchMotion || acceptedDelta >= 2.0)
            ? _bearing(previousAcceptedPoint, acceptedPoint)
            : null);

    final estimate = _ekf.update(
      measurementPoint: acceptedPoint,
      accuracyMeters: accuracyMeters,
      timeDeltaSec: timeDeltaSec,
      speedMs: speedMs.isFinite && speedMs >= 0.0 ? speedMs : null,
      headingDeg: headingDeg,
      activityType: activityType,
    );

    if (enableShadowMode &&
        estimate.correctionQuality != null &&
        estimate.correctionQuality != GnssCorrectionQuality.nominal) {
      debugPrint(
        '[GPS-P02-SHADOW] quality=${estimate.correctionQuality!.name} '
        'NIS=${estimate.mahalanobisDistanceSq}',
      );
    }
    return estimate.position;
  }

  LatLng _smoothPointFixedAlpha({
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required LatLng previousSmoothedPoint,
    required GpsConfidence confidence,
    required double acceptedDelta,
  }) {
    var alpha = switch (confidence) {
      GpsConfidence.high => 0.72,
      GpsConfidence.medium => 0.52,
      GpsConfidence.low => 0.34,
    };

    if (previousAcceptedPoint != null) {
      final turnDelta = _bearingDelta(
        _bearing(previousAcceptedPoint, acceptedPoint),
        _bearing(previousSmoothedPoint, acceptedPoint),
      );
      if (turnDelta > 28.0 && acceptedDelta > 4.0) {
        alpha = math.max(alpha, 0.82);
      }
    }

    return LatLng(
      previousSmoothedPoint.latitude * (1 - alpha) +
          acceptedPoint.latitude * alpha,
      previousSmoothedPoint.longitude * (1 - alpha) +
          acceptedPoint.longitude * alpha,
    );
  }

  double _bearingDelta(double a, double b) {
    final delta = (a - b).abs();
    return delta > 180 ? 360 - delta : delta;
  }

  double _minAppendDistanceMeters(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'walking':
        return 2.0;
      case 'cycling':
        return 4.0;
      case 'running':
      default:
        return 2.5;
    }
  }

  double _stationaryRadiusMeters(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'walking':
        return 2.2;
      case 'cycling':
        return 3.5;
      case 'running':
      default:
        return 2.6;
    }
  }

  double _stationaryFreezeMeters(String activityType) {
    switch (activityType.toLowerCase()) {
      case 'walking':
        return 1.6;
      case 'cycling':
        return 2.5;
      case 'running':
      default:
        return 2.0;
    }
  }

  double _bearing(LatLng from, LatLng to) {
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
}
