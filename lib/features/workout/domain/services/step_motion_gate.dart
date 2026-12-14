import 'dart:collection';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';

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

class _PendingMotionInterval {
  _PendingMotionInterval(this.start, this.end, this.steps);
  final DateTime start, end;
  final int steps;
  MotionDecision decision = MotionDecision.uncertain;
  bool terminal = false;
  String reason = 'pending_capture_support';
}

class StepMotionGate {
  StepMotionGate({this.experimentalPolicy});
  final ExperimentalMotionPolicy? experimentalPolicy;
  MotionWindowFeatures? _latestFeatures;
  MotionWindowFeatures? get latestFeatures => _latestFeatures;
  final _experimentalIntervals = <DateTime, _PendingMotionInterval>{};
  DateTime? _lastExperimentalCapture, _lastExperimentalReceipt;
  int expiredUncertainSteps = 0;
  static const observationHistory = Duration(seconds: 30);
  // Capacity derived from existing history and the 40 ms observation throttle.
  static const maxPendingIntervals = 30000 ~/ 40;

  int get pendingSteps => _experimentalIntervals.values
      .where((i) => !i.terminal)
      .fold(0, (sum, i) => sum + i.steps);

  ({MotionDecision decision, bool terminal, String reason})? decisionAt(
    DateTime capture,
  ) {
    if (experimentalPolicy == null) return _productionDecisions[capture];
    final interval = _experimentalIntervals[capture];
    return interval == null
        ? null
        : (
            decision: interval.decision,
            terminal: interval.terminal,
            reason: interval.reason,
          );
  }

  void _settle(_PendingMotionInterval interval, MotionValidationResult result) {
    if (interval.terminal || result.decision == MotionDecision.uncertain) {
      return;
    }
    interval.decision = result.decision;
    interval.reason = result.reason;
    interval.terminal = true;
    uncertainSteps -= interval.steps;
    if (result.decision == MotionDecision.accepted) {
      acceptedSteps += interval.steps;
      if (interval.steps > 0 &&
          (_lastAcceptedStepTime == null ||
              interval.end.isAfter(_lastAcceptedStepTime!))) {
        _lastAcceptedStepTime = interval.end;
      }
      _cadenceSteps += interval.steps;
      _cadenceUs += interval.end.difference(interval.start).inMicroseconds;
    } else {
      rejectedSteps += interval.steps;
    }
  }

  /// Re-evaluate only unresolved original capture intervals, within retained
  /// support. Terminal rejected/accepted intervals are never reconsidered.
  void resolvePending(
    DateTime receivedAt, {
    bool Function(DateTime, DateTime)? gpsSupports,
  }) {
    if (experimentalPolicy == null) return;
    for (final interval in _experimentalIntervals.values) {
      if (interval.terminal) continue;
      if (receivedAt.difference(interval.end) > observationHistory) {
        interval.terminal = true;
        interval.reason = 'expired_uncertain_capture';
        expiredUncertainSteps += interval.steps;
      } else {
        final result = gpsSupports?.call(interval.start, interval.end) == true
            ? const MotionValidationResult(
                MotionDecision.accepted,
                'gps_displacement',
              )
            : _experimentalDecision(interval.start, interval.end, receivedAt);
        interval.reason = result.reason;
        _settle(interval, result);
      }
    }
    final cutoff = receivedAt.subtract(observationHistory);
    _experimentalIntervals.removeWhere(
      (_, i) => i.terminal && i.end.isBefore(cutoff),
    );
    while (_experimentalIntervals.length > maxPendingIntervals) {
      final first = _experimentalIntervals.remove(
        _experimentalIntervals.keys.first,
      )!;
      if (!first.terminal) expiredUncertainSteps += first.steps;
    }
  }

  /// Close unresolved evidence at pause/finish without promoting or rejecting it.
  void finishPending() {
    if (experimentalPolicy == null) return;
    for (final interval in _experimentalIntervals.values) {
      if (!interval.terminal) {
        interval.terminal = true;
        interval.reason = 'closed_uncertain_capture';
        expiredUncertainSteps += interval.steps;
      }
    }
  }

