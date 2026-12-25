import 'dart:async';

import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/features/iod/domain/services/temporal_environment_classifier.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// 'detecting' is the legacy Record/UI spelling of the thesis' Uncertain state.
/// Distance-source availability is tracked independently of this classification.
enum TrackingEnvironment { detecting, outdoor, indoor }

class ClassifierEvent {
  final TrackingEnvironment environment;
  final String reason;

  /// Not a calibrated probability. Zero while field calibration is outstanding.
  final double confidence;

  /// Environment evidence alone never authorizes step-distance handover.
  final bool fallbackSuggested;

  const ClassifierEvent(
    this.environment,
    this.reason, {
    this.confidence = 0.0,
    this.fallbackSuggested = false,
  });
}

/// Optional thresholds calibrated on separately labeled development recordings.
///
/// All fields are initially absent. Published IODetector light > 2000 lux is
/// the sole built-in numerical classification threshold. A calibration ID is
/// required whenever site/device-specific thresholds are supplied. The ID
/// should identify the protocol, device and train/evaluation separation.
class EnvironmentRuleCalibration {
  final String reference;
  final String? deviceKey;
  final double? outdoorMaxGpsAccuracyMeters;
  final double? outdoorMaxMagneticVariance;
  final double? indoorMinMagneticVariance;
  final double? outdoorMinTop4Cn0DbHz;
  final double? indoorMinAbsPressureChange10sHpa;
  final int? indoorMinGpsFixAgeSeconds;

  const EnvironmentRuleCalibration({
    required this.reference,
    this.deviceKey,
    this.outdoorMaxGpsAccuracyMeters,
    this.outdoorMaxMagneticVariance,
    this.indoorMinMagneticVariance,
    this.outdoorMinTop4Cn0DbHz,
    this.indoorMinAbsPressureChange10sHpa,
    this.indoorMinGpsFixAgeSeconds,
  });

  void validate() {
    if (reference.trim().isEmpty) {
      throw ArgumentError.value(
        reference,
        'reference',
        'Calibration needs provenance',
      );
    }
    if (deviceKey != null && deviceKey!.trim().isEmpty) {
      throw ArgumentError.value(deviceKey, 'deviceKey');
    }
    for (final item in <String, double?>{
      'outdoorMaxGpsAccuracyMeters': outdoorMaxGpsAccuracyMeters,
      'outdoorMaxMagneticVariance': outdoorMaxMagneticVariance,
      'indoorMinMagneticVariance': indoorMinMagneticVariance,
      'outdoorMinTop4Cn0DbHz': outdoorMinTop4Cn0DbHz,
      'indoorMinAbsPressureChange10sHpa': indoorMinAbsPressureChange10sHpa,
    }.entries) {
      final value = item.value;
      // A perfectly stable one-second magnetic window has variance zero.
      // Device-calibrated variance bounds therefore admit zero, unlike
      // strictly positive accuracy, CN0 and pressure-change thresholds.
      final isVariance =
          item.key == 'outdoorMaxMagneticVariance' ||
          item.key == 'indoorMinMagneticVariance';
      if (value != null &&
          (!value.isFinite || (isVariance ? value < 0 : value <= 0))) {
        throw ArgumentError.value(
          value,
          item.key,
          isVariance
              ? 'Must be finite and nonnegative'
              : 'Must be finite and positive',
        );
      }
    }
    if (indoorMinGpsFixAgeSeconds != null && indoorMinGpsFixAgeSeconds! <= 0) {
      throw ArgumentError.value(
        indoorMinGpsFixAgeSeconds,
        'indoorMinGpsFixAgeSeconds',
      );
    }
    if (indoorMinMagneticVariance != null &&
        outdoorMaxMagneticVariance != null &&
        indoorMinMagneticVariance! <= outdoorMaxMagneticVariance!) {
      throw ArgumentError('Indoor magnetic variance must exceed outdoor bound');
    }
  }
}

/// Ground-truth labeled DEVELOPMENT observation. Uncertain and transitional
/// regions should be excluded rather than relabeled to satisfy a binary fit.
class EnvironmentDevelopmentObservation {
  final String deviceKey;
  final TrackingEnvironment groundTruth;
  final IodSensorSnapshot snapshot;

