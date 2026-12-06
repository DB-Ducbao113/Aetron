import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';

/// The Home fallback has one physical distance, regardless of display units.
const double kFallbackWeeklyDistanceTargetKm = 50.0;

double fallbackWeeklyDistanceTargetDisplay({required bool useMetricUnits}) {
  return useMetricUnits
      ? kFallbackWeeklyDistanceTargetKm
      : WorkoutFormatters.kmToMi(kFallbackWeeklyDistanceTargetKm);
}
