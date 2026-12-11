import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/ekf/matrix_math_4x4.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/gnss_correction_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gnss_correction/gnss_correction_models.dart';
import 'package:latlong2/latlong.dart';

/// Output estimation from an EKF update cycle
class EkfEstimate {
  final LatLng position;
  final double speedMs;
  final double headingDeg;
  final double positionVariance;
  final GnssCorrectionQuality? correctionQuality;
  final double? mahalanobisDistanceSq;
  final bool isMeasurementApplied;

  const EkfEstimate({
    required this.position,
    required this.speedMs,
    required this.headingDeg,
    required this.positionVariance,
    this.correctionQuality,
    this.mahalanobisDistanceSq,
    this.isMeasurementApplied = true,
  });
}

/// 4-State Extended Kalman Filter for real-time mobile GPS tracking.
///
/// State vector:
/// x = [ px,   (local East in meters)
///       py,   (local North in meters)
///       v,    (speed along track in m/s)
///       θ ]   (heading in radians, clockwise from North)
class ExtendedKalmanFilter {
  EquirectangularProjection? _projection;

  // State vector x: [px, py, v, theta]
  final Float64List _x = Float64List(4);

  // Error covariance matrix P (4x4)
  Matrix4x4 _p = Matrix4x4.identity();

  // Process noise standard deviations
  final double processPosStd; // meters/sec
  final double processSpeedStd; // m/s^2
  final double processHeadingStd; // rad/s

  // Phase 2 (P02) GNSS correction coupling
  final IGnssCorrectionEngine? gnssCorrectionEngine;
  final bool enableGnssCorrection;
  final bool enableShadowMode;
  final String activityType;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  ExtendedKalmanFilter({
    this.processPosStd = 0.5,
    this.processSpeedStd = 1.2,
    this.processHeadingStd = 0.35,
    this.gnssCorrectionEngine,
    this.enableGnssCorrection = kEnableGnssCorrection,
    this.enableShadowMode = kEnableGnssCorrectionShadowMode,
    this.activityType = 'running',
  });

  /// Re-seeds or initializes the filter with an initial anchor point.
  void init({
    required LatLng initialPoint,
    double initialAccuracyMeters = 5.0,
    double initialSpeedMs = 0.0,
    double? initialHeadingDeg,
    bool resetCorrectionEngine = true,
  }) {
    final safeAcc =
        (initialAccuracyMeters.isFinite && initialAccuracyMeters > 0.0)
        ? initialAccuracyMeters.clamp(1.0, 500.0)
        : 5.0;
    final safeSpeed = (initialSpeedMs.isFinite && initialSpeedMs >= 0.0)
        ? initialSpeedMs
        : 0.0;
    final hasHeading =
        initialHeadingDeg != null &&
        initialHeadingDeg.isFinite &&
        initialHeadingDeg >= 0.0;

    _projection = EquirectangularProjection(initialPoint);
    _x[0] = 0.0; // px
    _x[1] = 0.0; // py
    // Avoid projecting unmeasured velocity along an arbitrary 0° North axis
    // until a valid heading is available.
    _x[2] = hasHeading ? safeSpeed : 0.0;

    final headingDeg = hasHeading ? (initialHeadingDeg % 360.0) : 0.0;
    _x[3] = EquirectangularProjection.normalizeAngleRad(
      headingDeg * EquirectangularProjection.degToRad,
    );

    final posVar = math.max(2.25, safeAcc * safeAcc);
    _p = Matrix4x4.diagonal(
      posVar,
      posVar,
      4.0, // initial speed variance (2 m/s std)
      hasHeading ? 1.0 : math.pi * math.pi, // wide prior when heading unknown
    );
    if (resetCorrectionEngine) {
      gnssCorrectionEngine?.reset();
    }
    _initialized = true;
  }

  /// Resets filter state (e.g. after long GPS blackout > 5s)
  void reset() {
    _initialized = false;
    _projection = null;
    _x.fillRange(0, 4, 0.0);
    _p = Matrix4x4.identity();
    gnssCorrectionEngine?.reset();
  }

