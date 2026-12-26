import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';

const originUs = 1767225600000000;
DateTime at(int us) =>
    DateTime.fromMicrosecondsSinceEpoch(originUs + us, isUtc: true);

/// Synthetic or recorded input; vectors retain original timestamps and units.
/// No step detector, interpolation, fitted threshold or hidden ground truth.
class RawImu {
  const RawImu(this.kind, this.us, this.x, this.y, this.z);
  final MotionSensorKind kind;
  final int us;
  final double x, y, z;
  MotionSensorObservation get observation => (
    kind: kind,
    timestamp: at(us),
    magnitude: IodSensorSnapshot.computeVectorMagnitude(x, y, z),
  );
  List<Object> toJson() => [kind.name, us, x, y, z];
}

class NativeBatch {
  const NativeBatch(
    this.captureUs,
    this.receiptUs,
    this.steps,
    this.meters, {
    required this.genuine,
  });
  final int captureUs, receiptUs, steps;
  final double meters;
  final bool genuine;
  List<Object> toJson() => [captureUs, receiptUs, steps, meters, genuine];
}

class Trace {
  Trace(
    this.name,
    List<RawImu> samples,
    List<NativeBatch> batches, {
    this.activity = 'walking',
    this.stationaryGps = false,
  }) : samples = List.unmodifiable(samples),
       batches = List.unmodifiable(batches);
  final String name, activity;
  final List<RawImu> samples;
  final List<NativeBatch> batches;
  final bool stationaryGps;
  Map<String, Object> toJson() => {
    'name': name,
    'provenance': 'synthetic',
    'activity': activity,
    'stationary_gps': stationaryGps,
    'imu_columns': ['kind', 'capture_us', 'x', 'y', 'z'],
    'native_columns': [
      'capture_us',
      'receipt_us',
      'delta_steps',
      'delta_m',
      'genuine_label',
    ],
    'imu': samples.map((s) => s.toJson()).toList(),
    'native': batches.map((b) => b.toJson()).toList(),
  };
}

enum Ablation {
  nativeOnly,
  accelerometer,
  accelerometerGyroscope,
  allSensors;

  String get id => ['A', 'B', 'C', 'D'][index];
  bool includes(MotionSensorKind kind) => switch (kind) {
    MotionSensorKind.acceleration => index >= 1,
    MotionSensorKind.rotation => index >= 2,
    MotionSensorKind.magneticField => index >= 3,
  };
}