  MotionValidationResult _validateExperimental({
    required int steps,
    required DateTime? start,
    required DateTime end,
    required DateTime receivedAt,
    required bool stationaryGps,
    required bool gpsMovement,
    required bool implausibleInterval,
  }) {
    final previous = _experimentalIntervals[end];
    if (previous != null ||
        (_lastExperimentalCapture != null &&
            !end.isAfter(_lastExperimentalCapture!))) {
      return MotionValidationResult(
        previous?.decision ?? MotionDecision.uncertain,
        'duplicate_or_older_capture',
      );
    }
    if (_lastExperimentalCapture != null &&
        start != null &&
        start.isBefore(_lastExperimentalCapture!)) {
      return const MotionValidationResult(
        MotionDecision.uncertain,
        'overlapping_capture_support',
      );
    }
    if (!end.isAfter(receivedAt)) _lastExperimentalCapture = end;
    _lastExperimentalReceipt = receivedAt;
    if (start == null ||
        !end.isAfter(start) ||
        end.isAfter(receivedAt) ||
        steps < 0) {
      final unsupported =
          _PendingMotionInterval(start ?? end, end, math.max(0, steps))
            ..terminal = true
            ..reason = 'missing_capture_support';
      _experimentalIntervals[end] = unsupported;
      uncertainSteps += unsupported.steps;
      expiredUncertainSteps += unsupported.steps;
      resolvePending(receivedAt);
      return const MotionValidationResult(
        MotionDecision.uncertain,
        'missing_capture_support',
      );
    }
    final interval = _PendingMotionInterval(start, end, steps);
    _experimentalIntervals[end] = interval;
    uncertainSteps += steps;
    if (implausibleInterval ||
        steps * 1000000 / end.difference(start).inMicroseconds > 4.5) {
      _settle(
        interval,
        const MotionValidationResult(
          MotionDecision.rejected,
          'implausible_interval_speed',
        ),
      );
    } else if (stationaryGps) {
      _settle(
        interval,
        const MotionValidationResult(
          MotionDecision.rejected,
          'outdoor_stationary_gps',
        ),
      );
    } else if (gpsMovement) {
      _settle(
        interval,
        const MotionValidationResult(
          MotionDecision.accepted,
          'gps_displacement',
        ),
      );
    }
    resolvePending(receivedAt);
    return MotionValidationResult(interval.decision, interval.reason);
  }

  static double? _finiteFeature(double? value) =>
      value != null && value.isFinite ? value : null;

  MotionWindowFeatures _features(DateTime start, DateTime end) {
    final a = _window(MotionSensorKind.acceleration, start, end);
    final r = _window(MotionSensorKind.rotation, start, end);
    final m = experimentalPolicy!.useMagnetometer
        ? _window(MotionSensorKind.magneticField, start, end)
        : null;
    return MotionWindowFeatures(
      start: start,
      end: end,
      accelerationMeanMs2: _finiteFeature(
        a == null ? null : a.reduce((x, y) => x + y) / a.length,
      ),
      gyroVarianceRad2S2: _finiteFeature(r == null ? null : _variation(r)),
      magneticVarianceUt2: _finiteFeature(m == null ? null : _variation(m)),
      accelerationRhythm: _finiteFeature(a == null ? null : _periodicRhythm(a)),
      gyroRhythm: _finiteFeature(r == null ? null : _periodicRhythm(r)),
    );
  }

  bool _gaitEvidence(MotionWindowFeatures f) =>
      f.accelerationMeanMs2 != null &&
      f.accelerationRhythm != null &&
      f.accelerationMeanMs2! >= experimentalPolicy!.minAccelerationMeanMs2 &&
      f.accelerationRhythm! >= experimentalPolicy!.correlationThreshold;

  MotionValidationResult _experimentalWindow(
    MotionWindowFeatures f,
    DateTime receivedAt,
  ) {
    final p = experimentalPolicy!;
    final hasGyro = f.gyroVarianceRad2S2 != null && f.gyroRhythm != null;
    final magQuiet =
        f.magneticVarianceUt2 != null &&
        f.magneticVarianceUt2! <= p.quietMagneticVarianceUt2;
    if (_gaitEvidence(f)) {
      if (hasGyro &&
          (f.gyroVarianceRad2S2! <= p.quietGyroVarianceRad2S2 ||
              f.gyroRhythm! >= p.correlationThreshold)) {
        return const MotionValidationResult(
          MotionDecision.accepted,
          'gait_energy_and_consistent_rotation',
        );
      }
      if (f.magneticVarianceUt2 != null && !magQuiet) {
        return const MotionValidationResult(
          MotionDecision.accepted,
          'gait_with_magnetic_corroboration',
        );
      }
      // Phone handling can conflict with gait. Two complete non-overlapping
      // gait-energy/rhythm windows allow sustained movement without requiring
      // magnetic diversity (treadmills and uniform fields remain supported).
      for (final neighborStart in [
        f.start.subtract(kActiveBoutTimeout),
        f.end,
      ]) {
        final neighborEnd = neighborStart.add(kActiveBoutTimeout);
        if (!neighborEnd.isAfter(receivedAt) &&
            _gaitEvidence(_features(neighborStart, neighborEnd))) {
          return const MotionValidationResult(
            MotionDecision.accepted,
            'sustained_gait_during_handling',
          );
        }
      }
      return MotionValidationResult(
        MotionDecision.uncertain,
        f.magneticVarianceUt2 == null
            ? 'missing_magnetic_rotation_conflict'
            : 'quiet_field_rotation_conflict',
      );
    }
    final nonPeriodic =
        f.accelerationMeanMs2 != null &&
        f.accelerationRhythm != null &&
        f.accelerationRhythm! < p.correlationThreshold;
    // Low magnetic variation is never a stand-alone veto. This requires an
    // observed non-periodic acceleration signal AND non-periodic rotation.
    if (nonPeriodic &&
        hasGyro &&
        f.gyroRhythm! < p.correlationThreshold &&
        magQuiet) {
      return MotionValidationResult(
        MotionDecision.rejected,
        f.accelerationMeanMs2! < p.minAccelerationMeanMs2 &&
                f.gyroVarianceRad2S2! <= p.quietGyroVarianceRad2S2
            ? 'quiet_non_gait_three_sensor_window'
            : 'non_gait_motion_stable_field',
      );
    }
    return const MotionValidationResult(
      MotionDecision.uncertain,
      'conflicting_or_missing_motion_evidence',
    );
  }

