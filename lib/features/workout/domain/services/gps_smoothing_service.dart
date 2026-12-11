import 'dart:math' as math;
import 'adaptive/selected_outdoor_filters.dart';
import 'package:flutter/foundation.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/gnss_correction_models.dart';

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/extended_kalman_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/innovation_adaptive_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/adaptive_gnss_correction_engine.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/gnss_correction_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/kalman/tracelet_position_kalman.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/one_euro_filter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:latlong2/latlong.dart';

const Distance _gpsDistance = Distance();
const Distance _preciseGpsDistance = Distance(roundResult: false);

class GpsSmoothingUpdate {
  final LatLng smoothedPoint;
  final bool shouldAppendRoutePoint;
  final bool isStationary;
  final GpsConfidence confidence;
  final double? speedDistanceMeters;
  final double? filteredSpeedMs;

  /// False for a predict-only EKF result; it cannot support GPS distance.
  final bool isMeasurementApplied;

  const GpsSmoothingUpdate({
    required this.smoothedPoint,
    required this.shouldAppendRoutePoint,
    required this.isStationary,
    required this.confidence,
    this.speedDistanceMeters,
    this.filteredSpeedMs,
    this.isMeasurementApplied = true,
  });
}

/// Filter algorithm selection for GPS trajectory smoothing.
enum GpsFilterAlgorithm {
  caramaschi1d,
  adaptiveIirSpeed,
  bicycleCausal,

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
}

class GpsSmoothingService {
  final GpsFilterAlgorithm algorithm;
  final ExtendedKalmanFilter _ekf;
  final IGnssCorrectionEngine? _gnssCorrectionEngine;
  final bool enableGnssCorrection;
  final bool enableShadowMode;
  final bool _p02BearingLedger;

  /// P02 uses the exclusive live-distance ledger.
  bool get usesP02BearingLedger =>
      _p02BearingLedger &&
      algorithm == GpsFilterAlgorithm.ekf4State &&
      enableGnssCorrection;

  late final _cartesian = InnovationAdaptiveKalmanFilter(
    enableIae: false,
    enableIgg3: false,
  );
  final _traceletCv = TraceletPositionKalman();
  final _walking = CaramaschiWalkingFilter();
  final _running = AdaptiveIirRunningSpeed();

  bool get usesSelectedDistance =>
      usesP02BearingLedger ||
      algorithm == GpsFilterAlgorithm.caramaschi1d ||
      algorithm == GpsFilterAlgorithm.adaptiveIirSpeed ||
      algorithm == GpsFilterAlgorithm.bicycleCausal ||
      algorithm == GpsFilterAlgorithm.oneEuro;
  final _oneEuro = OneEuroGpsFilter(aetronOneEuroParameters);
  DateTime _oneEuroTime = _cartesianOrigin;
  bool _oneEuroAnchored = false;
  int _traceletTimestampMs = 0;
  static final _cartesianOrigin = DateTime.fromMillisecondsSinceEpoch(
    0,
    isUtc: true,
  );
  DateTime _cartesianTime = _cartesianOrigin;
  LatLng? _bearingAnchorPoint;

  /// Duration after which a GPS absence is treated as a major blackout gap.
  static const double kGpsGapThresholdSec = 5.0;

  factory GpsSmoothingService({
    ExtendedKalmanFilter? ekf,
    GpsFilterAlgorithm? algorithm,
    IGnssCorrectionEngine? gnssCorrectionEngine,
    bool? enableGnssCorrection,
    bool? enableShadowMode,
    bool p02BearingLedger = false,
  }) {
    final resolvedAlgo =
        algorithm ??
        (kGpsFilterAlgoConfig.toLowerCase() == 'fixedalpha'
            ? GpsFilterAlgorithm.fixedAlpha
            : GpsFilterAlgorithm.ekf4State);
    final resolvedCorrection = enableGnssCorrection ?? kEnableGnssCorrection;
    final resolvedShadow = enableShadowMode ?? kEnableGnssCorrectionShadowMode;
    final sharedEngine =
        gnssCorrectionEngine ??
        ekf?.gnssCorrectionEngine ??
        ((resolvedCorrection || resolvedShadow)
            ? AdaptiveGnssCorrectionEngine()
            : null);
    final resolvedEkf =
        ekf ??
        ExtendedKalmanFilter(
          processPosStd: 0.6,
          processSpeedStd: 1.2,
          processHeadingStd: 0.5,
          gnssCorrectionEngine: sharedEngine,
          enableGnssCorrection: resolvedCorrection,
          enableShadowMode: resolvedShadow,
        );
    return GpsSmoothingService._internal(
      algorithm: resolvedAlgo,
      enableGnssCorrection: resolvedCorrection,
      enableShadowMode: resolvedShadow,
      p02BearingLedger: p02BearingLedger,
      gnssCorrectionEngine: sharedEngine,
      ekf: resolvedEkf,
    );
  }

