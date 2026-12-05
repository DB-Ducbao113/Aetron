import 'dart:async';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  final origin = DateTime.utc(2026, 12, 5, 9, 0, 0);
  DateTime atSec(num seconds) =>
      origin.add(Duration(microseconds: (seconds * 1000000).round()));

  group('WP-08 A2 Running Native Authority & Xu Observational Isolation', () {
    test(
      'native Running owns canonical steps across resets, delayed batches, equal timestamps, pause/resume, and stop',
      () async {
        final fallback = MockStepSensorAdapter();
        final rawController = StreamController<AccelerometerEvent>.broadcast();
        final adapter = ResearchWalkingStepSensorAdapter(
          fallback: fallback,
          running: true,
          preferOperatingSystem: true,
          rawStream: () => rawController.stream,
        );
        final service = StepTrackingService(
          adapter: fallback,
          runningResearchAdapter: adapter,
        );
        final updates = <WorkoutStepUpdate>[];
        final sub = service.updateStream.listen(updates.add);

        try {
          await service.startTracking(
            activityType: 'Running',
            useResearchImu: true,
          );
          await pumpEventQueue();

          // Initial OS baseline (500 raw steps, 0 m)
          fallback.emitSample(
            rawSteps: 500,
            timestamp: origin,
            nativeCadenceStepsPerSec: 0.0,
            nativeDistanceMeters: 0.0,
            source: StepSensorSource.iosCoreMotion,
          );
          await pumpEventQueue();
          expect(service.currentActiveSteps, equals(0));
          expect(service.isCadenceAvailable, isTrue);

          // Delayed large batch (> 4.5 steps/s) and high native cadence -> admitted cleanly
          fallback.emitSample(
            rawSteps: 512,
            timestamp: atSec(2),
            nativeCadenceStepsPerSec: 3.1,
            nativeDistanceMeters: 15.6,
            source: StepSensorSource.iosCoreMotion,
          );
          // Equal timestamp cumulative increase -> also admitted
          fallback.emitSample(
            rawSteps: 518,
            timestamp: atSec(2),
            nativeCadenceStepsPerSec: 3.2,
            nativeDistanceMeters: 23.4,
            source: StepSensorSource.iosCoreMotion,
          );
          await pumpEventQueue();
          expect(service.currentActiveSteps, equals(18));
          expect(service.currentCadenceSpm, equals(192));

          // Pause & resume subtracts paused steps
          service.pauseTracking(atSec(3));
          fallback.emitSample(
            rawSteps: 525,
            timestamp: atSec(5),
            nativeCadenceStepsPerSec: 2.5,
            nativeDistanceMeters: 31.0,
            source: StepSensorSource.iosCoreMotion,
          );
          await pumpEventQueue();
          expect(service.currentActiveSteps, equals(18));

          service.resumeTracking(atSec(6));
          fallback.emitSample(
            rawSteps: 530,
            timestamp: atSec(8),
            nativeCadenceStepsPerSec: 3.0,
            nativeDistanceMeters: 37.5,
            source: StepSensorSource.iosCoreMotion,
          );
          await pumpEventQueue();
          expect(service.currentActiveSteps, equals(23));

          // Hardware reboot/reset mid-session (drops to rawSteps = 3, then advances to 9)
          fallback.emitSample(
            rawSteps: 3,
            timestamp: atSec(9),
            nativeCadenceStepsPerSec: 3.0,
            nativeDistanceMeters: 3.0,
            source: StepSensorSource.iosCoreMotion,
          );
          fallback.emitSample(
            rawSteps: 9,
            timestamp: atSec(11),
            nativeCadenceStepsPerSec: 3.0,
            nativeDistanceMeters: 10.8,
            source: StepSensorSource.iosCoreMotion,
          );
          await pumpEventQueue();
          expect(service.currentActiveSteps, equals(29));

          // Defect 1 check: nativeDistanceMeters flowed through _startFallback
          final distanceDeltas = updates
              .where((u) => (u.nativeDistanceDeltaMeters ?? 0) > 0)
              .map((u) => u.nativeDistanceDeltaMeters!)
              .toList();
          expect(distanceDeltas, [
            closeTo(15.6, 1e-9),
            closeTo(7.8, 1e-9),
            closeTo(6.5, 1e-9),
            closeTo(7.8, 1e-9),
          ]);

          // Stop releases stream and further raw OS samples are ignored
          service.stopTracking();
          await pumpEventQueue();
          expect(fallback.isStreaming, isFalse);
          fallback.emitSample(
            rawSteps: 99,
            timestamp: atSec(12),
            source: StepSensorSource.iosCoreMotion,
          );
          await pumpEventQueue();
          expect(service.currentActiveSteps, equals(0));
        } finally {
          await sub.cancel();
          service.dispose();
          await rawController.close();
        }
      },
    );

    test(
      'XuRunningStepDetector emits observedXuSteps strictly as observational metadata without altering canonical steps',
      () async {
        final fallback = MockStepSensorAdapter();
        final rawController = StreamController<AccelerometerEvent>.broadcast();
        final adapter = ResearchWalkingStepSensorAdapter(
          fallback: fallback,
          running: true,
          preferOperatingSystem: true,
          rawStream: () => rawController.stream,
        );
        final service = StepTrackingService(
          adapter: fallback,
          runningResearchAdapter: adapter,
        );
        final updates = <WorkoutStepUpdate>[];
        final sub = service.updateStream.listen(updates.add);

        try {
          final startFut = service.startTracking(
            activityType: 'Running',
            useResearchImu: true,
          );
          await pumpEventQueue();

          // Emit initial 50 Hz accelerometer sample so _rawSub becomes ready without timing out
          rawController.add(AccelerometerEvent(0.5, 0.5, 9.81, origin));
          await startFut;
          await pumpEventQueue();

          fallback.emitSample(
            rawSteps: 10,
            timestamp: origin,
            source: StepSensorSource.iosCoreMotion,
          );
          await pumpEventQueue();

          // Feed strong periodic 50 Hz running oscillation (~2.8 Hz stride)
          for (var i = 1; i <= 200; i++) {
            final tUs = i * 20000;
            final z = 9.81 + 14.0 * math.sin(2 * math.pi * 2.8 * (tUs / 1e6));
            rawController.add(
              AccelerometerEvent(0.5, 0.5, z, atSec(tUs / 1e6)),
            );
          }
          await pumpEventQueue();

          // Canonical active steps remain governed solely by native OS (0)
          expect(service.currentActiveSteps, equals(0));
          final totalObservedXu = updates
              .where((u) => u.source == StepSensorSource.xuRunning)
              .fold<int>(0, (sum, u) => sum + u.observedXuSteps);
          expect(totalObservedXu, greaterThan(0));
          expect(
            updates
                .where((u) => u.source == StepSensorSource.xuRunning)
                .every((u) => u.deltaSteps == 0 && u.activeSessionSteps == 0),
            isTrue,
          );
        } finally {
          await sub.cancel();
          service.dispose();
          await rawController.close();
        }
      },
    );
  });
}
