// http is a transitive Supabase dependency; the mock transport never uses a network.
// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/polyline_compression_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isar/isar.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/native_isar_library.dart';

const _userA = 'wp16-user-a';

class _FakeAuth extends Fake implements GoTrueClient {
  String? userId = _userA;

  @override
  User? get currentUser => userId == null
      ? null
      : User(
          id: userId!,
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: '2026-12-01T00:00:00Z',
        );
}

class _FakeSupabaseClient extends SupabaseClient {
  final _FakeAuth fakeAuth = _FakeAuth();

  _FakeSupabaseClient(MockClient transport)
    : super(
        'https://example.invalid',
        'test-anon-key',
        httpClient: transport,
        accessToken: () async => null,
      );

  @override
  GoTrueClient get auth => fakeAuth;
}

class _InMemoryPendingStore extends PendingWorkoutSyncStore {
  _InMemoryPendingStore() : super(DatabaseHelper.instance);

  final List<PendingWorkoutSyncOperation> operations = [];

  @override
  Future<List<PendingWorkoutSyncOperation>> listForUser(String userId) async =>
      operations.where((op) => op.userId == userId).toList();

  @override
  Future<List<PendingWorkoutSyncOperation>> listDue(
    String userId, {
    DateTime? now,
  }) => listForUser(userId);

  @override
  Future<void> complete(String operationKey) async =>
      operations.removeWhere((op) => op.key == operationKey);

  @override
  Future<void> recordFailure(
    PendingWorkoutSyncOperation operation,
    Object error,
  ) async {}
}

class _FaultRawTrackingRemote extends RawTrackingRemoteDataSource {
  _FaultRawTrackingRemote(super.supabase);

  final List<List<RawGpsPointPayload>> uploadedBatches = [];
  int failOnBatchNumber = 0; // 1-based; 0 = never fail
  int callCount = 0;

  @override
  Future<void> saveRawGpsPoints(List<RawGpsPointPayload> points) async {
    callCount++;
    if (failOnBatchNumber > 0 && callCount == failOnBatchNumber) {
      throw StateError('Injected chunk failure on batch #$callCount');
    }
    uploadedBatches.add(List<RawGpsPointPayload>.from(points));
  }
}

class _FaultWorkoutRemote extends WorkoutRemoteDataSource {
  _FaultWorkoutRemote(super.supabase);

  int saveCalls = 0;
  bool shouldFailSave = false;
  final List<String> savedSessionIds = [];

  @override
  Future<void> saveSession(WorkoutSession session) async {
    saveCalls++;
    if (shouldFailSave) {
      throw StateError('Injected remote 500 on saveSession #$saveCalls');
    }
    savedSessionIds.add(session.id);
  }
}

class _FaultProcessingRemote extends WorkoutProcessingRemoteDataSource {
  _FaultProcessingRemote(super.supabase);

  int deterministicEnqueueCalls = 0;
  int routeCorrectionEnqueueCalls = 0;
  bool simulate23505Conflict = false;

  @override
  Future<String?> enqueueDeterministicJob({
    required String workoutId,
    required Map<String, dynamic> payload,
  }) async {
    deterministicEnqueueCalls++;
    if (simulate23505Conflict) {
      // Mirrors existing 23505 unique-active/completed-job suppression behavior.
      return null;
    }
    return 'det-job-$workoutId-$deterministicEnqueueCalls';
  }

  @override
  Future<String?> enqueueRouteCorrectionJob({
    required String workoutId,
    required Map<String, dynamic> payload,
  }) async {
    routeCorrectionEnqueueCalls++;
    return 'rc-job-$workoutId-$routeCorrectionEnqueueCalls';
  }

  @override
  Future<void> insertLog({
    required String workoutId,
    String? jobId,
    required String eventType,
    required String message,
    required Map<String, dynamic> payload,
    String logLevel = 'info',
  }) async {}
}