/// Uses the existing gate, native distance authority and exclusive ledger.
/// Mirrors Record's rejection/reset and uncertain-distance policy. Scene,
/// source ownership and GPS evidence stay fixed to isolate the motion gate.
Map<String, Object?> replay(
  Trace trace,
  Ablation variant, {
  ExperimentalMotionPolicy? experimentalPolicy,
}) {
  final gate = StepMotionGate(experimentalPolicy: experimentalPolicy);
  final authority = NativeStepDistanceAuthority();
  final ledger = AdaptiveDistanceLedger(activityType: trace.activity);
  ledger.updateSources(atUs: 0, gpsAvailable: false, motionAvailable: true);
  authority.changeLane('step_fallback', at(0));
  WorkoutStepUpdate update(
    int capture,
    int receipt,
    int steps,
    double? meters,
    int? distanceStart,
  ) => WorkoutStepUpdate(
    totalSessionSteps: steps,
    activeSessionSteps: steps,
    deltaSteps: 0,
    currentCadenceSpm: 0,
    avgCadenceSpm: 0,
    timestamp: at(capture),
    capturedAt: at(capture),
    isPaused: false,
    source: StepSensorSource.iosCoreMotion,
    nativeDistanceDeltaMeters: meters,
    nativeDistanceStartedAt: distanceStart == null ? null : at(distanceStart),
  );
  authority.accept(
    update(0, 0, 0, null, null),
    lane: 'step_fallback',
    activityType: trace.activity,
    active: true,
    receivedAt: at(0),
  );
  var capture = 0, cumulative = 0, sampleIndex = 0;
  var falseConfirmed = 0,
      falseRetained = 0,
      genuineConfirmed = 0,
      genuineRetained = 0;
  var falseDistance = 0.0, genuineDistance = 0.0;
  var genuineInput = 0, falseInput = 0;
  int? firstAcceptedUs, firstRejectedUs;
  final decisions = <Map<String, Object?>>[];
  final creditedByCapture = <int, double>{};
  final resolvedAt = <int, int>{};
  void drain(int receipt) {
    for (final credit in authority.drainValidated(
      gate: gate,
      ledger: ledger,
      origin: at(0),
      receivedAt: at(receipt),
    )) {
      final key = credit.capture.microsecondsSinceEpoch - originUs;
      creditedByCapture.update(
        key,
        (m) => m + credit.meters,
        ifAbsent: () => credit.meters,
      );
    }
  }

  void recordResolutions(int receipt) {
    for (final input in trace.batches.where((b) => b.captureUs <= capture)) {
      if (gate.decisionAt(at(input.captureUs))?.decision ==
          MotionDecision.accepted) {
        resolvedAt.putIfAbsent(input.captureUs, () => receipt);
      }
    }
  }

  for (final batch in trace.batches) {
    while (sampleIndex < trace.samples.length &&
        trace.samples[sampleIndex].us <= batch.receiptUs) {
      final sample = trace.samples[sampleIndex++];
      if (variant.includes(sample.kind) &&
          (experimentalPolicy == null ||
              experimentalPolicy.useMagnetometer ||
              sample.kind != MotionSensorKind.magneticField)) {
        gate.observe(sample.observation);
      }
    }
    final result = variant == Ablation.nativeOnly
        ? const MotionValidationResult(
            MotionDecision.accepted,
            'native_only_bypass',
          )
        : gate.validateInterval(
            steps: batch.steps,
            start: at(capture),
            end: at(batch.captureUs),
            receivedAt: at(batch.receiptUs),
            stationaryGps: trace.stationaryGps,
          );
    cumulative += batch.steps;
    final previousCapture = capture;
    capture =
        batch.captureUs; // Consume all native increments, even rejected ones.
    if (batch.genuine) {
      genuineInput += batch.steps;
    } else {
      falseInput += batch.steps;
    }
    if (experimentalPolicy != null) {
      if (result.decision == MotionDecision.rejected) {
        gate.finishPending();
        drain(batch.receiptUs);
        authority.reset();
      } else {
        drain(batch.receiptUs);
        final native = authority.accept(
          update(
            batch.captureUs,
            batch.receiptUs,
            cumulative,
            batch.meters,
            previousCapture,
          ),
          lane: 'step_fallback',
          activityType: trace.activity,
          active: true,
          receivedAt: at(batch.receiptUs),
        );
        final nativeStart = authority.acceptedStart;
        if (native != null && nativeStart != null) {
          authority.deferDistance(
            capture: at(batch.captureUs),
            start: nativeStart,
            end: at(batch.captureUs),
            meters: native,
            generation: ledger.generation,
          );
        }
        drain(batch.receiptUs);
      }
      recordResolutions(batch.receiptUs);
      continue;
    }
    if (result.decision == MotionDecision.accepted) {
      if (batch.steps > 0) firstAcceptedUs ??= batch.receiptUs;
      if (batch.genuine) {
        genuineConfirmed += batch.steps;
      } else {
        falseConfirmed += batch.steps;
      }
    }
    var credited = 0.0;
    if (result.decision != MotionDecision.accepted) {
      if (result.decision == MotionDecision.rejected && batch.steps > 0) {
        firstRejectedUs ??= batch.receiptUs;
      }
      authority.reset();
    } else {
      if (batch.genuine) {
        genuineRetained += batch.steps;
      } else {
        falseRetained += batch.steps;
      }
      final native = authority.accept(
        update(
          batch.captureUs,
          batch.receiptUs,
          cumulative,
          batch.meters,
          previousCapture,
        ),
        lane: 'step_fallback',
        activityType: trace.activity,
        active: true,
        receivedAt: at(batch.receiptUs),
      );
      final start = authority.acceptedStart;
      if (native != null &&
          start != null &&
          ledger.credit(
            DistanceSource.motion,
            startUs: start.microsecondsSinceEpoch - originUs,
            endUs: batch.captureUs,
            meters: native,
            receivedAtUs: batch.receiptUs,
            supported: result.decision == MotionDecision.accepted,
          )) {
        credited = native;
      }
    }
    if (batch.genuine) {
      genuineDistance += credited;
    } else {
      falseDistance += credited;
    }
    decisions.add({
      'capture_us': batch.captureUs,
      'receipt_us': batch.receiptUs,
      'decision': result.decision.name,
      'reason': result.reason,
      'steps': batch.steps,
      'credited_m': credited,
    });
  }
  if (experimentalPolicy != null) {
    gate.finishPending();
    drain(trace.batches.last.receiptUs);
    for (final batch in trace.batches) {
      final status = gate.decisionAt(at(batch.captureUs));
      final decision = status?.decision ?? MotionDecision.uncertain;
      if (decision == MotionDecision.accepted) {
        final receipt = resolvedAt[batch.captureUs]!;
        if (batch.steps > 0 &&
            (firstAcceptedUs == null || receipt < firstAcceptedUs)) {
          firstAcceptedUs = receipt;
        }
        if (batch.genuine) {
          genuineConfirmed += batch.steps;
        } else {
          falseConfirmed += batch.steps;
        }
      }
      if (decision != MotionDecision.rejected) {
        if (batch.genuine) {
          genuineRetained += batch.steps;
        } else {
          falseRetained += batch.steps;
        }
      } else if (batch.steps > 0) {
        firstRejectedUs ??= batch.receiptUs;
      }
      final metres = creditedByCapture[batch.captureUs] ?? 0;
      if (batch.genuine) {
        genuineDistance += metres;
      } else {
        falseDistance += metres;
      }
      decisions.add({
        'capture_us': batch.captureUs,
        'receipt_us': batch.receiptUs,
        'decision': decision.name,
        'reason': status?.reason ?? 'expired_uncertain_capture',
        'steps': batch.steps,
        'credited_m': metres,
        'resolved_receipt_us': resolvedAt[batch.captureUs],
      });
    }
  }
  return {
    'variant': variant.id,
    if (experimentalPolicy != null) ...{
      'policy': experimentalPolicy.toJson(),
      'unresolved_uncertain_steps': gate.uncertainSteps,
      'pending_steps_at_completion': gate.pendingSteps,
      'acceleration_mean_ms2': gate.latestFeatures?.accelerationMeanMs2,
      'gyro_variance_rad2s2': gate.latestFeatures?.gyroVarianceRad2S2,
    },
    'false_input_steps': falseInput,
    'genuine_input_steps': genuineInput,
    'false_confirmed_steps': falseConfirmed,
    'false_retained_steps': falseRetained,
    'genuine_confirmed_steps': genuineConfirmed,
    'genuine_retained_steps': genuineRetained,
    'confirmed_retention': genuineInput == 0
        ? null
        : genuineConfirmed / genuineInput,
    'retained_retention': genuineInput == 0
        ? null
        : genuineRetained / genuineInput,
    'false_credited_m': falseDistance,
    'genuine_credited_m': genuineDistance,
    'total_credited_m': ledger.distanceMeters,
    'first_accept_receipt_s': firstAcceptedUs == null
        ? null
        : firstAcceptedUs / 1e6,
    'first_reject_receipt_s': firstRejectedUs == null
        ? null
        : firstRejectedUs / 1e6,
    'magnetic_variance_ut2': gate.magneticMagnitudeVariation,
    'accepted_steps': variant == Ablation.nativeOnly
        ? cumulative
        : gate.acceptedSteps,
    'uncertain_steps': variant == Ablation.nativeOnly ? 0 : gate.uncertainSteps,
    'rejected_steps': variant == Ablation.nativeOnly ? 0 : gate.rejectedSteps,
    'decisions': decisions,
  };
}

