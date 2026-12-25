// Synthetic-only custody reproduction harness using real public APIs.
// http is a transitive Supabase dependency; fake transports never hit the network.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/local/user_profile_local_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/models/user_profile_model.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isar/isar.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String kOwnerA = 'synthetic-owner-A';
const String kOwnerB = 'synthetic-owner-B';
const String kGuestOwner = 'local_user';
const String kSessionA = 'synthetic-session-A';
const String kSessionA2 = 'synthetic-session-A2';
const String kSessionB = 'synthetic-session-B';
const String kSessionUnknown = 'synthetic-session-U';
const MethodChannel kPathProviderChannel = MethodChannel(
  'plugins.flutter.io/path_provider',
);

final DateTime kBaseUtc = DateTime.utc(2026, 1, 1, 0, 0, 0);

Future<Directory> createCustodyTempDir(String prefix) =>
    Directory.systemTemp.createTemp(prefix);

Future<void> openIsolatedLocalDb(Directory root) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(kPathProviderChannel, (_) async => root.path);
  final cache =
      Platform.environment['PUB_CACHE'] ??
      '${Platform.environment['HOME']}/.pub-cache';
  final library =
      '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
  await Isar.initializeIsarCore(
    libraries: {Abi.macosArm64: library, Abi.macosX64: library},
  );
  await LocalDB.init();
}

Future<void> closeAndCleanTemp(Directory root) async {
  await Isar.getInstance()?.close();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(kPathProviderChannel, null);
  if (await root.exists()) {
    await root.delete(recursive: true);
  }
}

Directory markerDir(Directory root) =>
    Directory('${root.path}/raw-session-owners');

File markerFile(Directory root, String sessionId, {String? fileName}) => File(
  '${markerDir(root).path}/${fileName ?? '${Uri.encodeComponent(sessionId)}.json'}',
);

Future<File> writeLegacyOwnerMarker(
  Directory root,
  String sessionId,
  String ownerId, {
  String? fileName,
}) async {
  await markerDir(root).create(recursive: true);
  final file = markerFile(root, sessionId, fileName: fileName);
  await file.writeAsString(
    jsonEncode({'sessionId': sessionId, 'userId': ownerId}),
  );
  return file;
}

Position syntheticPosition(
  DateTime timestamp, {
  double latitude = 10.0,
  double longitude = 106.0,
}) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: timestamp,
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

LocalGPSPoint syntheticGpsPoint(
  String sessionId,
  DateTime timestamp, {
  double latitude = 10.0,
  double longitude = 106.0,
}) => LocalGPSPoint()
  ..sessionId = sessionId
  ..timestamp = timestamp
  ..latitude = latitude
  ..longitude = longitude
  ..confidence = 'high';

LocalStepInterval syntheticStepInterval(
  String sessionId,
  DateTime start, {
  Duration length = const Duration(seconds: 2),
  int steps = 2,
}) => LocalStepInterval()
  ..sessionId = sessionId
  ..intervalStart = start
  ..intervalEnd = start.add(length)
  ..stepsCount = steps;

WorkoutSession syntheticWorkout(
  String id,
  String ownerId, {
  DateTime? startedAt,
  int durationSec = 60,
  double distanceKm = 0.1,
  int steps = 100,
  String mode = 'outdoor',
  String activityType = 'running',
  String routeMatchMetricsJson = '',
}) {
  final start = (startedAt ?? kBaseUtc).toUtc();
  return WorkoutSession(
    id: id,
    userId: ownerId,
    activityType: activityType,
    startedAt: start,
    endedAt: start.add(Duration(seconds: durationSec)),
    createdAt: start,
    durationSec: durationSec,
    movingTimeSec: durationSec,
    distanceKm: distanceKm,
    steps: steps,
    avgSpeedKmh: durationSec == 0 ? 0 : (distanceKm / (durationSec / 3600.0)),
    caloriesKcal: 0,
    mode: mode,
    routeMatchMetricsJson: routeMatchMetricsJson,
  );
}

UserProfileModel syntheticProfileModel(
  String ownerId, {
  double weightKg = 70.0,
}) => UserProfileModel(
  id: ownerId,
  userId: ownerId,
  weightKg: weightKg,
  heightCm: 175,
  gender: 'male',
  createdAt: kBaseUtc,
  updatedAt: kBaseUtc,
);

Session syntheticSession(String ownerId, {String? accessToken}) => Session(
  accessToken: accessToken ?? 'token-$ownerId',
  tokenType: 'bearer',
  user: User(
    id: ownerId,
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: kBaseUtc.toIso8601String(),
  ),
);

http.Response jsonResponse(
  http.Request request,
  Object? value, [
  int status = 200,
]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json'},
  request: request,
);

http.Response workoutRowsResponse(
  http.Request request,
  List<WorkoutSession> sessions,
) => jsonResponse(
  request,
  sessions.map((s) => WorkoutSessionModel.fromEntity(s).toJson()).toList(),
);

class FakeAuth extends Fake implements GoTrueClient {
  FakeAuth({this.userId = kOwnerA});

  String? userId;
  int signOuts = 0;

  @override
  Future<void> signOut({SignOutScope scope = SignOutScope.global}) async {
    signOuts++;
    userId = null;
  }

  @override
  User? get currentUser => userId == null
      ? null
      : User(
          id: userId!,
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: kBaseUtc.toIso8601String(),
        );

