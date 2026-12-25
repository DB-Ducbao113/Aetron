/// Corroboration for native counts, plus the existing bout gate API retained
/// for comparative tests. Neither API creates step detections.
class StepMotionGateResult {
  final int acceptedDelta;
  final bool isActivelyStepping;
  final bool blockedByStationaryGps;

  const StepMotionGateResult({
    required this.acceptedDelta,
    required this.isActivelyStepping,
    this.blockedByStationaryGps = false,
  });
}

enum MotionDecision { accepted, rejected, uncertain }

/// Evidence quality, not an assertion that the user actually walked.
class MotionValidationResult {
  const MotionValidationResult(this.decision, this.reason);
  final MotionDecision decision;
  final String reason;
}

/// Uncalibrated, explicitly opted-in engineering policy. No experimental
/// parameter is installed by default. Units refer to SLAC Eq. 6 magnitudes:
/// https://doi.org/10.1109/TMC.2017.2757023 (§3.3, Eqs. 6–7, Figs. 4/10).
class ExperimentalMotionPolicy {
  ExperimentalMotionPolicy({
    required this.minAccelerationMeanMs2,
    required this.quietGyroVarianceRad2S2,
    required this.quietMagneticVarianceUt2,
    this.useMagnetometer = true,
    this.correlationThreshold = 0.5,
  }) {
    if (![
          minAccelerationMeanMs2,
          quietGyroVarianceRad2S2,
          quietMagneticVarianceUt2,
          correlationThreshold,
        ].every((v) => v.isFinite && v >= 0) ||
        correlationThreshold <= 0 ||
        correlationThreshold > 1) {
      throw ArgumentError(
        'Motion policy requires finite nonnegative noise budgets and correlation in (0,1]',
      );
    }
  }

  final double minAccelerationMeanMs2;
  final double quietGyroVarianceRad2S2;
  final double quietMagneticVarianceUt2;
  final double correlationThreshold;
  final bool useMagnetometer;

  Map<String, Object> toJson() => {
    'min_acceleration_mean_ms2': minAccelerationMeanMs2,
    'quiet_gyro_variance_rad2s2': quietGyroVarianceRad2S2,
    'quiet_magnetic_variance_ut2': quietMagneticVarianceUt2,
    'correlation_threshold': correlationThreshold,
    'use_magnetometer': useMagnetometer,
    'calibration': 'unvalidated_engineering_policy',
  };
}

/// Published Eq. 6 feature expressions use population variance (1/N).
/// Missing/unreliable windows stay null; a measured zero remains zero.
class MotionWindowFeatures {
  const MotionWindowFeatures({
    required this.start,
    required this.end,
    this.accelerationMeanMs2,
    this.gyroVarianceRad2S2,
    this.magneticVarianceUt2,
    this.accelerationRhythm,
    this.gyroRhythm,
  });

  final DateTime start, end;
  final double? accelerationMeanMs2, gyroVarianceRad2S2, magneticVarianceUt2;
  final double? accelerationRhythm, gyroRhythm;
}
