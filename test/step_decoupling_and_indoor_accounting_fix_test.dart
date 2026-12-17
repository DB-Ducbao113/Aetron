import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_athlete_profile.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_motion_evidence_validator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime at(int us) =>
    DateTime.utc(2026, 12, 14).add(Duration(microseconds: us));

class _Coordinator extends Fake implements WorkoutRecordingCoordinator {
  @override
  void bufferRawStepInterval(
    int stepsCount, {
    required DateTime? startedAt,
    required String? workoutId,
    DateTime? observationTime,
    String deviceSource = 'pedometer_step_count_stream',
  }) {}
}

WorkoutStepUpdate batch(int us, int count, {int? startUs, double? meters}) =>
    WorkoutStepUpdate(
      totalSessionSteps: count,
      activeSessionSteps: count,
      deltaSteps: count,
      currentCadenceSpm: 120,
      avgCadenceSpm: 120,
      timestamp: at(us),
      capturedAt: at(us),
      isPaused: false,
      source: StepSensorSource.iosCoreMotion,
      nativeDistanceDeltaMeters: meters,
      nativeDistanceStartedAt: startUs == null ? null : at(startUs),
    );

void feed(StepMotionGate gate, int fromUs, int toUs, {String shape = 'gait'}) {
  final random = math.Random(72);
  for (var us = fromUs; us <= toUs; us += 50000) {
    if (shape == 'gap' && us >= 1800000 && us < 2600000) continue;
    final value = switch (shape) {
      'stationary' => 2.0,
      'random' => random.nextDouble() * 4,
      'short' when us >= 1700000 => 2.0,
      _ => 2 + math.sin(2 * math.pi * 1.8 * us / 1000000),
    };
    gate.observe((
      kind: MotionSensorKind.acceleration,
      timestamp: at(us),
      magnitude: value,
    ));
    gate.observe((
      kind: MotionSensorKind.rotation,
      timestamp: at(us),
      magnitude: shape == 'random' ? random.nextDouble() * 4 : 0,
    ));
  }
}

class _Evidence {
  final gate = StepMotionGate();
  final timeline = RecordMotionTimeline();
  final accounting = WorkoutMotionAccounting();
  late final validator = RecordMotionEvidenceValidator(
    accounting: accounting,
    coordinator: _Coordinator(),
    timeline: timeline,
    gate: gate,
    gpsSupportsMotion: (_, _) => false,
  );

  _Evidence() {
    accounting.changeLane('step_fallback', at(0), elapsedActiveUs: 0);
    accounting.observeStepSource(StepSensorSource.iosCoreMotion);
  }