  /// Performs Predict-only cycle when GPS measurement is unavailable, rejected, or invalid.
  EkfEstimate predictOnly({required double timeDeltaSec}) {
    if (!_initialized || _projection == null) {
      throw StateError('Cannot predict without initialization');
    }
    final dt = (timeDeltaSec.isFinite && timeDeltaSec > 0.0)
        ? timeDeltaSec.clamp(0.05, 5.0)
        : 1.0;

    _predict(dt);

    if (_x[2] < 0.0) _x[2] = 0.0;
    _x[3] = EquirectangularProjection.normalizeAngleRad(_x[3]);

    final estimatedLatLng = _projection!.unproject(_x[0], _x[1]);
    final estimatedHeadingDeg = EquirectangularProjection.normalizeAngleDeg(
      _x[3] * EquirectangularProjection.radToDeg,
    );
    final posVariance = (_p.get(0, 0) + _p.get(1, 1)) / 2.0;

    return EkfEstimate(
      position: estimatedLatLng,
      speedMs: _x[2],
      headingDeg: estimatedHeadingDeg,
      positionVariance: posVariance,
      correctionQuality: GnssCorrectionQuality.nominal,
      mahalanobisDistanceSq: null,
      isMeasurementApplied: false,
    );
  }

  /// Performs Predict-Update cycle for a new accepted GPS measurement.
  ///
  /// - [measurementPoint]: raw accepted GPS LatLng
  /// - [accuracyMeters]: GPS reported horizontal accuracy (1-sigma)
  /// - [timeDeltaSec]: elapsed seconds since last update
  /// - [speedMs]: device measured GPS speed (optional)
  /// - [headingDeg]: device measured GPS heading in degrees (optional)
  /// - [activityType]: athletic sport modality for kinematic thresholds (optional)
  EkfEstimate update({
    required LatLng measurementPoint,
    required double accuracyMeters,
    required double timeDeltaSec,
    double? speedMs,
    double? headingDeg,
    String? activityType,
  }) {
    // Robust input validation and sanitization
    if (!measurementPoint.latitude.isFinite ||
        !measurementPoint.longitude.isFinite ||
        measurementPoint.latitude.abs() > 90.0 ||
        measurementPoint.longitude.abs() > 180.0 ||
        !accuracyMeters.isFinite ||
        accuracyMeters <= 0.0) {
      if (!_initialized) {
        return EkfEstimate(
          position: measurementPoint,
          speedMs: 0.0,
          headingDeg: 0.0,
          positionVariance: 50.0,
          correctionQuality: GnssCorrectionQuality.multipathRejected,
          isMeasurementApplied: false,
        );
      }
      return predictOnly(timeDeltaSec: timeDeltaSec);
    }

    if (!_initialized || _projection == null) {
      init(
        initialPoint: measurementPoint,
        initialAccuracyMeters: accuracyMeters,
        initialSpeedMs: speedMs ?? 0.0,
        initialHeadingDeg: headingDeg,
      );
      return EkfEstimate(
        position: measurementPoint,
        speedMs: _x[2],
        headingDeg: EquirectangularProjection.normalizeAngleDeg(
          _x[3] * EquirectangularProjection.radToDeg,
        ),
        positionVariance: accuracyMeters * accuracyMeters,
        correctionQuality: GnssCorrectionQuality.nominal,
        mahalanobisDistanceSq: 0.0,
        isMeasurementApplied: true,
      );
    }

    final dt = (timeDeltaSec.isFinite && timeDeltaSec > 0.0)
        ? timeDeltaSec.clamp(0.05, 5.0)
        : 1.0;

    // 1. PREDICT STEP: x_k|k-1 = f(x_k-1, dt)
    _predict(dt);

    var effectiveAccuracy = accuracyMeters;
    var effectiveHeading = headingDeg;
    var shouldApplyMeasurement = true;
    GnssCorrectionQuality? correctionQuality;
    double? mahalanobisDistanceSq;

    // P02 Innovation Testing & Adaptive Correction against filter prior state (x_k|k-1, P_k|k-1)
    if ((enableGnssCorrection || enableShadowMode) &&
        gnssCorrectionEngine != null) {
      final predLatLng = _projection!.unproject(_x[0], _x[1]);
      final predHeadingDeg = EquirectangularProjection.normalizeAngleDeg(
        _x[3] * EquirectangularProjection.radToDeg,
      );
      final p00 = _p.get(0, 0); // East variance
      final p11 = _p.get(1, 1); // North variance
      final p01 = _p.get(0, 1); // EN covariance

      final corr = gnssCorrectionEngine!.correctMeasurement(
        measurementPoint: measurementPoint,
        reportedAccuracyMeters: accuracyMeters,
        timeDeltaSec: dt,
        reportedSpeedMs: speedMs ?? _x[2],
        reportedHeadingDeg: headingDeg,
        predictedPosition: predLatLng,
        predictedHeadingDeg: predHeadingDeg,
        predictedPosVariance: (p00 + p11) * 0.5,
        predictedPosVarianceEast: p00,
        predictedPosVarianceNorth: p11,
        predictedPosCovarianceEN: p01,
        activityType: activityType ?? this.activityType,
      );

      correctionQuality = corr.quality;
      mahalanobisDistanceSq = corr.mahalanobisDistanceSq;

      if (enableGnssCorrection) {
        if (!corr.isAccepted) {
          // Critical multipath jump rejected (d_M^2 > 13.816)
          shouldApplyMeasurement = false;
        } else if (corr.shouldReanchor) {
          // Sustained abrupt shift established a real new trajectory anchor;
          // re-initialize filter cleanly rather than dragging stale velocity/P.
          final safeReanchorSpeed =
              (speedMs != null && speedMs.isFinite && speedMs >= 0.0)
              ? speedMs
              : 0.0;
          init(
            initialPoint: measurementPoint,
            initialAccuracyMeters: math.max(1.5, accuracyMeters),
            initialSpeedMs: safeReanchorSpeed,
            initialHeadingDeg: corr.effectiveHeadingDeg,
            resetCorrectionEngine: false,
          );
          final estimatedLatLng = _projection!.unproject(_x[0], _x[1]);
          final estimatedHeadingDeg =
              EquirectangularProjection.normalizeAngleDeg(
                _x[3] * EquirectangularProjection.radToDeg,
              );
          final posVariance = (_p.get(0, 0) + _p.get(1, 1)) / 2.0;
          return EkfEstimate(
            position: estimatedLatLng,
            speedMs: _x[2],
            headingDeg: estimatedHeadingDeg,
            positionVariance: posVariance,
            correctionQuality: correctionQuality,
            mahalanobisDistanceSq: mahalanobisDistanceSq,
            isMeasurementApplied: true,
          );
        } else {
          effectiveAccuracy = corr.effectiveAccuracyMeters;
          effectiveHeading = corr.effectiveHeadingDeg;
          if (corr.headingProcessNoiseMultiplier > 1.0) {
            // Add extra maneuver heading process noise delta Q_theta linearly [Li & Jilkov 2003; Groves 2013]
            // rather than geometrically multiplying posterior covariance P33 across consecutive epochs.
            final extraHeadingQ =
                (processHeadingStd * processHeadingStd * dt) *
                (corr.headingProcessNoiseMultiplier - 1.0);
            _p.set(3, 3, _p.get(3, 3) + extraHeadingQ);
          }
        }
      }
    }

    // 2. UPDATE STEP: calculate Kalman gain K and update with GPS measurement (if accepted)
    if (shouldApplyMeasurement) {
      _updateMeasurement(
        measurementPoint: measurementPoint,
        accuracyMeters: effectiveAccuracy,
        speedMs: speedMs,
        headingDeg: effectiveHeading,
        dt: dt,
      );
    }

    // Ensure speed non-negative
    if (_x[2] < 0.0) _x[2] = 0.0;
    _x[3] = EquirectangularProjection.normalizeAngleRad(_x[3]);

    final estimatedLatLng = _projection!.unproject(_x[0], _x[1]);
    final estimatedHeadingDeg = EquirectangularProjection.normalizeAngleDeg(
      _x[3] * EquirectangularProjection.radToDeg,
    );
    final posVariance = (_p.get(0, 0) + _p.get(1, 1)) / 2.0;

    return EkfEstimate(
      position: estimatedLatLng,
      speedMs: _x[2],
      headingDeg: estimatedHeadingDeg,
      positionVariance: posVariance,
      correctionQuality: correctionQuality,
      mahalanobisDistanceSq: mahalanobisDistanceSq,
      isMeasurementApplied: shouldApplyMeasurement,
    );
  }