  GpsSmoothingService._internal({
    required this.algorithm,
    required this.enableGnssCorrection,
    required this.enableShadowMode,
    required bool p02BearingLedger,
    required IGnssCorrectionEngine? gnssCorrectionEngine,
    required ExtendedKalmanFilter ekf,
  }) : _p02BearingLedger = p02BearingLedger,
       _gnssCorrectionEngine = gnssCorrectionEngine,
       _ekf = ekf;

  /// Production: P01 + EKF/P02. Historical filters are explicit opt-ins.
  factory GpsSmoothingService.forActivity(
    String activityType, {
    bool useDecemberBaseline = const bool.fromEnvironment(
      'AETRON_USE_DECEMBER_GPS',
    ),
  }) {
    if (!useDecemberBaseline &&
        !kReleaseMode &&
        const bool.hasEnvironment('FLOWFIT_GPS_FILTER_ALGO')) {
      return GpsSmoothingService();
    }
    if (!useDecemberBaseline &&
        const [
          'walking',
          'running',
          'cycling',
        ].contains(activityType.toLowerCase())) {
      return GpsSmoothingService(
        algorithm: GpsFilterAlgorithm.ekf4State,
        enableGnssCorrection: true,
        enableShadowMode: false,
        p02BearingLedger: true,
      );
    }
    return GpsSmoothingService(
      algorithm: switch (activityType.toLowerCase()) {
        'walking' => GpsFilterAlgorithm.caramaschi1d,
        'cycling' => GpsFilterAlgorithm.bicycleCausal,
        _ => GpsFilterAlgorithm.adaptiveIirSpeed,
      },
      enableGnssCorrection: false,
      enableShadowMode: false,
    );
  }

  /// Human-readable identifier of the active smoothing algorithm.
  String get algorithmName => switch (algorithm) {
    GpsFilterAlgorithm.caramaschi1d => 'caramaschi_1d_causal_adaptation_v1',
    GpsFilterAlgorithm.adaptiveIirSpeed => 'adaptive_iir_speed_butterworth_v1',
    GpsFilterAlgorithm.bicycleCausal =>
      'lissner_huber_causal_quality_subset_v1',
    GpsFilterAlgorithm.ekf4State =>
      usesP02BearingLedger
          ? 'aekf_4state_p02_bearing_ledger_v1'
          : enableGnssCorrection
          ? 'aekf_4state'
          : 'ekf_4state',
    GpsFilterAlgorithm.fixedAlpha => 'fixed_alpha',
    GpsFilterAlgorithm.acceptedGnss => 'accepted_gnss',
    GpsFilterAlgorithm.cartesianCv => 'cartesian_cv',
    GpsFilterAlgorithm.traceletCv => 'tracelet_cv_kalman_0f392370',
    GpsFilterAlgorithm.oneEuro => 'one_euro_m025_b0_d1',
  };

  void anchorRunningSpeed(double observation) => _running.anchor(observation);

  /// Seeds active filter state at an admitted initial or reset GPS anchor.
  void seedAnchor({
    required LatLng point,
    double accuracyMeters = 5.0,
    double speedMs = 0.0,
    double? headingDeg,
  }) {
    reset();
    _bearingAnchorPoint = point;
    if (algorithm == GpsFilterAlgorithm.caramaschi1d) {
      _walking.update(point, accuracyMeters, 0);
      return;
    }
    if (algorithm == GpsFilterAlgorithm.adaptiveIirSpeed ||
        algorithm == GpsFilterAlgorithm.bicycleCausal) {
      _running.anchor(speedMs);
      return;
    }
    if (algorithm == GpsFilterAlgorithm.oneEuro) {
      _oneEuro.update(point, _oneEuroTime);
      _oneEuroAnchored = true;
      return;
    }
    if (algorithm == GpsFilterAlgorithm.traceletCv) {
      _traceletCv.update(
        point: point,
        accuracyMeters: accuracyMeters,
        timestampMs: _traceletTimestampMs,
      );
      return;
    }
    if (algorithm == GpsFilterAlgorithm.cartesianCv) {
      _cartesian.update(
        point: point,
        timestamp: _cartesianTime,
        accuracyMeters: accuracyMeters,
      );
      return;
    }
    // Defer 4-state EKF initialization until the first moving segment can
    // provide a real displacement bearing instead of a zero-velocity prior.
  }

  /// Resets filter state (e.g. at workout start, mode flip, or after long GPS blackout)
  void reset() {
    _bearingAnchorPoint = null;
    _walking.reset();
    _running.reset();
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
    if (!identical(_ekf.gnssCorrectionEngine, _gnssCorrectionEngine)) {
      _gnssCorrectionEngine?.reset();
    }
  }

