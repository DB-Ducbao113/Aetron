part of 'step_motion_gate.dart';

class _PendingMotionInterval {
  _PendingMotionInterval(this.start, this.end, this.steps);
  final DateTime start, end;
  final int steps;
  MotionDecision decision = MotionDecision.uncertain;
  bool terminal = false;
  String reason = 'pending_capture_support';
}

extension _StepMotionGateExperimental on StepMotionGate {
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

  void _resolvePendingExperimental(
    DateTime receivedAt, {
    bool Function(DateTime, DateTime)? gpsSupports,
  }) {
    if (experimentalPolicy == null) return;
    for (final interval in _experimentalIntervals.values) {
      if (interval.terminal) continue;
      if (receivedAt.difference(interval.end) >
          StepMotionGate.observationHistory) {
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
    final cutoff = receivedAt.subtract(StepMotionGate.observationHistory);
    _experimentalIntervals.removeWhere(
      (_, i) => i.terminal && i.end.isBefore(cutoff),
    );
    while (_experimentalIntervals.length > StepMotionGate.maxPendingIntervals) {
      final first = _experimentalIntervals.remove(
        _experimentalIntervals.keys.first,
      )!;
      if (!first.terminal) expiredUncertainSteps += first.steps;
    }
  }

  void _finishPendingExperimental() {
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
      gyroVarianceRad2S2: _finiteFeature(
        r == null ? null : StepMotionSignalMath.populationVariance(r),
      ),
      magneticVarianceUt2: _finiteFeature(
        m == null ? null : StepMotionSignalMath.populationVariance(m),
      ),
      accelerationRhythm: _finiteFeature(
        a == null
            ? null
            : StepMotionSignalMath.periodicRhythm(
                a,
                windowDuration: StepMotionGate.kActiveBoutTimeout,
              ),
      ),
      gyroRhythm: _finiteFeature(
        r == null
            ? null
            : StepMotionSignalMath.periodicRhythm(
                r,
                windowDuration: StepMotionGate.kActiveBoutTimeout,
              ),
      ),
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
        f.start.subtract(StepMotionGate.kActiveBoutTimeout),
        f.end,
      ]) {
        final neighborEnd = neighborStart.add(
          StepMotionGate.kActiveBoutTimeout,
        );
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
    if (end.difference(start) < StepMotionGate.kActiveBoutTimeout) {
      final observations = _observations[MotionSensorKind.acceleration];
      if (observations != null &&
          observations.isNotEmpty &&
          !observations.first.at.isAfter(start)) {
        final firstComplete = observations.first.at.add(
          StepMotionGate.kActiveBoutTimeout,
        );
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
      var windowStart = windowEnd.subtract(StepMotionGate.kActiveBoutTimeout);
      if (end.difference(start) >= StepMotionGate.kActiveBoutTimeout &&
          windowStart.isBefore(start)) {
        windowStart = start;
        windowEnd = start.add(StepMotionGate.kActiveBoutTimeout);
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
}