List<RawImu> signals(
  String shape, {
  double hz = 1.8,
  int seconds = 7,
  int periodUs = 50000,
  bool varyingField = false,
}) {
  final random = math.Random(42);
  final samples = <RawImu>[];
  for (var us = 0; us <= seconds * 1000000; us += periodUs) {
    final t = us / 1e6;
    final a = switch (shape) {
      'irregular' => random.nextDouble() * 4,
      'tap' => us == 2000000 ? 4.0 : 0.0,
      'rotation' => 0.0,
      'ramp' => t / seconds * 4,
      _ => 2 + math.sin(2 * math.pi * hz * t),
    };
    final r = switch (shape) {
      'irregular' => random.nextDouble() * 5,
      'rotating_walk' => random.nextDouble() * 9,
      'rotation' => 4.0,
      _ => 0.0,
    };
    final angle = shape == 'rotating_walk' || shape == 'rotation' ? t * 4 : 0.0;
    samples.add(
      RawImu(
        MotionSensorKind.acceleration,
        us,
        a * math.cos(angle),
        a * math.sin(angle),
        0,
      ),
    );
    samples.add(RawImu(MotionSensorKind.rotation, us, r, 0, 0));
    // Shared runtime requests 20 Hz accel/gyro; default magnetometer is 5 Hz.
    if (us % 200000 == 0) {
      final m = varyingField ? 45 + 10 * math.sin(2 * math.pi * 0.5 * t) : 45.0;
      samples.add(
        RawImu(
          MotionSensorKind.magneticField,
          us,
          m * math.cos(angle),
          m * math.sin(angle),
          0,
        ),
      );
    }
  }
  return samples;
}