  @override
  Session? get currentSession =>
      currentUser == null ? null : syntheticSession(userId!);
}

class FakeSupabaseClient extends SupabaseClient {
  FakeSupabaseClient(
    MockClient transport, {
    String? initialUserId = kOwnerA,
    Future<String?> Function()? accessToken,
  }) : fakeAuth = FakeAuth(userId: initialUserId),
       super(
         'https://example.invalid',
         'synthetic-anon-key',
         httpClient: transport,
         accessToken: accessToken ?? () async => null,
       );

  final FakeAuth fakeAuth;

  @override
  GoTrueClient get auth => fakeAuth;
}

class FakeProfileDatabase extends Fake implements Database {
  final Map<String, Map<String, Object?>> rows = {};
  bool failDelete = false;
  bool failInsert = false;
  bool failUpdate = false;
  Completer<void>? deleteGate;
  Completer<void>? insertGate;
  Completer<void>? queryGate;
  int deleteCalls = 0;
  int insertCalls = 0;

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    insertCalls++;
    await insertGate?.future;
    if (failInsert) throw StateError('synthetic sqlite insert failed');
    rows[values['user_id']! as String] = Map<String, Object?>.of(values);
    return 1;
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (failUpdate) throw StateError('synthetic sqlite update failed');
    final owner = whereArgs!.first! as String;
    final existing = rows[owner];
    if (existing == null) return 0;
    rows[owner] = {...existing, ...values};
    return 1;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    deleteCalls++;
    await deleteGate?.future;
    if (failDelete) throw StateError('synthetic sqlite delete failed');
    final owner = whereArgs!.first! as String;
    return rows.remove(owner) == null ? 0 : 1;
  }

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    await queryGate?.future;
    final owner = whereArgs!.first! as String;
    final row = rows[owner];
    return row == null ? const [] : [Map<String, Object?>.of(row)];
  }
}

class _FakeDatabaseHelper extends Fake implements DatabaseHelper {
  _FakeDatabaseHelper(this.db);
  final Database db;
  @override
  Future<Database> get database async => db;
}

/// Real [UserProfileLocalDataSource] backed by an isolated in-memory table so
/// durable query/cache fallback behavior is exercised without real SQLite files.
class TestProfileLocalBundle {
  TestProfileLocalBundle() : db = FakeProfileDatabase() {
    dataSource = UserProfileLocalDataSource(_FakeDatabaseHelper(db));
  }

  final FakeProfileDatabase db;
  late final UserProfileLocalDataSource dataSource;
}

class FakeRawRemote extends Fake implements RawTrackingRemoteDataSource {}

class FakeWorkoutRemote extends Fake implements WorkoutRemoteDataSource {}

class FakeProcessingRemote extends Fake
    implements WorkoutProcessingRemoteDataSource {}

WorkoutRecordingCoordinator makeCoordinator({
  required String? Function() currentUserId,
  Future<void> Function(LocalGPSPoint)? persistGps,
  Future<void> Function(LocalStepInterval)? persistStep,
}) => WorkoutRecordingCoordinator(
  rawTracking: FakeRawRemote(),
  workoutRemote: FakeWorkoutRemote(),
  processingRemote: FakeProcessingRemote(),
  currentUserId: currentUserId,
  persistGps: persistGps,
  persistStep: persistStep,
);

class InMemoryPendingSyncStore extends PendingWorkoutSyncStore {
  InMemoryPendingSyncStore() : super(DatabaseHelper.instance);

  final List<PendingWorkoutSyncOperation> operations = [];
  final List<String> failedKeys = [];
  final List<String> completedKeys = [];
  int enqueueDeleteSessionCalls = 0;
  int enqueueDeleteAllCalls = 0;

  @override
  Future<List<PendingWorkoutSyncOperation>> listForUser(String userId) async =>
      operations.where((op) => op.userId == userId).toList();

  @override
  Future<List<PendingWorkoutSyncOperation>> listDue(
    String userId, {
    DateTime? now,
  }) => listForUser(userId);

  @override
  Future<void> enqueueDeleteSession({
    required String userId,
    required String sessionId,
  }) async {
    enqueueDeleteSessionCalls++;
    final op = PendingWorkoutSyncOperation.deleteSession(
      userId: userId,
      sessionId: sessionId,
    );
    if (!operations.any((existing) => existing.key == op.key)) {
      operations.add(op);
    }
  }

  @override
  Future<void> enqueueDeleteAll(String userId) async {
    enqueueDeleteAllCalls++;
    operations.removeWhere((op) => op.userId == userId);
    operations.add(PendingWorkoutSyncOperation.deleteAll(userId: userId));
  }

  @override
  Future<void> complete(String operationKey) async {
    completedKeys.add(operationKey);
    operations.removeWhere((op) => op.key == operationKey);
  }

  @override
  Future<void> recordFailure(
    PendingWorkoutSyncOperation operation,
    Object error,
  ) async {
    failedKeys.add(operation.key);
    final idx = operations.indexWhere((op) => op.key == operation.key);
    if (idx != -1) {
      final current = operations[idx];
      operations[idx] = PendingWorkoutSyncOperation(
        key: current.key,
        userId: current.userId,
        sessionId: current.sessionId,
        type: current.type,
        createdAt: current.createdAt,
        attemptCount: current.attemptCount + 1,
        nextAttemptAt: current.nextAttemptAt,
      );
    }
  }
}


