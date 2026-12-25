import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_journal.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Strict reader: malformed evidence is never silently dropped from an export.
Future<List<Map<String, dynamic>>> readFieldJsonLines(File file) async {
  if (!await file.exists()) return [];
  return (await file.readAsLines())
      .where((line) => line.trim().isNotEmpty)
      .map((line) => Map<String, dynamic>.from(jsonDecode(line) as Map))
      .toList();
}

Map<String, Object?> fieldWorkoutSnapshot(WorkoutSession session) => {
  'workout_id': session.id,
  'owner_id': session.userId,
  'activity_type': session.activityType,
  'started_at': session.startedAt.toUtc().toIso8601String(),
  'ended_at': session.endedAt.toUtc().toIso8601String(),
  'distance_m': session.distanceKm * 1000,
  'duration_sec': session.durationSec,
  'moving_time_sec': session.movingTimeSec,
  'steps': session.steps,
  'avg_speed_kmh': session.avgSpeedKmh,
  'calories_kcal': session.caloriesKcal,
  'mode': session.mode,
  'laps': session.lapSplits.map((lap) => lap.toJson()).toList(),
  'gps_analysis': session.gpsAnalysis.toJson(),
  'filtered_route': jsonDecode(session.filteredRouteJson),
  'matched_route': jsonDecode(session.matchedRouteJson),
  'route_match_status': session.routeMatchStatus,
  'route_distance_source': session.routeDistanceSource,
  'metadata': jsonDecode(session.routeMatchMetricsJson),
};

typedef FieldMetadataReader =
    Future<FieldMetadataResult> Function({
      required OperationStamp stamp,
      required String featureOwner,
      required String workoutId,
    });
typedef FieldExportPermit =
    bool Function(
      OperationStamp stamp, {
      required String featureOwner,
      required String workoutId,
    });

class FieldExportException extends StateError {
  FieldExportException(this.state) : super('Field export ${state.name}');
  final FieldMetadataState state;
}

