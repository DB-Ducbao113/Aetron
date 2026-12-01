import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
// The pinned Supabase client supplies HTTP types for this offline fixture.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'observation_custody.dart';

const owner = '00000000-0000-4000-8000-000000000010';
const workout = '00000000-0000-4000-8000-000000000001';
const foreignWorkout = '00000000-0000-4000-8000-000000000002';
final epoch = DateTime.utc(2026, 1, 1);

LocalGPSPoint point(String session, int micros) => LocalGPSPoint()
  ..sessionId = session
  ..timestamp = epoch.add(Duration(microseconds: micros))
  ..latitude = 0.00002
  ..longitude = 0
  ..deviceSource = 'geolocator_position_stream'
  ..confidence = 'synthetic';

Map<String, Object?> receipt(Map<String, Object?> sent, String rawId) => {
  'workout_id': sent['workout'],
  'event_id': sent['observation_id'],
  'raw_id': rawId,
  'capture_us': DateTime.parse(
    sent['capture_wire'] as String,
  ).microsecondsSinceEpoch.toString(),
  'latitude': sent['lat'],
  'longitude': sent['lon'],
};

Future<String> capture(ReviewObservationCustody store, LocalGPSPoint row) {
  return store.capture(
    ownerId: owner,
    point: row,
    receivedAt: row.timestamp.add(const Duration(microseconds: 1)),
    clockBasis: 'utc_wall_paired',
    admission: 'ordinary',
    recovery: false,
  );
}

Future<Isar> open(String directory) => Isar.open(
  [LocalGPSPointSchema, ReviewGpsObservationSchema, ReviewGpsClosureSchema],
  directory: directory,
  name: 'review_observation',
  relaxedDurability: false,
);

Future<void> initializeHostIsar() async {
  if (Platform.isMacOS) {
    final cache =
        Platform.environment['PUB_CACHE'] ??
        '${Platform.environment['HOME']}/.pub-cache';
    final lib =
        '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
    await Isar.initializeIsarCore(
      libraries: {Abi.macosArm64: lib, Abi.macosX64: lib},
    );
  }
}

void main() {
  setUpAll(initializeHostIsar);

  test(
    'exact receipt acknowledges only submitted durable event across restart',
    () async {
      final dir = await Directory.systemTemp.createTemp('p6_cd_review_');
      var db = await open(dir.path);
      addTearDown(() async {
        if (db.isOpen) await db.close();
        await dir.delete(recursive: true);
      });
      final requestEntered = Completer<Map<String, Object?>>();
      final response = Completer<Object?>();
      final firstStore = ReviewObservationCustody(db, (_, params) {
        requestEntered.complete(params);
        return response.future;
      });
      final first = point(workout, 123456);
      final firstEvent = await capture(firstStore, first);

      final running = firstStore.upload(owner, workout);
      final submitted = await requestEntered.future;
      expect(submitted['observation_id'], firstEvent);
      expect(submitted['capture_wire'], '2026-01-01T00:00:00.123456Z');

      final delayed = point(workout, 123455);
      final delayedEvent = await capture(firstStore, delayed);
      final foreign = point(foreignWorkout, 123456);
      await capture(firstStore, foreign);
      response.complete(receipt(submitted, '5101'));
      await running;
      expect((await db.localGPSPoints.get(first.id))?.isSynced, isTrue);
      expect((await db.localGPSPoints.get(delayed.id))?.isSynced, isFalse);
      expect((await db.localGPSPoints.get(foreign.id))?.isSynced, isFalse);
      expect(await firstStore.closeAndSeal(owner, workout), isNull);
      await expectLater(
        capture(firstStore, point(workout, 123457)),
        throwsStateError,
      );

      await db.close();
      db = await open(dir.path);
      final seen = <Map<String, Object?>>[];
      final reopened = ReviewObservationCustody(db, (procedure, params) async {
        if (procedure == 'p6_review_seal_observations') {
          expect(
            params['expected_members'],
            unorderedEquals([
              {'event_id': firstEvent, 'raw_id': '5101'},
              {'event_id': delayedEvent, 'raw_id': '5102'},
            ]),
          );
          return true;
        }
        seen.add(params);
        return receipt(params, '5102');
      });
      await reopened.upload(owner, workout);
      expect(seen.single['observation_id'], delayedEvent);
      expect(seen.single['capture_wire'], '2026-01-01T00:00:00.123455Z');
      expect(await reopened.closeAndSeal(owner, workout), hasLength(2));
      expect(await db.localGPSPoints.count(), 3);
      expect((await db.localGPSPoints.get(foreign.id))?.isSynced, isFalse);
    },
  );

  test(
    'foreign and wrong-key receipts leave both local custody entries pending',
    () async {
      final dir = await Directory.systemTemp.createTemp('p6_cd_bad_receipt_');
      final db = await open(dir.path);
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      var attempt = 0;
      final events = <String>[];
      final store = ReviewObservationCustody(db, (_, params) async {
        events.add(params['observation_id'] as String);
        final valid = receipt(params, '9007199254740993');
        return switch (attempt++) {
          0 => {...valid, 'workout_id': foreignWorkout},
          1 => {...valid, 'capture_us': '0'},
          _ => valid,
        };
      });
      final row = point(workout, 123456);
      final event = await capture(store, row);
      for (var retry = 0; retry < 2; retry++) {
        await expectLater(store.upload(owner, workout), throwsStateError);
        expect((await db.localGPSPoints.get(row.id))?.isSynced, isFalse);
        expect(
          (await db.reviewGpsObservations.getByEventId(event))?.remoteRawId,
          isNull,
        );
      }
      await store.upload(owner, workout);
      expect(events, [event, event, event]);
      expect(
        (await db.reviewGpsObservations.getByEventId(event))?.remoteRawId,
        '9007199254740993',
      );
      expect((await db.localGPSPoints.get(row.id))?.isSynced, isTrue);
    },
  );
  test(
    'actual Supabase adapter sends full-precision observation and exact seal',
    () async {
      final dir = await Directory.systemTemp.createTemp('p6_cd_rpc_');
      final db = await open(dir.path);
      final payloads = <Map<String, Object?>>[];
      final client = SupabaseClient(
        'https://example.invalid',
        'synthetic-key',
        httpClient: MockClient((request) async {
          final params = (jsonDecode(request.body) as Map)
              .cast<String, Object?>();
          payloads.add(params);
          expect(request.method, 'POST');
          expect(params.containsKey('owner_id'), isFalse);
          final response = switch (request.url.path) {
            '/rest/v1/rpc/p6_review_upload_observation' => receipt(
              params,
              '5200',
            ),
            '/rest/v1/rpc/p6_review_seal_observations' => true,
            final path => fail('Unexpected RPC $path'),
          };
          return http.Response(
            jsonEncode(response),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(() async {
        await client.dispose();
        await db.close();
        await dir.delete(recursive: true);
      });
      final store = ReviewObservationCustody.supabase(db, client);
      final event = await capture(store, point(workout, 123456));
      await store.upload(owner, workout);
      final sealed = await store.closeAndSeal(owner, workout);
      expect(payloads.first['capture_wire'], '2026-01-01T00:00:00.123456Z');
      expect(payloads.first['receipt_wire'], '2026-01-01T00:00:00.123457Z');
      expect(payloads.first['admission_state'], 'ordinary');
      expect(payloads.last['expected_members'], [
        {'event_id': event, 'raw_id': '5200'},
      ]);
      expect(sealed, payloads.last['expected_members']);
    },
  );
}