WorkoutSession _makeSession(
  String id, {
  String owner = _userA,
  double distanceKm = 1.25,
  double caloriesKcal = 85.0,
  int durationSec = 600,
  int movingTimeSec = 580,
  int steps = 1500,
  String filteredRouteJson =
      '[[{"lat":10.781234,"lng":106.701234},{"lat":10.781334,"lng":106.701334}]]',
  String routeMatchMetricsJson = '{}',
}) {
  final start = DateTime.utc(2026, 12, 1, 8, 0, 0);
  final end = start.add(Duration(seconds: durationSec));
  return WorkoutSession(
    id: id,
    userId: owner,
    activityType: 'Walking',
    startedAt: start,
    endedAt: end,
    durationSec: durationSec,
    movingTimeSec: movingTimeSec,
    distanceKm: distanceKm,
    steps: steps,
    avgSpeedKmh: durationSec > 0 ? distanceKm / (durationSec / 3600.0) : 0,
    caloriesKcal: caloriesKcal,
    mode: 'outdoor',
    createdAt: start,
    filteredRouteJson: filteredRouteJson,
    routeMatchMetricsJson: routeMatchMetricsJson,
  );
}

List<Position> _syntheticGpsTrace(int count) {
  final origin = DateTime.utc(2026, 12, 1, 9, 0, 0);
  const startLat = 48.208200;
  const startLng = 16.373800;
  // ~1.4 m/s walking pace north-east
  return List<Position>.generate(count, (i) {
    final t = origin.add(Duration(seconds: i));
    final lat = startLat + i * 0.000010;
    final lng = startLng + i * 0.000008 + math.sin(i * 0.05) * 0.000002;
    return Position(
      latitude: lat,
      longitude: lng,
      timestamp: t,
      accuracy: 5.0,
      altitude: 170.0,
      altitudeAccuracy: 2.0,
      heading: 38.0,
      headingAccuracy: 5.0,
      speed: 1.4,
      speedAccuracy: 0.3,
    );
  });
}