List<Trace> syntheticTraces() {
  Trace batch(
    String name,
    String shape, {
    double hz = 1.8,
    int steps = 12,
    bool genuine = false,
    bool stationaryGps = false,
    bool varyingField = false,
    int delayUs = 0,
    String activity = 'walking',
  }) => Trace(
    name,
    signals(shape, hz: hz, varyingField: varyingField),
    [
      NativeBatch(
        7000000,
        7000000 + delayUs,
        steps,
        steps * .7,
        genuine: genuine,
      ),
    ],
    stationaryGps: stationaryGps,
    activity: activity,
  );
  Trace stream(String name, double hz, {String activity = 'walking'}) =>
      Trace(name, signals('gait', hz: hz), [
        for (var second = 1; second <= 7; second++)
          NativeBatch(
            second * 1000000,
            second * 1000000,
            (second * hz).floor() - ((second - 1) * hz).floor(),
            ((second * hz).floor() - ((second - 1) * hz).floor()) * .7,
            genuine: true,
          ),
      ], activity: activity);
  final first = signals('irregular');
  final second = signals('gait')
      .where((s) => s.us > 0)
      .map((s) => RawImu(s.kind, s.us + 7000000, s.x, s.y, s.z));
  final third = signals('gait')
      .where((s) => s.us > 0)
      .map((s) => RawImu(s.kind, s.us + 14000000, s.x, s.y, s.z));
  return [
    batch('irregular_shaking', 'irregular'),
    batch('rhythmic_shaking_flat_field', 'gait'),
    batch('rhythmic_shaking_varying_field', 'gait', varyingField: true),
    batch('rhythmic_shaking_stationary_gps', 'gait', stationaryGps: true),
    batch('rotation', 'rotation'),
    batch('screen_tapping', 'tap'),
    batch('monotonic_non_gait_ramp', 'ramp'),
    batch('slow_walking', 'gait', hz: .65, steps: 4, genuine: true),
    batch('normal_walking', 'gait', genuine: true),
    batch(
      'running',
      'gait',
      hz: 3,
      steps: 21,
      genuine: true,
      activity: 'running',
    ),
    batch('treadmill', 'gait', hz: 2, steps: 14, genuine: true),
    batch('walking_rotating_phone', 'rotating_walk', genuine: true),
    batch('delayed_native_batch', 'gait', genuine: true, delayUs: 2000000),
    stream('streaming_slow_walking', .65),
    stream('streaming_normal_walking', 1.8),
    stream('streaming_running', 3, activity: 'running'),
    Trace(
      'shaking_then_walking',
      [...first, ...second, ...third],
      [
        const NativeBatch(7000000, 7000000, 12, 8.4, genuine: false),
        const NativeBatch(14000000, 14000000, 12, 8.4, genuine: true),
        const NativeBatch(21000000, 21000000, 12, 8.4, genuine: true),
      ],
    ),
  ];
}

/// Returns null when JSON structures match exactly except doubles within [tolerance].
String? jsonDifference(
  Object? actual,
  Object? expected, {
  double tolerance = 1e-12,
  String path = r'$',
}) {
  if (actual is double && expected is double) {
    if (actual == expected) return null;
    if (actual.isNaN ||
        expected.isNaN ||
        !actual.isFinite ||
        !expected.isFinite ||
        (actual - expected).abs() > tolerance) {
      return '$path: $actual != $expected (tolerance $tolerance)';
    }
    return null;
  }
  if (actual is List && expected is List) {
    if (actual.length != expected.length) {
      return '$path: length ${actual.length} != ${expected.length}';
    }
    for (var i = 0; i < actual.length; i++) {
      final diff = jsonDifference(
        actual[i],
        expected[i],
        tolerance: tolerance,
        path: '$path[$i]',
      );
      if (diff != null) return diff;
    }
    return null;
  }
  if (actual is Map && expected is Map) {
    if (actual.length != expected.length ||
        !expected.keys.every(actual.containsKey)) {
      return '$path: keys ${actual.keys.toList()} != ${expected.keys.toList()}';
    }
    for (final key in expected.keys) {
      final diff = jsonDifference(
        actual[key],
        expected[key],
        tolerance: tolerance,
        path: '$path.$key',
      );
      if (diff != null) return diff;
    }
    return null;
  }
  if (actual != expected || actual.runtimeType != expected.runtimeType) {
    return '$path: $actual (${actual.runtimeType}) != $expected (${expected.runtimeType})';
  }
  return null;
}