/// Read-only local evidence export; never changes workout metrics or credit.
/// Remote authority, when available, is a separate snapshot.
Future<File> exportFieldTrial({
  required String workoutId,
  required String ownerId,
  required OperationStamp stamp,
  required FieldMetadataReader readMetadata,
  required FieldExportPermit isEligible,
  required Future<Map<String, dynamic>?> Function() fetchRemote,
  int? referenceStepsAfter,
}) async {
  void requireEligible([EligibleFieldMetadata? metadata]) {
    if (!isEligible(stamp, featureOwner: ownerId, workoutId: workoutId) ||
        (metadata != null &&
            (metadata.session.id != workoutId ||
                metadata.session.userId != ownerId))) {
      throw FieldExportException(FieldMetadataState.invalidated);
    }
  }

  if (!kFieldBenchmarkMode || !isFieldWorkoutId(workoutId)) {
    throw FieldExportException(FieldMetadataState.unavailable);
  }
  requireEligible();
  final result = await readMetadata(
    stamp: stamp,
    featureOwner: ownerId,
    workoutId: workoutId,
  );
  requireEligible(result.value);
  if (result.state != FieldMetadataState.eligible || result.value == null) {
    throw FieldExportException(
      result.state == FieldMetadataState.eligible
          ? FieldMetadataState.unavailable
          : result.state,
    );
  }
  final metadata = result.value!;
  final local = metadata.session;
  final dir = await fieldTrialDirectory();
  final journal = await readFieldJsonLines(
    File(p.join(dir.path, '$workoutId.jsonl')),
  );
  if (journal.isEmpty ||
      journal.first['type'] != 'trial' ||
      journal.first['workout_id'] != workoutId ||
      journal.first['owner_id'] != ownerId) {
    throw StateError(
      'No matching trial journal (older workouts are not field trials)',
    );
  }
  final issues = <String>[];
  if (journal.last['type'] != 'finalized') issues.add('journal_not_finalized');
  final documents = await getApplicationDocumentsDirectory();
  final iodDir = p.join(documents.path, 'iod_experiments');
  final samples = await readFieldJsonLines(
    File(p.join(iodDir, 'session_$workoutId.jsonl')),
  );
  final labels = await readFieldJsonLines(
    File(p.join(iodDir, 'ground_truth_$workoutId.jsonl')),
  );
  if (samples.any((row) => row['session_id'] != workoutId)) {
    throw StateError('IOD session identity mismatch');
  }
  final outcome = journal
      .where((row) => row['type'] == 'iod_outcome')
      .lastOrNull;
  final cycling = local.activityType.toLowerCase() == 'cycling';
  if (!cycling &&
      (outcome == null ||
          outcome['write_failed'] != false ||
          outcome['expected_samples'] != samples.length ||
          samples.isEmpty)) {
    issues.add('iod_samples_incomplete_or_unavailable');
  }
  final archive = File(
    p.join(
      dir.parent.path,
      FieldBenchmarkConfig.archiveDirectoryName,
      '$workoutId.json',
    ),
  );
  Map<String, dynamic>? original;
  if (await archive.exists()) {
    original = Map<String, dynamic>.from(
      jsonDecode(await archive.readAsString()) as Map,
    );
    if (original['workout_id'] != workoutId || original['user_id'] != ownerId) {
      throw StateError('Original client identity mismatch');
    }
  } else {
    issues.add('original_client_archive_missing');
  }
  // No filters on sync status: keep the actual raw local identities.
  final gps = await LocalDB.getPointsForSession(workoutId);
  final steps = await LocalDB.getStepIntervalsForSession(workoutId);
  final localSnapshot = fieldWorkoutSnapshot(local);
  requireEligible(metadata);
  Map<String, dynamic>? remote;
  try {
    remote = await fetchRemote().timeout(const Duration(seconds: 5));
  } catch (_) {
    // Offline is a normal field case. Never invent a server verdict.
  }
  requireEligible(metadata);
  if (remote != null &&
      (remote['id'] != workoutId || remote['user_id'] != ownerId)) {
    throw StateError('Remote identity mismatch');
  }
  final export = {
    'schema_version': 1,
    'exported_at': DateTime.now().toUtc().toIso8601String(),
    'workout_id': workoutId,
    'owner_id': ownerId,
    'trial': journal.first,
    'journal': journal,
    'local_evidence_status': issues.isEmpty
        ? 'journal_and_archive_present'
        : 'incomplete',
    'evidence_issues': issues,
    'reference_steps_after': referenceStepsAfter,
    'reference_steps_after_provenance': referenceStepsAfter == null
        ? null
        : 'observer_entered_after_workout',
    'local_workout': localSnapshot,
    'local_workout_synced': metadata.isSynced,
    'original_client': original,
    'iod_status': cycling
        ? 'not_applicable_cycling'
        : (issues.contains('iod_samples_incomplete_or_unavailable')
              ? 'incomplete'
              : 'recorded'),
    'iod_samples': samples,
    'iod_ground_truth_events': labels,
    'raw_gps': gps
        .map(
          (point) => {
            ...LocalDB.rawGpsPointToPayload(point).toJson(),
            'local_id': point.id,
            'local_confidence': point.confidence,
            'local_synced': point.isSynced,
          },
        )
        .toList(),
    'raw_steps': steps
        .map(
          (step) => {
            ...step.toPayload().toJson(),
            'local_id': step.id,
            'local_synced': step.isSynced,
          },
        )
        .toList(),
    'remote_status': remote == null
        ? 'unavailable_or_not_uploaded'
        : 'observed_at_export',
    'remote_workout': remote,
  };
  final destination = await Directory(
    p.join(dir.path, 'exports'),
  ).create(recursive: true);
  final filename =
      'field-$workoutId-${DateTime.now().microsecondsSinceEpoch}.json';
  requireEligible(metadata);
  final stage = await destination.createTemp('.pending-');
  try {
    requireEligible(metadata);
    final temporary = await File(
      p.join(stage.path, filename),
    ).writeAsString(jsonEncode(export), flush: true);
    requireEligible(metadata);
    final finalized = await temporary.rename(
      p.join(destination.path, filename),
    );
    try {
      requireEligible(metadata);
      return finalized;
    } catch (_) {
      await finalized.delete();
      rethrow;
    }
  } finally {
    await stage.delete(recursive: true);
  }
}
