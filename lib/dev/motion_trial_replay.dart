import 'dart:math' as math;

import '../core/services/sensor/step_sensor_types.dart';
import '../features/iod/domain/models/iod_sensor_snapshot.dart';
import '../features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import '../features/workout/domain/services/research_running_step_length.dart';
import '../features/workout/domain/services/research_walking_step_length.dart';
import '../features/workout/domain/services/step_motion_gate.dart';
import '../features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart';
import '../features/workout/presentation/screens/record/workout_motion_accounting.dart';

DateTime trialTime(num us) =>
    DateTime.fromMicrosecondsSinceEpoch(us.toInt(), isUtc: true);

/// Controlled motion-gate trial, reusing the audit's gate/authority/ledger path.
/// Step ownership is fixed, as in test/helpers/motion_audit/replay.dart. GPS is
/// recorded context; this does not replay GPS filters, IOD or source arbitration.
/// Labels never reach a policy. Events are delivered in recorded receipt order.
class MotionTrialReplay {
  MotionTrialReplay(Map<String, dynamic> header)
    : _runs = [
        for (final name in ['native_only', 'production', 'refined'])
          _PolicyRun(name, header),
      ];
  final List<_PolicyRun> _runs;

  Map<String, Object?> add(Map<String, dynamic> event) => {
    for (final run in _runs) run.name: run.add(event),
  };
}

class _PolicyRun {
  _PolicyRun(this.name, Map<String, dynamic> header)
    : origin = trialTime(header['started_at_us'] as num),
      activity = header['activity'] as String,
      heightCm = (header['height_cm'] as num?)?.toDouble(),
      gender = header['gender'] as String?,
      gate = StepMotionGate(
        experimentalPolicy: name == 'refined'
            ? _policy(header['experimental_policy'] as Map)
            : null,
      ),
      ledger = AdaptiveDistanceLedger(
        activityType: header['activity'] as String,
      ) {
    ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
    authority.changeLane('step_fallback', origin);
  }

  static ExperimentalMotionPolicy _policy(Map p) => ExperimentalMotionPolicy(
    minAccelerationMeanMs2: (p['min_acceleration_mean_ms2'] as num).toDouble(),
    quietGyroVarianceRad2S2: (p['quiet_gyro_variance_rad2s2'] as num)
        .toDouble(),
    quietMagneticVarianceUt2: (p['quiet_magnetic_variance_ut2'] as num)
        .toDouble(),
    correlationThreshold: (p['correlation_threshold'] as num).toDouble(),
    useMagnetometer: p['use_magnetometer'] as bool,
  );

  final String name, activity;
  final DateTime origin;
  final double? heightCm;
  final String? gender;
  final StepMotionGate gate;
  final AdaptiveDistanceLedger ledger;
  final authority = NativeStepDistanceAuthority();
  DateTime? lastCapture;
  StepSensorSource? lastSource;
  int lastSteps = 0, nativeAccepted = 0;
  final captures = <DateTime, ({int steps, double? offeredMeters})>{};
  final reported = <DateTime, String>{};

