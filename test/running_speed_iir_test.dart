import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/running_speed_iir.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026, 12, 5);

  test('first measurement is an anchor; causal 1Hz IIR has exact gain', () {
    final f = RunningSpeedIir();
    expect(
      f.update(
        speedMetersPerSecond: 1,
        horizontalAccuracyMeters: 10,
        capturedAt: start,
      ),
      1,
    );
    final next = f.update(
      speedMetersPerSecond: 6,
      horizontalAccuracyMeters: 10,
      capturedAt: start.add(const Duration(seconds: 1)),
    )!;
    // tau=1.5 s => alpha=1/(1+1.5)=0.4.
    expect(next, closeTo(3, 1e-12));
  });

  test('weak accuracy has slower response with the same time interval', () {
    double second(double accuracy) {
      final f = RunningSpeedIir();
      f.update(
        speedMetersPerSecond: 1,
        horizontalAccuracyMeters: accuracy,
        capturedAt: start,
      );
      return f.update(
        speedMetersPerSecond: 6,
        horizontalAccuracyMeters: accuracy,
        capturedAt: start.add(const Duration(seconds: 1)),
      )!;
    }

    expect(second(50), lessThan(second(5)));
  });

  test('duplicate/reordered/corrupt native data never advances filter', () {
    final f = RunningSpeedIir();
    expect(
      f.update(
        speedMetersPerSecond: -1,
        horizontalAccuracyMeters: 5,
        capturedAt: start,
      ),
      isNull,
    );
    expect(
      f.update(
        speedMetersPerSecond: double.nan,
        horizontalAccuracyMeters: 5,
        capturedAt: start,
      ),
      isNull,
    );
    expect(
      f.update(
        speedMetersPerSecond: 2,
        horizontalAccuracyMeters: 5,
        capturedAt: start,
      ),
      2,
    );
    expect(
      f.update(
        speedMetersPerSecond: 10,
        horizontalAccuracyMeters: 5,
        capturedAt: start,
      ),
      isNull,
    );
    expect(
      f.update(
        speedMetersPerSecond: 10,
        horizontalAccuracyMeters: 5,
        capturedAt: start.subtract(const Duration(seconds: 1)),
      ),
      isNull,
    );
    expect(
      f.update(
        speedMetersPerSecond: 4,
        horizontalAccuracyMeters: 5,
        capturedAt: start.add(const Duration(seconds: 1)),
      ),
      closeTo(2.8, 1e-12),
    );
  });

  test('reset clears motion history for pause/resume/source transitions', () {
    final f = RunningSpeedIir();
    f.update(
      speedMetersPerSecond: 8,
      horizontalAccuracyMeters: 5,
      capturedAt: start,
    );
    f.reset();
    expect(
      f.update(
        speedMetersPerSecond: 2,
        horizontalAccuracyMeters: 5,
        capturedAt: start.add(const Duration(seconds: 10)),
      ),
      2,
    );
  });
}