  RecordMotionEvidenceResult validate(WorkoutStepUpdate update, int delta) {
    final us = update.timestamp.difference(at(0)).inMicroseconds;
    accounting.observeWallClock(update.timestamp, elapsedActiveUs: us);
    return validator.validate(
      input: RecordMotionEvidenceInput(
        update: update,
        rawDelta: delta,
        capturedAt: update.capturedAt,
        receivedAt: update.timestamp,
        activityType: 'walking',
        startedAt: at(0),
        sessionId: 'synthetic-f2',
        currentMovingTimeSeconds: accounting.movingSeconds,
        stationaryGpsLock: false,
        isOutdoor: false,
        pedestrianStepMeters: .7221,
      ),
      elapsedActiveUs: () => us,
      elapsedSeconds: () => us ~/ 1000000,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('10 steps / 5.35 seconds survive an implausible native 20 metres', () {
    final f = _Evidence();
    feed(f.gate, 0, 5350000);
    final result = f.validate(batch(5350000, 10, startUs: 0, meters: 20), 10);
    expect(result.excessiveDistance, isTrue);
    expect(result.validation.decision, MotionDecision.accepted);
    expect(f.gate.acceptedSteps, 10);
    expect(f.gate.rejectedSteps, 0);
    final authority = NativeStepDistanceAuthority()
      ..changeLane('step_fallback', at(0));
    final distance = authority.accept(
      batch(5350000, 10, startUs: 0, meters: 20),
      lane: 'step_fallback',
      activityType: 'walking',
      active: true,
      receivedAt: at(5350000),
      metersPerStep: .7221,
      acceptedSteps: 10,
      countIntervalStart: result.countIntervalStart,
      nativeDistancePlausible: result.nativeDistancePlausible,
    );
    expect(distance, closeTo(7.221, 1e-12));
    expect(authority.usedNativeDistance, isFalse);
    expect(
      authority.accept(
        batch(10350000, 20, startUs: 5350000, meters: 0),
        lane: 'step_fallback',
        activityType: 'walking',
        active: true,
        receivedAt: at(10350000),
        metersPerStep: .7221,
      ),
      closeTo(7.221, 1e-12),
    );
  });

  test('zero heartbeat at 5.30 seconds cannot shrink the next count span', () {
    final f = _Evidence();
    feed(f.gate, 0, 5353000);
    f.validate(batch(5300000, 0), 0);
    final result = f.validate(batch(5353000, 10), 10);
    expect(result.validation.decision, MotionDecision.accepted);
    expect(f.gate.acceptedSteps, 10);
    expect(f.gate.supportedCadenceSpm, closeTo(10 * 60 / 5.353, 1e-9));
  });

  for (final source in [
    StepSensorSource.iosCoreMotion,
    StepSensorSource.androidStepCounter,
  ]) {
    test(
      'first positive callback keeps session vs boot baseline for $source',
      () async {
        var now = at(0);
        final adapter = MockStepSensorAdapter();
        final service = StepTrackingService(adapter: adapter, now: () => now);
        addTearDown(service.dispose);
        await service.startTracking();
        now = at(4000000);
        adapter.emitSample(
          rawSteps: 8,
          timestamp: now,
          capturedAt: now,
          source: source,
        );
        await pumpEventQueue();
        expect(
          service.currentActiveSteps,
          source == StepSensorSource.iosCoreMotion ? 8 : 0,
        );
        service.pauseTracking(at(5000000));
        now = at(6000000);
        adapter.emitSample(
          rawSteps: 10,
          timestamp: now,
          capturedAt: now,
          source: source,
        );
        await pumpEventQueue();
        service.resumeTracking(at(10000000));
        now = at(14000000);
        adapter.emitSample(
          rawSteps: 18,
          timestamp: now,
          capturedAt: now,
          source: source,
        );
        await pumpEventQueue();
        expect(
          service.currentActiveSteps,
          source == StepSensorSource.iosCoreMotion ? 16 : 8,
        );
      },
    );
  }

  test(
    'zero distance with supported steps falls back to the real 174cm profile',
    () {
      final f = _Evidence();
      final profile = RecordAthleteProfile()
        ..update(heightCm: 174, gender: 'male');
      final authority = NativeStepDistanceAuthority();
      authority.accept(
        batch(0, 0),
        lane: 'step_fallback',
        activityType: 'walking',
        active: true,
        receivedAt: at(0),
      );
      feed(f.gate, 0, 5000000);
      final update = batch(5000000, 10, startUs: 0, meters: 0);
      expect(
        f.validate(update, 10).validation.decision,
        MotionDecision.accepted,
      );
      final meters = authority.accept(
        update,
        lane: 'step_fallback',
        activityType: 'walking',
        active: true,
        receivedAt: at(5000000),
        metersPerStep: profile.pedestrianStepMetres(
          activityType: 'walking',
          cadenceSpm: 120,
        ),
      );
      expect(meters, closeTo(7.221, 1e-12));
      expect(authority.usedNativeDistance, isFalse);
      expect(
        f.accounting
            .buildSnapshot(elapsedActiveUs: 5000000, manualPausedUs: 0)
            .partition()
            .supportedMovingMs,
        5000,
      );
    },
  );

  for (final shape in ['stationary', 'random', 'short', 'gap']) {
    // Owner 2026-12-15: only a flat table vetoes native indoor counts.
    test('native trust with flat-table sanity for $shape', () {
      final f = _Evidence();
      feed(f.gate, 0, 5000000, shape: shape);
      final result = f.validate(batch(5000000, 10), 10);
      expect(
        result.validation.decision,
        shape == 'stationary'
            ? MotionDecision.rejected
            : MotionDecision.accepted,
      );
      f.gate.reconcileGpsSupport((_, _) => false, now: at(5000000));
      expect(f.gate.acceptedSteps, shape == 'stationary' ? 0 : 10);
      expect(
        f.gate.acceptedSteps + f.gate.rejectedSteps + f.gate.uncertainSteps,
        10,
      );
    });
  }

  test('a true burst above 4.5 steps/second stays terminally rejected', () {
    final f = _Evidence();
    feed(f.gate, 0, 5000000);
    final result = f.validate(batch(5000000, 23), 23);
    expect(result.validation.decision, MotionDecision.rejected);
    expect(result.validation.reason, 'implausible_interval_speed');
    f.gate.reconcileGpsSupport((_, _) => true, now: at(5500000));
    expect(f.gate.rejectedSteps, 23);
    expect(f.gate.acceptedSteps, 0);
  });

  test('cadence excludes accepted zero-step callback duration', () {
    final gate = StepMotionGate();
    gate.validateInterval(
      steps: 0,
      start: at(0),
      end: at(10000000),
      receivedAt: at(10000000),
      gpsMovement: true,
    );
    gate.validateInterval(
      steps: 10,
      start: at(10000000),
      end: at(15000000),
      receivedAt: at(15000000),
      gpsMovement: true,
    );
    expect(gate.supportedCadenceSpm, 120);
  });

  test(
    'native zero/missing/rejected distance never invents an absent stride',
    () {
      for (final meters in [null, 0.0, 20.0]) {
        final authority = NativeStepDistanceAuthority()
          ..changeLane('step_fallback', at(0));
        expect(
          authority.accept(
            batch(5000000, 10, startUs: 0, meters: meters),
            lane: 'step_fallback',
            activityType: 'walking',
            active: true,
            receivedAt: at(5000000),
            acceptedSteps: 10,
            countIntervalStart: at(0),
            nativeDistancePlausible: meters != 20,
          ),
          isNull,
        );
      }
    },
  );

  test(
    'native gait coverage excludes paused time and unions duplicate reports',
    () {
      final accounting = WorkoutMotionAccounting()
        ..changeLane('step_fallback', at(0), elapsedActiveUs: 0)
        ..observeStepSource(StepSensorSource.iosCoreMotion);
      void record(int start, int end, int activeUs) =>
          accounting.recordAcceptedNativeMotionInterval(
            start: at(start),
            end: at(end),
            receivedAt: at(end),
            elapsedActiveUs: activeUs,
            source: StepSensorSource.iosCoreMotion,
          );
      record(0, 5000000, 5000000);
      accounting.changeLane(null, at(5000000), elapsedActiveUs: 5000000);
      accounting.changeLane(
        'step_fallback',
        at(10000000),
        elapsedActiveUs: 5000000,
      );
      accounting.observeStepSource(StepSensorSource.iosCoreMotion);
      record(10000000, 15000000, 10000000);
      record(10000000, 15000000, 10000000);
      final snapshot = accounting.buildSnapshot(
        elapsedActiveUs: 10000000,
        manualPausedUs: 5000000,
      );
      expect(snapshot.partition().supportedMovingMs, 10000);
      expect(snapshot.nativeStepSupportedMovingMs, 10000);
      expect(snapshot.partition().unknownActiveMs, 0);
      expect(snapshot.partition().manualPausedMs, 5000);
    },
  );

  test(
    'native gait unions with GPS and exposes only admitted distance support',
    () {
      final accounting = WorkoutMotionAccounting()
        ..changeLane('gps', at(0), elapsedActiveUs: 0)
        ..recordGpsAnchor(at(0), at(0), elapsedActiveUs: 0);
      for (var us = 1000000; us <= 5000000; us += 1000000) {
        accounting.addGpsMovementTick(at(us), elapsedActiveUs: us);
      }
      accounting.recordGpsAnchor(
        at(5000000),
        at(5000000),
        elapsedActiveUs: 5000000,
        distanceMeters: 5,
        canSupportMotion: true,
      );
      accounting.recordAcceptedNativeMotionInterval(
        start: at(0),
        end: at(5000000),
        receivedAt: at(5000000),
        elapsedActiveUs: 5000000,
        source: StepSensorSource.iosCoreMotion,
      );
      expect(
        accounting
            .buildSnapshot(elapsedActiveUs: 5000000, manualPausedUs: 0)
            .partition()
            .supportedMovingMs,
        5000,
      );
      accounting.changeLane(
        'step_fallback',
        at(5000000),
        elapsedActiveUs: 5000000,
      );
      accounting.observeStepSource(StepSensorSource.iosCoreMotion);
      accounting.recordAcceptedNativeMotionInterval(
        start: at(5000000),
        end: at(10000000),
        receivedAt: at(10000000),
        elapsedActiveUs: 10000000,
        source: StepSensorSource.iosCoreMotion,
      );
      accounting.recordAdmittedNativeDistance(
        start: at(5000000),
        end: at(10000000),
        receivedAt: at(10000000),
        elapsedActiveUs: 10000000,
        meters: 7.221,
      );
      accounting.recordAdmittedNativeDistance(
        start: at(5000000),
        end: at(10000000),
        receivedAt: at(10000000),
        elapsedActiveUs: 10000000,
        meters: 7.221,
      );
      final snapshot = accounting.buildSnapshot(
        elapsedActiveUs: 10000000,
        manualPausedUs: 0,
      );
      expect(snapshot.partition().supportedMovingMs, 10000);
      expect(snapshot.nativeStepDistanceMeters, 7.221);
      expect(snapshot.nativeStepEnergySupport, (
        distanceMeters: 7.221,
        movingMs: 5000,
      ));
      for (final source in MovingSupportSource.values) {
        expect(MovingSupportSource.fromWireValue(source.wireValue), source);
      }
    },
  );

  test(
    '9e6d1fb0 count spans replay with synthetic gait and native zero metres',
    () {
      // Original raw count spans; IMU and heartbeat placement are synthetic.
      const intervals = [
        (10, 5352972),
        (10, 7669000),
        (4, 2557000),
        (8, 2556000),
        (8, 2557000),
        (9, 2557000),
        (7, 2556000),
        (8, 5113000),
        (12, 5114000),
        (16, 7670000),
      ];
      final f = _Evidence();
      final authority = NativeStepDistanceAuthority();
      authority.accept(
        batch(0, 0),
        lane: 'step_fallback',
        activityType: 'walking',
        active: true,
        receivedAt: at(0),
      );
      var us = 0, count = 0;
      var distance = 0.0;
      for (final (steps, duration) in intervals) {
        final previous = us;
        us += duration;
        feed(f.gate, previous, us);
        final heartbeat = batch(
          us - 53000,
          count,
          startUs: previous,
          meters: 0,
        );
        f.validate(heartbeat, 0);
        expect(
          authority.accept(
            heartbeat,
            lane: 'step_fallback',
            activityType: 'walking',
            active: true,
            receivedAt: at(us - 53000),
            acceptedSteps: 0,
            countIntervalStart: at(previous),
            metersPerStep: .7221,
          ),
          isNull,
        );
        count += steps;
        final update = batch(us, count, startUs: us - 53000, meters: 0);
        final result = f.validate(update, steps);
        expect(result.validation.decision, MotionDecision.accepted);
        distance +=
            authority.accept(
              update,
              lane: 'step_fallback',
              activityType: 'walking',
              active: true,
              receivedAt: at(us),
              metersPerStep: .7221,
              acceptedSteps: steps,
              countIntervalStart: result.countIntervalStart,
              nativeDistancePlausible: result.nativeDistancePlausible,
            ) ??
            0;
      }
      expect(f.gate.acceptedSteps, 92);
      expect(f.gate.rejectedSteps, 0);
      expect(f.gate.uncertainSteps, 0);
      expect(distance, closeTo(92 * .7221, 1e-9));
      expect(
        f.accounting
            .buildSnapshot(elapsedActiveUs: us, manualPausedUs: 0)
            .partition()
            .supportedMovingMs,
        us ~/ 1000,
      );
      expect(f.gate.supportedCadenceSpm, closeTo(92 * 60000000 / us, 1e-9));
    },
  );
}
