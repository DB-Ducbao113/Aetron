import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';

/// Android TYPE_STEP_COUNTER reports cumulative counts and last-step capture
/// time, but never metres. This optional accuracy refinement supplies a
/// measured mode/placement-specific scale. Normal fallback may instead use
/// the selected population/development estimator within its supported inputs.
///
/// Measurement source: Adamakis (2021), Section 2.3,
/// DOI 10.3390/technologies9030055, measures separate walking and jogging
/// step lengths as distance over independently counted steps. AETRON adapts
/// this to measured metres per native counter increment, separately checking
/// native counts against manual/video references and disjoint validation;
/// no population coefficient or promise of distance accuracy is imported.
/// Renaudin et al. (2012), DOI 10.3390/s120708507, is related walking-model
/// literature, not the implementation or evidence for Running transfer.
enum AndroidStepGait { walking, running }

enum AndroidDistanceReference { measuringWheel, independentlySurveyedTrack }

enum AndroidStepCountReference { manualCount, independentlyReviewedVideo }

class AndroidStepCalibrationTrial {
  const AndroidStepCalibrationTrial({
    required this.trialId,
    required this.groupId,
    required this.evidenceId,
    required this.deviceKey,
    required this.participantKey,
    required this.placementKey,
    required this.gait,
    required this.distanceReference,
    required this.stepReference,
    required this.referenceDistanceMeters,
    required this.referenceSteps,
    required this.androidCounterSteps,
  });

  /// Immutable raw measurement identifiers: held-out and DEV groups differ.
  final String trialId;
  final String groupId;
  final String evidenceId;
  final String deviceKey;
  final String participantKey;
  final String placementKey;
  final AndroidStepGait gait;
  final AndroidDistanceReference distanceReference;
  final AndroidStepCountReference stepReference;
  final double referenceDistanceMeters;
  final int referenceSteps;
  final int androidCounterSteps;

  bool get isWellFormed =>
      [
        trialId,
        groupId,
        evidenceId,
        deviceKey,
        participantKey,
        placementKey,
      ].every((value) => value.trim().isNotEmpty) &&
      referenceDistanceMeters.isFinite &&
      referenceDistanceMeters > 0 &&
      referenceSteps > 0 &&
      androidCounterSteps >= 0;
}

/// Caller must preregister these bounds before inspecting development labels.
/// No implicit accuracy target or arbitrary source coefficient is installed.
class AndroidStepCalibrationAcceptance {
  const AndroidStepCalibrationAcceptance({
    required this.maxNativeCountRelativeError,
    required this.maxValidationDistanceRelativeError,
  });

  final double maxNativeCountRelativeError;
  final double maxValidationDistanceRelativeError;

  bool get isValid =>
      maxNativeCountRelativeError.isFinite &&
      maxNativeCountRelativeError >= 0 &&
      maxNativeCountRelativeError <= 1 &&
      maxValidationDistanceRelativeError.isFinite &&
      maxValidationDistanceRelativeError >= 0 &&
      maxValidationDistanceRelativeError <= 1;
}

/// A validated person/device/placement/gait profile. Constructor is private:
/// callers cannot provide a speculative step length as an approved profile.
class AndroidStepLengthCalibration {
  const AndroidStepLengthCalibration._({
    required this.evidenceRevision,
    required this.deviceKey,
    required this.participantKey,
    required this.placementKey,
    required this.gait,
    required this.metersPerStep,
    required this.developmentTrialIds,
    required this.validationTrialIds,
    required this.maxObservedValidationRelativeError,
  });

  final String evidenceRevision;
  final String deviceKey;
  final String participantKey;
  final String placementKey;
  final AndroidStepGait gait;
  final double metersPerStep;
  final List<String> developmentTrialIds;
  final List<String> validationTrialIds;
  final double maxObservedValidationRelativeError;