  void _predict(double dt) {
    final px = _x[0];
    final py = _x[1];
    final v = _x[2];
    final theta = _x[3];

    final sinTheta = math.sin(theta);
    final cosTheta = math.cos(theta);

    // Non-linear state transition f(x, dt)
    _x[0] = px + v * sinTheta * dt;
    _x[1] = py + v * cosTheta * dt;
    // v and theta are modeled as constant velocity / heading with process noise

    // Jacobian F = df / dx
    final f = Matrix4x4.identity();
    f.set(0, 2, sinTheta * dt);
    f.set(0, 3, v * cosTheta * dt);
    f.set(1, 2, cosTheta * dt);
    f.set(1, 3, -v * sinTheta * dt);

    // Process noise covariance Q
    final qPos = processPosStd * processPosStd * dt;
    final qSpeed = processSpeedStd * processSpeedStd * dt;
    final qHeading = processHeadingStd * processHeadingStd * dt;
    final q = Matrix4x4.diagonal(qPos, qPos, qSpeed, qHeading);

    // P = F * P * F^T + Q
    final fTranspose = f.transpose();
    _p = (f * _p * fTranspose) + q;
    _p.symmetrizeAndClamp();
  }

  void _updateMeasurement({
    required LatLng measurementPoint,
    required double accuracyMeters,
    double? speedMs,
    double? headingDeg,
    required double dt,
  }) {
    final (zx, zy) = _projection!.project(measurementPoint);
    final safeAcc = (accuracyMeters.isFinite && accuracyMeters > 0.0)
        ? accuracyMeters.clamp(1.0, 500.0)
        : 10.0;
    final rPos = math.max(2.25, safeAcc * safeAcc);

    final hasValidSpeed = speedMs != null && speedMs.isFinite && speedMs >= 0.0;
    final hasValidHeading =
        headingDeg != null &&
        headingDeg.isFinite &&
        headingDeg >= 0.0 &&
        (speedMs == null || !speedMs.isFinite || speedMs > 0.6);

    final headingSpeedScale = hasValidSpeed
        ? math.max(1.0, speedMs)
        : math.max(1.0, _x[2]);
    final headingStd = (safeAcc / (headingSpeedScale * dt)).clamp(0.1, 1.25);
    final rHeading = math.max(0.04, headingStd * headingStd);

    if (hasValidSpeed && hasValidHeading) {
      // Full 4x4 measurement update: z = [zx, zy, speed, headingRad]
      final zHeadingRad = EquirectangularProjection.normalizeAngleRad(
        (headingDeg % 360.0) * EquirectangularProjection.degToRad,
      );

      const rSpeed = 1.0; // (1.0 m/s)^2
      final r = Matrix4x4.diagonal(rPos, rPos, rSpeed, rHeading);

      // S = P + R (since H = I)
      final s = _p + r;
      Matrix4x4 sInv;
      try {
        sInv = s.invert();
      } catch (_) {
        // Fallback to position-only update if 4x4 near singular
        _updatePositionOnly(zx, zy, rPos);
        return;
      }

      // K = P * S^-1
      final k = _p * sInv;

      // Innovation y = z - x
      var headingInnov = zHeadingRad - _x[3];
      headingInnov = EquirectangularProjection.normalizeAngleRad(headingInnov);

      final y = Float64List(4);
      y[0] = zx - _x[0];
      y[1] = zy - _x[1];
      y[2] = speedMs - _x[2];
      y[3] = headingInnov;

      final ky = k.multiplyVector(y);
      _x[0] += ky[0];
      _x[1] += ky[1];
      _x[2] += ky[2];
      _x[3] += ky[3];

      _updateCovariance(k, r);
    } else if (hasValidSpeed && speedMs > 0.6) {
      // 3x3 update: z = [zx, zy, speed] (when speed is above stationary deadband)
      _updatePositionAndScalar(
        zx: zx,
        zy: zy,
        rPos: rPos,
        scalarIndex: 2,
        innovation: speedMs - _x[2],
        rScalar: 1.0,
      );
    } else if (hasValidHeading) {
      // 3x3 update: z = [zx, zy, headingRad]
      final zHeadingRad = EquirectangularProjection.normalizeAngleRad(
        (headingDeg % 360.0) * EquirectangularProjection.degToRad,
      );
      _updatePositionAndScalar(
        zx: zx,
        zy: zy,
        rPos: rPos,
        scalarIndex: 3,
        innovation: EquirectangularProjection.normalizeAngleRad(
          zHeadingRad - _x[3],
        ),
        rScalar: rHeading,
      );
    } else {
      // Position-only 2x2 update: H = [1 0 0 0; 0 1 0 0]
      _updatePositionOnly(zx, zy, rPos);
    }
  }

