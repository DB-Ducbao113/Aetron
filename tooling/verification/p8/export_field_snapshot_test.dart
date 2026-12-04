import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_client_result_archive.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;

import 'copied_isar.dart';
import 'export_field_snapshot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeCopiedIsar);
  final root = Platform.environment['AETRON_FIELD_PRIVATE_DIR'];
  if (root != null) {
    test(
      'Export the original client and raw observations separately',
      () async {
        await exportFieldSnapshot(
          File(p.join(root, 'default.isar')),
          File(p.join(root, 'original-client.json')),
          Directory(p.join(root, 'export')),
        );
      },
    );
    return;
  }

  test('Field Supabase URL is restricted to private IPv4 addresses', () {
    for (final input in [
      'https://example.supabase.co',
      'https://10.1.2.3.example.com',
      'https://1.1.1.1',
      'http://fieldhost.local',
      'http://172.32.0.1:8765',
      'http://192.168.1.3:100000',
      'http://192.168.1.3?redirect=https://example.supabase.co',
      'http://user@192.168.1.3',
    ]) {
      expect(
        () => FieldBenchmarkConfig.validateOrigin(input),
        throwsStateError,
      );
    }
    expect(
      FieldBenchmarkConfig.validateOrigin('http://127.0.0.1:8765/'),
      'http://127.0.0.1:8765',
    );
    expect(
      FieldBenchmarkConfig.validateOrigin('https://172.16.0.1'),
      'https://172.16.0.1',
    );
  });

  test(
    'Finish preserves the field client result beyond canonical cache refresh',
    () async {
      expect(
        kFieldBenchmarkMode,
        isTrue,
        reason: 'Run with the field benchmark defines.',
      );
      final temporary = await Directory.systemTemp.createTemp('aetron-field-');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => temporary.path);
      addTearDown(() async {
        await Isar.getInstance()?.close();
        messenger.setMockMethodCallHandler(channel, null);
        await temporary.delete(recursive: true);
      });
      final folder = p.join(temporary.path, FieldBenchmarkConfig.directoryName);
      const id = '7b3a60af-9825-43d1-9a3e-dadaf53f5d6c';
      const owner = '55bd3936-bd23-43d0-bb70-2caa934bc100';
      final startedAt = DateTime.utc(2026);
      // A checkpoint is recoverable, but has no original finalized client result.
      final workout = LocalWorkout()
        ..sessionId = id
        ..userId = owner
        ..activityType = 'cycling'
        ..startedAt = startedAt
        ..endedAt = startedAt.add(const Duration(seconds: 15))
        ..createdAt = startedAt
        ..durationSec = 15
        ..movingTimeSec = 15
        ..distanceKm = .090562254879
        ..routeMatchMetricsJson = '{"recording_checkpoint":true}';
      await LocalDB.saveSession(workout);
      final client = File(
        p.join(folder, FieldBenchmarkConfig.archiveDirectoryName, '$id.json'),
      );
      expect(await client.exists(), isFalse);
      expect(
        await File(p.join(temporary.path, 'default.isar')).exists(),
        isFalse,
      );
      workout.routeMatchMetricsJson = '{}';
      await expectLater(LocalDB.saveSession(workout), throwsStateError);
      expect(await client.exists(), isFalse);
      expect(
        LocalDB.isRecordingCheckpoint((await LocalDB.getSessionById(id))!),
        isTrue,
      );
      workout.routeMatchMetricsJson =
          '{"scientific_result_version":1,"gps_live_distance_m":90.562254879}';
      // A process can stop after the file rename but before the Isar commit.
      await archiveFieldClientResult(
        Directory(folder),
        workout.toEntity().copyWith(distanceKm: .1),
        supabaseOrigin: FieldBenchmarkConfig.validateOrigin(
          FieldBenchmarkConfig.supabaseUrl,
        ),
      );
      final abandoned = await client.readAsString();
      expect(
        LocalDB.isRecordingCheckpoint((await LocalDB.getSessionById(id))!),
        isTrue,
      );
      await LocalDB.saveSession(workout);
      final initial = await client.readAsString();
      final orphaned = await Directory(
        p.join(folder, FieldBenchmarkConfig.archiveDirectoryName, '.orphaned'),
      ).list().single;
      expect(await (orphaned as File).readAsString(), abandoned);
      await LocalDB.saveSession(workout);
      expect(await client.readAsString(), initial);
      await expectLater(
        LocalDB.saveSession(
          LocalWorkout.fromEntity(
            workout.toEntity().copyWith(distanceKm: .080),
          ),
        ),
        throwsStateError,
      );
      expect(await client.readAsString(), initial);

      await LocalDB.instance.writeTxn(() async {
        await LocalDB.instance.localGPSPoints.put(
          LocalGPSPoint()
            ..sessionId = id
            ..timestamp = startedAt
            ..latitude = 0
            ..longitude = 0
            ..altitude = double.infinity
            ..confidence = 'high'
            ..deviceSource = 'geolocator_position_stream_recovery',
        );
        await LocalDB.instance.localStepIntervals.put(
          LocalStepInterval()
            ..sessionId = id
            ..intervalStart = startedAt
            ..intervalEnd = startedAt.add(const Duration(milliseconds: 300))
            ..deviceSource = 'forestOak_stationary_observational'
            ..stepsCount = 1,
        );
      });
      workout.isSynced = true;
      await LocalDB.saveSession(workout);
      final canonical = workout.toEntity().copyWith(distanceKm: .075);
      await LocalDB.syncRemoteSessions([canonical], forUserId: owner);
      expect((await LocalDB.getSessionById(id))!.distanceKm, .075);
      expect(await client.readAsString(), initial);
      await LocalDB.instance.close();

      final database = File(p.join(folder, 'default.isar'));
      final before = await database.readAsBytes();
      final export = Directory(p.join(temporary.path, 'export'));
      await exportFieldSnapshot(database, client, export);
      final result = File(p.join(export.path, 'client.json'));
      expect(await result.readAsString(), initial);
      expect(
        jsonDecode(initial)['client_research_result_json']['distance_km'],
        .090562254879,
      );
      final raw = jsonDecode(
        await File(p.join(export.path, 'raw.json')).readAsString(),
      );
      expect(raw['workout_id'], id);
      expect(
        raw['gps_observations'].single['device_source'],
        'geolocator_position_stream_recovery',
      );
      expect(raw['gps_observations'].single['altitude'], 'Infinity');
      expect(
        raw['step_intervals'].single['device_source'],
        'forestOak_stationary_observational',
      );
      expect(await database.readAsBytes(), before);
      await expectLater(
        exportFieldSnapshot(database, client, export),
        throwsStateError,
      );
      expect(await result.readAsString(), initial);
    },
  );
}
