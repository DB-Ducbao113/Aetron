import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

/// Non-blocking feedback; recorded metrics remain visible in the same view.
class WorkoutEligibilityNotice extends StatelessWidget {
  const WorkoutEligibilityNotice({
    super.key,
    required this.metadata,
    this.recordedDistanceKm,
  });

  final Object? metadata;
  final double? recordedDistanceKm;

  @override
  Widget build(BuildContext context) {
    final status = WorkoutEligibility.statusFromMetadata(metadata);
    if (status == WorkoutEligibilityStatus.valid ||
        status == WorkoutEligibilityStatus.legacy) {
      return const SizedBox.shrink();
    }
    final text = switch (status) {
      WorkoutEligibilityStatus.pending =>
        'Workout saved. Activity verification is pending.',
      WorkoutEligibilityStatus.unverified =>
        "We couldn't verify this activity. It has been saved but will not count toward your fitness goals yet.",
      WorkoutEligibilityStatus.invalid =>
        'This activity does not meet the requirements for the selected workout type. Your recording has been saved but will not count toward your fitness goals or personal records.',
      _ => '',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text,
              style: KineticTypography.label.copyWith(
                color: context.kinetic.textSecondary,
              ),
            ),
            if (recordedDistanceKm != null)
              Text(
                'Credited distance: 0.00 km',
                style: KineticTypography.label.copyWith(
                  color: context.kinetic.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
