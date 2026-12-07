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
    'new GPS rows acknowledge exact returned keys and preserve metadata',
    () async {
      final point = _gps();
      var requests = 0;
      configure((request) async {
        requests++;
        expect(request.method, 'POST');
        expect(
          request.url.queryParameters['on_conflict'],
          'workout_id,timestamp,latitude,longitude',
        );
        expect((jsonDecode(request.body) as List).single, point.toJson());
        expect(request.headers['prefer'], contains('return=representation'));
        return _json([point.toJson()], 201);
      });
      await remote.saveRawGpsPoints([point]);
      expect(requests, 1);
    },
  );

  test('idempotent duplicate is confirmed by exact persisted key', () async {
    final point = _gps();
    final persisted = {
      ...point.toJson(),
      'timestamp': '2026-12-07T16:00:00.123456+07:00',
    };
    final methods = <String>[];
    configure((request) async {
      methods.add(request.method);
      if (request.method == 'POST') return _json([], 201);
      expect(request.url.queryParameters['workout_id'], 'eq.workout-a');
      expect(request.url.queryParameters['timestamp'], contains('123456'));
      return _json([persisted]);
    });
    await remote.saveRawGpsPoints([point, point]);
    expect(methods, ['POST', 'GET']);
  });

  test(
    'same row count with different coordinate or microsecond is not an ack',
    () async {
      final point = _gps();
      for (final wrong in [
        _gps(lat: point.latitude + 0.000000000001),
        _gps(timestamp: _timestamp.add(const Duration(microseconds: 1))),
        _gps(workoutId: 'workout-b'),
      ]) {
        configure(
          (request) async =>
              _json([wrong.toJson()], request.method == 'POST' ? 201 : 200),
        );
        await expectLater(
          remote.saveRawGpsPoints([point]),
          throwsA(isA<StateError>()),
        );
      }
    },
  );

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
        if (request.method == 'POST') {
          if (!inserted) {
            inserted = true;
            throw TimeoutException('Injected lost response after commit');
          }
          return _json([], 201);
        }
        return _json([point.toJson()]);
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