  MotionValidationResult _experimentalDecision(
    DateTime start,
    DateTime end,
    DateTime receivedAt,
  ) {
    var windowEnd = end;
    if (end.difference(start) < kActiveBoutTimeout) {
      final observations = _observations[MotionSensorKind.acceleration];
      if (observations != null &&
          observations.isNotEmpty &&
          !observations.first.at.isAfter(start)) {
        final firstComplete = observations.first.at.add(kActiveBoutTimeout);
        if (firstComplete.isAfter(windowEnd)) windowEnd = firstComplete;
      }
    }
    if (windowEnd.isAfter(receivedAt)) {
      return const MotionValidationResult(
        MotionDecision.uncertain,
        'pending_startup_window',
      );
    }
    MotionValidationResult? firstDecision;
    var mixed = false;
    var first = true;
    do {
      var windowStart = windowEnd.subtract(kActiveBoutTimeout);
      if (end.difference(start) >= kActiveBoutTimeout &&
          windowStart.isBefore(start)) {
        windowStart = start;
        windowEnd = start.add(kActiveBoutTimeout);
      }
      final f = _features(windowStart, windowEnd);
      if (first) {
        _latestFeatures = f;
        _lastMagneticVariation = f.magneticVarianceUt2;
        first = false;
      }
      final result = _experimentalWindow(f, receivedAt);
      firstDecision ??= result;
      if (result.decision != firstDecision.decision) mixed = true;
      windowEnd = windowStart;
    } while (windowEnd.isAfter(start));
    // A native batch is indivisible: never allocate counts to subwindows or
    // discard genuine gait because another part of the batch was non-gait.
    return mixed
        ? const MotionValidationResult(
            MotionDecision.uncertain,
            'mixed_native_batch_evidence',
          )
        : firstDecision;
  }

  final _observations =
      <MotionSensorKind, Queue<({DateTime at, double value})>>{};
  int acceptedSteps = 0, rejectedSteps = 0, uncertainSteps = 0;
  int _cadenceSteps = 0, _cadenceUs = 0;
  final _uncertainIntervals =
      <({DateTime start, DateTime end, int steps, String reason})>[];
  final _reasonTotals = <MotionDecision, Map<String, int>>{};
  final _productionDecisions =
      <DateTime, ({MotionDecision decision, bool terminal, String reason})>{};
  final _gpsChecks = <DateTime, Object>{};
  DateTime? _lastReconciledAcceleration;

  void _prunePending(DateTime now) {
    final cutoff = now.subtract(observationHistory);
    // Expiry removes recovery eligibility, never the conserved uncertainty.
    _uncertainIntervals.removeWhere((i) => i.end.isBefore(cutoff));
    while (_uncertainIntervals.length > maxPendingIntervals) {
      _uncertainIntervals.removeAt(0);
    }
    _productionDecisions.removeWhere((at, _) => at.isBefore(cutoff));
    while (_productionDecisions.length > maxPendingIntervals) {
      _productionDecisions.remove(_productionDecisions.keys.first);
    }
    _gpsChecks.removeWhere((at, _) => !_productionDecisions.containsKey(at));
  }

  void _countReason(MotionDecision decision, String reason, int steps) {
    if (steps == 0) return;
    final totals = _reasonTotals.putIfAbsent(decision, () => {});
    final total = (totals[reason] ?? 0) + steps;
    if (total == 0) {
      totals.remove(reason);
    } else {
      totals[reason] = total;
    }
  }

