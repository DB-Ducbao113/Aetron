import 'package:fitness_exercise_application/core/services/cadence_calculator_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final origin = DateTime.utc(2026, 12, 5, 8, 0, 0);
  DateTime atMs(int ms) => origin.add(Duration(milliseconds: ms));

  group('WP-10 A3 Cadence Contracts', () {
    test(
      'computeInstantCadenceOrNull separates unavailable warm-up from measured zero',
      () {
        final calc = CadenceCalculatorService();

        // Single anchor sample without native cadence -> unavailable (null)
        expect(
          calc.computeInstantCadenceOrNull(activeSteps: 0, timestamp: origin),
          isNull,
        );

        // Warm-up span < 1.5 s (1.25 s) -> still unavailable (null), not zero
        expect(
          calc.computeInstantCadenceOrNull(activeSteps: 2, timestamp: atMs(1250)),
          isNull,
        );

        // Once span reaches >= 1.5 s (2.0 s, delta = 4 steps), computes 120 spm
        expect(
          calc.computeInstantCadenceOrNull(activeSteps: 4, timestamp: atMs(2000)),
          equals(120),
        );

        // Inactivity > 4 s (t = 6.5 s, still 4 steps) -> measured 0 spm (not null)
        expect(
          calc.computeInstantCadenceOrNull(activeSteps: 4, timestamp: atMs(6500)),
          equals(0),
        );

        // Native 0.0 sps -> explicit measured 0 spm immediately
        final nativeCalc = CadenceCalculatorService();
        expect(
          nativeCalc.computeInstantCadenceOrNull(
            activeSteps: 0,
            timestamp: origin,
            nativeCadenceStepsPerSec: 0.0,
          ),
          equals(0),
        );
      },
    );

    test(
      'count-window cadence > 270 spm is preserved without false-zero clamping',
      () {
        final calc = CadenceCalculatorService();
        expect(
          calc.computeInstantCadenceOrNull(activeSteps: 0, timestamp: origin),
          isNull,
        );
        // 10 steps in 2.0 s = 300 spm (> legacy 270 spm ceiling)
        expect(
          calc.computeInstantCadenceOrNull(
            activeSteps: 10,
            timestamp: atMs(2000),
          ),
          equals(300),
        );
        expect(calc.computeInstantCadence(activeSteps: 10, timestamp: atMs(2000)), equals(300));
      },
    );

    test(
      'StepTrackingService emits isCadenceAvailable=false during warm-up and pause, true on measured zero',
      () async {
        final adapter = MockStepSensorAdapter();
        final service = StepTrackingService(adapter: adapter);
        final updates = <WorkoutStepUpdate>[];
        final sub = service.updateStream.listen(updates.add);

        try {
          await service.startTracking(activityType: 'walking');
          expect(service.isCadenceAvailable, isFalse);

          // Baseline without native cadence -> unavailable (false)
          adapter.emitSample(
            rawSteps: 100,
            timestamp: origin,
            source: StepSensorSource.androidStepCounter,
          );
          await pumpEventQueue();
          expect(updates.last.isCadenceAvailable, isFalse);
          expect(updates.last.currentCadenceSpm, equals(0));
          expect(service.isCadenceAvailable, isFalse);

          // Step update inside 1.5 s warm-up -> still unavailable (false)
          adapter.emitSample(
            rawSteps: 102,
            timestamp: atMs(1000),
            source: StepSensorSource.androidStepCounter,
          );
          await pumpEventQueue();
          expect(updates.last.activeSessionSteps, equals(2));
          expect(updates.last.isCadenceAvailable, isFalse);

          // Step update once >= 1.5 s elapsed from baseline -> available (true)
          adapter.emitSample(
            rawSteps: 104,
            timestamp: atMs(2000),
            source: StepSensorSource.androidStepCounter,
          );
          await pumpEventQueue();
          expect(updates.last.activeSessionSteps, equals(4));
          expect(updates.last.currentCadenceSpm, equals(120));
          expect(updates.last.isCadenceAvailable, isTrue);

          // Inactivity > 4 s -> measured 0 spm with isCadenceAvailable=true
          adapter.emitSample(
            rawSteps: 104,
            timestamp: atMs(7000),
            source: StepSensorSource.androidStepCounter,
          );
          await pumpEventQueue();
          expect(service.currentCadenceSpm, equals(0));
          expect(service.isCadenceAvailable, isTrue);

          // Pause -> cadence resets and is unavailable
          service.pauseTracking(atMs(7500));
          await pumpEventQueue();
          expect(updates.last.isPaused, isTrue);
          expect(updates.last.isCadenceAvailable, isFalse);
          expect(service.isCadenceAvailable, isFalse);

          // Resume -> unavailable until post-resume window is established
          service.resumeTracking(atMs(8000));
          expect(service.isCadenceAvailable, isFalse);

          adapter.emitSample(
            rawSteps: 106,
            timestamp: atMs(10000),
            receivedTimestamp: DateTime.now(),
            source: StepSensorSource.androidStepCounter,
          );
          await pumpEventQueue();
          expect(updates.last.activeSessionSteps, equals(6));
        } finally {
          await sub.cancel();
          service.dispose();
        }
      },
    );

    test(
      '4.5 steps/s legacy burst gate never blocks iosCoreMotion or androidStepCounter batches',
      () async {
        for (final source in [
          StepSensorSource.iosCoreMotion,
          StepSensorSource.androidStepCounter,
        ]) {
          final adapter = MockStepSensorAdapter();
          final service = StepTrackingService(adapter: adapter);
          try {
            await service.startTracking(activityType: 'running');
            adapter.emitSample(rawSteps: 0, timestamp: origin, source: source);
            // 20 steps in 1.0 s = 20 st/s (> 4.5 st/s legacy limit)
            adapter.emitSample(
              rawSteps: 20,
              timestamp: atMs(1000),
              source: source,
            );
            await pumpEventQueue();
            expect(service.currentActiveSteps, equals(20));
          } finally {
            service.dispose();
          }
        }
      },
    );
  });
}
