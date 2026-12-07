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

class StepMotionGate {
  final _observations =
      <MotionSensorKind, Queue<({DateTime at, double value})>>{};
  int acceptedSteps = 0, rejectedSteps = 0, uncertainSteps = 0;
  int _cadenceSteps = 0, _cadenceUs = 0;
  final _uncertainIntervals = <({DateTime start, DateTime end, int steps})>[];

  /// Late GPS support may resolve uncertain observations. Rejected counts are
  /// never queued, so shaking cannot be revived by later genuine walking.
  void reconcileGpsSupport(
    bool Function(DateTime start, DateTime end) supports,
  ) {
    _uncertainIntervals.removeWhere((interval) {
      if (!supports(interval.start, interval.end)) return false;
      uncertainSteps -= interval.steps;
      acceptedSteps += interval.steps;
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

  void clearObservationWindow() => _observations.clear();

  double? get supportedCadenceSpm =>
      _cadenceUs > 0 ? _cadenceSteps * 60000000 / _cadenceUs : null;

  Map<String, Object?> get validationSnapshot => {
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
    } else if (stationaryGps) {
      result = const MotionValidationResult(
        MotionDecision.rejected,
        'outdoor_stationary_gps',
      );
    } else if (gpsMovement) {
      result = const MotionValidationResult(
        MotionDecision.accepted,
        'gps_displacement',
      );
    } else {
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
      result = MotionValidationResult(decision, switch (decision) {
        MotionDecision.accepted => 'acceleration_rhythm',
        MotionDecision.rejected => 'non_gait_acceleration_and_rotation',
        MotionDecision.uncertain => 'insufficient_aligned_motion',
      });
    }
    switch (result.decision) {
      case MotionDecision.accepted:
        acceptedSteps += steps;
        if (steps > 0) _lastAcceptedStepTime = end;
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
          _uncertainIntervals.add((start: start, end: end, steps: steps));
        }
    }
    return result;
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

  static double _rhythm(List<double> values) {
    final mean = values.reduce((a, b) => a + b) / values.length;
    var best = 0.0;
    // Normalized autocorrelation, without creating a step event. Existing gait
    // band: 0.65–4.5 Hz. Magnitude can contain the second gait harmonic.
    final sampleRate =
        (values.length - 1) / (kActiveBoutTimeout.inMilliseconds / 1000);
    for (
      var lag = (sampleRate / 4.5).ceil();
      lag <= (sampleRate / 0.65).floor() && lag < values.length ~/ 2;
      lag++
    ) {
      var cross = 0.0, left = 0.0, right = 0.0;
      for (var i = lag; i < values.length; i++) {
        final a = values[i] - mean, b = values[i - lag] - mean;
        cross += a * b;
        left += a * a;
        right += b * b;
      }
      if (left > 0 && right > 0) {
        best = math.max(best, cross / math.sqrt(left * right));
      }
    }
    return best;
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
    _lastMagneticVariation = null;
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