  /// Late GPS or a completed startup IMU window may resolve uncertain counts.
  /// Rejected counts are never queued; IMU cannot revive stationary conflicts.
  void reconcileGpsSupport(
    bool Function(DateTime start, DateTime end) supports, {
    DateTime? now,
    Object? gpsRevision,
  }) {
    if (experimentalPolicy != null) {
      if (now ?? _lastExperimentalReceipt case final receipt?) {
        resolvePending(receipt, gpsSupports: supports);
      }
      return;
    }
    if (now != null) _prunePending(now);
    final samples = _observations[MotionSensorKind.acceleration];
    final accelerationAt = samples == null || samples.isEmpty
        ? null
        : samples.last.at;
    final newAcceleration = accelerationAt != _lastReconciledAcceleration;
    _lastReconciledAcceleration = accelerationAt;
    _uncertainIntervals.removeWhere((interval) {
      final checkGps =
          gpsRevision == null || _gpsChecks[interval.end] != gpsRevision;
      final gps = checkGps && supports(interval.start, interval.end);
      if (gpsRevision != null) _gpsChecks[interval.end] = gpsRevision;
      final motion =
          !gps &&
              now != null &&
              newAcceleration &&
              interval.reason == 'insufficient_aligned_motion'
          ? _completedStartupWindow(interval.start, interval.end, now)
          : null;
      if (!gps && motion == null) return false;
      _productionDecisions[interval.end] = (
        decision: MotionDecision.accepted,
        terminal: true,
        reason: gps ? 'gps_displacement' : motion!.reason,
      );
      _gpsChecks.remove(interval.end);
      uncertainSteps -= interval.steps;
      acceptedSteps += interval.steps;
      _countReason(MotionDecision.uncertain, interval.reason, -interval.steps);
      _countReason(
        MotionDecision.accepted,
        gps ? 'gps_displacement' : motion!.reason,
        interval.steps,
      );
      if (_lastAcceptedStepTime == null ||
          interval.end.isAfter(_lastAcceptedStepTime!)) {
        _lastAcceptedStepTime = interval.end;
      }
      _cadenceSteps += interval.steps;
      _cadenceUs += interval.end.difference(interval.start).inMicroseconds;
      return true;
    });
  }

  /// The existing bout timeout supplies a short causal window. Thirty seconds
  /// of bounded history allow capture-aligned native batches; older support is
  /// unknown. No samples are synthesized across missing sensor intervals.
  void observe(MotionSensorObservation observation) {
    if (!observation.magnitude.isFinite || observation.magnitude < 0) return;
    final queue = _observations.putIfAbsent(observation.kind, Queue.new);
    if (queue.isNotEmpty && !observation.timestamp.isAfter(queue.last.at)) {
      return;
    }
    // 20 Hz suffices for the existing 0.65–4.5 Hz gait band. This throttles
    // feature work, while the shared acquisition retains its own observations.
    if (queue.isNotEmpty &&
        observation.timestamp.difference(queue.last.at).inMilliseconds < 40) {
      return;
    }
    queue.add((at: observation.timestamp, value: observation.magnitude));
    final cutoff = observation.timestamp.subtract(const Duration(seconds: 30));
    while (queue.isNotEmpty && queue.first.at.isBefore(cutoff)) {
      queue.removeFirst();
    }
  }

  void clearObservationWindow() {
    _observations.clear();
    _uncertainIntervals.clear();
    _productionDecisions.clear();
    _gpsChecks.clear();
    _lastReconciledAcceleration = null;
    if (experimentalPolicy != null) {
      expiredUncertainSteps += pendingSteps;
      _experimentalIntervals.clear();
      _lastExperimentalCapture = _lastExperimentalReceipt = null;
      _latestFeatures = null;
    }
  }

  double? get supportedCadenceSpm =>
      _cadenceUs > 0 ? _cadenceSteps * 60000000 / _cadenceUs : null;

  Map<String, Object?> get validationSnapshot => {
    'motion_policy': experimentalPolicy == null
        ? 'production_759781f9'
        : 'experimental_slac_features_v1',
    if (experimentalPolicy != null) ...{
      'experimental_parameters': experimentalPolicy!.toJson(),
      'pending_steps': pendingSteps,
      'expired_uncertain_steps': expiredUncertainSteps,
      'linear_acceleration_mean_ms2': latestFeatures?.accelerationMeanMs2,
      'gyro_magnitude_variance_rad2s2': latestFeatures?.gyroVarianceRad2S2,
    },
    if (experimentalPolicy == null)
      'step_reason_totals': {
        for (final decision in MotionDecision.values)
          decision.name: Map<String, int>.unmodifiable(
            _reasonTotals[decision] ?? const {},
          ),
      },
    if (experimentalPolicy == null)
      'pending_intervals': _uncertainIntervals.length,
    'accepted_steps': acceptedSteps,
    'rejected_steps': rejectedSteps,
    'uncertain_steps': uncertainSteps,
    'supported_cadence_spm': supportedCadenceSpm,
    'native_activity_recognition': 'unavailable',
    'compass_orientation': 'unavailable',
    'magnetic_magnitude_variation_ut2': _lastMagneticVariation,
  };