  const EnvironmentDevelopmentObservation({
    required this.deviceKey,
    required this.groundTruth,
    required this.snapshot,
  });
}

/// Calibration report describes a development fit, not held-out evaluation.
class EnvironmentRuleCalibrationFit {
  final EnvironmentRuleCalibration? calibration;
  final int indoorCount;
  final int outdoorCount;
  final int excludedDifferentDevice;
  final String status;

  const EnvironmentRuleCalibrationFit({
    required this.calibration,
    required this.indoorCount,
    required this.outdoorCount,
    required this.excludedDifferentDevice,
    required this.status,
  });
}

/// Deterministic per-device development calibration with an explicitly
/// predeclared maximum FALSE-POSITIVE rate. No default tolerance is assumed.
/// Candidate boundaries are observed sensor values; ties prefer fewer false
/// positives, then the stricter decision. Holdout rows must never be passed.
class EnvironmentRuleDevelopmentCalibrator {
  static EnvironmentRuleCalibrationFit fit({
    required String reference,
    required String deviceKey,
    required double maximumDevelopmentFalsePositiveRate,
    required Iterable<EnvironmentDevelopmentObservation> development,
  }) {
    if (reference.trim().isEmpty || deviceKey.trim().isEmpty) {
      throw ArgumentError(
        'Calibration requires dev data reference and device key',
      );
    }
    if (!maximumDevelopmentFalsePositiveRate.isFinite ||
        maximumDevelopmentFalsePositiveRate < 0 ||
        maximumDevelopmentFalsePositiveRate > 1) {
      throw ArgumentError.value(
        maximumDevelopmentFalsePositiveRate,
        'maximumDevelopmentFalsePositiveRate',
      );
    }
    final all = development.toList();
    final selected = all
        .where(
          (s) =>
              s.deviceKey == deviceKey &&
              s.groundTruth != TrackingEnvironment.detecting,
        )
        .toList();
    final indoorCount = selected
        .where((s) => s.groundTruth == TrackingEnvironment.indoor)
        .length;
    final outdoorCount = selected
        .where((s) => s.groundTruth == TrackingEnvironment.outdoor)
        .length;
    EnvironmentRuleCalibrationFit missing(String status) =>
        EnvironmentRuleCalibrationFit(
          calibration: null,
          indoorCount: indoorCount,
          outdoorCount: outdoorCount,
          excludedDifferentDevice: all
              .where((s) => s.deviceKey != deviceKey)
              .length,
          status: status,
        );
    if (indoorCount == 0 || outdoorCount == 0) {
      return missing('uncalibrated_missing_both_verified_classes');
    }

    final magIndoor = _chooseBound(
      selected,
      TrackingEnvironment.indoor,
      false,
      (s) => s.hasImuData ? s.magneticVariance : null,
      maximumDevelopmentFalsePositiveRate,
    );
    final magOutdoor = _chooseBound(
      selected,
      TrackingEnvironment.outdoor,
      true,
      (s) => s.hasImuData ? s.magneticVariance : null,
      maximumDevelopmentFalsePositiveRate,
    );
    final gpsOutdoor = _chooseBound(
      selected,
      TrackingEnvironment.outdoor,
      true,
      (s) => s.hasGpsFix ? s.horizontalAccuracy : null,
      maximumDevelopmentFalsePositiveRate,
    );
    final cn0Outdoor = _chooseBound(
      selected,
      TrackingEnvironment.outdoor,
      false,
      (s) => s.hasGnssStatus ? s.top4Cn0DbHz : null,
      maximumDevelopmentFalsePositiveRate,
    );
    final indoorPressure = _chooseBound(
      selected,
      TrackingEnvironment.indoor,
      false,
      (s) => s.hasBarometer ? s.pressureDelta10sHpa?.abs() : null,
      maximumDevelopmentFalsePositiveRate,
    );
    final indoorOutage = _chooseBound(
      selected,
      TrackingEnvironment.indoor,
      false,
      (s) => s.gpsFixAgeSeconds?.toDouble(),
      maximumDevelopmentFalsePositiveRate,
    );

    // No extrapolation when a feature cannot separate the labeled classes.
    // An overlap of the two magnetic rules would be internally contradictory.
    final canUseMag =
        magIndoor != null && magOutdoor != null && magIndoor > magOutdoor;
    final effectiveIndoorMag = canUseMag ? magIndoor : null;
    final effectiveOutdoorMag = canUseMag ? magOutdoor : null;
    final hasAnyRules =
        effectiveIndoorMag != null &&
        (gpsOutdoor != null ||
            cn0Outdoor != null ||
            (indoorPressure != null && indoorOutage != null));
    if (!hasAnyRules) return missing('uncalibrated_no_multi_cue_separation');

    final fit = EnvironmentRuleCalibration(
      reference: reference,
      deviceKey: deviceKey,
      indoorMinMagneticVariance: effectiveIndoorMag,
      outdoorMaxMagneticVariance: effectiveOutdoorMag,
      outdoorMaxGpsAccuracyMeters: gpsOutdoor,
      outdoorMinTop4Cn0DbHz: cn0Outdoor,
      indoorMinAbsPressureChange10sHpa: indoorPressure,
      indoorMinGpsFixAgeSeconds: indoorOutage?.ceil(),
    );
    fit.validate();
    // Per-feature false-positive constraints do not automatically constrain
    // the combined AND/OR decision rule. Reject a fitted profile if its
    // actual end-to-end DEV decisions exceed the declared class budget.
    final rules = RuleBasedEnvironmentClassifier(
      calibration: fit,
      deviceKey: deviceKey,
    );
    final falseIndoor = selected
        .where(
          (observation) =>
              observation.groundTruth == TrackingEnvironment.outdoor &&
              rules.classify(observation.snapshot).environment ==
                  TrackingEnvironment.indoor,
        )
        .length;
    final falseOutdoor = selected
        .where(
          (observation) =>
              observation.groundTruth == TrackingEnvironment.indoor &&
              rules.classify(observation.snapshot).environment ==
                  TrackingEnvironment.outdoor,
        )
        .length;
    if (falseIndoor / outdoorCount > maximumDevelopmentFalsePositiveRate ||
        falseOutdoor / indoorCount > maximumDevelopmentFalsePositiveRate) {
      return missing('uncalibrated_composite_false_positive_budget_exceeded');
    }
    return EnvironmentRuleCalibrationFit(
      calibration: fit,
      indoorCount: indoorCount,
      outdoorCount: outdoorCount,
      excludedDifferentDevice: all
          .where((s) => s.deviceKey != deviceKey)
          .length,
      status: 'development_fit_only_requires_heldout_validation',
    );
  }