  void _updatePositionAndScalar({
    required double zx,
    required double zy,
    required double rPos,
    required int scalarIndex,
    required double innovation,
    required double rScalar,
  }) {
    var effectiveRPos = rPos;
    var effectiveRScalar = rScalar;
    var s00 = _p.get(0, 0) + effectiveRPos;
    final s01 = _p.get(0, 1);
    final s02 = _p.get(0, scalarIndex);
    var s11 = _p.get(1, 1) + effectiveRPos;
    final s12 = _p.get(1, scalarIndex);
    var s22 = _p.get(scalarIndex, scalarIndex) + effectiveRScalar;

    double c00() => s11 * s22 - s12 * s12;
    double c01() => s02 * s12 - s01 * s22;
    double c02() => s01 * s12 - s02 * s11;
    double c11() => s00 * s22 - s02 * s02;
    double c12() => s01 * s02 - s00 * s12;
    double c22() => s00 * s11 - s01 * s01;

    var det = s00 * c00() + s01 * c01() + s02 * c02();
    if (!det.isFinite || det.abs() < 1e-12) {
      const regularizer = 1e-4;
      effectiveRPos += regularizer;
      effectiveRScalar += regularizer;
      s00 += regularizer;
      s11 += regularizer;
      s22 += regularizer;
      det = s00 * c00() + s01 * c01() + s02 * c02();
      if (!det.isFinite || det.abs() < 1e-12) {
        _updatePositionOnly(zx, zy, rPos);
        return;
      }
    }

    final invDet = 1.0 / det;
    final si00 = c00() * invDet;
    final si01 = c01() * invDet;
    final si02 = c02() * invDet;
    final si11 = c11() * invDet;
    final si12 = c12() * invDet;
    final si22 = c22() * invDet;

    final kCol0 = Float64List(4);
    final kCol1 = Float64List(4);
    final kColK = Float64List(4);
    for (var r = 0; r < 4; r++) {
      final p0 = _p.get(r, 0);
      final p1 = _p.get(r, 1);
      final pk = _p.get(r, scalarIndex);
      kCol0[r] = p0 * si00 + p1 * si01 + pk * si02;
      kCol1[r] = p0 * si01 + p1 * si11 + pk * si12;
      kColK[r] = p0 * si02 + p1 * si12 + pk * si22;
    }

    final y0 = zx - _x[0];
    final y1 = zy - _x[1];
    for (var r = 0; r < 4; r++) {
      _x[r] += kCol0[r] * y0 + kCol1[r] * y1 + kColK[r] * innovation;
    }

    // Zero-pad K and R in the unobserved scalar dimension so K * H == K.
    final kCol2 = scalarIndex == 2 ? kColK : Float64List(4);
    final kCol3 = scalarIndex == 3 ? kColK : Float64List(4);
    final gain = Matrix4x4.fromList([
      kCol0[0],
      kCol1[0],
      kCol2[0],
      kCol3[0],
      kCol0[1],
      kCol1[1],
      kCol2[1],
      kCol3[1],
      kCol0[2],
      kCol1[2],
      kCol2[2],
      kCol3[2],
      kCol0[3],
      kCol1[3],
      kCol2[3],
      kCol3[3],
    ]);
    _updateCovariance(
      gain,
      Matrix4x4.diagonal(
        effectiveRPos,
        effectiveRPos,
        scalarIndex == 2 ? effectiveRScalar : 0.0,
        scalarIndex == 3 ? effectiveRScalar : 0.0,
      ),
    );
  }