  /// Corroborates an existing native count; never detects or creates steps.
  ///
  /// Research basis: SLAC §3.3 (https://doi.org/10.1109/TMC.2017.2757023),
  /// Susi et al. §6 (https://doi.org/10.3390/s130201539), and Khedr & El-Sheimy
  /// §3 (https://doi.org/10.3390/s17112573). Rhythm and multi-sensor consistency
  /// are useful; a uniform field, arm swing, or device rotation is not a veto.
  /// This is an Aetron adaptation, not any paper's classifier or step detector.
  /// The correlation cut at 0.5 is a conservative engineering condition awaiting
  /// real-device validation, not a published accuracy guarantee. The observed
  /// rhythm cannot distinguish a deliberately matched shaking signal from gait.
  /// These are consistency decisions, not physical activity authentication.
  MotionValidationResult validateInterval({
    required int steps,
    required DateTime? start,
    required DateTime end,
    required DateTime receivedAt,
    bool stationaryGps = false,
    bool gpsMovement = false,
    bool implausibleInterval = false,
  }) {
    if (experimentalPolicy != null) {
      return _validateExperimental(
        steps: steps,
        start: start,
        end: end,
        receivedAt: receivedAt,
        stationaryGps: stationaryGps,
        gpsMovement: gpsMovement,
        implausibleInterval: implausibleInterval,
      );
    }
    MotionValidationResult result;
    final impossibleStepRate =
        start != null &&
        end.isAfter(start) &&
        steps * 1000000 / end.difference(start).inMicroseconds > 4.5;
    if (implausibleInterval || impossibleStepRate) {
      result = const MotionValidationResult(
        MotionDecision.rejected,
        'implausible_interval_speed',
      );
    } else if (start == null ||
        !end.isAfter(start) ||
        end.isAfter(receivedAt)) {
      result = const MotionValidationResult(
        MotionDecision.uncertain,
        'missing_capture_support',
      );
    } else if (gpsMovement) {
      result = const MotionValidationResult(
        MotionDecision.accepted,
        'gps_displacement',
      );
    } else {
      result = _motionDecision(start, end, stationaryGps);
    }

    _productionDecisions[end] = (
      decision: result.decision,
      terminal:
          result.decision != MotionDecision.uncertain ||
          result.reason == 'missing_capture_support',
      reason: result.reason,
    );
    _countReason(result.decision, result.reason, steps);
    switch (result.decision) {
      case MotionDecision.accepted:
        acceptedSteps += steps;
        if (steps > 0 &&
            (_lastAcceptedStepTime == null ||
                end.isAfter(_lastAcceptedStepTime!))) {
          _lastAcceptedStepTime = end;
        }
        if (start != null && end.isAfter(start)) {
          _cadenceSteps += steps;
          _cadenceUs += end.difference(start).inMicroseconds;
        }
      case MotionDecision.rejected:
        rejectedSteps += steps;
      case MotionDecision.uncertain:
        uncertainSteps += steps;
        if (steps > 0 &&
            start != null &&
            end.isAfter(start) &&
            !end.isAfter(receivedAt)) {
          _lastReconciledAcceleration = null;
          _uncertainIntervals.add((
            start: start,
            end: end,
            steps: steps,
            reason: result.reason,
          ));
        }
    }
    _prunePending(receivedAt);
    return result;
  }

  MotionValidationResult _motionDecision(
    DateTime start,
    DateTime end,
    bool stationaryGps,
  ) {
    // Every part of a delayed batch must have support. No extrapolation from
    // only the final window into an earlier shaking or missing-sensor span.
    var windowEnd = end;
    var decision = MotionDecision.accepted;
    do {
      var windowStart = windowEnd.subtract(kActiveBoutTimeout);
      // A non-multiple delayed batch uses an overlapping first window,
      // without demanding observations captured before its actual start.
      if (end.difference(start) >= kActiveBoutTimeout &&
          windowStart.isBefore(start)) {
        windowStart = start;
        windowEnd = start.add(kActiveBoutTimeout);
      }
      final accel = _window(
        MotionSensorKind.acceleration,
        windowStart,
        windowEnd,
      );
      final gyro = _window(MotionSensorKind.rotation, windowStart, windowEnd);
      final magnetic = _window(
        MotionSensorKind.magneticField,
        windowStart,
        windowEnd,
      );
      // Capture field variation for audit only; uniform fields and treadmill
      // use make SLAC's indoor magnetic veto unsuitable here.
      if (magnetic != null) _lastMagneticVariation = _variation(magnetic);
      final a = accel == null ? null : _rhythm(accel);
      final r = gyro == null ? null : _rhythm(gyro);
      if (a != null && a >= 0.5) {
        // Rhythmic native detections have corroboration, including treadmill
        // and walking while rotating the handset. Gyro cannot override this.
      } else if (a != null && a < 0.5 && r != null && r < 0.5) {
        decision = MotionDecision.rejected;
        break;
      } else {
        decision = MotionDecision.uncertain;
      }
      windowEnd = windowStart;
    } while (windowEnd.isAfter(start));
    final observedNonGait = decision == MotionDecision.rejected;
    // A point stationary fix conflicts with rhythmic motion, but cannot
    // distinguish gait from identically rhythmic shaking.
    if (stationaryGps && decision == MotionDecision.accepted) {
      decision = MotionDecision.uncertain;
    } else if (stationaryGps && decision == MotionDecision.uncertain) {
      decision = MotionDecision.rejected;
    }
    return MotionValidationResult(decision, switch (decision) {
      MotionDecision.accepted => 'acceleration_rhythm',
      MotionDecision.rejected =>
        observedNonGait
            ? 'non_gait_acceleration_and_rotation'
            : 'stationary_without_aligned_motion',
      MotionDecision.uncertain =>
        stationaryGps
            ? 'stationary_gait_conflict'
            : 'insufficient_aligned_motion',
    });
  }