  bool appliesTo({
    required AndroidStepGait gait,
    required String deviceKey,
    required String participantKey,
    required String placementKey,
  }) =>
      this.gait == gait &&
      this.deviceKey == deviceKey &&
      this.participantKey == participantKey &&
      this.placementKey == placementKey;
}

class AndroidStepCalibrationFit {
  const AndroidStepCalibrationFit(this.status, this.calibration);
  final String status;
  final AndroidStepLengthCalibration? calibration;

  bool get isEligible => calibration != null;
}

class AndroidStepLengthDevelopmentCalibrator {
  /// Ratio is total **independently measured** DEV metres / native DEV steps.
  /// Native count errors and distances are checked on disjoint validation
  /// groups; no calibration may be fitted to final independent test results.
  static AndroidStepCalibrationFit fit({
    required String evidenceRevision,
    required AndroidStepGait gait,
    required String deviceKey,
    required String participantKey,
    required String placementKey,
    required List<AndroidStepCalibrationTrial> development,
    required List<AndroidStepCalibrationTrial> validation,
    required AndroidStepCalibrationAcceptance preregisteredAcceptance,
  }) {
    AndroidStepCalibrationFit rejected(String reason) =>
        AndroidStepCalibrationFit(reason, null);
    if (!preregisteredAcceptance.isValid ||
        [
          evidenceRevision,
          deviceKey,
          participantKey,
          placementKey,
        ].any((value) => value.trim().isEmpty)) {
      return rejected('invalid_preregistered_calibration_protocol');
    }
    if (development.isEmpty || validation.isEmpty) {
      return rejected('unavailable_independent_development_and_validation');
    }
    final all = [...development, ...validation];
    if (all.any(
      (trial) =>
          !trial.isWellFormed ||
          trial.gait != gait ||
          trial.deviceKey != deviceKey ||
          trial.participantKey != participantKey ||
          trial.placementKey != placementKey,
    )) {
      return rejected('unverified_device_gait_placement_or_reference');
    }
    final devGroups = development.map((trial) => trial.groupId).toSet();
    final validationGroups = validation.map((trial) => trial.groupId).toSet();
    final trialIds = all.map((trial) => trial.trialId).toSet();
    final evidenceIds = all.map((trial) => trial.evidenceId).toSet();
    if (devGroups.intersection(validationGroups).isNotEmpty ||
        trialIds.length != all.length ||
        evidenceIds.length != all.length) {
      return rejected('development_validation_custody_overlap');
    }
    double nativeStepRelativeError(AndroidStepCalibrationTrial t) =>
        (t.androidCounterSteps - t.referenceSteps).abs() / t.referenceSteps;
    if (all.any(
      (trial) =>
          nativeStepRelativeError(trial) >
          preregisteredAcceptance.maxNativeCountRelativeError,
    )) {
      return rejected('android_step_count_failed_reference_validation');
    }
    final measuredMeters = development.fold<double>(
      0,
      (sum, trial) => sum + trial.referenceDistanceMeters,
    );
    final nativeSteps = development.fold<int>(
      0,
      (sum, trial) => sum + trial.androidCounterSteps,
    );
    final metersPerStep = measuredMeters / nativeSteps;
    if (!metersPerStep.isFinite || metersPerStep <= 0) {
      return rejected('unavailable_measured_step_length');
    }
    var worstRelativeDistanceError = 0.0;
    for (final trial in validation) {
      final estimated = trial.androidCounterSteps * metersPerStep;
      final relativeError =
          (estimated - trial.referenceDistanceMeters).abs() /
          trial.referenceDistanceMeters;
      if (!relativeError.isFinite ||
          relativeError >
              preregisteredAcceptance.maxValidationDistanceRelativeError) {
        return rejected('measured_validation_distance_error_exceeded');
      }
      if (relativeError > worstRelativeDistanceError) {
        worstRelativeDistanceError = relativeError;
      }
    }
    return AndroidStepCalibrationFit(
      'development_calibrated_requires_physical_field_acceptance',
      AndroidStepLengthCalibration._(
        evidenceRevision: evidenceRevision,
        deviceKey: deviceKey,
        participantKey: participantKey,
        placementKey: placementKey,
        gait: gait,
        metersPerStep: metersPerStep,
        developmentTrialIds: List.unmodifiable(
          development.map((trial) => trial.trialId),
        ),
        validationTrialIds: List.unmodifiable(
          validation.map((trial) => trial.trialId),
        ),
        maxObservedValidationRelativeError: worstRelativeDistanceError,
      ),
    );
  }
}