  static double? _chooseBound(
    List<EnvironmentDevelopmentObservation> data,
    TrackingEnvironment positiveClass,
    bool lessOrEqual,
    double? Function(IodSensorSnapshot) feature,
    double maximumFalsePositiveRate,
  ) {
    final available = <(TrackingEnvironment, double)>[];
    for (final sample in data) {
      final value = feature(sample.snapshot);
      if (value != null && value.isFinite && value >= 0) {
        available.add((sample.groundTruth, value));
      }
    }
    final positives = available.where((v) => v.$1 == positiveClass).length;
    final negatives = available.where((v) => v.$1 != positiveClass).length;
    if (positives == 0 || negatives == 0) return null;

    final candidates = available.map((v) => v.$2).toSet().toList()..sort();
    double? best;
    var bestTruePositive = 0;
    var bestFalsePositive = negatives + 1;
    for (final cutoff in candidates) {
      final truePositive = available
          .where(
            (v) =>
                v.$1 == positiveClass &&
                (lessOrEqual ? v.$2 <= cutoff : v.$2 >= cutoff),
          )
          .length;
      final falsePositive = available
          .where(
            (v) =>
                v.$1 != positiveClass &&
                (lessOrEqual ? v.$2 <= cutoff : v.$2 >= cutoff),
          )
          .length;
      if (truePositive == 0 ||
          falsePositive / negatives > maximumFalsePositiveRate) {
        continue;
      }
      if (truePositive > bestTruePositive ||
          (truePositive == bestTruePositive &&
              (falsePositive < bestFalsePositive ||
                  (falsePositive == bestFalsePositive &&
                      (best == null ||
                          (lessOrEqual ? cutoff < best : cutoff > best)))))) {
        best = cutoff;
        bestTruePositive = truePositive;
        bestFalsePositive = falsePositive;
      }
    }
    return best;
  }
}