  MotionValidationResult? _completedStartupWindow(
    DateTime start,
    DateTime end,
    DateTime now,
  ) {
    final samples = _observations[MotionSensorKind.acceleration];
    if (samples == null || samples.isEmpty) return null;
    final intersection = samples
        .where((s) => !s.at.isBefore(start) && !s.at.isAfter(end))
        .map((s) => s.value)
        .toList();
    if (intersection.length < 3 || !_hasDynamicEnergy(intersection)) {
      return null;
    }
    final first = samples.first.at;
    // Only the first contiguous acquisition window can complete a short batch.
    // Never borrow a later walking bout to corroborate an earlier interval.
    if (first.difference(start) > const Duration(milliseconds: 250) ||
        !end.isAfter(first) ||
        end.difference(first) >= kActiveBoutTimeout) {
      return null;
    }
    final windowStart = first.isAfter(start) ? start : first;
    final windowEnd = windowStart.add(kActiveBoutTimeout);
    if (windowEnd.isAfter(now)) return null;
    final accel = _window(
      MotionSensorKind.acceleration,
      windowStart,
      windowEnd,
    );
    if (accel == null) return null;
    // Startup corroboration must persist through both halves. A rhythmic
    // prefix must not normalize a later quiet/noisy suffix into gait. This is
    // an application consistency veto using the existing 0.5 rhythm cutoff;
    // the full window above still requires 35 samples and 250 ms continuity.
    final peak = _rhythmPeak(accel);
    if (peak.score < 0.5) return null;
    final midpoint = windowStart.add(kActiveBoutTimeout ~/ 2);
    for (final bounds in [(windowStart, midpoint), (midpoint, windowEnd)]) {
      final half = samples
          .where((s) => !s.at.isBefore(bounds.$1) && !s.at.isAfter(bounds.$2))
          .toList();
      if (half.length < 3 ||
          _lagCorrelation(half.map((s) => s.value).toList(), peak.lag) < 0.5) {
        return null;
      }
    }
    final decision = _motionDecision(windowStart, windowEnd, false);
    return decision.decision == MotionDecision.accepted ? decision : null;
  }

  double? _lastMagneticVariation;
  double? get magneticMagnitudeVariation => _lastMagneticVariation;

  List<double>? _window(MotionSensorKind kind, DateTime start, DateTime end) {
    final samples = _observations[kind]
        ?.where((s) => !s.at.isBefore(start) && !s.at.isAfter(end))
        .toList();
    // Oxford's existing 250 ms continuity guard, applied to capture time.
    const maxGap = Duration(milliseconds: 250);
    if (samples == null ||
        samples.length < 3 ||
        samples.first.at.difference(start) > maxGap ||
        end.difference(samples.last.at) > maxGap) {
      return null;
    }
    for (var i = 1; i < samples.length; i++) {
      if (samples[i].at.difference(samples[i - 1].at) > maxGap) return null;
    }
    // At least 10 Hz capture is required for IMU rhythm; a low-rate stream is
    // unknown rather than aliased into a gait decision. Field is auxiliary.
    if (kind != MotionSensorKind.magneticField && samples.length < 35) {
      return null;
    }
    return samples.map((s) => s.value).toList();
  }

  static double _variation(List<double> values) {
    final mean = values.reduce((a, b) => a + b) / values.length;
    return values.fold(0.0, (sum, v) => sum + (v - mean) * (v - mean)) /
        values.length;
  }