  Map<String, Object?> add(Map<String, dynamic> e) {
    final receipt = trialTime(e['receipt_us'] as num);
    final credits = <Map<String, Object?>>[];
    void drain() {
      for (final credit in authority.drainValidated(
        gate: gate,
        ledger: ledger,
        origin: origin,
        receivedAt: receipt,
      )) {
        credits.add({
          'capture_us': credit.capture.microsecondsSinceEpoch,
          'meters': credit.meters,
          'source': credit.nativeDistance
              ? 'native_distance'
              : 'existing_step_length_model',
        });
      }
    }

    MotionValidationResult? result;
    Map<String, Object?>? increment;
    if (e['type'] == 'imu') {
      final x = (e['x'] as num).toDouble();
      final y = (e['y'] as num).toDouble();
      final z = (e['z'] as num).toDouble();
      final capture = trialTime(e['capture_us'] as num);
      if (!capture.isAfter(receipt)) {
        gate.observe((
          kind: MotionSensorKind.values.byName(e['kind'] as String),
          timestamp: capture,
          magnitude: IodSensorSnapshot.computeVectorMagnitude(x, y, z),
        ));
      }
    } else if (e['type'] == 'native_update') {
      final capture = e['capture_us'] == null
          ? null
          : trialTime(e['capture_us'] as num);
      final source = StepSensorSource.values.byName(e['source'] as String);
      final steps = e['active_steps'] as int;
      final update = WorkoutStepUpdate(
        totalSessionSteps: e['total_steps'] as int,
        activeSessionSteps: steps,
        deltaSteps: e['delta_steps'] as int,
        currentCadenceSpm: e['cadence_spm'] as int,
        avgCadenceSpm: e['average_cadence_spm'] as int,
        timestamp: trialTime(e['timestamp_us'] as num),
        capturedAt: capture,
        isPaused: e['paused'] as bool,
        source: source,
        isCadenceAvailable: e['cadence_available'] as bool,
        nativeDistanceDeltaMeters: (e['distance_delta_m'] as num?)?.toDouble(),
        nativeDistanceStartedAt: e['distance_start_us'] == null
            ? null
            : trialTime(e['distance_start_us'] as num),
      );
      // Same cumulative publication guard as Record. Do not backfill duplicates.
      if (steps >= lastSteps && !update.isPaused) {
        if (lastSource != null && source != lastSource) {
          gate.clearObservationWindow();
          authority.reset();
          lastCapture = null;
        }
        lastSource = source;
        final delta = steps - lastSteps;
        lastSteps = steps;
        final start = lastCapture;
        if (capture != null && !capture.isAfter(receipt)) lastCapture = capture;
        final metersPerStep = activity == 'walking'
            ? (heightCm == null
                  ? null
                  : ResearchWalkingStepLength.pratamaMeters(
                      heightMeters: heightCm! / 100,
                      gender: gender,
                    ))
            : ResearchRunningStepLength.estimateMeters(
                activityType: activity,
                heightCm: heightCm,
                cadenceSpm: update.isCadenceAvailable
                    ? update.currentCadenceSpm
                    : null,
              );
        final distanceStart = update.nativeDistanceStartedAt ?? start;
        final seconds = capture != null && distanceStart != null
            ? capture.difference(distanceStart).inMicroseconds / 1e6
            : 0.0;
        final meters =
            update.nativeDistanceDeltaMeters ?? delta * (metersPerStep ?? 0);
        final offeredMeters =
            update.nativeDistanceDeltaMeters ??
            (metersPerStep == null ? null : delta * metersPerStep);
        increment = {
          'capture_us': capture?.microsecondsSinceEpoch,
          'start_us': start?.microsecondsSinceEpoch,
          'steps': delta,
          'offered_m': offeredMeters,
        };
        result = name == 'native_only'
            ? const MotionValidationResult(
                MotionDecision.accepted,
                'native_only_bypass',
              )
            : gate.validateInterval(
                steps: math.max(0, delta),
                start: start,
                end: capture ?? update.timestamp,
                receivedAt: receipt,
                implausibleInterval:
                    seconds > 0 &&
                    (!meters.isFinite ||
                        meters < 0 ||
                        meters / seconds >
                            KinematicLimits.forActivity(activity).maxSpeedMs),
              );
        if (name == 'native_only') nativeAccepted += delta;
        if (capture != null && name == 'refined') {
          captures.putIfAbsent(
            capture,
            () => (steps: delta, offeredMeters: offeredMeters),
          );
        }
        // Keep the zero-step origin anchor, never an uncertain distance packet.
        // Refined experiments may defer uncertain spans until later evidence.
        final originAnchor =
            start == null &&
            delta == 0 &&
            update.nativeDistanceDeltaMeters == null;
        if (result.decision == MotionDecision.rejected ||
            (name != 'refined' &&
                result.decision != MotionDecision.accepted &&
                !originAnchor)) {
          if (name == 'refined') {
            gate.finishPending();
            drain();
          }
          authority.reset();
        } else {
          if (name == 'refined') drain();
          final distance = authority.accept(
            update,
            lane: 'step_fallback',
            activityType: activity,
            active: true,
            receivedAt: receipt,
            metersPerStep: metersPerStep,
          );
          final distanceOrigin = authority.acceptedStart;
          if (distance != null && distanceOrigin != null && capture != null) {
            if (name == 'refined') {
              authority.deferDistance(
                capture: capture,
                start: distanceOrigin,
                end: capture,
                meters: distance,
                generation: ledger.generation,
              );
            } else if (ledger.credit(
              DistanceSource.motion,
              startUs: distanceOrigin.difference(origin).inMicroseconds,
              endUs: capture.difference(origin).inMicroseconds,
              meters: distance,
              receivedAtUs: receipt.difference(origin).inMicroseconds,
              supported: result.decision == MotionDecision.accepted,
            )) {
              credits.add({
                'capture_us': capture.microsecondsSinceEpoch,
                'meters': distance,
                'source': authority.usedNativeDistance
                    ? 'native_distance'
                    : 'existing_step_length_model',
              });
            }
          }
        }
      }
    }
    // Match Record's native/ticker resolution points, not every IMU event.
    if (name == 'refined' &&
        ['native_update', 'tick', 'stop'].contains(e['type'])) {
      gate.resolvePending(receipt);
      if (e['type'] == 'stop') gate.finishPending();
      drain();
    }
    final settlements = <Map<String, Object?>>[];
    if (name == 'refined') {
      for (final entry in captures.entries) {
        final status = gate.decisionAt(entry.key);
        final state =
            '${status?.decision.name}:${status?.terminal}:${status?.reason}';
        if (reported[entry.key] != state) {
          reported[entry.key] = state;
          settlements.add({
            'capture_us': entry.key.microsecondsSinceEpoch,
            'steps': entry.value.steps,
            'offered_m': entry.value.offeredMeters,
            'decision': status?.decision.name ?? 'uncertain',
            'terminal': status?.terminal ?? true,
            'reason': status?.reason ?? 'expired_uncertain_capture',
          });
        }
      }
      final cutoff = receipt.subtract(StepMotionGate.observationHistory);
      captures.removeWhere((capture, _) => capture.isBefore(cutoff));
      reported.removeWhere((capture, _) => capture.isBefore(cutoff));
    }
    final f = gate.latestFeatures;
    return {
      'accepted_steps': name == 'native_only'
          ? nativeAccepted
          : gate.acceptedSteps,
      'rejected_steps': gate.rejectedSteps,
      'uncertain_steps': gate.uncertainSteps,
      'pending_steps': gate.pendingSteps,
      'pending_distance_increments': authority.pendingDistanceCount,
      'pending_distance_m': authority.pendingDistanceMeters,
      'authoritative_credited_m': ledger.distanceMeters,
      'native_increment': increment,
      if (result != null)
        'decision': {'value': result.decision.name, 'reason': result.reason},
      if (f != null)
        'features': {
          'start_us': f.start.microsecondsSinceEpoch,
          'end_us': f.end.microsecondsSinceEpoch,
          'acceleration_mean_ms2': f.accelerationMeanMs2,
          'gyro_variance_rad2s2': f.gyroVarianceRad2S2,
          'magnetic_variance_ut2': f.magneticVarianceUt2,
          'acceleration_rhythm': f.accelerationRhythm,
          'gyro_rhythm': f.gyroRhythm,
        },
      'settlements': settlements,
      'credits': credits,
    };
  }
}
