import 'package:fitness_exercise_application/features/home/domain/weekly_distance_goal.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fallback Home goal has one physical target after unit switching', () {
    final metricTarget = fallbackWeeklyDistanceTargetDisplay(
      useMetricUnits: true,
    );
    final imperialTarget = fallbackWeeklyDistanceTargetDisplay(
      useMetricUnits: false,
    );

    expect(metricTarget, kFallbackWeeklyDistanceTargetKm);
    expect(imperialTarget, closeTo(WorkoutFormatters.kmToMi(metricTarget), 1e-12));

    const weeklyKm = 60.642;
    final metricProgress = weeklyKm / metricTarget;
    final imperialProgress = WorkoutFormatters.kmToMi(weeklyKm) / imperialTarget;
    expect(imperialProgress, closeTo(metricProgress, 1e-12));
  });
}
