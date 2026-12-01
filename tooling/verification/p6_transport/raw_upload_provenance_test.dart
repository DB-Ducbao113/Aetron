import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
// The pinned Supabase dependency supplies HTTP types for this offline fixture.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _ordinary = 'geolocator_position_stream';
const _flagged = 'geolocator_position_stream_recovery_future_at_receipt';
final _origin = DateTime.utc(2026, 1, 1);

class _Observation {
  const _Observation(this.time, this.latitude, this.source);

  final DateTime time;
  final double latitude;
  final String source;

  RawGpsPointPayload payload(String id) => RawGpsPointPayload(
    workoutId: id,
    timestamp: time,
    latitude: latitude,
    longitude: 106,
    altitude: 10,
    speed: 2,
    accuracy: 5,
    heading: 0,
    deviceSource: source,
  );

  Position position() => Position(
    latitude: latitude,
    longitude: 106,
    timestamp: time,
    accuracy: 5,
    altitude: 10,
    altitudeAccuracy: 1,
    heading: 0,
    headingAccuracy: 1,
    speed: 2,
    speedAccuracy: 0.2,
  );
}

class _Case {
  const _Case(
    this.label,
    this.idSuffix,
    this.first,
    this.second,
    this.dbRows, {
    this.omitFourthSecond = false,
  });

  final String label;
  final String idSuffix;
  final _Observation first;
  final _Observation second;
  final int dbRows;
  final bool omitFourthSecond;

  String get id => '00000000-0000-4000-8000-00000000000$idSuffix';
}

/// Controlled seam for the two previously executed PostgreSQL migrations.
/// The schema's ON CONFLICT DO NOTHING rule is modeled from the real HTTP
/// payload, while temporal sorting replicates the worker query's timestamp/id.
class _ConflictStore {
  final requests = <List<Map<String, dynamic>>>[];
  final _rows = <(String, int, num, num), Map<String, dynamic>>{};

  Future<http.Response> submit(http.Request request) async {
    expect(request.method, 'POST');
    expect(request.url.host, 'example.invalid');
    expect(request.url.path, '/rest/v1/raw_gps_points');
    expect(
      request.url.queryParameters['on_conflict'],
      'workout_id,timestamp,latitude,longitude',
    );
    expect(request.headers['prefer'], contains('resolution=ignore-duplicates'));
    final rows = (jsonDecode(request.body) as List)
        .cast<Map<String, dynamic>>();
    requests.add(rows);
    for (final row in rows) {
      final instant = DateTime.parse(row['timestamp'] as String);
      expect(instant.isUtc, isTrue);
      final key = (
        row['workout_id'] as String,
        instant.microsecondsSinceEpoch,
        row['latitude'] as num,
        row['longitude'] as num,
      );
      _rows.putIfAbsent(
        key,
        () => {...row, 'test_insert_id': _rows.length + 1},
      );
    }
    return http.Response('', 201, request: request);
  }

  List<Map<String, dynamic>> workerRows(String id) {
    final rows = _rows.values.where((row) => row['workout_id'] == id).toList();
    rows.sort((a, b) {
      final timeOrder = (a['timestamp'] as String).compareTo(
        b['timestamp'] as String,
      );
      return timeOrder != 0
          ? timeOrder
          : (a['test_insert_id'] as int).compareTo(b['test_insert_id'] as int);
    });
    return rows;
  }
}

_Observation _ordinaryFix(int sec, double latitude) =>
    _Observation(_origin.add(Duration(seconds: sec)), latitude, _ordinary);

