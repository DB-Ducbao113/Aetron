// The HTTP transport is a transitive dependency of Supabase.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Fake implements GoTrueClient {
  String? userId = 'test-owner';

  @override
  User? get currentUser => userId == null
      ? null
      : User(
          id: userId!,
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: '2026-01-01T00:00:00Z',
        );
}

class _Client extends SupabaseClient {
  final _Auth fakeAuth = _Auth();

  _Client(MockClient transport)
    : super(
        'https://example.invalid',
        'test-anon-key',
        httpClient: transport,
        accessToken: () async => null,
      );

  @override
  GoTrueClient get auth => fakeAuth;
}

final _timestamp = DateTime.utc(2026, 12, 7, 9, 0, 0, 123, 456);

RawGpsPointPayload _gps({
  String workoutId = 'workout-a',
  double lat = 10.123456789012,
  DateTime? timestamp,
}) => RawGpsPointPayload(
  workoutId: workoutId,
  timestamp: timestamp ?? _timestamp,
  latitude: lat,
  longitude: 106.987654321098,
  receivedAt: _timestamp.add(const Duration(milliseconds: 200)),
  accuracy: -1,
  headingAccuracy: 3,
  isMocked: false,
);

http.Response _json(Object value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late _Client client;
  late RawTrackingRemoteDataSource remote;

  void configure(Future<http.Response> Function(http.Request) handler) {
    client = _Client(
      MockClient((request) async {
        final response = await handler(request);
        return http.Response(
          response.body,
          response.statusCode,
          headers: response.headers,
          request: request,
        );
      }),
    );
    remote = RawTrackingRemoteDataSource(client);
    addTearDown(client.dispose);
  }

  test(
    'new GPS rows require server-side exact identity verification',
    () async {
      final point = _gps();
      var requests = 0;
      configure((request) async {
        requests++;
        expect(request.method, 'POST');
        if (request.url.path.endsWith('/rpc/verify_raw_gps_identities')) {
          final body = jsonDecode(request.body) as Map;
          expect(body['p_workout_id'], point.workoutId);
          expect(body['p_identities'], [
            {
              'timestamp': point.timestamp.toIso8601String(),
              'latitude': point.latitude,
              'longitude': point.longitude,
            },
          ]);
          return _json([
            {'ordinal': 1},
          ]);
        }
        expect(
          request.url.queryParameters['on_conflict'],
          'workout_id,timestamp,latitude,longitude',
        );
        expect((jsonDecode(request.body) as List).single, point.toJson());
        return _json([], 201);
      });
      await remote.saveRawGpsPoints([point]);
      expect(requests, 2);
    },
  );

  test('idempotent duplicate is confirmed by exact persisted key', () async {
    final point = _gps();
    final methods = <String>[];
    configure((request) async {
      methods.add(request.url.path.split('/').last);
      if (request.url.path.endsWith('/raw_gps_points')) return _json([], 201);
      expect((jsonDecode(request.body)['p_identities'] as List).length, 2);
      return _json([
        {'ordinal': 1},
        {'ordinal': 2},
      ]);
    });
    await remote.saveRawGpsPoints([point, point]);
    expect(methods, ['raw_gps_points', 'verify_raw_gps_identities']);
  });

  test('wrong or missing input ordinal is not an ack', () async {
    final point = _gps();
    for (final wrong in [0, 2, -1]) {
      configure(
        (request) async => request.url.path.endsWith('/raw_gps_points')
            ? _json([], 201)
            : _json([
                {'ordinal': wrong},
              ]),
      );
      await expectLater(
        remote.saveRawGpsPoints([point]),
        throwsA(isA<StateError>()),
      );
    }
  });

  test(
    'successful empty response with no persisted row fails closed',
    () async {
      configure(
        (request) async => _json([], request.method == 'POST' ? 201 : 200),
      );
      await expectLater(remote.saveRawGpsPoints([_gps()]), throwsStateError);
    },
  );

  test(
    'missing schema, RLS, auth and constraint failures do not acknowledge',
    () async {
      for (final failure in [
        ('PGRST204', 400),
        ('42501', 403),
        ('PGRST301', 401),
        ('23514', 400),
      ]) {
        var requests = 0;
        configure((request) async {
          requests++;
          expect(request.method, 'POST');
          return _json({
            'code': failure.$1,
            'message': 'Injected database rejection',
            'details': null,
            'hint': null,
          }, failure.$2);
        });
        await expectLater(
          remote.saveRawGpsPoints([_gps()]),
          throwsA(
            isA<PostgrestException>().having(
              (error) => error.code,
              'code',
              failure.$1,
            ),
          ),
        );
        expect(requests, 1);
      }
    },
  );

  test(
    'timeout after commit can retry as duplicate with verified readback',
    () async {
      final point = _gps();
      var inserted = false;
      configure((request) async {
        if (request.url.path.endsWith('/raw_gps_points')) {
          if (!inserted) {
            inserted = true;
            throw TimeoutException('Injected lost response after commit');
          }
          return _json([], 201);
        }
        return _json([
          {'ordinal': 1},
        ]);
      });
      await expectLater(remote.saveRawGpsPoints([point]), throwsA(anything));
      await remote.saveRawGpsPoints([point]);
    },
  );

  test(
    'mixed workout IDs and signed-out requests fail before transport',
    () async {
      configure((_) async => fail('Unexpected HTTP request'));
      await expectLater(
        remote.saveRawGpsPoints([_gps(), _gps(workoutId: 'workout-b')]),
        throwsStateError,
      );
      client.fakeAuth.userId = null;
      await expectLater(remote.saveRawGpsPoints([_gps()]), throwsStateError);
    },
  );

  test(
    'account switch during remote acknowledgement leaves operation failed',
    () async {
      configure((request) async {
        client.fakeAuth.userId = 'other-owner';
        return _json([_gps().toJson()], 201);
      });
      await expectLater(remote.saveRawGpsPoints([_gps()]), throwsStateError);
    },
  );

  test(
    'step identity requires both endpoints, with duplicate readback',
    () async {
      final interval = RawStepIntervalPayload(
        workoutId: 'workout-a',
        intervalStart: _timestamp,
        intervalEnd: _timestamp.add(const Duration(seconds: 2)),
        stepsCount: 4,
        deviceSource: 'test',
      );
      var wrongEnd = true;
      configure((request) async {
        if (request.method == 'POST') return _json([], 201);
        return _json([
          {
            ...interval.toJson(),
            if (wrongEnd)
              'interval_end': interval.intervalEnd
                  .add(const Duration(microseconds: 1))
                  .toIso8601String(),
          },
        ]);
      });
      await expectLater(
        remote.saveRawStepIntervals([interval]),
        throwsStateError,
      );
      wrongEnd = false;
      await remote.saveRawStepIntervals([interval]);
    },
  );
}
