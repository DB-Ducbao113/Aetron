import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:path/path.dart' as p;

/// Saves the original v1 client result before the Isar transaction exposes the
/// finalized row to sync. Identical retries are accepted from the same owner.
Future<void> archiveFieldClientResult(
  Directory fieldDatabaseDirectory,
  WorkoutSession session, {
  required String supabaseOrigin,
  bool recoverUncommitted = false,
}) async {
  final audit = ScientificResultMetadata.decode(session.routeMatchMetricsJson);
  if (audit.containsKey('scientific_server_processing_status')) return;
  if (!RegExp(
    r'^[a-fA-F0-9]{8}(-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}$',
  ).hasMatch(session.id)) {
    throw StateError('Field workout ID must be a UUID.');
  }
  final client = WorkoutRemoteDataSource.buildResearchResult(session);
  if (client == null) {
    throw StateError('Missing original v1 field client result.');
  }

  final directory = await Directory(
    p.join(
      fieldDatabaseDirectory.path,
      FieldBenchmarkConfig.archiveDirectoryName,
    ),
  ).create(recursive: true);
  final destination = File(p.join(directory.path, '${session.id}.json'));
  final record = jsonEncode({
    'archive_version': 1,
    'origin': 'field_client_before_sync',
    'supabase_origin': supabaseOrigin,
    'workout_id': session.id,
    'user_id': session.userId,
    'started_at': session.startedAt.toUtc().toIso8601String(),
    'ended_at': session.endedAt.toUtc().toIso8601String(),
    'client_research_result_json': client,
  });
  if (await destination.exists()) {
    final previous = await destination.readAsBytes();
    final previousText = utf8.decode(previous);
    if (previousText == record) return;
    final old = ScientificResultMetadata.decode(previousText);
    if (!recoverUncommitted ||
        old['archive_version'] != 1 ||
        old['origin'] != 'field_client_before_sync' ||
        old['workout_id'] != session.id ||
        old['user_id'] != session.userId ||
        old['supabase_origin'] != supabaseOrigin) {
      throw StateError('Existing original field client result differs.');
    }
    // The Isar transaction did not leave a terminal row. Keep the abandoned
    // archive as evidence while letting a recovered checkpoint finalize.
    final orphaned = await Directory(
      p.join(directory.path, '.orphaned'),
    ).create();
    await destination.rename(
      p.join(orphaned.path, '${session.id}-${sha256.convert(previous)}.json'),
    );
  }
  final stage = await directory.createTemp('.pending-');
  try {
    final temporary = await File(
      p.join(stage.path, 'client.json'),
    ).writeAsString(record, flush: true);
    await temporary.rename(destination.path);
  } finally {
    await stage.delete(recursive: true);
  }
}
