import 'dart:collection';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_signal_math.dart';

export 'package:fitness_exercise_application/features/workout/domain/services/step_motion_models.dart';

part 'step_motion_experimental.dart';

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

  /// Re-evaluate only unresolved original capture intervals, within retained
  /// support. Terminal rejected/accepted intervals are never reconsidered.
  void resolvePending(
    DateTime receivedAt, {
    bool Function(DateTime, DateTime)? gpsSupports,
  }) => _resolvePendingExperimental(receivedAt, gpsSupports: gpsSupports);

  /// Close unresolved evidence at pause/finish without promoting or rejecting it.
  void finishPending() => _finishPendingExperimental();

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

  /// Late GPS may resolve retained uncertain counts; terminal decisions stay fixed.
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
    _uncertainIntervals.removeWhere((interval) {
      final checkGps =
          gpsRevision == null || _gpsChecks[interval.end] != gpsRevision;
      final gps = checkGps && supports(interval.start, interval.end);
      if (gpsRevision != null) _gpsChecks[interval.end] = gpsRevision;
      if (!gps) return false;
      _productionDecisions[interval.end] = (
        decision: MotionDecision.accepted,
        terminal: true,
        reason: 'gps_displacement',
      );
      _gpsChecks.remove(interval.end);
      uncertainSteps -= interval.steps;
      acceptedSteps += interval.steps;
      _countReason(MotionDecision.uncertain, interval.reason, -interval.steps);
      _countReason(MotionDecision.accepted, 'gps_displacement', interval.steps);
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
        ? 'production_native_pedometer_sanity_v3'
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

  /// Trusts native counts with capture, rate and stationary sanity checks.
  /// Owner policy 2026-12-15: scalar IMU rhythm must not veto hardware gait.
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
        implausibleInterval: false,
      );
    }
    MotionValidationResult result;
    final impossibleStepRate =
        start != null &&
        end.isAfter(start) &&
        steps * 1000000 / end.difference(start).inMicroseconds > 4.5;
    // Distance plausibility belongs to the distance authority, never counts.
    if (impossibleStepRate) {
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
    } else if (stationaryGps) {
      result = const MotionValidationResult(
        MotionDecision.rejected,
        'stationary_gps_conflict',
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
        if (steps > 0 && start != null && end.isAfter(start)) {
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
    final magnetic = _window(MotionSensorKind.magneticField, start, end);
    if (magnetic != null) {
      _lastMagneticVariation = StepMotionSignalMath.populationVariance(
        magnetic,
      );
    }
    if (stationaryGps) {
      return const MotionValidationResult(
        MotionDecision.rejected,
        'stationary_gps_conflict',
      );
    }
    final acceleration = _observations[MotionSensorKind.acceleration]
        ?.where((s) => !s.at.isBefore(start) && !s.at.isAfter(end))
        .map((s) => s.value)
        .toList();
    // Fewer than three samples cannot establish flatness. Missing/sparse IMU
    // never withholds a native batch or waits for a later acquisition window.
    if (acceleration != null &&
        acceleration.length >= 3 &&
        !StepMotionSignalMath.hasDynamicEnergy(acceleration)) {
      return const MotionValidationResult(
        MotionDecision.rejected,
        'stationary_without_motion',
      );
    }
    // Legacy wire reason: both Record callers use it for native gait coverage.
    return const MotionValidationResult(
      MotionDecision.accepted,
      'acceleration_rhythm',
    );
  }

  double? _lastMagneticVariation;
  double? get magneticMagnitudeVariation => _lastMagneticVariation;

  List<double>? _window(MotionSensorKind kind, DateTime start, DateTime end) =>
      _captureWindow(kind, start, end)?.samples.map((s) => s.value).toList();

  ({List<({DateTime at, double value})> samples, Duration duration})?
  _captureWindow(MotionSensorKind kind, DateTime start, DateTime end) {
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
    return (
      samples: samples,
      duration: samples.last.at.difference(samples.first.at),
    );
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