  /// Experimental correction: a large short-lag correlation also describes a
  /// trend. Remove the least-squares line (including its mean), then require a
  /// positive local correlation peak with at least two periods in the window.
  /// Detrending rationale: NIST §6.4.4.2 / §6.6.2.2:
  /// https://www.itl.nist.gov/div898/handbook/pmc/section6/pmc622.htm
  /// Peak selection is an Aetron consistency rule, not a new step detector.
  /// Keep the existing gait band, window and caller's correlation threshold.
  static double _periodicRhythm(List<double> values) {
    final n = values.length;
    final center = (n - 1) / 2;
    final mean = values.reduce((a, b) => a + b) / n;
    var covariance = 0.0, timeEnergy = 0.0, scale = 0.0;
    for (var i = 0; i < n; i++) {
      final t = i - center;
      covariance += t * (values[i] - mean);
      timeEnergy += t * t;
      scale = math.max(scale, values[i].abs());
    }
    final slope = covariance / timeEnergy;
    final residual = List.generate(
      n,
      (i) => values[i] - mean - slope * (i - center),
    );
    // Floating-point cancellation must not normalize a numerically flat line
    // into perfect rhythm. This is round-off protection, not a sensor budget.
    final roundoff = scale * n * 2.220446049250313e-16;
    if (residual.every((v) => v.abs() <= roundoff)) return 0;
    double correlation(int lag) {
      var cross = 0.0, left = 0.0, right = 0.0;
      for (var i = lag; i < n; i++) {
        final a = residual[i], b = residual[i - lag];
        cross += a * b;
        left += a * a;
        right += b * b;
      }
      return left > 0 && right > 0 ? cross / math.sqrt(left * right) : 0;
    }

    final sampleRate = (n - 1) / (kActiveBoutTimeout.inMilliseconds / 1000);
    // Include the bin straddling the slow-band edge: at 20 Hz, 0.65 Hz
    // has period 30.77 samples and its discrete peak is at lag 31.
    final maxLag = math.min((sampleRate / 0.65).ceil(), n ~/ 2 - 1);
    final correlations = List.generate(maxLag + 2, correlation);
    var best = 0.0;
    for (var lag = (sampleRate / 4.5).ceil(); lag <= maxLag; lag++) {
      final score = correlations[lag];
      if (score > correlations[lag - 1] && score >= correlations[lag + 1]) {
        best = math.max(best, score);
      }
    }
    return best;
  }

  static double _rhythm(List<double> values) => _rhythmPeak(values).score;

  static ({int lag, double score}) _rhythmPeak(List<double> values) {
    var best = (lag: 0, score: 0.0);
    if (!_hasDynamicEnergy(values)) return best;
    // Normalized autocorrelation, without creating a step event. Existing gait
    // band: 0.65–4.5 Hz. Magnitude can contain the second gait harmonic.
    final sampleRate =
        (values.length - 1) / (kActiveBoutTimeout.inMilliseconds / 1000);
    final mean = values.reduce((a, b) => a + b) / values.length;
    for (
      var lag = (sampleRate / 4.5).ceil();
      lag <= (sampleRate / 0.65).floor() && lag < values.length ~/ 2;
      lag++
    ) {
      final score = _lagCorrelation(values, lag, mean: mean);
      if (score.isNaN) return (lag: lag, score: score);
      if (score > best.score) best = (lag: lag, score: score);
    }
    return best;
  }

  static bool _hasDynamicEnergy(List<double> values) {
    if (values.length < 3) return false;
    var minimum = values.first, maximum = values.first;
    for (final v in values) {
      minimum = math.min(minimum, v);
      maximum = math.max(maximum, v);
    }
    // IEEE-754 roundoff guard, not a calibrated motion threshold.
    final roundoff =
        math.max(minimum.abs(), maximum.abs()) *
        values.length *
        2.220446049250313e-16;
    return maximum - minimum > roundoff;
  }

  static double _lagCorrelation(List<double> values, int lag, {double? mean}) {
    if (lag <= 0 || lag >= values.length || !_hasDynamicEnergy(values)) {
      return 0;
    }
    mean ??= values.reduce((a, b) => a + b) / values.length;
    var cross = 0.0, left = 0.0, right = 0.0;
    for (var i = lag; i < values.length; i++) {
      final a = values[i] - mean, b = values[i - lag] - mean;
      cross += a * b;
      left += a * a;
      right += b * b;
    }
    return left > 0 && right > 0 ? cross / math.sqrt(left * right) : 0;
  }

  /// Minimum consecutive rhythmic steps required to confirm locomotion from rest.
  static const int kMinBoutSteps = 5;

  /// Max gap allowed between step events while building an unconfirmed bout.
  static const Duration kMaxBoutBuildGap = Duration(milliseconds: 2200);

  /// Max gap allowed before an already-confirmed stepping bout resets to rest.
  static const Duration kActiveBoutTimeout = Duration(milliseconds: 3500);

  /// Grace window at bout onset during which outdoor GNSS is allowed to observe
  /// the first ~2.5m of displacement before enforcing stationary GPS lock.
  static const Duration kGpsDisplacementGrace = Duration(milliseconds: 3500);

  int _pendingBoutSteps = 0;
  DateTime? _boutStartTime;
  DateTime? _lastCandidateStepTime;
  DateTime? _lastAcceptedStepTime;
  bool _isBoutActive = false;
  bool _wasGpsStationary = false;

  bool get isBoutActive => _isBoutActive;
  DateTime? get lastAcceptedStepTime => _lastAcceptedStepTime;

  void reset() {
    clearObservationWindow();
    acceptedSteps = rejectedSteps = uncertainSteps = 0;
    _cadenceSteps = _cadenceUs = 0;
    _uncertainIntervals.clear();
    _reasonTotals.clear();
    _lastMagneticVariation = null;
    expiredUncertainSteps = 0;
    _pendingBoutSteps = 0;
    _boutStartTime = null;
    _lastCandidateStepTime = null;
    _lastAcceptedStepTime = null;
    _isBoutActive = false;
    _wasGpsStationary = false;
  }

