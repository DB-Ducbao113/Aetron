import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_signal_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const window = Duration(milliseconds: 3500);

  group('StepMotionSignalMath', () {
    test('populationVariance computes 1/N variance', () {
      expect(
        StepMotionSignalMath.populationVariance([2, 4, 4, 4, 5, 5, 7, 9]),
        closeTo(4.0, 1e-12),
      );
    });

    test('hasDynamicEnergy rejects flat or tiny arrays', () {
      expect(StepMotionSignalMath.hasDynamicEnergy([1.0, 1.0]), isFalse);
      expect(
        StepMotionSignalMath.hasDynamicEnergy([5.0, 5.0, 5.0, 5.0]),
        isFalse,
      );
      expect(StepMotionSignalMath.hasDynamicEnergy([5.0, 5.1, 5.0]), isTrue);
    });

    test(
      'periodicRhythm scores strong gait-band sine wave high and linear trend at zero',
      () {
        // 71 samples over 3.5s => 20 Hz, 2.0 Hz sinusoid is inside 0.65-4.5 Hz gait band.
        final sine = List<double>.generate(
          71,
          (i) => math.sin(2 * math.pi * 2.0 * (i / 20.0)),
        );
        final trend = List<double>.generate(71, (i) => 1.5 * i + 3.0);

        expect(
          StepMotionSignalMath.periodicRhythm(sine, windowDuration: window),
          greaterThan(0.9),
        );
        expect(
          StepMotionSignalMath.periodicRhythm(trend, windowDuration: window),
          equals(0.0),
        );
      },
    );

    test('rhythmPeak finds gait lag for periodic wave', () {
      final sine = List<double>.generate(
        71,
        (i) => math.sin(2 * math.pi * 2.0 * (i / 20.0)),
      );
      final peak = StepMotionSignalMath.rhythmPeak(
        sine,
        windowDuration: window,
      );
      expect(peak.lag, 10);
      expect(peak.score, greaterThan(0.95));
    });
  });
}