void main() {
  final ordinary = _ordinaryFix(3, 10.00003);
  // An offset spelling represents exactly the same UTC instant.
  final flagTime = DateTime.parse('2025-12-31T19:00:03-05:00');
  final flagged = _Observation(flagTime, ordinary.latitude, _flagged);
  final flaggedConflict = _Observation(flagTime, 10.000031, _flagged);
  final cases = [
    _Case('PB-01-ordinary-first-exact', '1', ordinary, flagged, 5),
    _Case('PB-02-flag-first-exact', '2', flagged, ordinary, 5),
    _Case('PB-03-flagged-distinct-position', '3', ordinary, flaggedConflict, 6),
    _Case(
      'PB-04-missing-distinct-upload',
      '4',
      ordinary,
      flagged,
      4,
      omitFourthSecond: true,
    ),
  ];
  final evidence = <Map<String, dynamic>>[];
  for (final scenario in cases) {
    test(scenario.label, () async {
      final store = _ConflictStore();
      final supabase = SupabaseClient(
        'https://example.invalid',
        'synthetic-key',
        httpClient: MockClient(store.submit),
        accessToken: () async => null,
      );
      addTearDown(supabase.dispose);
      final adapter = RawTrackingRemoteDataSource(supabase);
      final a = _ordinaryFix(0, 10);
      final b = _ordinaryFix(2, 10.00002);
      final c = _ordinaryFix(4, 10.00004);
      final d = _ordinaryFix(6, 10.00006);
      final captured = [a, b, scenario.first, c, d, scenario.second];
      final firstBatch = [
        a,
        b,
        scenario.first,
        if (!scenario.omitFourthSecond) c,
        d,
      ];
      await adapter.saveRawGpsPoints(
        firstBatch.map((o) => o.payload(scenario.id)).toList(),
      );
      await adapter.saveRawGpsPoints([scenario.second.payload(scenario.id)]);
      final firstWire = store.requests.first[2];
      final secondWire = store.requests.last.single;
      expect(
        [firstWire['device_source'], secondWire['device_source']],
        [scenario.first.source, scenario.second.source],
      );
      expect(firstWire['timestamp'], secondWire['timestamp']);
      expect(firstWire['timestamp'], '2026-01-01T00:00:03.000Z');
      expect(firstWire['workout_id'], scenario.id);
      expect(secondWire['workout_id'], scenario.id);
      expect(store.requests.map((chunk) => chunk.length), [
        scenario.omitFourthSecond ? 4 : 5,
        1,
      ]);
      final rows = store.workerRows(scenario.id);
      expect(rows, hasLength(scenario.dbRows));
      final persistedAtT3 = rows.where(
        (row) => row['timestamp'] == firstWire['timestamp'],
      );
      expect(persistedAtT3.map((row) => row['device_source']), [
        scenario.first.source,
        if (scenario.first.latitude != scenario.second.latitude)
          scenario.second.source,
      ]);

      final finalized = const WorkoutSessionFinalizer()
          .finalize(
            state: WorkoutSessionState(
              status: RecordingState.finished,
              sessionId: scenario.id,
              activityType: 'Walking',
              trackingMode: 'outdoor',
              startedAt: _origin,
              durationSeconds: 8,
              movingTimeSeconds: 6,
              distanceMeters: 7,
              gpsDistanceMeters: 7,
            ),
            userId: '00000000-0000-4000-8000-000000000010',
            finishedAt: _origin.add(const Duration(seconds: 8)),
            caloriesBurned: 0,
            fallbackStrideLengthMeters: 0.75,
            trackingEngine: const WorkoutTrackingEngine(),
            rawGpsPositions: captured.map((value) => value.position()).toList(),
            filteredRouteSegments: [],
            enableTrajectoryPreprocessing: false,
            enableTrajectoryReconstruction: false,
          )
          .session;
      // This test-only fixture is outside the default test directory.
      // ignore: invalid_use_of_visible_for_testing_member
      final claim = WorkoutRemoteDataSource.buildResearchResult(finalized)!;
      final audit = claim['audit'] as Map;
      expect(audit['raw_gps_observation_count'], 6);
      expect(
        audit['raw_gps_fix_count'],
        scenario.first.latitude == scenario.second.latitude ? 5 : 6,
      );
      expect(audit['distance_selection_policy'], 'recorded_gps_distance');
      expect(claim['distance_km'], 0.007);
      evidence.add({
        'case': scenario.label,
        'workout': {
          'id': finalized.id,
          'user_id': finalized.userId,
          'activity_type': finalized.activityType,
          'mode': finalized.mode,
          'started_at': _origin.toIso8601String(),
          'ended_at': _origin.add(const Duration(seconds: 8)).toIso8601String(),
          'duration_sec': finalized.durationSec,
          'moving_time_sec': finalized.movingTimeSec,
          'distance_km': finalized.distanceKm,
          'avg_speed_kmh': finalized.avgSpeedKmh,
          'calories_kcal': finalized.caloriesKcal,
          'steps': finalized.steps,
          'client_research_result_json': claim,
        },
        'wire_requests': store.requests,
        'deduplicated_worker_rows': rows,
      });
    });
  }
  tearDownAll(() async {
    final output = Platform.environment['AETRON_P6_TRANSPORT_TRACE'];
    if (output == null) return;
    expect(evidence, hasLength(cases.length));
    await File(output).writeAsString('${jsonEncode({'cases': evidence})}\n');
  });
}