/// Deterministic environment rules using only telemetry actually acquired.
///
/// The IODetector SenSys'12 §3.2 light rule (>2000 lux in daytime) is
/// published empirical evidence, not a universal operating threshold.
/// Its original proximity/cellular components are unavailable in the Aetron
/// sensor path, and its low-light/night branches are NOT ported as indoor
/// evidence because a covered phone or cloudy urban exterior can be dark.
/// The optional multi-cue GPS/magnetic/barometer rules require independent
/// device/site calibration. See docs/research/ADAPTIVE_CLASSIFIER_RULES.md.
class RuleBasedEnvironmentClassifier {
  RuleBasedEnvironmentClassifier({
    this.calibration,
    this.deviceKey,
    TemporalEnvironmentCalibration? temporalCalibration,
  }) : _temporal = calibration == null || temporalCalibration != null
           ? TemporalEnvironmentClassifier(
               calibration: temporalCalibration ?? defaultTemporalCalibration,
             )
           : null {
    calibration?.validate();
    if (calibration?.deviceKey != null && calibration!.deviceKey != deviceKey) {
      throw ArgumentError(
        'Device-specific calibration cannot be applied to another device',
      );
    }
  }

  static const double iodetectorDaylightLux = 2000.0;

  /// Aetron exposed ADVIO development fit, not IODetector/SUNS constants.
  /// Same default on Android/iOS and host replay; optional device profiles can
  /// refine it. See adaptive_temporal_default_development_20261205.json.
  static const defaultTemporalCalibration = TemporalEnvironmentCalibration(
    magneticVarianceThreshold: 5.586760182306787,
    gpsAccuracyThresholdMeters: 10.0,
    reference: 'ADVIO-venue-development-20261205',
  );
  final EnvironmentRuleCalibration? calibration;
  final String? deviceKey;
  final TemporalEnvironmentClassifier? _temporal;