  GpsSmoothingUpdate smoothAcceptedPoint({
    required String activityType,
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required LatLng? previousSmoothedPoint,
    required LatLng? lastSmoothedRoutePoint,
    required double accuracyMeters,
    required double speedMs,
    double? speedAccuracyMs,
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
    // The selected P02 path shares filtered geometry with the distance ledger.
    // Holding its marker despite a positive resolved speed accumulates several
    // short walking edges into one apparent acceleration spike on release.
    // Use the reported speed uncertainty, when available, to distinguish this
    // case from a drift-sized displacement with an unresolved speed. The
    // kinematic ledger still decides whether each resulting edge is admissible.
    final hasResolvedPositiveSpeed =
        usesP02BearingLedger &&
        speedAccuracyMs != null &&
        speedAccuracyMs.isFinite &&
        speedAccuracyMs > 0 &&
        speedMs.isFinite &&
        speedMs > speedAccuracyMs;
    final isStationary =
        previousAcceptedPoint != null &&
        !hasResolvedPositiveSpeed &&
        gpsGapDurationSec <= 0 &&
        acceptedDelta <= _stationaryRadiusMeters(activityType) &&
        (researchMotion || usesSelectedDistance
            ? (speedMs.isFinite && speedMs >= 0
                  ? speedMs <= 0.8
                  : timeDeltaSec > 0 && acceptedDelta / timeDeltaSec <= 0.8)
            : (speedMs <= 0.8 || timeDeltaSec >= 1.0));

    final filtered = _smoothPoint(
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
      // Match the bearing-fallback arm rather than assuming native course
      // accuracy; preserve native heading in the raw recording.
      sensorHeadingDeg: usesP02BearingLedger ? null : sensorHeadingDeg,
      resetAnchor: resetAnchor,
      researchMotion: researchMotion,
    );
    // A predict-only EKF state is not a measured route or distance sample.
    final smoothedPoint = filtered.isMeasurementApplied
        ? filtered.point
        : previousSmoothedPoint ?? acceptedPoint;

    final appendThreshold = _minAppendDistanceMeters(activityType);
    final routeDelta = lastSmoothedRoutePoint == null
        ? double.infinity
        : _gpsDistance.distance(lastSmoothedRoutePoint, smoothedPoint);
    final shouldAppendRoutePoint =
        filtered.isMeasurementApplied &&
        (usesP02BearingLedger
            ? (!isStationary ||
                  resetAnchor ||
                  gpsGapDurationSec > kGpsGapThresholdSec ||
                  lastSmoothedRoutePoint == null)
            : (usesSelectedDistance ||
                  resetAnchor ||
                  gpsGapDurationSec > kGpsGapThresholdSec ||
                  lastSmoothedRoutePoint == null ||
                  (!isStationary &&
                      routeDelta >= appendThreshold &&
                      confidence != GpsConfidence.low)));

    final speedDistance =
        algorithm == GpsFilterAlgorithm.adaptiveIirSpeed &&
            !resetAnchor &&
            gpsGapDurationSec == 0
        ? _running.update(speedMs, timeDeltaSec)
        : null;
    return GpsSmoothingUpdate(
      filteredSpeedMs: algorithm == GpsFilterAlgorithm.adaptiveIirSpeed
          ? _running.speed
          : null,
      smoothedPoint: smoothedPoint,
      shouldAppendRoutePoint: shouldAppendRoutePoint,
      isStationary: isStationary,
      confidence: confidence,
      speedDistanceMeters: speedDistance,
      isMeasurementApplied: filtered.isMeasurementApplied,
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

  ({LatLng point, bool isMeasurementApplied}) _smoothPoint({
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
    if (algorithm == GpsFilterAlgorithm.caramaschi1d) {
      if (resetAnchor ||
          previousSmoothedPoint == null ||
          gpsGapDurationSec > 0) {
        _walking.reset();
      }
      // Seed with the actual previous accepted fix, never an invented position.
      if (!_walking.isInitialized &&
          previousSmoothedPoint != null &&
          previousAcceptedPoint != null &&
          !resetAnchor &&
          gpsGapDurationSec == 0) {
        _walking.update(previousAcceptedPoint, accuracyMeters, 0);
      }
      return (
        point: _walking.update(acceptedPoint, accuracyMeters, timeDeltaSec),
        isMeasurementApplied: true,
      );
    }
    if (algorithm == GpsFilterAlgorithm.adaptiveIirSpeed ||
        algorithm == GpsFilterAlgorithm.bicycleCausal) {
      if (resetAnchor || gpsGapDurationSec > 0) _running.anchor(speedMs);
      // Running filters speed, never latitude/longitude. Cycling retains the
      // admitted raw geometry; the offline Gaussian smoother is not causal.
      return (point: acceptedPoint, isMeasurementApplied: true);
    }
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
      _bearingAnchorPoint = acceptedPoint;
      if (algorithm == GpsFilterAlgorithm.oneEuro) {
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
      return (point: acceptedPoint, isMeasurementApplied: true);
    }

    if (algorithm == GpsFilterAlgorithm.oneEuro) {
      if (!timeDeltaSec.isFinite || timeDeltaSec <= 0) {
        return (point: previousSmoothedPoint, isMeasurementApplied: true);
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
      final point = _oneEuro.update(acceptedPoint, _oneEuroTime);
      return (
        point: point ?? previousSmoothedPoint,
        isMeasurementApplied: true,
      );
    }

    if (algorithm == GpsFilterAlgorithm.traceletCv) {
      // Preserve reference filtering with the actual interval between fixes.
      // No previously tuned EKF/AEKF or fixed-alpha coefficients enter here.
      _traceletTimestampMs += (timeDeltaSec * 1000).round();
      return (
        point: _traceletCv.update(
          point: acceptedPoint,
          accuracyMeters: accuracyMeters,
          timestampMs: _traceletTimestampMs,
        ),
        isMeasurementApplied: true,
      );
    }

    final freezeMarker =
        isStationary && acceptedDelta < _stationaryFreezeMeters(activityType);
    if (freezeMarker && !researchMotion) {
      return (point: previousSmoothedPoint, isMeasurementApplied: true);
    }

    if (algorithm == GpsFilterAlgorithm.acceptedGnss) {
      return (
        point: freezeMarker ? previousSmoothedPoint : acceptedPoint,
        isMeasurementApplied: true,
      );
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
      return (
        point: freezeMarker ? previousSmoothedPoint : estimate.position,
        isMeasurementApplied: true,
      );
    }

    if (algorithm == GpsFilterAlgorithm.fixedAlpha) {
      return (
        point: _smoothPointFixedAlpha(
          acceptedPoint: acceptedPoint,
          previousAcceptedPoint: previousAcceptedPoint,
          previousSmoothedPoint: previousSmoothedPoint,
          confidence: confidence,
          acceptedDelta: acceptedDelta,
        ),
        isMeasurementApplied: true,
      );
    }

    // Default: 4-State Extended Kalman Filter (EKF) Core
    final estimate = _smoothPointEkf(
      acceptedPoint: acceptedPoint,
      previousAcceptedPoint: previousAcceptedPoint,
      accuracyMeters: accuracyMeters,
      speedMs: (freezeMarker && usesP02BearingLedger) ? 0.0 : speedMs,
      timeDeltaSec: timeDeltaSec,
      activityType: activityType,
      sensorHeadingDeg: researchMotion ? validHeading : null,
      researchMotion: researchMotion,
      acceptedDelta: acceptedDelta,
      isStationary: isStationary,
      freezeMarker: freezeMarker,
    );
    // Update filter time even while freezing the stationary display marker.
    return (
      point: freezeMarker ? previousSmoothedPoint : estimate.position,
      isMeasurementApplied: estimate.isMeasurementApplied,
    );
  }

  EkfEstimate _smoothPointEkf({
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required double accuracyMeters,
    required double speedMs,
    required double timeDeltaSec,
    required String activityType,
    required double? sensorHeadingDeg,
    required bool researchMotion,
    required double acceptedDelta,
    required bool isStationary,
    required bool freezeMarker,
  }) {
    // Accumulate sub-2m displacements across high-rate/slow fixes so valid
    // movement still supplies EKF heading updates without short-segment noise.
    double? headingDeg = sensorHeadingDeg;
    if (headingDeg == null) {
      if (usesP02BearingLedger) {
        if (isStationary || freezeMarker) {
          _bearingAnchorPoint = acceptedPoint;
        } else {
          final anchor = _bearingAnchorPoint ?? previousAcceptedPoint;
          if (anchor != null) {
            final cumulativeDisplacement = _preciseGpsDistance.distance(
              anchor,
              acceptedPoint,
            );
            if (cumulativeDisplacement >= 2.0) {
              headingDeg = _bearing(anchor, acceptedPoint);
              _bearingAnchorPoint = acceptedPoint;
            }
          } else {
            _bearingAnchorPoint = acceptedPoint;
          }
        }
      } else if (previousAcceptedPoint != null &&
          (!researchMotion || acceptedDelta >= 2.0)) {
        headingDeg = _bearing(previousAcceptedPoint, acceptedPoint);
      }
    }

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
    return estimate;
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
