import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'observation_custody.dart';

/// Review-only builder. The server still validates its own creation record
/// and exact sealed membership independently of the returned payload.
Future<Map<String, Object?>?> buildReviewedGpsEnvelope({
  required ReviewObservationCustody custody,
  required WorkoutSession session,
}) async {
  // This validation-only builder reuses the exact shipping serializer.
  // ignore: invalid_use_of_visible_for_testing_member
  final baseline = WorkoutRemoteDataSource.buildResearchResult(session);
  final audit = baseline?['audit'];
  if (baseline == null ||
      audit is! Map<String, dynamic> ||
      !const {
        'recorded_gps_distance',
        'aekf_filtered_then_preprocessed_clean',
      }.contains(audit['distance_selection_policy'])) {
    return null;
  }
  final parsed = extractMeasurementCoverage(baseline);
  if (parsed.coverage == null) return null;
  final sealed = await custody.closeAndSeal(session.userId, session.id);
  if (sealed == null) return null;
  return {
    ...baseline,
    'version': 2,
    'audit': {...audit}..remove(kMeasurementCoverageKey),
    'custody_members': sealed,
  };
}
