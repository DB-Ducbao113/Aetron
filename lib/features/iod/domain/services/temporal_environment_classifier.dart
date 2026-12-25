import '../models/iod_sensor_snapshot.dart';

enum TemporalEnvironmentLabel { indoor, outdoor, uncertain }

/// Aetron development thresholds; not published IODetector/SUNS constants.
class TemporalEnvironmentCalibration {
  const TemporalEnvironmentCalibration({
    required this.magneticVarianceThreshold,
    required this.gpsAccuracyThresholdMeters,
    required this.reference,
  });
  final double magneticVarianceThreshold;
  final double gpsAccuracyThresholdMeters;
  final String reference;

  void validate() {
    if (reference.trim().isEmpty ||
        !magneticVarianceThreshold.isFinite ||
        magneticVarianceThreshold < 0 ||
        !gpsAccuracyThresholdMeters.isFinite ||
        gpsAccuracyThresholdMeters <= 0) {
      throw ArgumentError(
        'Temporal calibration needs finite thresholds and provenance',
      );
    }
  }

  Map<String, Object> toJson() => {
    'magnetic_variance_threshold_ut2': magneticVarianceThreshold,
    'gps_accuracy_threshold_m': gpsAccuracyThresholdMeters,
    'reference': reference,
    'window_epochs': TemporalEnvironmentClassifier.windowEpochs,
  };
}

class TemporalEnvironmentDecision {
  const TemporalEnvironmentDecision(
    this.label,
    this.reason, {
    this.magneticTemporalVariance,
  });
  final TemporalEnvironmentLabel label;
  final String reason;
  final double? magneticTemporalVariance;
}

/// Causal statistical corroboration of temporal magnetism and GPS quality.
/// Uses variance of ten 1-Hz epoch means, not raw magnetometer variance.
/// See docs/research/ADAPTIVE_TEMPORAL_CLASSIFIER.md for source/adaptation.
class TemporalEnvironmentClassifier {
  TemporalEnvironmentClassifier({this.calibration}) {
    calibration?.validate();
  }
  static const windowEpochs = 10;
  static const maximumEpochGap = Duration(seconds: 2);
  static const gpsFreshnessSeconds = 5;
  final TemporalEnvironmentCalibration? calibration;
  final _magneticMeans = <double>[];
  DateTime? _lastCapture;
  TemporalEnvironmentDecision _current = const TemporalEnvironmentDecision(
    TemporalEnvironmentLabel.uncertain,
    'warming_temporal_environment_window',
  );
  TemporalEnvironmentDecision get current => _current;

  void reset() {
    _magneticMeans.clear();
    _lastCapture = null;
    _current = const TemporalEnvironmentDecision(
      TemporalEnvironmentLabel.uncertain,
      'warming_temporal_environment_window',
    );
  }

  TemporalEnvironmentDecision update(
    IodSensorSnapshot snapshot, {
    DateTime? receivedAt,
  }) {
    final capture = snapshot.timestamp;
    if (receivedAt != null &&
        (capture.isAfter(receivedAt) ||
            receivedAt.difference(capture) > maximumEpochGap)) {
      return _current = const TemporalEnvironmentDecision(
        TemporalEnvironmentLabel.uncertain,
        'stale_or_future_environment_epoch',
      );
    }
    final previous = _lastCapture;
    if (previous != null && !capture.isAfter(previous)) return _current;
    if (previous != null) {
      final bucket = capture.microsecondsSinceEpoch ~/ 1000000;
      final previousBucket = previous.microsecondsSinceEpoch ~/ 1000000;
      // One mean per one-second epoch; callbacks cannot compress the window.
      if (bucket == previousBucket) return _current;
      if (bucket != previousBucket + 1 ||
          capture.difference(previous) >= maximumEpochGap) {
        _magneticMeans.clear();
      }
    }
    _lastCapture = capture;
    final mean = snapshot.magneticMagnitudeMean;
    if (!snapshot.hasImuData || mean == null || !mean.isFinite || mean < 0) {
      _magneticMeans.clear();
    } else {
      _magneticMeans.add(mean);
      if (_magneticMeans.length > windowEpochs) _magneticMeans.removeAt(0);
    }
    double? variance;
    if (_magneticMeans.length == windowEpochs) {
      final center = _magneticMeans.reduce((a, b) => a + b) / windowEpochs;
      variance =
          _magneticMeans.fold(
            0.0,
            (sum, value) => sum + (value - center) * (value - center),
          ) /
          (windowEpochs - 1);
      if (!variance.isFinite) variance = null;
    }
    TemporalEnvironmentDecision result(
      TemporalEnvironmentLabel label,
      String reason,
    ) => _current = TemporalEnvironmentDecision(
      label,
      reason,
      magneticTemporalVariance: variance,
    );
    final config = calibration;
    final light = snapshot.ambientLux;
    final bright =
        snapshot.hasLightSensor &&
        !snapshot.isNightTime &&
        light != null &&
        light.isFinite &&
        light > 2000 &&
        !(snapshot.hasProximitySensor &&
            (snapshot.proximityCm == null ||
                !snapshot.proximityCm!.isFinite ||
                snapshot.proximityCm! <= 0));
    final accuracy = snapshot.horizontalAccuracy,
        age = snapshot.gpsFixAgeSeconds;
    final fresh =
        snapshot.hasGpsFix &&
        accuracy != null &&
        accuracy.isFinite &&
        accuracy > 0 &&
        (age == null || age >= 0 && age < gpsFreshnessSeconds);
    final good =
        fresh &&
        config != null &&
        accuracy <= config.gpsAccuracyThresholdMeters;
    if (bright) {
      if (config != null &&
          variance != null &&
          variance > config.magneticVarianceThreshold) {
        return result(
          TemporalEnvironmentLabel.uncertain,
          'conflicting_daylight_and_magnetic_variation',
        );
      }
      if (good ||
          config != null &&
              variance != null &&
              variance <= config.magneticVarianceThreshold) {
        return result(
          TemporalEnvironmentLabel.outdoor,
          'iodetector_daylight_with_independent_corroboration',
        );
      }
    }
    if (config == null) {
      return result(
        TemporalEnvironmentLabel.uncertain,
        'temporal_thresholds_uncalibrated',
      );
    }
    if (variance == null) {
      return result(
        TemporalEnvironmentLabel.uncertain,
        'missing_or_warming_temporal_magnetic_window',
      );
    }
    if ((accuracy != null && (!accuracy.isFinite || accuracy <= 0)) ||
        (age != null && age < 0)) {
      return result(TemporalEnvironmentLabel.uncertain, 'invalid_gps_quality');
    }
    final poor =
        (fresh && accuracy > config.gpsAccuracyThresholdMeters) ||
        (!snapshot.hasGpsFix && age != null && age >= gpsFreshnessSeconds);
    if (variance <= config.magneticVarianceThreshold && good) {
      return result(
        TemporalEnvironmentLabel.outdoor,
        'calibrated_temporal_magnetic_and_gps_outdoor',
      );
    }
    if (variance > config.magneticVarianceThreshold && poor) {
      return result(
        TemporalEnvironmentLabel.indoor,
        'calibrated_temporal_magnetic_and_gps_indoor',
      );
    }
    return result(
      TemporalEnvironmentLabel.uncertain,
      'missing_or_conflicting_temporal_environment_cues',
    );
  }
}