class AndroidMeasuredStepInterval {
  const AndroidMeasuredStepInterval({
    required this.start,
    required this.end,
    required this.receivedAt,
    required this.steps,
    required this.distanceMeters,
    required this.evidenceRevision,
  });
  final DateTime start;
  final DateTime end;
  final DateTime receivedAt;
  final int steps;
  final double distanceMeters;
  final String evidenceRevision;
}

/// Optional, causal Android motion estimator. Without a verified profile it
/// will always return null. A resulting interval must still be admitted by the
/// session's exclusive AdaptiveDistanceLedger before it may affect metrics.
class AndroidCalibratedStepDistanceAuthority {
  AndroidCalibratedStepDistanceAuthority(this.calibration);

  final AndroidStepLengthCalibration? calibration;
  String? _sessionId;
  String? _sourceEpoch;
  DateTime? _lastCapture;
  DateTime? _lastReceipt;
  int? _lastCumulativeSteps;

  void reset() {
    _sessionId = _sourceEpoch = null;
    _lastCapture = _lastReceipt = null;
    _lastCumulativeSteps = null;
  }

  AndroidMeasuredStepInterval? observe({
    required String sessionId,
    required String sourceEpoch,
    required DateTime sourceEpochStart,
    required AndroidStepGait gait,
    required String deviceKey,
    required String participantKey,
    required String placementKey,
    required bool motionAuthoritative,
    required StepSensorSource sensorSource,
    required DateTime capturedAt,
    required DateTime receivedAt,
    required int cumulativeSteps,
  }) {
    final profile = calibration;
    if (profile == null ||
        !motionAuthoritative ||
        sensorSource != StepSensorSource.androidStepCounter ||
        !profile.appliesTo(
          gait: gait,
          deviceKey: deviceKey,
          participantKey: participantKey,
          placementKey: placementKey,
        ) ||
        sessionId.isEmpty ||
        sourceEpoch.isEmpty) {
      reset();
      return null;
    }
    if (cumulativeSteps < 0 ||
        capturedAt.isAfter(receivedAt) ||
        capturedAt.isBefore(sourceEpochStart) ||
        (_lastCapture != null && !capturedAt.isAfter(_lastCapture!)) ||
        (_lastReceipt != null && receivedAt.isBefore(_lastReceipt!))) {
      return null;
    }
    if (_sessionId != sessionId || _sourceEpoch != sourceEpoch) {
      reset();
      _sessionId = sessionId;
      _sourceEpoch = sourceEpoch;
    }
    final previousCapture = _lastCapture;
    final previousSteps = _lastCumulativeSteps;
    _lastCapture = capturedAt;
    _lastReceipt = receivedAt;
    _lastCumulativeSteps = cumulativeSteps;
    if (previousCapture == null ||
        previousSteps == null ||
        cumulativeSteps <= previousSteps ||
        previousCapture.isBefore(sourceEpochStart)) {
      // First packet, counter reset, or a previously unowned span: anchor
      // only. TYPE_STEP_COUNTER cannot timestamp individual batched steps.
      return null;
    }
    final delta = cumulativeSteps - previousSteps;
    final distance = delta * profile.metersPerStep;
    if (!distance.isFinite || distance <= 0) return null;
    return AndroidMeasuredStepInterval(
      start: previousCapture,
      end: capturedAt,
      receivedAt: receivedAt,
      steps: delta,
      distanceMeters: distance,
      evidenceRevision: profile.evidenceRevision,
    );
  }
}
