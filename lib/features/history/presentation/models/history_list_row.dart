import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';

sealed class HistoryListRow {
  const HistoryListRow();
}

final class HistoryDayHeaderRow extends HistoryListRow {
  final String dateLabel;
  final double totalDistanceKm;
  final bool hasDisplayDistance;
  final int sessionCount;

  const HistoryDayHeaderRow({
    required this.dateLabel,
    required this.totalDistanceKm,
    required this.hasDisplayDistance,
    required this.sessionCount,
  });
}

final class HistoryWorkoutItemRow extends HistoryListRow {
  final WorkoutSession workout;
  final int animationIndex;
  final bool isLastInGroup;

  const HistoryWorkoutItemRow({
    required this.workout,
    required this.animationIndex,
    required this.isLastInGroup,
  });
}
