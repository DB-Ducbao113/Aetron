import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

/// Non-blocking feedback; recorded metrics remain visible in the same view.
class WorkoutEligibilityNotice extends StatelessWidget {
  const WorkoutEligibilityNotice({
    super.key,
    required this.metadata,
    this.recordedDistanceKm,
    this.workout,
  });

  final Object? metadata;
  final double? recordedDistanceKm;
  final WorkoutSession? workout;

  @override
  Widget build(BuildContext context) {
    final status = workout == null
        ? WorkoutEligibility.statusFromMetadata(metadata)
        : WorkoutEligibility.status(workout!);
    final credit = WorkoutEligibility.contractFromMetadata(metadata);
    final distanceCredited =
        status == WorkoutEligibilityStatus.valid &&
        (credit?.allows(FitnessCreditMetric.distance) ?? false) &&
        ((workout != null &&
                WorkoutEligibility.countsTowardMetric(
                  workout!,
                  FitnessCreditMetric.distance,
                )) ||
            (recordedDistanceKm != null &&
                (credit?.matchesDistanceKm(recordedDistanceKm!) ?? false)));
    final grantsAllMetrics = FitnessCreditMetric.values.every(
      (metric) => credit?.allows(metric) ?? false,
    );
    if (status == WorkoutEligibilityStatus.legacy ||
        (status == WorkoutEligibilityStatus.valid && grantsAllMetrics)) {
      return const SizedBox.shrink();
    }
    final text = switch (status) {
      WorkoutEligibilityStatus.pending =>
        'Workout saved. Activity verification is pending.',
      WorkoutEligibilityStatus.unverified =>
        "We couldn't verify this activity. It has been saved but will not count toward your fitness goals yet.",
      WorkoutEligibilityStatus.invalid =>
        'This activity does not meet the requirements for the selected workout type. Your recording has been saved but will not count toward your fitness goals or personal records.',
      WorkoutEligibilityStatus.valid =>
        'This activity has limited verified credit. Unsupported measurements will not count toward goals, achievements or records.',
      _ => '',
    };
    final reason = WorkoutEligibility.reasonCodes(metadata).firstOrNull;
    final details = switch (reason) {
      'cycling_pedal_evidence_unavailable' =>
        'Phone sensors cannot reliably confirm pedal-powered cycling.',
      'measurement_coverage_or_clock_uncertain' =>
        'Movement coverage or device timestamps could not be verified.',
      'awaiting_raw_gps_upload' || 'incomplete_raw_gps_evidence' =>
        'Some location observations have not reached the server.',
      'awaiting_raw_step_upload' || 'incomplete_raw_step_evidence' =>
        'Some step observations have not reached the server.',
      'processing_retry_exhausted' =>
        'Activity processing could not be completed.',
      'platform_step_source_not_supported' =>
        'Reliable platform step observations were unavailable.',
      'sustained_step_activity_not_corroborated' =>
        'There was insufficient sustained step evidence for verification.',
      'outdoor_gps_segments_not_corroborated' ||
      'insufficient_sustained_gps_movement' =>
        'The recorded movement could not be corroborated by GPS observations.',
      _ => null,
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
            if (details != null)
              Text(
                details,
                style: KineticTypography.label.copyWith(
                  color: context.kinetic.textSecondary,
                ),
              ),
            if (recordedDistanceKm != null)
              Text(
                'Recorded distance: ${recordedDistanceKm!.toStringAsFixed(2)} km',
                style: KineticTypography.label.copyWith(
                  color: context.kinetic.textSecondary,
                ),
              ),
            if (recordedDistanceKm != null)
              Text(
                'Credited distance: ${distanceCredited ? recordedDistanceKm!.toStringAsFixed(2) : '0.00'} km',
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