  void _updatePositionOnly(double zx, double zy, double rPos) {
    // S = H P H^T + R (2x2)
    // H selects top-left 2x2 of P
    var effectiveR = rPos;
    final s00 = _p.get(0, 0) + rPos;
    final s01 = _p.get(0, 1);
    final s10 = _p.get(1, 0);
    final s11 = _p.get(1, 1) + rPos;

    final s = Matrix2x2(s00, s01, s10, s11);
    Matrix2x2 sInv;
    try {
      sInv = s.invert();
    } catch (_) {
      // If singular, add diagonal regularizer
      const regularizer = 1e-4;
      effectiveR += regularizer;
      sInv = Matrix2x2(s00 + regularizer, s01, s10, s11 + regularizer).invert();
    }

    // P * H^T is 4x2 matrix consisting of first two columns of P:
    // Row r: [ P(r, 0), P(r, 1) ]
    // K = (P * H^T) * S^-1 -> 4x2 matrix
    final k00 = _p.get(0, 0) * sInv.m00 + _p.get(0, 1) * sInv.m10;
    final k01 = _p.get(0, 0) * sInv.m01 + _p.get(0, 1) * sInv.m11;

    final k10 = _p.get(1, 0) * sInv.m00 + _p.get(1, 1) * sInv.m10;
    final k11 = _p.get(1, 0) * sInv.m01 + _p.get(1, 1) * sInv.m11;

    final k20 = _p.get(2, 0) * sInv.m00 + _p.get(2, 1) * sInv.m10;
    final k21 = _p.get(2, 0) * sInv.m01 + _p.get(2, 1) * sInv.m11;

    final k30 = _p.get(3, 0) * sInv.m00 + _p.get(3, 1) * sInv.m10;
    final k31 = _p.get(3, 0) * sInv.m01 + _p.get(3, 1) * sInv.m11;

    // Innovation y = [zx - px, zy - py]
    final y0 = zx - _x[0];
    final y1 = zy - _x[1];

    _x[0] += k00 * y0 + k01 * y1;
    _x[1] += k10 * y0 + k11 * y1;
    _x[2] += k20 * y0 + k21 * y1;
    _x[3] += k30 * y0 + k31 * y1;

    // Zero-pad K and R in the unobserved speed and heading dimensions.
    // With this representation K H equals the padded gain.
    final gain = Matrix4x4.fromList([
      k00,
      k01,
      0.0,
      0.0,
      k10,
      k11,
      0.0,
      0.0,
      k20,
      k21,
      0.0,
      0.0,
      k30,
      k31,
      0.0,
      0.0,
    ]);
    _updateCovariance(
      gain,
      Matrix4x4.diagonal(effectiveR, effectiveR, 0.0, 0.0),
    );
  }

  void _updateCovariance(Matrix4x4 gain, Matrix4x4 measurementNoise) {
    // Joseph form retains measurement noise when the gain is close to one.
    final residual = Matrix4x4.identity() - gain;
    _p =
        residual * _p * residual.transpose() +
        gain * measurementNoise * gain.transpose();
    _p.symmetrizeAndClamp();
  }
}
