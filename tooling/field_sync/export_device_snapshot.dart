// Creates a private, immutable transfer snapshot from a copied iPhone Isar DB.
// This script never opens or modifies the live phone database.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;

Future<void> main(List<String> args) async {
  if (args.length != 3) {
    stderr.writeln(
      'Usage: dart run tooling/field_sync/export_device_snapshot.dart <copied-Documents-dir> <YYYY-MM-DD UTC cutoff> <private-output.json>',
    );
    exitCode = 2;
    return;
  }
  final documents = Directory(args[0]).absolute;
  final since = DateTime.parse('${args[1]}T00:00:00Z');
  final destination = File(args[2]).absolute;
  final source = File(
    p.join(documents.path, 'field-benchmark', 'default.isar'),
  );
  if (!source.existsSync())
    throw StateError('Copied Field Isar snapshot is missing');
  if (destination.existsSync())
    throw StateError('Snapshot destination already exists');
  final lib = File(
    '${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib',
  );
  if (!lib.existsSync())
    throw StateError('Native Isar for macOS is unavailable');
  await Isar.initializeIsarCore(
    libraries: {Abi.macosArm64: lib.path, Abi.macosX64: lib.path},
  );
  final temp = await Directory.systemTemp.createTemp('aetron-sync-readonly-');
  Isar? isar;
  try {
    // Isar obtains write locks on open; it must only open a disposable copy.
    await source.copy(p.join(temp.path, 'default.isar'));
    isar = await Isar.open(
      [LocalWorkoutSchema, LocalGPSPointSchema, LocalStepIntervalSchema],
      name: 'default',
      directory: temp.path,
      inspector: false,
    );
    final workouts = await isar.localWorkouts.where().findAll();
    final allGps = await isar.localGPSPoints.where().findAll();
    final allSteps = await isar.localStepIntervals.where().findAll();
    final eligible =
        workouts.where((w) => !w.startedAt.toUtc().isBefore(since)).toList()
          ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final owners = eligible.map((w) => w.userId).toSet();
    if (owners.length != 1)
      throw StateError('Only a single Field owner may be exported at a time');
    final rows = <Map<String, dynamic>>[];
    for (final workout in eligible) {
      final session = workout.toEntity();
      final archive = File(
        p.join(
          documents.path,
          'field-benchmark',
          'client-results',
          '${session.id}.json',
        ),
      );
      final journal = File(
        p.join(
          documents.path,
          'field-benchmark',
          'evaluation',
          '${session.id}.jsonl',
        ),
      );
      if (!archive.existsSync() || !journal.existsSync())
        throw StateError('Original Field evidence missing');
      final original =
          jsonDecode(await archive.readAsString()) as Map<String, dynamic>;
      if (original['workout_id'] != session.id ||
          original['user_id'] != session.userId) {
        throw StateError('Workout archive owner/id mismatch');
      }
      final journalLines = await journal.readAsLines();
      if (journalLines.isEmpty ||
          (jsonDecode(journalLines.last) as Map)['type'] != 'finalized') {
        throw StateError('Workout journal has not finalized');
      }
      final client =
          original['client_research_result_json'] as Map<String, dynamic>;
      if (client['session_id'] != session.id ||
          client['distance_km'] != session.distanceKm ||
          client['duration_sec'] != session.durationSec ||
          client['moving_time_sec'] != session.movingTimeSec ||
          client['steps'] != session.steps ||
          client['calories_kcal'] != session.caloriesKcal) {
        throw StateError('Original metrics and Isar values differ');
      }
      final gps = allGps
          .where((point) => point.sessionId == session.id)
          .toList();
      final steps = allSteps
          .where((step) => step.sessionId == session.id)
          .toList();
      rows.add({
        'session': {
          'id': session.id,
          'user_id': session.userId,
          'activity_type': session.activityType,
          'mode': session.mode,
          'started_at': session.startedAt.toUtc().toIso8601String(),
          'ended_at': session.endedAt.toUtc().toIso8601String(),
          'duration_sec': session.durationSec,
          'moving_time_sec': session.movingTimeSec,
          'distance_km': session.distanceKm,
          'avg_speed_kmh': session.avgSpeedKmh,
          'steps': session.steps,
          'calories_kcal': session.caloriesKcal,
          'created_at': session.createdAt.toUtc().toIso8601String(),
          'lap_splits': session.lapSplits.map((lap) => lap.toJson()).toList(),
          'filtered_route_json': jsonDecode(session.filteredRouteJson),
          'client_research_result_json': client,
          'processing_status': 'client_finished_pending_processing',
          'metrics_version': 1,
        },
        'raw_gps_points': [
          for (final g in gps)
            {
              'workout_id': session.id,
              'timestamp': g.timestamp.toUtc().toIso8601String(),
              'latitude': g.latitude,
              'longitude': g.longitude,
              'received_at': g.receivedAt?.toUtc().toIso8601String(),
              'altitude': g.altitude,
              'speed': g.speed,
              'accuracy': g.accuracy,
              'heading': g.heading,
              'heading_accuracy': g.headingAccuracy,
              'speed_accuracy': g.speedAccuracy,
              'altitude_accuracy': g.altitudeAccuracy,
              'is_mocked': g.isMocked,
              'device_source': g.deviceSource,
            },
        ],
        'raw_step_intervals': [
          for (final s in steps)
            {
              'workout_id': session.id,
              'interval_start': s.intervalStart.toUtc().toIso8601String(),
              'interval_end': s.intervalEnd.toUtc().toIso8601String(),
              'steps_count': s.stepsCount,
              'device_source': s.deviceSource,
            },
        ],
      });
    }
    if (rows.isEmpty)
      throw StateError('No finalized Field workout after cutoff');
    final snapshot = {
      'format': 'aetron_field_owner_snapshot_v1',
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'source': 'copied_iphone_isar_and_original_client_journal',
      'source_user_id': owners.single,
      'workouts': rows,
    };
    await destination.parent.create(recursive: true);
    final stage = File('${destination.path}.pending');
    await stage.writeAsString(jsonEncode(snapshot), flush: true);
    await stage.rename(destination.path);
    final gpsCount = rows.fold<int>(
      0,
      (sum, row) => sum + (row['raw_gps_points'] as List).length,
    );
    final stepCount = rows.fold<int>(
      0,
      (sum, row) => sum + (row['raw_step_intervals'] as List).length,
    );
    stdout.writeln(
      'EXPORT_VERIFIED workouts=${rows.length} gps=$gpsCount intervals=$stepCount',
    );
  } finally {
    if (isar != null && isar.isOpen) await isar.close();
    await temp.delete(recursive: true);
  }
}