  ClassifierEvent classify(IodSensorSnapshot snapshot) {
    final temporal = _temporal;
    if (temporal != null) {
      final decision = temporal.update(snapshot);
      return ClassifierEvent(switch (decision.label) {
        TemporalEnvironmentLabel.indoor => TrackingEnvironment.indoor,
        TemporalEnvironmentLabel.outdoor => TrackingEnvironment.outdoor,
        TemporalEnvironmentLabel.uncertain => TrackingEnvironment.detecting,
      }, decision.reason);
    }
    final hasLight =
        snapshot.hasLightSensor &&
        snapshot.ambientLux != null &&
        snapshot.ambientLux!.isFinite &&
        snapshot.ambientLux! >= 0;
    final hasMagnetic =
        snapshot.hasImuData &&
        snapshot.magneticVariance != null &&
        snapshot.magneticVariance!.isFinite &&
        snapshot.magneticVariance! >= 0;
    final hasGoodGpsFix =
        snapshot.hasGpsFix &&
        snapshot.horizontalAccuracy != null &&
        snapshot.horizontalAccuracy!.isFinite &&
        snapshot.horizontalAccuracy! >= 0;
    final hasGnss =
        snapshot.hasGnssStatus &&
        snapshot.top4Cn0DbHz != null &&
        snapshot.top4Cn0DbHz!.isFinite &&
        snapshot.top4Cn0DbHz! >= 0;
    final hasPressure =
        snapshot.hasBarometer &&
        snapshot.pressureDelta10sHpa != null &&
        snapshot.pressureDelta10sHpa!.isFinite &&
        snapshot.lastValidPressureReceivedAt != null &&
        !snapshot.timestamp
            .difference(snapshot.lastValidPressureReceivedAt!)
            .isNegative &&
        snapshot.timestamp.difference(snapshot.lastValidPressureReceivedAt!) <=
            EnvironmentClassifier.snapshotMaxAge;

    // Contradictory/invalid declarations never become evidence by coercion.
    if ((snapshot.hasLightSensor && snapshot.ambientLux != null && !hasLight) ||
        (snapshot.hasImuData &&
            snapshot.magneticVariance != null &&
            !hasMagnetic) ||
        (snapshot.hasGpsFix &&
            snapshot.horizontalAccuracy != null &&
            !hasGoodGpsFix) ||
        (snapshot.hasGnssStatus && snapshot.top4Cn0DbHz != null && !hasGnss) ||
        (snapshot.hasBarometer &&
            snapshot.pressureDelta10sHpa != null &&
            !hasPressure)) {
      return const ClassifierEvent(
        TrackingEnvironment.detecting,
        'invalid_sensor_measurement',
      );
    }

    // A proximity reading of zero reports that the optical aperture is near
    // an obstruction. Missing proximity data cannot validate low light.
    final lightBlocked =
        snapshot.hasProximitySensor &&
        (snapshot.proximityCm == null ||
            !snapshot.proximityCm!.isFinite ||
            snapshot.proximityCm! <= 0);
    final daylightLight = hasLight && !snapshot.isNightTime && !lightBlocked;
    final brightDaylight =
        daylightLight && snapshot.ambientLux! > iodetectorDaylightLux;
    final dimDaylight =
        daylightLight && snapshot.ambientLux! <= iodetectorDaylightLux;

    final c = calibration;
    final magIndoor =
        hasMagnetic &&
        c?.indoorMinMagneticVariance != null &&
        snapshot.magneticVariance! >= c!.indoorMinMagneticVariance!;
    final magOutdoor =
        hasMagnetic &&
        c?.outdoorMaxMagneticVariance != null &&
        snapshot.magneticVariance! <= c!.outdoorMaxMagneticVariance!;
    final gpsOutdoor =
        hasGoodGpsFix &&
        c?.outdoorMaxGpsAccuracyMeters != null &&
        snapshot.horizontalAccuracy! <= c!.outdoorMaxGpsAccuracyMeters!;
    final cn0Outdoor =
        hasGnss &&
        c?.outdoorMinTop4Cn0DbHz != null &&
        snapshot.top4Cn0DbHz! >= c!.outdoorMinTop4Cn0DbHz!;

    // Two independent calibrated cues support iOS without Android-only lux
    // or raw GNSS status. A good GPS fix by itself is not an outdoor proof.
    final outdoor =
        (brightDaylight && (magOutdoor || gpsOutdoor || cn0Outdoor)) ||
        (magOutdoor && (gpsOutdoor || cn0Outdoor));

    // iOS barometer corroboration is intentionally disabled unless both
    // independent feature bounds AND GPS blackout age were calibrated.
    final indoorPressureAndOutage =
        magIndoor &&
        hasPressure &&
        c.indoorMinAbsPressureChange10sHpa != null &&
        c.indoorMinGpsFixAgeSeconds != null &&
        snapshot.gpsFixAgeSeconds != null &&
        snapshot.gpsFixAgeSeconds! >= c.indoorMinGpsFixAgeSeconds! &&
        snapshot.pressureDelta10sHpa!.abs() >=
            c.indoorMinAbsPressureChange10sHpa!;

    // A dim sensor alone or absent/degraded GPS is not indoor evidence.
    final indoor = magIndoor && dimDaylight || indoorPressureAndOutage;

    if (outdoor && indoor ||
        (brightDaylight && magIndoor) ||
        (indoor && (gpsOutdoor || cn0Outdoor))) {
      return const ClassifierEvent(
        TrackingEnvironment.detecting,
        'conflicting_indoor_outdoor_cues',
      );
    }
    if (outdoor) {
      return ClassifierEvent(
        TrackingEnvironment.outdoor,
        brightDaylight
            ? 'iodetector_daylight_above_2000_lux'
            : 'calibrated_magnetic_and_gnss_outdoor',
      );
    }
    if (indoor) {
      return ClassifierEvent(
        TrackingEnvironment.indoor,
        indoorPressureAndOutage
            ? 'calibrated_magnetic_pressure_and_gps_outage'
            : 'calibrated_magnetic_and_daylight_indoor',
      );
    }
    return const ClassifierEvent(
      TrackingEnvironment.detecting,
      'uncalibrated_or_insufficient_independent_evidence',
    );
  }
}

