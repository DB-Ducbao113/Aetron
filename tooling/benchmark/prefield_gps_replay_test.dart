// ignore_for_file: avoid_print
// AETRON_GPS_REPLAY_INPUT=/private/trial/replay.json
// AETRON_GPS_REPLAY_OUTPUT=/private/results.json flutter test --no-pub <this file>
// Raw rows that cannot fit the required replay contract are counted explicitly.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import '../../test/helpers/prefield_gps.dart';
import 'gnss_p01_p02_active_replay_test.dart' as pipeline;
import 'gnss_phase_selection_test.dart' as data;

double? number(Object? x) => x is num
    ? x.toDouble()
    : x is String
    ? double.tryParse(x)
    : null;

data.Fix fixFromRow(Map<String, dynamic> row) => (
  DateTime.parse(row['timestamp'] as String).microsecondsSinceEpoch,
  LatLng(number(row['latitude'])!, number(row['longitude'])!),
  number(row['speed'])!,
  number(row['accuracy'])!,
  number(row['heading']),
);

void main() {
  test('component replay preserves original sub-millisecond capture times', () {
    final captures = [
      DateTime.utc(2026, 12, 7),
      DateTime.utc(2026, 12, 7, 0, 0, 1, 0, 100),
      DateTime.utc(2026, 12, 7, 0, 0, 1, 0, 900),
    ];
    final result = pipeline.replay(
      [
        for (final capture in captures)
          fixFromRow({
            'timestamp': capture.toIso8601String(),
            'latitude': 10,
            'longitude': 106,
            'speed': 0,
            'accuracy': 3,
          }),
      ],
      admission: false,
      enableCorrection: false,
      course: false,
      timestampsInMicroseconds: true,
    );
    expect(result.rawPositions.map((p) => p.timestamp), captures);
    expect(result.unordered, 0);
  });
  final reports = <Map<String, Object?>>[];
  final inputs = <Map<String, dynamic>>[
    for (final c in prefieldGpsCases().where(
      (c) => c.name != 'timing_spike_gap_pause',
    ))
      {
        'id': '${c.activity}-${c.name}',
        'activity_type': c.activity,
        'scope': 'synthetic component verification',
        'reference_distance_m': c.referenceMeters,
        'raw_points': [
          for (final e in c.events.where((e) => e['kind'] == 'gps'))
            {
              'timestamp': DateTime.fromMillisecondsSinceEpoch(
                e['capture_ms'] as int,
                isUtc: true,
              ).toIso8601String(),
              'latitude': e['lat'],
              'longitude': e['lon'],
              'speed': e['speed_ms'],
              'accuracy': e['hacc_m'],
              'heading': null,
              'speed_accuracy': e['speed_accuracy_ms'],
              'received_at': null,
              'truth_lat': e['truth_lat'],
              'truth_lon': e['truth_lon'],
              'truth_heading': e['truth_heading'],
            },
        ],
      },
  ];
  final inputPath = Platform.environment['AETRON_GPS_REPLAY_INPUT'];
  if (inputPath != null) {
    final files = FileSystemEntity.isDirectorySync(inputPath)
        ? Directory(
            inputPath,
          ).listSync().whereType<File>().where((f) => f.path.endsWith('.json'))
        : [File(inputPath)];
    for (final file in files) {
      final value = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      if (value['raw_points'] is List) inputs.add(value);
    }
  }
  for (final input in inputs) {
    test(
      'prefield component replay ${input['id'] ?? input['activity_type']}',
      () {
        final raw = (input['raw_points'] as List).cast<Map<String, dynamic>>();
        final complete = raw
            .where(
              (r) =>
                  [
                    'latitude',
                    'longitude',
                    'speed',
                    'accuracy',
                  ].every((k) => number(r[k])?.isFinite == true) &&
                  r['timestamp'] is String &&
                  DateTime.tryParse(r['timestamp'] as String) != null &&
                  number(r['latitude'])! >= -90 &&
                  number(r['latitude'])! <= 90 &&
                  number(r['longitude'])! >= -180 &&
                  number(r['longitude'])! <= 180,
            )
            .toList();
        final fixes = <data.Fix>[for (final r in complete) fixFromRow(r)];
        expect(fixes.length, greaterThan(1));
        var rawDistance = 0.0, gaps = 0;
        for (var i = 1; i < fixes.length; i++) {
          if (fixes[i].$1 > fixes[i - 1].$1) {
            rawDistance += data.d(fixes[i - 1].$2, fixes[i].$2);
          }
          if (fixes[i].$1 - fixes[i - 1].$1 > 5000000) gaps++;
        }
        final activity = (input['activity_type'] as String).toLowerCase();
        for (final (name, algorithm, admission, correction) in [
          ('P01-only', GpsSmoothingMode.acceptedGnss, true, false),
          ('EKF', GpsSmoothingMode.ekf4State, false, false),
          ('P01+EKF+P02', GpsSmoothingMode.ekf4State, true, true),
          (
            'December',
            GpsSmoothingService.forActivity(
              activity,
              useDecemberBaseline: true,
            ).algorithm,
            true,
            false,
          ),
          ('Cartesian', GpsSmoothingMode.cartesianCv, true, false),
          ('OneEuro', GpsSmoothingMode.oneEuro, true, false),
        ]) {
          pipeline.Replay run() => pipeline.replay(
            fixes,
            admission: admission,
            enableCorrection: correction,
            course: false,
            activityType: activity,
            algorithm: algorithm,
            bearingLedger: correction,
            timestampsInMicroseconds: true,
            nativeFixMetadata: {
              for (final row in complete)
                DateTime.parse(
                  row['timestamp'] as String,
                ).microsecondsSinceEpoch: (
                  altitude: number(row['altitude']) ?? double.nan,
                  headingAccuracy: number(row['heading_accuracy']) ?? -1,
                ),
            },
            speedAccuracyByTime: {
              for (final row in complete)
                if (number(row['speed_accuracy']) != null)
                  DateTime.parse(
                    row['timestamp'] as String,
                  ).microsecondsSinceEpoch: number(
                    row['speed_accuracy'],
                  )!,
            },
          );
          final timer = Stopwatch()..start();
          final result = run();
          timer.stop();
          final repeated = run();
          expect(
            result.accepted + result.unordered,
            lessThanOrEqualTo(fixes.length),
          );
          expect(
            result.correctedDistanceMeters,
            repeated.correctedDistanceMeters,
          );
          expect(result.positions, repeated.positions);
          expect(
            result.correctedDistanceMeters.isFinite &&
                result.correctedDistanceMeters >= 0,
            isTrue,
          );
          final errors = <double>[];
          final headings = <double>[];
          LatLng? previous;
          for (var i = 0; i < fixes.length; i++) {
            final point = result.positions[fixes[i].$1];
            final measurement = result.acceptedMeasurements[fixes[i].$1];
            if (point == null || measurement == null) continue;
            if (measurement.reset) previous = null;
            expect(point.latitude.isFinite && point.longitude.isFinite, isTrue);
            final row = complete[i];
            if (row['truth_lat'] != null) {
              errors.add(
                data.d(
                  point,
                  LatLng(number(row['truth_lat'])!, number(row['truth_lon'])!),
                ),
              );
              if (previous != null &&
                  data.d(previous, point) > 0 &&
                  row['truth_heading'] != null) {
                final diff =
                    (data.distance.bearing(previous, point) -
                            number(row['truth_heading'])!)
                        .abs() %
                    360;
                headings.add(math.min(diff, 360 - diff));
              }
            }
            previous = point;
          }
          reports.add({
            'input': input['id'] ?? input['activity_type'],
            'scope':
                input['scope'] ??
                'diagnostic; actual activity and ground truth unverified',
            'recorded_activity': activity,
            'method': name,
            'raw_distance_m': rawDistance,
            'estimated_distance_m': result.correctedDistanceMeters,
            'reference_distance_m': input['reference_distance_m'],
            'distance_error_m': input['reference_distance_m'] == null
                ? null
                : result.correctedDistanceMeters -
                      number(input['reference_distance_m'])!,
            'position_rmse_m': errors.isEmpty
                ? null
                : math.sqrt(
                    errors.fold(0.0, (s, v) => s + v * v) / errors.length,
                  ),
            'mean_heading_error_deg': headings.isEmpty
                ? null
                : headings.reduce((a, b) => a + b) / headings.length,
            'accepted': result.accepted,
            'rejected': fixes.length - result.accepted - result.unordered,
            'p02_rejected': result.correctionRejected,
            'unordered': result.unordered,
            'incomplete_input_rows': raw.length - fixes.length,
            'raw_gaps_over_5s': gaps,
            'route_breaks': result.breaks,
            'missing_receipt_rows': raw
                .where((r) => r['received_at'] == null)
                .length,
            'host_component_us': timer.elapsedMicroseconds,
            'repeat_consistent': true,
            'limitation':
                'Capture-ordered component replay; no invented receipt time, no original source arbitration replay, no physical accuracy claim',
          });
        }
      },
    );
  }
  tearDownAll(() {
    final output = Platform.environment['AETRON_GPS_REPLAY_OUTPUT'];
    if (output != null) File(output).writeAsStringSync(jsonEncode(reports));
    print(
      'Completed ${reports.length} component replay comparisons; synthetic and diagnostic scopes remain separate.',
    );
  });
}