double _percentile(List<double> sortedValues, double p) {
  if (sortedValues.isEmpty) return 0;
  final idx = ((sortedValues.length - 1) * p).clamp(
    0.0,
    (sortedValues.length - 1).toDouble(),
  );
  final lo = idx.floor();
  final hi = idx.ceil();
  if (lo == hi) return sortedValues[lo];
  final frac = idx - lo;
  return sortedValues[lo] + (sortedValues[hi] - sortedValues[lo]) * frac;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ===========================================================================
  // WP-16 G04 Arm 3 — Google Encoded Polyline Precision & Display Isolation
  // ===========================================================================
  group('WP-16 G04 Arm 3 — Google Polyline precision-5/6 & metric isolation', () {
    const codec = PolylineCompressionService();
    const haversine = Distance(roundResult: false);

    test(
      'official Google Polyline precision-5 reference vector matches byte-for-byte',
      () {
        final officialPoints = <LatLng>[
          const LatLng(38.5, -120.2),
          const LatLng(40.7, -120.95),
          const LatLng(43.252, -126.453),
        ];
        const officialEncoded = r'_p~iF~ps|U_ulLnnqC_mqNvxq`@';

        final encoded = codec.encode(
          officialPoints,
          precision: PolylineCompressionService.kDefaultPrecision,
        );
        expect(encoded, officialEncoded);

        final decoded = codec.decode(
          encoded,
          precision: PolylineCompressionService.kDefaultPrecision,
        );
        expect(decoded.length, officialPoints.length);
        for (var i = 0; i < officialPoints.length; i++) {
          expect(
            (decoded[i].latitude - officialPoints[i].latitude).abs(),
            lessThanOrEqualTo(5e-6 + 1e-12),
          );
          expect(
            (decoded[i].longitude - officialPoints[i].longitude).abs(),
            lessThanOrEqualTo(5e-6 + 1e-12),
          );
        }
      },
    );

    test(
      'precision-6 signed half-step ties (±0.0000005), boundary coords, per-axis <=0.5e-6 deg, Haversine <0.079 m',
      () {
        // Explicit signed half-step ties document Dart .round() (half away from zero).
        final tiePoints = <LatLng>[
          const LatLng(0.0000005, -0.0000005),
          const LatLng(10.0000005, -10.0000005),
          const LatLng(-45.1234565, 120.6543215),
          const LatLng(90.0, -180.0),
          const LatLng(-90.0, 180.0),
        ];
        final tieEncoded = codec.encode(
          tiePoints,
          precision: PolylineCompressionService.kHighPrecision,
        );
        final tieDecoded = codec.decode(
          tieEncoded,
          precision: PolylineCompressionService.kHighPrecision,
        );
        expect(tieDecoded.length, tiePoints.length);
        // Half away from zero: +0.0000005 -> +0.000001, -0.0000005 -> -0.000001
        expect(tieDecoded[0].latitude, closeTo(0.000001, 1e-12));
        expect(tieDecoded[0].longitude, closeTo(-0.000001, 1e-12));
        expect(tieDecoded[1].latitude, closeTo(10.000001, 1e-12));
        expect(tieDecoded[1].longitude, closeTo(-10.000001, 1e-12));
        expect(tieDecoded[2].latitude, closeTo(-45.123457, 1e-12));
        expect(tieDecoded[2].longitude, closeTo(120.654322, 1e-12));
        expect(tieDecoded[3].latitude, 90.0);
        expect(tieDecoded[3].longitude, -180.0);
        expect(tieDecoded[4].latitude, -90.0);
        expect(tieDecoded[4].longitude, 180.0);

        // Worst-case diagonal offsets at equator and mid-latitude (Vienna 48.2N)
        final fixturePoints = <LatLng>[
          const LatLng(0.00000049, 0.00000049),
          const LatLng(-0.00000049, -0.00000049),
          const LatLng(0.0000005, 0.0000005),
          const LatLng(48.20820049, 16.37380049),
          const LatLng(48.2082015, 16.3738015),
          const LatLng(10.78123449, 106.70123449),
        ];
        final encoded = codec.encode(
          fixturePoints,
          precision: PolylineCompressionService.kHighPrecision,
        );
        final decoded = codec.decode(
          encoded,
          precision: PolylineCompressionService.kHighPrecision,
        );
        var maxLatErr = 0.0;
        var maxLngErr = 0.0;
        var maxHaversineM = 0.0;
        for (var i = 0; i < fixturePoints.length; i++) {
          final latErr = (decoded[i].latitude - fixturePoints[i].latitude)
              .abs();
          final lngErr = (decoded[i].longitude - fixturePoints[i].longitude)
              .abs();
          final distM = haversine.as(
            LengthUnit.Meter,
            fixturePoints[i],
            decoded[i],
          );
          if (latErr > maxLatErr) maxLatErr = latErr;
          if (lngErr > maxLngErr) maxLngErr = lngErr;
          if (distM > maxHaversineM) maxHaversineM = distM;
        }
        expect(maxLatErr, lessThanOrEqualTo(0.5e-6 + 1e-12));
        expect(maxLngErr, lessThanOrEqualTo(0.5e-6 + 1e-12));
        expect(maxHaversineM, lessThan(0.079));

        // Empty and single-point boundary cases
        expect(
          codec.encode(
            const [],
            precision: PolylineCompressionService.kHighPrecision,
          ),
          '',
        );
        expect(
          codec.decode(
            '',
            precision: PolylineCompressionService.kHighPrecision,
          ),
          isEmpty,
        );
        final single = codec.decode(
          codec.encode(const [
            LatLng(10.123456, 106.654321),
          ], precision: PolylineCompressionService.kHighPrecision),
          precision: PolylineCompressionService.kHighPrecision,
        );
        expect(single.length, 1);
        expect(single.first.latitude, closeTo(10.123456, 1e-12));
        expect(single.first.longitude, closeTo(106.654321, 1e-12));
      },
    );

    test(
      'cacheConfirmedFilteredRoute strictly isolates metrics, archived claim metadata, and per-point metadata',
      () {
        final rawRoute = jsonEncode([
          [
            {'lat': 10.78123456, 'lng': 106.70123456},
            {'lat': 10.78133456, 'lng': 106.70133456},
            {'lat': 10.78143456, 'lng': 106.70143456},
            {'lat': 10.78153456, 'lng': 106.70153456},
          ],
        ]);
        final claimArchiveMetadata = jsonEncode({
          'scientific_result_version': 1,
          'scientific_server_processing_status': 'client_finalized',
          'client_scientific_reconciliation': {
            'selected': true,
            'client_distance_km': 2.345678,
          },
        });
        final session = _makeSession(
          'arm3-isolation-1',
          distanceKm: 2.345678,
          caloriesKcal: 164.0,
          steps: 2900,
          filteredRouteJson: rawRoute,
          routeMatchMetricsJson: claimArchiveMetadata,
        );
        final row = LocalWorkout.fromEntity(session, isSynced: true);
        row.cacheConfirmedFilteredRoute(rawRoute);

        // Compressed in storage with polyline6 prefix
        expect(row.filteredRouteJson.startsWith('polyline6:'), isTrue);
        expect(row.filteredRouteJson.length, lessThan(rawRoute.length));

        // Metrics and metadata are 100% invariant
        final entity = row.toEntity();
        expect(entity.distanceKm, 2.345678);
        expect(entity.caloriesKcal, 164.0);
        expect(entity.steps, 2900);
        expect(entity.routeMatchMetricsJson, claimArchiveMetadata);

        // Segments with extra per-point metadata MUST NOT be compressed
        final reconstructedRoute = jsonEncode([
          [
            {'lat': 10.78123456, 'lng': 106.70123456, 'interpolated': true},
            {'lat': 10.78133456, 'lng': 106.70133456, 'interpolated': true},
          ],
        ]);
        final rowMeta = LocalWorkout.fromEntity(session, isSynced: true);
        rowMeta.cacheConfirmedFilteredRoute(reconstructedRoute);
        expect(rowMeta.filteredRouteJson, reconstructedRoute);
      },
    );
  });

  // ===========================================================================
  // WP-16 G04 Arm 3 (Isar gating) & Arm 4 (S1/S2/S3-S6 & Exploratory Latency)
  // ===========================================================================
  group(
    'WP-16 G04 Arm 3/4 — isolated real Isar fault-injection (S1, S2, S3–S6) & host latency',
    () {
      late Directory tempDir;
      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');

      setUpAll(() async {
        tempDir = await Directory.systemTemp.createTemp('aetron-wp16-g04-');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, (_) async => tempDir.path);
        await initializeBundledIsar();
        await LocalDB.init();
        expect(Isar.getInstance()!.directory, tempDir.path);
      });

      tearDownAll(() async {
        await Isar.getInstance()?.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, null);
        await tempDir.delete(recursive: true);
      });

      Future<void> clearIsar() async {
        final isar = Isar.getInstance()!;
        await isar.writeTxn(() async {
          await isar.localWorkouts.clear();
          await isar.localGPSPoints.clear();
        });
      }

      test(
        'Arm 3 Isar gate: unconfirmed remote rows never compress filteredRouteJson',
        () async {
          await clearIsar();
          final route = jsonEncode([
            for (var i = 0; i < 6; i++)
              {'lat': 10.781 + i * 0.0001, 'lng': 106.701 + i * 0.0001},
          ]);
          final wrappedRoute = '[$route]';

          final unconfirmed = _makeSession(
            'arm3-unconfirmed',
            filteredRouteJson: wrappedRoute,
            routeMatchMetricsJson: jsonEncode({
              'scientific_server_processing_status':
                  'client_finished_pending_processing',
            }),
          );
          final confirmed = _makeSession(
            'arm3-confirmed',
            filteredRouteJson: wrappedRoute,
            routeMatchMetricsJson: jsonEncode({
              'scientific_server_processing_status': 'client_finalized',
              'client_scientific_reconciliation': {'selected': true},
            }),
          );

          await LocalDB.syncRemoteSessions([
            unconfirmed,
            confirmed,
          ], forUserId: _userA);

          final storedUnconfirmed = (await LocalDB.getSessionById(
            'arm3-unconfirmed',
          ))!;
          final storedConfirmed = (await LocalDB.getSessionById(
            'arm3-confirmed',
          ))!;
          expect(
            storedUnconfirmed.filteredRouteJson.startsWith('polyline6:'),
            isFalse,
          );
          expect(storedUnconfirmed.filteredRouteJson, wrappedRoute);
          expect(
            storedConfirmed.filteredRouteJson.startsWith('polyline6:'),
            isTrue,
          );
        },
      );

      test(
        'declared GPS custody deficit blocks job and recovers with late observation',
        () async {
          await clearIsar();
          final client = _FakeSupabaseClient(
            MockClient((_) async => http.Response('[]', 200)),
          );
          addTearDown(client.dispose);
          final raw = _FaultRawTrackingRemote(client);
          final processing = _FaultProcessingRemote(client);
          final remote = _FaultWorkoutRemote(client);
          final store = _InMemoryPendingStore();
          WorkoutRepositoryImpl repository() => WorkoutRepositoryImpl(
            remote,
            raw,
            processing,
            client,
            pendingSyncStore: store,
          );
          final session = _makeSession(
            'custody-deficit',
            routeMatchMetricsJson: jsonEncode({'raw_gps_fix_count': 2}),
          );
          await LocalDB.saveSession(
            LocalWorkout.fromEntity(session, isSynced: false),
          );
          Future<void> addPoint(int offset) => LocalDB.saveRawGpsPoint(
            LocalGPSPoint()
              ..sessionId = session.id
              ..timestamp = DateTime.utc(
                2026,
                1,
                1,
              ).add(Duration(seconds: offset))
              ..latitude = 10
              ..longitude = 106
              ..confidence = 'high',
          );
          await addPoint(1);
          await repository().syncPendingData();
          expect(processing.deterministicEnqueueCalls, 0);
          expect((await LocalDB.getSessionById(session.id))!.isSynced, isFalse);
          await addPoint(2);
          await Future.wait([
            repository().syncPendingData(),
            repository().syncPendingData(),
          ]);
          expect(processing.deterministicEnqueueCalls, 1);
          expect((await LocalDB.getSessionById(session.id))!.isSynced, isTrue);
          expect(raw.uploadedBatches.expand((batch) => batch).length, 2);
        },
      );

      test(
        'Arm 4 S1 baseline: Isar unsynced uploads have no persisted retry backoff (retries immediately every sync)',
        () async {
          await clearIsar();
          final client = _FakeSupabaseClient(
            MockClient((_) async => http.Response('[]', 200)),
          );
          addTearDown(client.dispose);
          final workoutRemote = _FaultWorkoutRemote(client)
            ..shouldFailSave = true;
          final rawRemote = _FaultRawTrackingRemote(client);
          final procRemote = _FaultProcessingRemote(client);
          final repo = WorkoutRepositoryImpl(
            workoutRemote,
            rawRemote,
            procRemote,
            client,
            pendingSyncStore: _InMemoryPendingStore(),
          );

          final s1Session = _makeSession('s1-no-backoff');
          await LocalDB.saveSession(
            LocalWorkout.fromEntity(s1Session, isSynced: false),
          );

          // Three consecutive immediate syncs all re-attempt saveSessionRemote
          // with zero persisted backoff or dead-letter suppression.
          await repo.syncPendingData();
          await repo.syncPendingData();
          await repo.syncPendingData();

          expect(workoutRemote.saveCalls, 3);
          final row = (await LocalDB.getSessionById('s1-no-backoff'))!;
          expect(row.isSynced, isFalse);
          expect(procRemote.deterministicEnqueueCalls, 0);
        },
      );

      test(
        'Arm 4 S2 regression check: exact-ID raw GPS acknowledgement preserves delayed older-timestamp unsynced row',
        () async {
          await clearIsar();
          final t1 = DateTime.utc(2026, 12, 1, 10, 0, 1);
          final t2 = DateTime.utc(2026, 12, 1, 10, 0, 2);
          final t3 = DateTime.utc(2026, 12, 1, 10, 0, 3);

          final p1 = LocalGPSPoint()
            ..sessionId = 's2-exact-id'
            ..timestamp = t1
            ..latitude = 10.0
            ..longitude = 106.0
            ..confidence = 'high'
            ..isSynced = false;
          await LocalDB.saveRawGpsPoint(p1);
          final p3 = LocalGPSPoint()
            ..sessionId = 's2-exact-id'
            ..timestamp = t3
            ..latitude = 10.00003
            ..longitude = 106.0
            ..confidence = 'high'
            ..isSynced = false;
          await LocalDB.saveRawGpsPoint(p3);
          // Delayed older capture timestamp (t2 < t3) inserted while flush of [p1, p3] is in flight.
          final p2Delayed = LocalGPSPoint()
            ..sessionId = 's2-exact-id'
            ..timestamp = t2
            ..latitude = 10.00002
            ..longitude = 106.0
            ..confidence = 'high'
            ..isSynced = false;
          await LocalDB.saveRawGpsPoint(p2Delayed);

          await LocalDB.markGpsPointsAsSyncedByIds(
            sessionId: 's2-exact-id',
            pointIds: [p1.id, p3.id],
          );

          final unsynced = await LocalDB.getUnsyncedGpsPointsForSession(
            's2-exact-id',
          );
          expect(unsynced.map((p) => p.id).toList(), [p2Delayed.id]);
        },
      );

      test(
        'Arm 4 partial chunk upload failure & reconnect retry preserves drain-before-enqueue invariant',
        () async {
          await clearIsar();
          final client = _FakeSupabaseClient(
            MockClient((_) async => http.Response('[]', 200)),
          );
          addTearDown(client.dispose);
          final workoutRemote = _FaultWorkoutRemote(client);
          // Fail on chunk #2 (raw uploads use 250-point chunks, so 300 pts -> 2 chunks).
          final rawRemote = _FaultRawTrackingRemote(client)
            ..failOnBatchNumber = 2;
          final procRemote = _FaultProcessingRemote(client);
          final repo = WorkoutRepositoryImpl(
            workoutRemote,
            rawRemote,
            procRemote,
            client,
            pendingSyncStore: _InMemoryPendingStore(),
          );

          const sessionId = 'arm4-partial-chunk';
          await LocalDB.saveSession(
            LocalWorkout.fromEntity(
              _makeSession(sessionId, durationSec: 300),
              isSynced: false,
            ),
          );
          final origin = DateTime.utc(2026, 12, 1, 11, 0, 0);
          for (var i = 0; i < 300; i++) {
            await LocalDB.saveRawGpsPoint(
              LocalGPSPoint()
                ..sessionId = sessionId
                ..timestamp = origin.add(Duration(seconds: i))
                ..latitude = 10.0 + i * 0.00001
                ..longitude = 106.0
                ..confidence = 'high'
                ..isSynced = false,
            );
          }

          // Pass 1: chunk 1 (250 pts) succeeds and is marked synced; chunk 2 (50 pts) fails.
          await repo.syncPendingData();
          expect(procRemote.deterministicEnqueueCalls, 0);
          expect((await LocalDB.getSessionById(sessionId))!.isSynced, isFalse);
          expect(
            (await LocalDB.getUnsyncedGpsPointsForSession(sessionId)).length,
            50,
          );

          // Pass 2 (reconnect): remaining 50 pts upload cleanly -> job enqueued once -> isSynced flips true.
          await repo.syncPendingData();
          expect(procRemote.deterministicEnqueueCalls, 1);
          expect((await LocalDB.getSessionById(sessionId))!.isSynced, isTrue);
          expect(
            await LocalDB.getUnsyncedGpsPointsForSession(sessionId),
            isEmpty,
          );
          final uploadedTotal = rawRemote.uploadedBatches.fold<int>(
            0,
            (sum, batch) => sum + batch.length,
          );
          expect(uploadedTotal, 300);
        },
      );

      test(
        'Arm 4 S3 baseline: late raw GPS upload after synced workout uploads row without re-enqueuing worker job',
        () async {
          await clearIsar();
          final client = _FakeSupabaseClient(
            MockClient((_) async => http.Response('[]', 200)),
          );
          addTearDown(client.dispose);
          final workoutRemote = _FaultWorkoutRemote(client);
          final rawRemote = _FaultRawTrackingRemote(client);
          final procRemote = _FaultProcessingRemote(client);
          final repo = WorkoutRepositoryImpl(
            workoutRemote,
            rawRemote,
            procRemote,
            client,
            pendingSyncStore: _InMemoryPendingStore(),
          );

          const sessionId = 's3-late-raw-after-synced';
          await LocalDB.saveSession(
            LocalWorkout.fromEntity(_makeSession(sessionId), isSynced: true),
          );
          await LocalDB.saveRawGpsPoint(
            LocalGPSPoint()
              ..sessionId = sessionId
              ..timestamp = DateTime.utc(2026, 12, 1, 12, 0, 5)
              ..latitude = 10.0001
              ..longitude = 106.0001
              ..confidence = 'high'
              ..isSynced = false,
          );

          await repo.syncPendingData();

          // Late raw row is uploaded & acknowledged, but NO new worker job is enqueued.
          expect(rawRemote.uploadedBatches.length, 1);
          expect(rawRemote.uploadedBatches.first.length, 1);
          expect(
            await LocalDB.getUnsyncedGpsPointsForSession(sessionId),
            isEmpty,
          );
          expect(procRemote.deterministicEnqueueCalls, 0);
        },
      );

      test(
        'Arm 4 S4/S5 baseline: 23505 job conflict handled idempotently and snapshot guard blocks checkpoint/mismatched ack',
        () async {
          await clearIsar();
          final client = _FakeSupabaseClient(
            MockClient((_) async => http.Response('[]', 200)),
          );
          addTearDown(client.dispose);
          final workoutRemote = _FaultWorkoutRemote(client);
          final rawRemote = _FaultRawTrackingRemote(client);
          final procRemote = _FaultProcessingRemote(client)
            ..simulate23505Conflict = true;
          final repo = WorkoutRepositoryImpl(
            workoutRemote,
            rawRemote,
            procRemote,
            client,
            pendingSyncStore: _InMemoryPendingStore(),
          );

          const sessionId = 's4-s5-idempotent';
          final finalized = _makeSession(sessionId, distanceKm: 3.5);
          await LocalDB.saveSession(
            LocalWorkout.fromEntity(finalized, isSynced: false),
          );

          // S5: Checkpoint cannot overwrite finalized row; mismatched isSynced=true ack rejected.
          final checkpointAttempt = LocalWorkout.fromEntity(
            finalized.copyWith(
              distanceKm: 1.0,
              routeMatchMetricsJson: jsonEncode({'recording_checkpoint': true}),
            ),
            isSynced: false,
          );
          await expectLater(
            LocalDB.saveSession(checkpointAttempt),
            throwsStateError,
          );
          expect((await LocalDB.getSessionById(sessionId))!.distanceKm, 3.5);

          final mismatchedAck = LocalWorkout.fromEntity(
            finalized.copyWith(distanceKm: 9.9),
            isSynced: true,
          );
          await expectLater(
            LocalDB.saveSession(mismatchedAck),
            throwsStateError,
          );
          expect((await LocalDB.getSessionById(sessionId))!.isSynced, isFalse);
          expect((await LocalDB.getSessionById(sessionId))!.distanceKm, 3.5);

          // S4/S5: Even when server returns null/23505 for existing job, sync completes idempotently.
          await repo.syncPendingData();
          expect((await LocalDB.getSessionById(sessionId))!.isSynced, isTrue);
          expect(procRemote.deterministicEnqueueCalls, 1);

          // Re-running syncPendingData is a pure no-op (zero duplicate uploads or enqueues).
          await repo.syncPendingData();
          expect(workoutRemote.saveCalls, 1);
          expect(procRemote.deterministicEnqueueCalls, 1);
        },
      );

      test(
        'Arm 4 S6 baseline: authoritativeSnapshot=false retains remote-deleted local row; true evicts it',
        () async {
          await clearIsar();
          final deletedRemotely = _makeSession('s6-deleted-on-device-b');
          await LocalDB.saveSession(
            LocalWorkout.fromEntity(deletedRemotely, isSynced: true),
          );

          // Production replaceLocalCache behavior: authoritativeSnapshot=false
          await LocalDB.syncRemoteSessions(const [], forUserId: _userA);
          expect(
            await LocalDB.getSessionById('s6-deleted-on-device-b'),
            isNotNull,
          );

          // Explicit authoritativeSnapshot=true DOES evict synced row missing from snapshot
          await LocalDB.syncRemoteSessions(
            const [],
            forUserId: _userA,
            authoritativeSnapshot: true,
          );
          expect(
            await LocalDB.getSessionById('s6-deleted-on-device-b'),
            isNull,
          );
        },
      );

      test(
        'Arm 4 B07 exploratory host-only latency benchmark (2 warmup + 15 reps on 100/1000/3000-pt traces)',
        () async {
          await clearIsar();
          const finalizer = WorkoutSessionFinalizer();
          final engine = WorkoutTrackingEngine();
          const warmupReps = 2;
          const measuredReps = 15;
          const traceSizes = [100, 1000, 3000];
          final results = <String, dynamic>{};

          for (final count in traceSizes) {
            final positions = _syntheticGpsTrace(count);
            final route = [
              positions.map((p) => LatLng(p.latitude, p.longitude)).toList(),
            ];
            final startedAt = positions.first.timestamp;
            final finishedAt = positions.last.timestamp;
            final state = WorkoutSessionState(
              sessionId: 'bench-$count',
              activityType: 'Walking',
              trackingMode: 'outdoor',
              status: RecordingState.stopping,
              startedAt: startedAt,
              durationSeconds: count - 1,
              movingTimeSeconds: count - 1,
              distanceMeters: (count - 1) * 1.4,
              gpsDistanceMeters: (count - 1) * 1.4,
              stepCount: ((count - 1) * 1.8).round(),
              caloriesBurned: ((count - 1) * 0.08).round(),
              routeSegments: route,
              smoothedRouteSegments: route,
            );

            final finalizeTimesMs = <double>[];
            final saveTimesMs = <double>[];
            final compressTimesMs = <double>[];

            for (var rep = 0; rep < warmupReps + measuredReps; rep++) {
              final swFinalize = Stopwatch()..start();
              final finalized = finalizer.finalize(
                state: state.copyWith(sessionId: 'bench-$count-$rep'),
                userId: _userA,
                finishedAt: finishedAt,
                caloriesBurned: state.caloriesBurned,
                fallbackStrideLengthMeters: 0.75,
                trackingEngine: engine,
                rawGpsPositions: positions,
                filteredRouteSegments: route,
                enableTrajectoryReconstruction: false,
              );
              swFinalize.stop();

              final localRow = LocalWorkout.fromEntity(
                finalized.session,
                isSynced: false,
              );
              final swSave = Stopwatch()..start();
              await LocalDB.saveSession(localRow);
              swSave.stop();

              final routeJson = finalized.session.filteredRouteJson;
              final cacheRow = LocalWorkout.fromEntity(
                finalized.session,
                isSynced: true,
              );
              final swCompress = Stopwatch()..start();
              cacheRow.cacheConfirmedFilteredRoute(routeJson);
              swCompress.stop();

              expect(
                cacheRow.filteredRouteJson.startsWith('polyline6:'),
                isTrue,
              );

              if (rep >= warmupReps) {
                finalizeTimesMs.add(swFinalize.elapsedMicroseconds / 1000.0);
                saveTimesMs.add(swSave.elapsedMicroseconds / 1000.0);
                compressTimesMs.add(swCompress.elapsedMicroseconds / 1000.0);
              }
            }

            Map<String, double> stats(List<double> samples) {
              final sorted = List<double>.from(samples)..sort();
              return {
                'p50_ms': double.parse(
                  _percentile(sorted, 0.50).toStringAsFixed(3),
                ),
                'p95_ms': double.parse(
                  _percentile(sorted, 0.95).toStringAsFixed(3),
                ),
                'max_ms': double.parse(sorted.last.toStringAsFixed(3)),
              };
            }

            final fStats = stats(finalizeTimesMs);
            final sStats = stats(saveTimesMs);
            final cStats = stats(compressTimesMs);
            expect(fStats['max_ms']!, greaterThanOrEqualTo(0));
            expect(sStats['max_ms']!, greaterThanOrEqualTo(0));
            expect(cStats['max_ms']!, greaterThanOrEqualTo(0));

            results['$count'] = {
              'finalize': fStats,
              'local_db_save_session': sStats,
              'cache_confirmed_filtered_route': cStats,
            };
          }

          stdout.writeln(
            'WP16_G04_HOST_LATENCY_DIAGNOSTIC: ${jsonEncode({'environment': Platform.operatingSystem, 'warmup_reps': warmupReps, 'measured_reps': measuredReps, 'note': 'Exploratory host diagnostic; no iPhone budget measurement', 'traces': results})}',
          );
        },
      );
    },
    skip: !supportsBundledIsar,
  );
}