/// Record-facing state stream. The existing addPosition/addStepDelta API is
/// preserved for session lifecycle compatibility. Only independent sensor
/// snapshots can resolve an environmental state; position/step absence cannot.
class EnvironmentClassifier {
  EnvironmentClassifier({
    required this.activityType,
    EnvironmentRuleCalibration? calibration,
    String? deviceKey,
    TemporalEnvironmentCalibration? temporalCalibration,
  }) : _rules = RuleBasedEnvironmentClassifier(
         calibration: calibration,
         deviceKey: deviceKey,
         temporalCalibration: temporalCalibration,
       );

  final String activityType;
  final RuleBasedEnvironmentClassifier _rules;
  final _controller = StreamController<ClassifierEvent>.broadcast();
  TrackingEnvironment _hint = TrackingEnvironment.detecting;
  DateTime? _lastPositionAt;
  DateTime? _lastSnapshotAt;

  /// A 1 Hz normalized snapshot is retained for at most two sample epochs.
  /// This is transport freshness, not an environment-classification threshold.
  static const snapshotMaxAge = Duration(seconds: 2);

  Stream<ClassifierEvent> get stateStream => _controller.stream;
  TrackingEnvironment get currentState => _hint;

  void addSensorSnapshot(IodSensorSnapshot snapshot, {DateTime? now}) {
    if (_controller.isClosed) return;
    final ts = snapshot.timestamp;
    // Delayed packets cannot invalidate a fresher label merely because their
    // own receipt age exceeds the freshness contract.
    if (_lastSnapshotAt != null && !ts.isAfter(_lastSnapshotAt!)) return;
    final age = now?.difference(ts);
    if (age != null && (age.isNegative || age > snapshotMaxAge)) {
      _emit(
        const ClassifierEvent(
          TrackingEnvironment.detecting,
          'stale_or_future_sensor_snapshot',
        ),
      );
      return;
    }
    _lastSnapshotAt = ts;
    _emit(_rules.classify(snapshot));
  }

  void addPosition(Position position) {
    if (_controller.isClosed) return;
    final valid =
        position.latitude.isFinite &&
        position.longitude.isFinite &&
        position.latitude >= -90 &&
        position.latitude <= 90 &&
        position.longitude >= -180 &&
        position.longitude <= 180 &&
        position.accuracy.isFinite &&
        position.accuracy >= 0;
    if (!valid) {
      _emit(
        const ClassifierEvent(TrackingEnvironment.detecting, 'invalid_gps_fix'),
      );
      return;
    }
    if (_lastPositionAt != null &&
        !position.timestamp.isAfter(_lastPositionAt!)) {
      return;
    }
    _lastPositionAt = position.timestamp;
    _expireIfOlderThan(position.timestamp);
  }

  void addStepDelta(int delta, {DateTime? now}) {
    if (_controller.isClosed || delta <= 0) return;
    if (now != null) _expireIfOlderThan(now);
    // GPS blackout + steps can imply that GPS distance is unavailable,
    // but cannot distinguish an indoor gym from an urban canyon.
  }

  /// Called from the existing session clock, including complete sensor
  /// silence. A label's freshness is independent from GPS/step availability.
  void heartbeat(DateTime now) {
    if (_controller.isClosed) return;
    _expireIfOlderThan(now, emitIfAlreadyUnknown: false);
  }

  void _expireIfOlderThan(DateTime now, {bool emitIfAlreadyUnknown = true}) {
    final observedAt = _lastSnapshotAt;
    if ((observedAt == null || now.difference(observedAt) > snapshotMaxAge) &&
        (emitIfAlreadyUnknown || _hint != TrackingEnvironment.detecting)) {
      _emit(
        const ClassifierEvent(
          TrackingEnvironment.detecting,
          'no_fresh_environment_snapshot',
        ),
      );
    }
  }

  void _emit(ClassifierEvent event) {
    if (_controller.isClosed) return;
    final changed = event.environment != _hint;
    _hint = event.environment;
    if (changed && kDebugMode) {
      debugPrint(
        '[Classifier] state=${event.environment} reason=${event.reason}',
      );
    }
    _controller.add(event);
  }

  void dispose() {
    if (!_controller.isClosed) _controller.close();
  }
}
