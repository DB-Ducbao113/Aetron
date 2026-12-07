import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';

/// Eligibility is independent of recording quality and measurement availability.
/// Only a server-issued, versioned decision may award new fitness credit.
enum WorkoutEligibilityStatus { pending, valid, unverified, invalid, legacy }

/// Each fitness consumer requests its own independently authorized credit.
/// Recorded workout values are never changed by this policy.
enum FitnessCreditMetric {
  distance,
  duration,
  steps,
  calories,
  workout,
  personalRecords,
}

/// All fields are required. A partially populated or future-version contract
/// cannot authorize any new fitness credit.
class FitnessCreditContract {
  const FitnessCreditContract._(this.flags);

  final Map<FitnessCreditMetric, bool> flags;

  bool allows(FitnessCreditMetric metric) => flags[metric] == true;

  static FitnessCreditContract? parse(Object? value) {
    if (value is! Map || value['version'] != 1) return null;
    const names = <FitnessCreditMetric, String>{
      FitnessCreditMetric.distance: 'distance',
      FitnessCreditMetric.duration: 'duration',
      FitnessCreditMetric.steps: 'steps',
      FitnessCreditMetric.calories: 'calories',
      FitnessCreditMetric.workout: 'workout',
      FitnessCreditMetric.personalRecords: 'personal_records',
    };
    final flags = <FitnessCreditMetric, bool>{};
    for (final entry in names.entries) {
      final flag = value[entry.value];
      if (flag is! bool) return null;
      flags[entry.key] = flag;
    }
    return FitnessCreditContract._(Map.unmodifiable(flags));
  }
}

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

  /// Only explicit server Legacy decisions retain grandfathered credit.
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
    final decision = data['achievement_eligibility'];
    if (decision == null) {
      return WorkoutEligibilityStatus.pending;
    }
    if (decision is! Map || decision['version'] != 1) {
      return WorkoutEligibilityStatus.pending;
    }
    if (decision['authority'] != 'server') {
      return WorkoutEligibilityStatus.pending;
    }
    return switch (decision['status']) {
      'valid' =>
        FitnessCreditContract.parse(
                  decision['evidence'] is Map
                      ? (decision['evidence'] as Map)['credit_contract']
                      : null,
                ) !=
                null
            ? WorkoutEligibilityStatus.valid
            : WorkoutEligibilityStatus.unverified,
      'invalid' => WorkoutEligibilityStatus.invalid,
      'unverified' => WorkoutEligibilityStatus.unverified,
      'legacy' => WorkoutEligibilityStatus.legacy,
      _ => WorkoutEligibilityStatus.pending,
    };
  }

  static FitnessCreditContract? contractFromMetadata(Object? metadata) {
    final decision = ScientificResultMetadata.decode(
      metadata,
    )['achievement_eligibility'];
    if (decision is! Map ||
        decision['version'] != 1 ||
        decision['authority'] != 'server' ||
        decision['status'] != 'valid') {
      return null;
    }
    final evidence = decision['evidence'];
    return FitnessCreditContract.parse(
      evidence is Map ? evidence['credit_contract'] : null,
    );
  }

  static FitnessCreditContract? contract(WorkoutSession workout) =>
      contractFromMetadata(workout.routeMatchMetricsJson);

  static bool countsTowardMetric(
    WorkoutSession workout,
    FitnessCreditMetric metric,
  ) {
    final decisionStatus = status(workout);
    final authorized =
        decisionStatus == WorkoutEligibilityStatus.legacy ||
        (decisionStatus == WorkoutEligibilityStatus.valid &&
            (contract(workout)?.allows(metric) ?? false));
    if (!authorized || workout.id.isEmpty || workout.userId.isEmpty) {
      return false;
    }
    return switch (metric) {
      FitnessCreditMetric.distance =>
        workout.distanceKm.isFinite && workout.distanceKm >= 0,
      FitnessCreditMetric.duration => workout.durationSec >= 0,
      FitnessCreditMetric.steps => workout.steps >= 0,
      FitnessCreditMetric.calories =>
        workout.caloriesKcal.isFinite && workout.caloriesKcal >= 0,
      FitnessCreditMetric.workout ||
      FitnessCreditMetric.personalRecords => true,
    };
  }

  /// Workout count is distinct from distance, duration, step and energy credit.
  static bool countsTowardFitness(WorkoutSession workout) =>
      countsTowardMetric(workout, FitnessCreditMetric.workout);

  static bool countsTowardAll(
    WorkoutSession workout,
    Iterable<FitnessCreditMetric> metrics,
  ) {
    final requested = metrics.toList(growable: false);
    return requested.isNotEmpty &&
        requested.every((metric) => countsTowardMetric(workout, metric));
  }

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

  static List<WorkoutSession> credited(
    List<WorkoutSession> workouts, {
    FitnessCreditMetric metric = FitnessCreditMetric.workout,
    String? ownerId,
  }) => creditedForMetrics(workouts, [metric], ownerId: ownerId);

  /// Duplicate snapshots may arrive in either order across local/cloud cache.
  /// Any contradictory verdict suppresses the whole session until the remote
  /// repository delivers one canonical revision. Never combine permissions
  /// from two different versions or from two distinct account owners.
  static List<WorkoutSession> creditedForMetrics(
    List<WorkoutSession> workouts,
    Iterable<FitnessCreditMetric> metrics, {
    String? ownerId,
  }) {
    final requested = metrics.toList(growable: false);
    if (requested.isEmpty) return const [];
    if (ownerId == null && workouts.map((w) => w.userId).toSet().length > 1) {
      // An aggregate without an authenticated owner must not silently blend
      // two users when a repository or cache isolation boundary misbehaves.
      return const [];
    }
    final grouped = <(String, String), List<WorkoutSession>>{};
    for (final workout in workouts) {
      if (ownerId != null && workout.userId != ownerId) continue;
      grouped.putIfAbsent((workout.userId, workout.id), () => []).add(workout);
    }
    return [
      for (final versions in grouped.values)
        if (versions.every((w) => countsTowardAll(w, requested)) &&
            versions.every(
              (w) =>
                  w.distanceKm == versions.first.distanceKm &&
                  w.durationSec == versions.first.durationSec &&
                  w.steps == versions.first.steps &&
                  w.caloriesKcal == versions.first.caloriesKcal,
            ))
          versions.first,
    ];
  }
}
