import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;

import 'copied_isar.dart';

/// Exports one owner-checked workout from a stopped-process snapshot and its
/// independently frozen client result. Writes only to a new private directory.
Future<void> exportFieldSnapshot(
  File database,
  File clientArchive,
  Directory destination,
) async {
  final clientBytes = await clientArchive.readAsBytes();
  final archive = jsonDecode(utf8.decode(clientBytes)) as Map<String, dynamic>;
  final id = archive['workout_id'];
  final claim = archive['client_research_result_json'];
  if (archive['archive_version'] != 1 ||
      archive['origin'] != 'field_client_before_sync' ||
      id is! String ||
      claim is! Map ||
      claim['session_id'] != id ||
      claim['version'] != 1) {
    throw StateError('Invalid original field client archive.');
  }
  final origin = FieldBenchmarkConfig.validateOrigin(
    archive['supabase_origin'] as String,
  );
  final observed = await readCopiedIsar(database, (db, snapshotHash) async {
    final row = await db.localWorkouts
        .filter()
        .sessionIdEqualTo(id)
        .findFirst();
    if (row == null ||
        LocalDB.isRecordingCheckpoint(row) ||
        row.userId != archive['user_id'] ||
        row.activityType.toLowerCase() != claim['activity_type'] ||
        row.mode != claim['mode']) {
      throw StateError('Isar snapshot and client archive do not match.');
    }
    final gps = await db.localGPSPoints
        .filter()
        .sessionIdEqualTo(id)
        .sortByTimestamp()
        .findAll();
    final steps = await db.localStepIntervals
        .filter()
        .sessionIdEqualTo(id)
        .sortByIntervalStart()
        .findAll();
    return {
      'export_version': 1,
      'origin': 'field_isar_raw_observations',
      'supabase_origin': origin,
      'workout_id': id,
      'user_id': row.userId,
      'snapshot_sha256': snapshotHash,
      'client_sha256': sha256.convert(clientBytes).toString(),
      'gps_observations': [
        for (final point in gps)
          {
            'id': point.id,
            'timestamp': point.timestamp.toUtc().toIso8601String(),
            'latitude': _rawNumber(point.latitude),
            'longitude': _rawNumber(point.longitude),
            'altitude': _rawNumber(point.altitude),
            'speed': _rawNumber(point.speed),
            'accuracy': _rawNumber(point.accuracy),
            'heading': _rawNumber(point.heading),
            'device_source': point.deviceSource,
            'confidence': point.confidence,
            'is_synced': point.isSynced,
          },
      ],
      'step_intervals': [
        for (final point in steps)
          {
            'id': point.id,
            ...point.toPayload().toJson(),
            'is_synced': point.isSynced,
          },
      ],
    };
  });
  if (await destination.exists()) {
    throw StateError('Field export already exists.');
  }
  final stage = await destination.parent.createTemp('.field-export-');
  try {
    await File(
      p.join(stage.path, 'client.json'),
    ).writeAsBytes(clientBytes, flush: true);
    await File(
      p.join(stage.path, 'raw.json'),
    ).writeAsString(jsonEncode(observed), flush: true);
    await stage.rename(destination.path);
  } finally {
    if (await stage.exists()) await stage.delete(recursive: true);
  }
}

Object? _rawNumber(double? value) =>
    value == null || value.isFinite ? value : value.toString();
