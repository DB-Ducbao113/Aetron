import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_coverage_values.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:flutter/foundation.dart';

extension TimePeriodLabelX on TimePeriod {
  String labelFor(bool isVi) => switch (this) {
    TimePeriod.week => isVi ? '7 ngày qua' : 'Last 7 days',
    TimePeriod.month => isVi ? '30 ngày qua' : 'Last 30 days',
    TimePeriod.year => isVi ? 'Năm nay' : 'This Year',
  };

  String totalLabelFor(bool isVi) => switch (this) {
    TimePeriod.week => isVi ? 'Tổng 7 ngày' : '7-Day Total',
    TimePeriod.month => isVi ? 'Tổng 30 ngày' : '30-Day Total',
    TimePeriod.year => isVi ? 'Tổng năm' : 'Year Total',
  };

  String dateRangeSubtitle(DateTime referenceDate, bool isVi) {
    final end = DateTimeHelper.localDateOnly(referenceDate);
    switch (this) {
      case TimePeriod.week:
        final start = DateTime(end.year, end.month, end.day - 6);
        final suffix = isVi ? '7 ngày' : '7 days';
        return '${formatShortDayMonth(start)} – ${formatShortDayMonth(end)} ($suffix)';
      case TimePeriod.month:
        final start = DateTime(end.year, end.month, end.day - 29);
        final suffix = isVi ? '30 ngày' : '30 days';
        return '${formatShortDayMonth(start)} – ${formatShortDayMonth(end)} ($suffix)';
      case TimePeriod.year:
        final start = DateTime(end.year, 1, 1);
        return '${formatShortDayMonth(start)} – ${formatFullLocalDate(end)}';
    }
  }
}

@immutable
class AnalyticsPeriodComparison {
  const AnalyticsPeriodComparison({
    required this.currentDistanceKm,
    this.previousDistanceKm = 0.0,
  });

  final double currentDistanceKm;
  final double previousDistanceKm;
}

List<WorkoutSession> _workoutsInRange(
  List<WorkoutSession> workouts,
  DateTime start,
  DateTime end,
) {
  return workouts.where((workout) {
    final day = DateTimeHelper.localDateOnly(workout.startedAt);
    return !day.isBefore(start) && !day.isAfter(end);
  }).toList();
}

(DateTime, DateTime) _currentWindow(DateTime refDay, TimePeriod period) =>
    switch (period) {
      TimePeriod.week => (
        DateTime(refDay.year, refDay.month, refDay.day - 6),
        refDay,
      ),
      TimePeriod.month => (
        DateTime(refDay.year, refDay.month, refDay.day - 29),
        refDay,
      ),
      TimePeriod.year => (DateTime(refDay.year, 1, 1), refDay),
    };

(DateTime, DateTime) _previousWindow(DateTime refDay, TimePeriod period) {
  switch (period) {
    case TimePeriod.week:
      final prevEnd = DateTime(refDay.year, refDay.month, refDay.day - 7);
      return (DateTime(prevEnd.year, prevEnd.month, prevEnd.day - 6), prevEnd);
    case TimePeriod.month:
      final prevEnd = DateTime(refDay.year, refDay.month, refDay.day - 30);
      return (DateTime(prevEnd.year, prevEnd.month, prevEnd.day - 29), prevEnd);
    case TimePeriod.year:
      final prevYear = refDay.year - 1;
      final maxDay = DateTime(prevYear, refDay.month + 1, 0).day;
      final clampedDay = refDay.day > maxDay ? maxDay : refDay.day;
      return (
        DateTime(prevYear, 1, 1),
        DateTime(prevYear, refDay.month, clampedDay),
      );
  }
}

List<WorkoutSession> filterAnalyticsWorkouts(
  List<WorkoutSession> workouts,
  TimePeriod period, {
  DateTime? now,
}) {
  if (workouts.isEmpty) {
    return const <WorkoutSession>[];
  }
  final refDay = DateTimeHelper.localDateOnly(now ?? DateTime.now());
  final (start, end) = _currentWindow(refDay, period);
  return _workoutsInRange(workouts, start, end);
}

double _sumDisplayableDistance(
  List<WorkoutSession> workouts,
  Map<String, CachedWorkoutCoverage>? coverageById,
) {
  return WorkoutEligibility.creditedForMetrics(workouts, [
    FitnessCreditMetric.distance,
    FitnessCreditMetric.workout,
  ]).fold<double>(
    0.0,
    (sum, item) => sum + (displayableDistanceKm(item, coverageById) ?? 0.0),
  );
}

AnalyticsPeriodComparison computeAnalyticsComparison(
  List<WorkoutSession> workouts,
  List<WorkoutSession> current,
  TimePeriod period, {
  Map<String, CachedWorkoutCoverage>? coverageById,
  DateTime? now,
}) {
  final currentDist = _sumDisplayableDistance(current, coverageById);
  if (workouts.isEmpty) {
    return const AnalyticsPeriodComparison(
      currentDistanceKm: 0.0,
      previousDistanceKm: 0.0,
    );
  }
  final refDay = DateTimeHelper.localDateOnly(now ?? DateTime.now());
  final (prevStart, prevEnd) = _previousWindow(refDay, period);
  final previous = _workoutsInRange(workouts, prevStart, prevEnd);
  final prevDist = _sumDisplayableDistance(previous, coverageById);
  return AnalyticsPeriodComparison(
    currentDistanceKm: currentDist,
    previousDistanceKm: prevDist,
  );
}

final RegExp _thousandsPattern = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');

String formatWholeNumberWithCommas(num value) {
  if (!value.isFinite) {
    return '—';
  }
  return value.round().toString().replaceAllMapped(
    _thousandsPattern,
    (match) => '${match[1]},',
  );
}

String formatShortDayMonth(DateTime date) {
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  return '$day/$month';
}

String formatFullLocalDate(DateTime date) {
  final local = date.toLocal();
  return '${formatShortDayMonth(local)}/${local.year}';
}
