import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';

/// Eligibility is independent of recording quality and measurement availability.
/// Only a server-issued, versioned decision may award new fitness credit.
enum WorkoutEligibilityStatus { pending, valid, unverified, invalid, legacy }

class WorkoutEligibility {
  const WorkoutEligibility._();

  /// Every newly saved workout starts pending, even when client metadata contains
  /// a forged server verdict. Existing legacy history is read separately.
  static WorkoutSession ensurePending(WorkoutSession workout) {
    final data = ScientificResultMetadata.decode(workout.routeMatchMetricsJson);
    final current = data['achievement_eligibility'];
    if (current is Map &&
        current['version'] == 1 &&
        current['status'] == 'pending' &&
        current['authority'] == 'client') {
      return workout;
    }
    final clientSummary = data['client_research_summary'];
    if (clientSummary is Map) {
      final sanitized = Map<String, dynamic>.from(clientSummary);
      final audit = sanitized['audit'];
      if (audit is Map) {
        sanitized['audit'] = Map<String, dynamic>.from(audit)
          ..remove('achievement_eligibility');
      }
      data['client_research_summary'] = sanitized;
    }
    return workout.copyWith(
      routeMatchMetricsJson: jsonEncode({
        ...data,
        'achievement_eligibility': {
          'version': 1,
          'status': 'pending',
          'authority': 'client',
        },
      }),
    );
  }

  /// A legacy record has no eligibility contract. Preserve historical credits
  /// until a migration can establish an explicit grandfathered snapshot.
  static WorkoutEligibilityStatus status(WorkoutSession workout) {
    return statusFromMetadata(workout.routeMatchMetricsJson);
  }

  static WorkoutEligibilityStatus statusFromMetadata(Object? metadata) {
    if (metadata is String) {
      try {
        if (jsonDecode(metadata) is! Map) {
          return WorkoutEligibilityStatus.pending;
        }
      } on FormatException {
        return WorkoutEligibilityStatus.pending;
      }
    }
    final data = ScientificResultMetadata.decode(metadata);
    final summary = data['client_research_summary'];
    final audit = summary is Map ? summary['audit'] : null;
    final decision =
        data['achievement_eligibility'] ??
        (audit is Map ? audit['achievement_eligibility'] : null);
    if (decision == null) {
      return WorkoutEligibilityStatus.legacy;
    }
    if (decision is! Map || decision['version'] != 1) {
      return WorkoutEligibilityStatus.pending;
    }
    if (decision['authority'] != 'server') {
      return WorkoutEligibilityStatus.pending;
    }
    return switch (decision['status']) {
      'valid' => WorkoutEligibilityStatus.valid,
      'invalid' => WorkoutEligibilityStatus.invalid,
      'unverified' => WorkoutEligibilityStatus.unverified,
      'legacy' => WorkoutEligibilityStatus.legacy,
      _ => WorkoutEligibilityStatus.pending,
    };
  }

  static bool countsTowardFitness(WorkoutSession workout) => switch (status(
    workout,
  )) {
    WorkoutEligibilityStatus.valid || WorkoutEligibilityStatus.legacy => true,
    _ => false,
  };

  /// A pending local upload may preserve a more complete measurement, but it
  /// must not shadow a confirmed server verdict or borrow credit for a local
  /// distance the server has not published. Outstanding raw evidence withholds
  /// credit until the server has evaluated it.
  static WorkoutSession reconcilePendingLocal(
    WorkoutSession local,
    WorkoutSession? remote, {
    required bool rawEvidencePending,
  }) {
    if (rawEvidencePending || remote == null) return ensurePending(local);
    if (local.id != remote.id || local.userId != remote.userId) {
      return ensurePending(local);
    }
    final decision = ScientificResultMetadata.decode(
      remote.routeMatchMetricsJson,
    )['achievement_eligibility'];
    if (decision is Map &&
        decision['version'] == 1 &&
        decision['authority'] == 'server' &&
        status(remote) != WorkoutEligibilityStatus.pending) {
      return remote;
    }
    return ensurePending(local);
  }

  /// Server-issued reason codes are explanatory evidence, not raw client text.
  static List<String> reasonCodes(Object? metadata) {
    final data = ScientificResultMetadata.decode(metadata);
    final decision = data['achievement_eligibility'];
    if (decision is! Map ||
        decision['version'] != 1 ||
        decision['authority'] != 'server') {
      return const [];
    }
    return switch (decision['reasons']) {
      List reasons => reasons.whereType<String>().toList(growable: false),
      _ => const <String>[],
    };
  }

  static List<WorkoutSession> credited(List<WorkoutSession> workouts) {
    // All aggregation is derived from canonical session IDs, never additive
    // retry events. The repository normally deduplicates; this is a safeguard.
    final latestById = <String, WorkoutSession>{};
    for (final workout in workouts) {
      latestById[workout.id] = workout;
    }
    return latestById.values.where(countsTowardFitness).toList(growable: false);
  }
}