  /// Evaluates a positive incremental sensor step delta [rawDelta] at [now].
  StepMotionGateResult evaluate({
    required int rawDelta,
    required DateTime now,
    required bool isOutdoorGpsStationaryLocked,
    bool? hasNativeGaitEvidence,
    bool hasGpsMovementEvidence = false,
  }) {
    if (hasNativeGaitEvidence == false) {
      reset();
      return const StepMotionGateResult(
        acceptedDelta: 0,
        isActivelyStepping: false,
      );
    }
    if ((_wasGpsStationary &&
            !isOutdoorGpsStationaryLocked &&
            !hasGpsMovementEvidence) ||
        (isOutdoorGpsStationaryLocked && _isBoutActive)) {
      reset();
    }
    _wasGpsStationary = isOutdoorGpsStationaryLocked;
    if (rawDelta <= 0) {
      _expireIfStale(now);
      return StepMotionGateResult(
        acceptedDelta: 0,
        isActivelyStepping: _isBoutActive,
        blockedByStationaryGps: isOutdoorGpsStationaryLocked,
      );
    }

    // Check whether a previously active bout has gone stale due to stillness.
    if (_isBoutActive && _lastCandidateStepTime != null) {
      final gapMs = now.difference(_lastCandidateStepTime!).inMilliseconds;
      final isValidDelayedBatch =
          rawDelta >= kMinBoutSteps &&
          gapMs > 0 &&
          (rawDelta * 1000.0 / gapMs) >= 0.65 &&
          (rawDelta * 1000.0 / gapMs) <= 4.5;
      if (gapMs > kActiveBoutTimeout.inMilliseconds && !isValidDelayedBatch) {
        _isBoutActive = false;
        _pendingBoutSteps = 0;
        _boutStartTime = null;
      }
    }

    // Check whether an unconfirmed pending bout broke rhythm.
    if (!_isBoutActive && _lastCandidateStepTime != null) {
      final gapMs = now.difference(_lastCandidateStepTime!).inMilliseconds;
      if (gapMs > kMaxBoutBuildGap.inMilliseconds || gapMs < 0) {
        _pendingBoutSteps = 0;
        _boutStartTime = null;
      }
    }

    _boutStartTime ??= now;
    _lastCandidateStepTime = now;

    // Outdoor stationary GNSS lock:
    // Allow brief onset buffering (<= 3.5s) in case athlete just started moving
    // and GNSS displacement hasn't crossed 2.5m yet; if GNSS still proves the
    // athlete is standing in the exact same spot beyond the grace window,
    // purge buffered impulses and block step counting completely.
    if (isOutdoorGpsStationaryLocked) {
      final boutAge = now.difference(_boutStartTime!);
      if (_isBoutActive || boutAge > kGpsDisplacementGrace) {
        _isBoutActive = false;
        _pendingBoutSteps = 0;
        _boutStartTime = null;
        return const StepMotionGateResult(
          acceptedDelta: 0,
          isActivelyStepping: false,
          blockedByStationaryGps: true,
        );
      }
      // Within initial grace window: hold candidate steps in pending buffer
      // (capped to a single bout) without crediting until GNSS moves or unlocks.
      _pendingBoutSteps = (_pendingBoutSteps + rawDelta).clamp(0, 12);
      return const StepMotionGateResult(
        acceptedDelta: 0,
        isActivelyStepping: false,
        blockedByStationaryGps: true,
      );
    }

    if (_isBoutActive) {
      _lastAcceptedStepTime = now;
      return StepMotionGateResult(
        acceptedDelta: rawDelta,
        isActivelyStepping: true,
      );
    }

    // Accumulate toward bout confirmation threshold.
    _pendingBoutSteps += rawDelta;
    if (_pendingBoutSteps >= kMinBoutSteps) {
      final flushed = _pendingBoutSteps;
      _pendingBoutSteps = 0;
      _isBoutActive = true;
      _lastAcceptedStepTime = now;
      return StepMotionGateResult(
        acceptedDelta: flushed,
        isActivelyStepping: true,
      );
    }

    return const StepMotionGateResult(
      acceptedDelta: 0,
      isActivelyStepping: false,
    );
  }

  void _expireIfStale(DateTime now) {
    if (_isBoutActive &&
        _lastCandidateStepTime != null &&
        now.difference(_lastCandidateStepTime!) > kActiveBoutTimeout) {
      _isBoutActive = false;
    }
    if (!_isBoutActive &&
        _lastCandidateStepTime != null &&
        now.difference(_lastCandidateStepTime!) > kMaxBoutBuildGap) {
      _pendingBoutSteps = 0;
      _boutStartTime = null;
    }
  }
}
