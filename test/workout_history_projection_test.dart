// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Fake implements GoTrueClient {
  @override
  User get currentUser => User(
    id: 'owner',
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  );
}

class _Client extends SupabaseClient {
  _Client(MockClient transport)
    : super(
        'https://example.invalid',
        'test-key',
        httpClient: transport,
        accessToken: () async => null,
      );
  @override
  GoTrueClient get auth => _Auth();
}

Map<String, dynamic> _row(
  Object? archive, {
  String status = 'client_finalized',
}) => {
  'id': 'session',
  'user_id': 'owner',
  'activity_type': 'running',
  'mode': 'outdoor',
  'started_at': '2026-01-01T00:00:00Z',
  'ended_at': '2026-01-01T00:10:00Z',
  'created_at': '2026-01-01T00:00:00Z',
  'duration_sec': 600,
  'moving_time_sec': 590,
  'distance_km': 1.2,
  'steps': 1500,
  'avg_speed_kmh': 7.2,
  'calories_kcal': 60,
  'lap_splits': [],
  'filtered_route_json': [
    [
      {'lat': 10.1, 'lng': 106.1},
    ],
  ],
  'matched_route_json': [
    [
      {'lat': 10.2, 'lng': 106.2},
    ],
  ],
  'route_match_status': 'not_requested',
  'route_distance_source': 'filtered',
  'processing_status': status,
  'metrics_version': 2,
  'achievement_eligibility_status': 'unverified',
  'achievement_eligibility_version': 1,
  'achievement_eligibility_reasons': ['insufficient_evidence'],
  'achievement_eligibility_evidence': {'version': 1},
  'gps_analysis': {
    'totalDistanceKm': 1.3,
    'validDistanceKm': 1.1,
    'validityFlag': 'verified',
  },
  'route_match_metrics_json': {'workout_validity_status': 'valid'},
  'client_research_result_json': archive,
};

Map<String, dynamic> _project(Map<String, dynamic> row) {
  final archive = row['client_research_result_json'];
  // Apply the actual selected column names; spreading the full fixture would
  // hide accidentally omitted fields on manually bootstrapped databases.
  final selected = WorkoutRemoteDataSource.historyColumns
      .split(',')
      .map((column) => column.split(':').first)
      .toSet();
  return {
    for (final entry in row.entries)
      if (selected.contains(entry.key)) entry.key: entry.value,
    if (archive is Map<String, dynamic>)
      'client_research_result_json': {
        for (final entry in archive.entries)
          if (!{
            'filtered_route',
            'reconstructed_route',
            'lap_splits',
          }.contains(entry.key))
            entry.key: entry.value,
      },
  };
}

void main() {
  test(
    'history transfers compact archive with complete entity parity',
    () async {
      final points = List.generate(
        2000,
        (i) => {'lat': 10 + i / 100000, 'lng': 106.1},
      );
      final full = _row({
        'version': 1,
        'session_id': 'session',
        'distance_km': 1.2,
        'coverage': null,
        'audit': null,
        'filtered_route': [points],
        'reconstructed_route': [points],
        'lap_splits': List.filled(100, {'distance_km': 1}),
      });
      var bytes = 0;
      final client = _Client(
        MockClient((request) async {
          final query = request.url.queryParameters;
          expect(query['user_id'], 'eq.owner');
          if (query['id'] != null) {
            return http.Response(
              '[]',
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
          final compact = query['select']!.contains(
            'client_research_result_json:workout_history_client_result',
          );
          final body = jsonEncode([compact ? _project(full) : full]);
          bytes += utf8.encode(body).length;
          return http.Response(
            body,
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      final result = await WorkoutRemoteDataSource(
        client,
      ).getSessionsByUser('owner');
      expect(
        WorkoutSessionModel.fromEntity(result.single).toJson(),
        WorkoutSessionModel.fromEntity(
          WorkoutRemoteDataSource.decodeRemoteSession(full),
        ).toJson(),
      );
      expect(bytes, lessThan(utf8.encode(jsonEncode([full])).length ~/ 2));
      expect(result.single.filteredRouteJson, isNot('[]'));
      expect(result.single.matchedRouteJson, isNot('[]'));
      expect(result.single.measurementCoverage.isMalformed, isTrue);
    },
  );

  for (final archive in <Object?>[
    null,
    [],
    'malformed',
    7,
    {'version': 2},
    {'version': 1},
    {'version': 1, 'coverage': null, 'audit': null},
    {
      'version': 1,
      'coverage': 'bad',
      'audit': {
        'achievement_eligibility': {'status': 'valid'},
      },
    },
  ]) {
    for (final status in [
      'client_finalized',
      'client_finished_pending_processing',
    ]) {
      test('archive parity: ${jsonEncode(archive)} / $status', () {
        final row = _row(archive, status: status);
        final full = WorkoutRemoteDataSource.decodeRemoteSession(row);
        final compact = WorkoutRemoteDataSource.decodeRemoteSession(
          _project(row),
        );
        expect(
          WorkoutSessionModel.fromEntity(compact).toJson(),
          WorkoutSessionModel.fromEntity(full).toJson(),
        );
        expect(
          compact.measurementCoverage.status,
          full.measurementCoverage.status,
        );
        expect(compact.displayCaloriesKcal, full.displayCaloriesKcal);
      });
    }
  }

  test(
    'old schema falls back only when computed history field is absent',
    () async {
      final requested = <String>[];
      final row = _row(null);
      final client = _Client(
        MockClient((request) async {
          final query = request.url.queryParameters;
          requested.add(query['select']!);
          if (query['select']!.contains('workout_history_client_result')) {
            return http.Response(
              jsonEncode({
                'code': '42703',
                'message':
                    'column workout_sessions.workout_history_client_result does not exist',
              }),
              400,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
          return http.Response(
            jsonEncode(query['id'] == null ? [row] : []),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      expect(
        (await WorkoutRemoteDataSource(
          client,
        ).getSessionsByUser('owner')).single.id,
        'session',
      );
      expect(requested.first, contains('workout_history_client_result'));
      expect(requested.skip(1), everyElement('*'));
    },
  );

  final fixture = Platform.environment['AETRON_DB_OPT_PARITY_FIXTURE'];
  if (fixture != null) {
    test('real PostgREST full/projection responses decode identically', () {
      final pairs = jsonDecode(File(fixture).readAsStringSync()) as List;
      expect(pairs, isNotEmpty);
      for (final pair in pairs) {
        final full = WorkoutRemoteDataSource.decodeRemoteSession(
          Map<String, dynamic>.from(pair['full']),
        );
        final compact = WorkoutRemoteDataSource.decodeRemoteSession(
          Map<String, dynamic>.from(pair['compact']),
        );
        expect(
          WorkoutSessionModel.fromEntity(compact).toJson(),
          WorkoutSessionModel.fromEntity(full).toJson(),
        );
        expect(
          compact.measurementCoverage.status,
          full.measurementCoverage.status,
        );
      }
    });
  }
}
