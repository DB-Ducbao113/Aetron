import 'dart:async';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/oxford_reference_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

Future<void> flush() => Future<void>.delayed(Duration.zero);

void main() {
  test('Running counts OS steps and cadence while preserving independent Xu', () async {
    final os = MockStepSensorAdapter();
    final raw = StreamController<AccelerometerEvent>.broadcast();
    final adapter = ResearchWalkingStepSensorAdapter(
      fallback: os,
      running: true,
      preferOperatingSystem: true,
      rawStream: () => raw.stream,
    );
    final service = StepTrackingService(adapter: os, runningResearchAdapter: adapter);
    final updates = <WorkoutStepUpdate>[];
    final sub = service.updateStream.listen(updates.add);
    addTearDown(() async {
      await sub.cancel();
      await adapter.stopStream();
      service.dispose();
      await raw.close();
    });

    final started = service.startTracking(activityType: 'Running', useResearchImu: true);
    await flush();
    final time = DateTime.now();
    for (var i = 0; i < 500; i++) {
      raw.add(AccelerometerEvent(
        0,
        0,
        9.81 + 4 * math.sin(2 * math.pi * 2.5 * i / 50),
        time.add(Duration(milliseconds: i * 20)),
      ));
    }
    await started;
    await flush();
    expect(os.isStreaming, isTrue);
    expect(updates.fold(0, (sum, update) => sum + update.observedXuSteps),
        inInclusiveRange(20, 25));
    expect(service.currentActiveSteps, 0);

    void send(int count, int second, StepSensorSource source) {
      os.emitSample(
        rawSteps: count,
        timestamp: time.add(Duration(seconds: second)),
        nativeCadenceStepsPerSec: 2.8,
        source: source,
      );
    }

    send(1000, 0, StepSensorSource.iosCoreMotion);
    send(1005, 2, StepSensorSource.iosCoreMotion);
    await flush();
    expect(service.currentActiveSteps, 5);
    expect(service.currentCadenceSpm, 168);

    send(9000, 3, StepSensorSource.pedometerPlugin);
    send(9003, 4, StepSensorSource.pedometerPlugin);
    await flush();
    expect(service.currentActiveSteps, 8);
    raw.addError(StateError('raw observation stream lost'));
    await flush();
    send(9005, 5, StepSensorSource.pedometerPlugin);
    await flush();
    expect(service.currentActiveSteps, 10);
  });

  test(
    'raw timeline keeps ordered relative microseconds and ignores invalid packets',
    () async {
      final os = MockStepSensorAdapter();
      final raw = StreamController<AccelerometerEvent>(sync: true);
      final adapter = ResearchWalkingStepSensorAdapter(
        fallback: os,
        rawStream: () => raw.stream,
      );
      final samples = <StepSensorSample>[];
      final subscription = adapter.sampleStream.listen(samples.add);
      addTearDown(() async {
        await adapter.stopStream();
        await subscription.cancel();
        await raw.close();
        adapter.dispose();
        os.dispose();
      });

      final origin = DateTime.utc(2026);
      void feed(int elapsedUs, [double z = 9.81]) {
        raw.add(
          AccelerometerEvent(
            0,
            0,
            z,
            origin.add(Duration(microseconds: elapsedUs)),
          ),
        );
      }

      final start = adapter.startStream();
      await flush();
      feed(0);
      await start;
      for (var i = 1; i <= 9; i++) {
        feed(i * 100000);
      }
      feed(1600000, double.nan);
      feed(900000);
      feed(850000);
      expect(samples, hasLength(1));

      feed(1000019);
      expect(samples, hasLength(2));
      final first = samples.first;
      final last = samples.last;
      expect(first.timestamp, first.receivedTimestamp);
      expect(
        last.timestamp.difference(first.timestamp).inMicroseconds,
        1000019,
      );
      expect(last.rawSteps, 0);
      expect(last.source, StepSensorSource.forestOak);
      expect(
        last.capturedAt,
        origin.add(const Duration(microseconds: 1000019)),
      );
      expect(samples.every((sample) => sample.motionIntervals.isEmpty), isTrue);
      expect(os.isStreaming, isFalse);
      await adapter.stopStream();
      feed(2100000);
      expect(samples, hasLength(2));
    },
  );

  test(
    'Oak emits closed capture evidence before step publication',
    () async {
      final os = MockStepSensorAdapter();
      final raw = StreamController<AccelerometerEvent>(sync: true);
      final adapter = ResearchWalkingStepSensorAdapter(
        fallback: os,
        rawStream: () => raw.stream,
      );
      final service = StepTrackingService(adapter: os, researchAdapter: adapter);
      final updates = <WorkoutStepUpdate>[];
      final subscription = service.updateStream.listen(updates.add);
      addTearDown(() async {
        await subscription.cancel();
        service.dispose();
        await adapter.stopStream();
        await raw.close();
      });

      final origin = DateTime.utc(2026);
      void feed(int ms, double z) {
        raw.add(AccelerometerEvent(
          0, 0, z, origin.add(Duration(milliseconds: ms)),
        ));
      }
      List<OakActivityEpoch> epochs() => [
        for (final update in updates) ?update.oakActivity,
      ];
      final started = service.startTracking(
        activityType: 'Walking',
        useResearchImu: true,
      );
      await flush();
      feed(0, 9.80665);
      await started;
      for (var ms = 10; ms < 1000; ms += 10) {
        feed(ms, 9.80665);
      }
      // A delayed, malformed packet does not interrupt the current capture.
      feed(400, double.nan);
      await flush();
      expect(epochs(), isEmpty);

      for (var ms = 1000; ms <= 2000; ms += 10) {
        feed(ms, 9.80665 + 3.2 * math.sin(4 * math.pi * ms / 1000));
      }
      await flush();
      expect(epochs(), [
        (end: origin.add(const Duration(seconds: 1)), isQuiet: true),
        (end: origin.add(const Duration(seconds: 2)), isQuiet: false),
      ]);
      expect(updates.every((u) => u.deltaSteps == 0 && u.motionIntervals.isEmpty),
          isTrue);
      expect(service.currentActiveSteps, 0);

      feed(3400, 9.80665);
      await flush();
      expect(epochs(), hasLength(2),
          reason: 'An accelerometer gap does not produce quiet evidence');
    },
  );

  test(
    'Oak flush retains valid capture after a future accelerometer sample',
    () async {
      final os = MockStepSensorAdapter();
      final raw = StreamController<AccelerometerEvent>(sync: true);
      final adapter = ResearchWalkingStepSensorAdapter(
        fallback: os,
        rawStream: () => raw.stream,
      );
      final samples = <StepSensorSample>[];
      final subscription = adapter.sampleStream.listen(samples.add);
      addTearDown(() async {
        await adapter.stopStream();
        await subscription.cancel();
        await raw.close();
        adapter.dispose();
        os.dispose();
      });

      final start = adapter.startStream();
      await flush();
      final origin = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
      void feed(int i) {
        raw.add(
          AccelerometerEvent(
            0,
            0,
            9.80665 + 3.2 * math.sin(4 * math.pi * i / 100),
            origin.add(Duration(milliseconds: i * 10)),
          ),
        );
      }
      for (var i = 0; i < 675; i++) {
        feed(i);
      }
      await start;
      expect(samples.every((sample) => sample.motionIntervals.isEmpty), isTrue);
      final published = samples.length;
      raw.add(
        AccelerometerEvent(0, 0, 9.81, origin.add(const Duration(hours: 1))),
      );
      expect(samples, hasLength(published));
      feed(675);
      expect(adapter.flushWalkingBout(), isTrue);
      final terminal = samples.last;
      final observedUntil = origin.add(const Duration(milliseconds: 6750));
      expect(terminal.capturedAt, observedUntil);
      expect(terminal.rawSteps, greaterThan(0));
      expect(terminal.motionIntervals, isNotEmpty);
      expect(terminal.motionIntervals.first.start, origin);
      expect(terminal.motionIntervals.last.end, observedUntil);
      expect(adapter.flushWalkingBout(), isFalse);
    },
  );

  test(
    'walking stream can use the original Oxford detector on workout samples',
    () async {
      final os = MockStepSensorAdapter();
      final raw = StreamController<AccelerometerEvent>();
      final adapter = ResearchWalkingStepSensorAdapter(
        fallback: os,
        rawStream: () => raw.stream,
        useOxfordReference: true,
      );
      final samples = <StepSensorSample>[];
      final sub = adapter.sampleStream.listen(samples.add);
      addTearDown(() async {
        await adapter.stopStream();
        await sub.cancel();
        await raw.close();
        adapter.dispose();
        os.dispose();
      });
      final start = adapter.startStream();
      await flush();
      final epoch = DateTime.utc(2026);
      final reference = OxfordReferenceStepDetector();
      var expected = 0;
      for (final offset in [0, 15000]) {
        reference.reset();
        for (var i = 0; i < 700; i++) {
          final acceleration = 9.81 + 3 * math.sin(2 * math.pi * 2 * i / 100);
          raw.add(
            AccelerometerEvent(
              0,
              0,
              acceleration,
              epoch.add(Duration(milliseconds: offset + i * 10)),
            ),
          );
          expected += reference.addSample(i * 10000000, 0, 0, acceleration);
        }
      }
      await start;
      await flush();
      expect(expected, greaterThan(0));
      expect(samples.last.rawSteps, expected);
      expect(samples.last.source, StepSensorSource.oxfordWpd);
      expect(os.isStreaming, isFalse);
    },
  );

  test(
    'raw IMU source owns counts, then OS fallback rebases without duplication',
    () async {
      final os = MockStepSensorAdapter(initialRawSteps: 1000);
      final raw = StreamController<AccelerometerEvent>();
      final adapter = ResearchWalkingStepSensorAdapter(
        fallback: os,
        rawStream: () => raw.stream,
      );
      final samples = <StepSensorSample>[];
      final sub = adapter.sampleStream.listen(samples.add);
      final start = adapter.startStream();
      await flush();
      final epoch = DateTime.now().subtract(const Duration(minutes: 1));
      for (var i = 0; i < 1000; i++) {
        raw.add(
          AccelerometerEvent(
            0,
            0,
            9.81 + 3 * math.sin(2 * math.pi * 2 * i / 100),
            epoch.add(Duration(milliseconds: i * 10)),
          ),
        );
      }
      await start;
      await flush();
      expect(os.isStreaming, isFalse);
      expect(
        samples.every((s) => s.source == StepSensorSource.forestOak),
        isTrue,
      );
      final before = samples.last.rawSteps;
      expect(before, greaterThan(10));

      raw.addError(StateError('accelerometer disconnected'));
      await flush();
      expect(os.isStreaming, isTrue);
      final next = epoch.add(const Duration(seconds: 11));
      os.emitSample(rawSteps: 50000, timestamp: next);
      await flush();
      expect(samples.last.rawSteps, before);
      expect(samples.last.source, StepSensorSource.mock);
      os.emitSample(
        rawSteps: 50003,
        timestamp: next.add(const Duration(seconds: 2)),
      );
      await flush();
      expect(samples.last.rawSteps, before + 3);
      os.emitSample(
        rawSteps: 50001,
        timestamp: next.add(const Duration(seconds: 1)),
      );
      await flush();
      expect(samples.last.rawSteps, before + 3);

      await adapter.stopStream();
      expect(os.isStreaming, isFalse);
      await sub.cancel();
      await raw.close();
      adapter.dispose();
      os.dispose();
    },
  );

  test(
    'Running selects Xu, excludes paused motion and rebases OS fallback',
    () async {
      final os = MockStepSensorAdapter(initialRawSteps: 1000);
      final raw = StreamController<AccelerometerEvent>();
      final adapter = ResearchWalkingStepSensorAdapter(
        fallback: os,
        running: true,
        rawStream: () => raw.stream,
      );
      final service = StepTrackingService(
        adapter: os,
        runningResearchAdapter: adapter,
      );
      final updates = <WorkoutStepUpdate>[];
      final sub = service.updateStream.listen(updates.add);
      final started = service.startTracking(
        activityType: 'Running',
        useResearchImu: true,
      );
      await flush();
      final epoch = DateTime.now();
      void feed(int start, int end, {bool resting = false}) {
        for (var i = start; i < end; i++) {
          raw.add(
            AccelerometerEvent(
              0,
              0,
              resting ? 9.81 : 9.81 + 4 * math.sin(2 * math.pi * 2.5 * i / 50),
              epoch.add(Duration(milliseconds: i * 20)),
            ),
          );
        }
      }

      feed(0, 500);
      await started;
      await flush();
      final initial = service.currentActiveSteps;
      expect(initial, inInclusiveRange(20, 25));
      expect(updates.last.source, StepSensorSource.xuRunning);
      expect(os.isStreaming, false);
      service.pauseTracking(epoch.add(const Duration(seconds: 10)));
      feed(500, 1000);
      await flush();
      expect(service.currentActiveSteps, initial);
      expect(service.currentCadenceSpm, 0);
      service.resumeTracking(epoch.add(const Duration(seconds: 20)));
      feed(1000, 1500);
      await flush();
      expect(service.currentActiveSteps - initial, inInclusiveRange(20, 25));
      feed(1500, 2000, resting: true);
      await flush();
      expect(service.currentCadenceSpm, 0);
      final beforeFallback = service.currentActiveSteps;
      raw.addError(StateError('raw lost'));
      await flush();
      expect(os.isStreaming, true);
      final fallbackStart = epoch.add(const Duration(seconds: 41));
      os.emitSample(rawSteps: 50000, timestamp: fallbackStart);
      await flush();
      expect(service.currentActiveSteps, beforeFallback);
      os.emitSample(
        rawSteps: 50003,
        timestamp: fallbackStart.add(const Duration(seconds: 2)),
      );
      await flush();
      expect(service.currentActiveSteps, beforeFallback + 3);
      expect(updates.last.source, StepSensorSource.mock);
      service.stopTracking();
      await flush();
      await sub.cancel();
      await raw.close();
      service.dispose();
    },
  );

  test('raw unavailable at startup falls back to OS', () async {
    final os = MockStepSensorAdapter();
    final adapter = ResearchWalkingStepSensorAdapter(
      fallback: os,
      rawStream: () =>
          Stream<AccelerometerEvent>.error(StateError('no sensor')),
    );
    final samples = <StepSensorSample>[];
    final sub = adapter.sampleStream.listen(samples.add);
    await adapter.startStream();
    expect(os.isStreaming, isTrue);
    os.emitSample(rawSteps: 2400);
    await flush();
    expect(samples.last.rawSteps, 0);
    os.emitSample(rawSteps: 2401);
    await flush();
    expect(samples.last.rawSteps, 1);
    await adapter.stopStream();
    await sub.cancel();
    adapter.dispose();
    os.dispose();
  });

  test('cycling retains original OS counters with research flag', () async {
    for (final mode in ['cycling']) {
      final os = MockStepSensorAdapter();
      final service = StepTrackingService(adapter: os);
      await service.startTracking(activityType: mode, useResearchImu: true);
      final start = DateTime.now();
      os.emitSample(rawSteps: 2000, timestamp: start);
      os.emitSample(
        rawSteps: 2004,
        timestamp: start.add(const Duration(seconds: 2)),
      );
      await flush();
      expect(service.currentActiveSteps, 4);
      service.stopTracking();
      service.dispose();
    }
  });

  test(
    'walking service excludes paused raw motion and emits zero cadence at rest',
    () async {
      final os = MockStepSensorAdapter();
      final raw = StreamController<AccelerometerEvent>();
      final adapter = ResearchWalkingStepSensorAdapter(
        fallback: os,
        rawStream: () => raw.stream,
      );
      final service = StepTrackingService(
        adapter: os,
        researchAdapter: adapter,
      );
      final updates = <WorkoutStepUpdate>[];
      final sub = service.updateStream.listen(updates.add);
      final started = service.startTracking(
        activityType: 'walking',
        useResearchImu: true,
      );
      await flush();
      final epoch = DateTime.now().subtract(const Duration(minutes: 1));
      void feed(int from, int end, {bool stationary = false}) {
        for (var i = from; i < end; i++) {
          raw.add(
            AccelerometerEvent(
              0,
              0,
              stationary
                  ? 9.81
                  : 9.81 + 3 * math.sin(2 * math.pi * 2 * i / 100),
              epoch.add(Duration(milliseconds: i * 10)),
            ),
          );
        }
      }

      feed(0, 1000);
      await started;
      await flush();
      final initial = service.currentActiveSteps;
      expect(initial, greaterThan(10));
      expect(updates.last.source, StepSensorSource.forestOak);
      service.pauseTracking(epoch.add(const Duration(seconds: 10)));
      feed(1000, 2000);
      await flush();
      expect(service.currentActiveSteps, initial);
      expect(service.currentCadenceSpm, 0);
      service.resumeTracking(epoch.add(const Duration(seconds: 20)));
      feed(2000, 3000);
      await flush();
      expect(service.currentActiveSteps, greaterThan(initial));
      feed(3000, 4000, stationary: true);
      await flush();
      expect(updates.last.currentCadenceSpm, 0);
      expect(updates.last.deltaSteps, 0);
      service.stopTracking();
      await flush();
      await sub.cancel();
      await raw.close();
      service.dispose();
    },
  );

  test(
    'partial Forest Oak bout reaches the workout before pause and stop',
    () async {
      final os = MockStepSensorAdapter();
      final raw = StreamController<AccelerometerEvent>();
      final adapter = ResearchWalkingStepSensorAdapter(
        fallback: os,
        rawStream: () => raw.stream,
      );
      final service = StepTrackingService(
        adapter: os,
        researchAdapter: adapter,
      );
      final updates = <WorkoutStepUpdate>[];
      final sub = service.updateStream.listen(updates.add);
      final epoch = DateTime.now().subtract(const Duration(minutes: 1));
      void feed(int start, int end) {
        for (var i = start; i < end; i++) {
          raw.add(
            AccelerometerEvent(
              0,
              0,
              9.81 + 3 * math.sin(2 * math.pi * 2 * i / 100),
              epoch.add(Duration(milliseconds: i * 10)),
            ),
          );
        }
      }

      final started = service.startTracking(
        activityType: 'walking',
        useResearchImu: true,
      );
      await flush();
      feed(0, 600);
      await started;
      await flush();
      expect(service.currentActiveSteps, 0);
      await service.flushPendingWalkingSteps();
      final beforePause = updates.last.activeSessionSteps;
      expect(beforePause, greaterThan(0));
      expect(updates.last.source, StepSensorSource.forestOak);
      service.pauseTracking();
      feed(600, 1800);
      await flush();
      expect(service.currentActiveSteps, beforePause);
      service.resumeTracking();
      feed(1800, 2400);
      await flush();
      expect(service.currentActiveSteps, beforePause);
      await service.flushPendingWalkingSteps();
      expect(updates.last.activeSessionSteps, greaterThan(beforePause));
      service.stopTracking();
      await sub.cancel();
      await raw.close();
      service.dispose();
    },
  );
}
