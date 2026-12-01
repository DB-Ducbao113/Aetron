import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';

const schemas = [
  LocalWorkoutSchema,
  LocalGPSPointSchema,
  LocalStepIntervalSchema,
];
const modes = {'R01': 'walking', 'R02': 'running', 'R03': 'cycling'};
const gpsSources = {
  'geolocator_position_stream',
  'geolocator_position_stream_future_at_receipt',
  'geolocator_position_stream_recovery',
  'geolocator_position_stream_recovery_future_at_receipt',
  'indoor_synthetic_route',
};
final stepSources = StepSensorSource.values
    .map((source) => source.name)
    .toSet();

void main() {
  final folder = Platform.environment['AETRON_P8_PRIVATE_DIR'];
  final native = Platform.environment['AETRON_P8_ISAR_LIBRARY'];
  setUpAll(() async {
    if (Platform.isMacOS) {
      final cache =
          Platform.environment['PUB_CACHE'] ??
          '${Platform.environment['HOME']}/.pub-cache';
      final library =
          native ??
          '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
      await Isar.initializeIsarCore(
        libraries: {Abi.macosArm64: library, Abi.macosX64: library},
      );
    }
  });

  if (folder != null) {
    test(
      'Inspect authorized exports on a disposable private Isar copy',
      () async {
        final selected =
            jsonDecode(File('$folder/selection.json').readAsStringSync())
                as Map<String, dynamic>;
        if (selected.isEmpty ||
            selected.entries.any(
              (entry) =>
                  !modes.containsKey(entry.key) ||
                  entry.value is! String ||
                  !RegExp(
                    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
                    r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
                  ).hasMatch(entry.value as String),
            )) {
          fail(
            'selection.json requires known record aliases and workout UUIDs',
          );
        }
        final results = await inspect(
          File('$folder/default.isar'),
          selected.cast<String, String>(),
        );
        for (final entry in results.entries) {
          final target = File('$folder/${entry.key}-local.json');
          if (target.existsSync()) {
            fail('Move previous scalar snapshots before inspection');
          }
        }
        for (final entry in results.entries) {
          File('$folder/${entry.key}-local.json').writeAsStringSync(
            const JsonEncoder.withIndent('  ').convert(entry.value),
          );
        }
      },
    );
  } else {
    test(
      'Synthetic DB readback keeps .isar bytes unchanged and keys private',
      () async {
        final root = Directory.systemTemp.createTempSync('p8-fixture-');
        final input = File('${root.path}/default.isar');
        final stamp = DateTime.utc(2026);
        const session = 'ba4155a2-a22c-46a0-ab8a-8b7a2913fa99';
        final db = await Isar.open(
          schemas,
          directory: root.path,
          inspector: false,
        );
        try {
          await db.writeTxn(() async {
            await db.localWorkouts.put(
              LocalWorkout()
                ..sessionId = session
                ..userId = 'private-account-example'
                ..activityType = 'walking'
                ..startedAt = stamp
                ..endedAt = stamp.add(const Duration(milliseconds: 1900))
                ..createdAt = stamp
                ..distanceKm = .003
                ..routeMatchMetricsJson = jsonEncode({
                  'private_route': ['do-not-copy'],
                  'coverage': {'elapsed_active_ms': 1900},
                }),
            );
            await db.localGPSPoints.put(
              LocalGPSPoint()
                ..sessionId = session
                ..timestamp = stamp
                ..latitude = 10.25
                ..longitude = 11.25
                ..confidence = 'high',
            );
            await db.localStepIntervals.put(
              LocalStepInterval()
                ..sessionId = session
                ..intervalStart = stamp
                ..intervalEnd = stamp.add(const Duration(milliseconds: 100))
                ..deviceSource = StepSensorSource.forestOak.name
                ..stepsCount = 3,
            );
          });
        } finally {
          await db.close();
        }
        try {
          final before = await sha256.bind(input.openRead()).first;
          final result = await inspect(input, {
            'R01': session,
            'R02': 'missing',
          });
          expect(await sha256.bind(input.openRead()).first, before);
          expect(result['R01']?['snapshot_sha256'], before.toString());
          expect(result['R01']?['distance_km'], .003);
          expect(result['R01']?['raw_gps_rows'], 1);
          expect(result['R01']?['step_source_counts'], {'forestOak': 1});
          expect(result['R02']?['row_found'], isFalse);
          final output = jsonEncode(result);
          for (final secret in [
            session,
            'private-account-example',
            'do-not-copy',
            '10.25',
          ]) {
            expect(output, isNot(contains(secret)));
          }
        } finally {
          root.deleteSync(recursive: true);
        }
      },
    );
  }
}

Future<Map<String, Map<String, Object?>>> inspect(
  File input,
  Map<String, String> selection,
) async {
  final originalHash = await sha256.bind(input.openRead()).first;
  final scratch = Directory.systemTemp.createTempSync('p8-copied-isar-');
  Isar? db;
  try {
    final copied = input.copySync('${scratch.path}/default.isar');
    if ((await sha256.bind(copied.openRead()).first) != originalHash) {
      throw StateError('Isar export changed while being copied');
    }
    db = await Isar.open(schemas, directory: scratch.path, inspector: false);
    final results = <String, Map<String, Object?>>{};
    for (final entry in selection.entries) {
      final id = entry.value;
      final row = await db.localWorkouts
          .filter()
          .sessionIdEqualTo(id)
          .findFirst();
      final gps = await db.localGPSPoints
          .filter()
          .sessionIdEqualTo(id)
          .findAll();
      final steps = await db.localStepIntervals
          .filter()
          .sessionIdEqualTo(id)
          .findAll();
      if (row != null && row.activityType.toLowerCase() != modes[entry.key]) {
        throw StateError('Export and declared record mode differ');
      }
      final meta = ScientificResultMetadata.decode(row?.routeMatchMetricsJson);
      results[entry.key] = {
        'snapshot_sha256': originalHash.toString(),
        'row_found': row != null,
        'checkpoint': row != null ? meta['recording_checkpoint'] == true : null,
        'synced': row?.isSynced,
        'distance_km': row?.distanceKm,
        'duration_sec': row?.durationSec,
        'moving_time_sec': row?.movingTimeSec,
        'steps': row?.steps,
        'avg_speed_kmh': row?.avgSpeedKmh,
        'calories_kcal': row?.caloriesKcal,
        'raw_gps_rows': gps.length,
        'raw_step_rows': steps.length,
        'unsynced_gps_rows': gps.where((point) => !point.isSynced).length,
        'unsynced_step_rows': steps
            .where((interval) => !interval.isSynced)
            .length,
        'gps_source_counts': counts(
          gps.map((point) => point.deviceSource),
          gpsSources,
        ),
        'step_source_counts': counts(
          steps.map((interval) => interval.deviceSource),
          stepSources,
        ),
        'route_match_metrics_json': {
          for (final field in [
            'coverage',
            'gps_live_distance_m',
            'step_distance_m',
            'scientific_server_processing_status',
            'source_revision',
            'source_fingerprint',
          ])
            if (meta.containsKey(field)) field: meta[field],
        },
      };
    }
    if ((await sha256.bind(input.openRead()).first) != originalHash) {
      throw StateError('Isar export changed during inspection');
    }
    return results;
  } finally {
    await db?.close();
    scratch.deleteSync(recursive: true);
  }
}

Map<String, int> counts(Iterable<String?> keys, Set<String> supported) {
  final result = <String, int>{};
  for (final key in keys) {
    final source = supported.contains(key) ? key! : 'unknown';
    result.update(source, (value) => value + 1, ifAbsent: () => 1);
  }
  return result;
}
