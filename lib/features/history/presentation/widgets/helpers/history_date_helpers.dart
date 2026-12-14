import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/models/history_range.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:intl/intl.dart';

final DateFormat _enFullDateFormat = DateFormat('MMM dd, yyyy', 'en_US');
final DateFormat _enShortDateFormat = DateFormat('MMM d', 'en_US');

String formatHistoryDayKey(DateTime localDate, AppLanguage lang) {
  if (lang == AppLanguage.vi) {
    final day = localDate.day.toString().padLeft(2, '0');
    final month = localDate.month.toString().padLeft(2, '0');
    return '$day/$month/${localDate.year}';
  }
  return _enFullDateFormat.format(localDate);
}

String formatShortDayMonth(DateTime date, AppLanguage lang) {
  final local = date.toLocal();
  if (lang == AppLanguage.vi) {
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month';
  }
  return _enShortDateFormat.format(local);
}

String _formatAllTimeSpan(List<WorkoutSession> workouts, AppLanguage lang) {
  if (workouts.isEmpty) {
    return '';
  }
  var oldest = workouts.first.startedAt.toLocal();
  var newest = oldest;
  for (final workout in workouts.skip(1)) {
    final local = workout.startedAt.toLocal();
    if (local.isBefore(oldest)) {
      oldest = local;
    }
    if (local.isAfter(newest)) {
      newest = local;
    }
  }
  final startText = formatHistoryDayKey(oldest, lang);
  final endText = formatHistoryDayKey(newest, lang);
  return startText == endText ? startText : '$startText – $endText';
}

String formatHistoryRangeCaption(
  HistoryRange range,
  List<WorkoutSession> workouts,
  AppLanguage lang,
) {
  final isVi = lang == AppLanguage.vi;
  switch (range) {
    case HistoryRange.week:
      return isVi ? '7 ngày gần nhất' : 'Past 7 days';
    case HistoryRange.month:
      return isVi ? '30 ngày gần nhất' : 'Past 30 days';
    case HistoryRange.year:
      return isVi ? '365 ngày gần nhất' : 'Past 365 days';
    case HistoryRange.all:
      return _formatAllTimeSpan(workouts, lang);
  }
}

bool isSameLocalCalendarDay(DateTime a, DateTime b) {
  final localA = a.toLocal();
  final localB = b.toLocal();
  return localA.year == localB.year &&
      localA.month == localB.month &&
      localA.day == localB.day;
}

List<WorkoutSession> filterHistoryByRangeSorted(
  List<WorkoutSession> workouts,
  HistoryRange range, {
  DateTime? now,
}) {
  final List<WorkoutSession> filtered;
  if (range == HistoryRange.all) {
    filtered = List<WorkoutSession>.of(workouts);
  } else {
    final localNow = (now ?? DateTime.now()).toLocal();
    final maxDays = switch (range) {
      HistoryRange.all => 0,
      HistoryRange.week => 7,
      HistoryRange.month => 30,
      HistoryRange.year => 365,
    };
    final start = DateTime(
      localNow.year,
      localNow.month,
      localNow.day - maxDays + 1,
    );
    final end = DateTime(localNow.year, localNow.month, localNow.day + 1);
    filtered = workouts.where((workout) {
      final local = workout.startedAt.toLocal();
      return !local.isBefore(start) && local.isBefore(end);
    }).toList();
  }
  return filtered..sort((a, b) => b.startedAt.compareTo(a.startedAt));
}

List<WorkoutSession> filterHistoryByDay(
  List<WorkoutSession> items,
  DateTime? selectedDay,
) {
  if (selectedDay == null) {
    return items;
  }
  return items
      .where((w) => isSameLocalCalendarDay(w.startedAt.toLocal(), selectedDay))
      .toList();
}

List<WorkoutSession> filterHistoryBySport(
  List<WorkoutSession> items,
  String activityFilter,
) {
  if (activityFilter == 'all') {
    return items;
  }
  final target = activityFilter.toLowerCase();
  return items.where((w) => w.activityType.toLowerCase() == target).toList();
}
