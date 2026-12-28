// Synthetic accounts and mock HTTP; native Isar uses an isolated temporary DB.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common/src/factory.dart';
import 'package:isar/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/core/services/notification_state_store.dart';
import 'package:fitness_exercise_application/core/services/session_revocation_guard.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/local/user_profile_local_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/models/user_profile_model.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_setup_screen.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/data/local/pending_workout_sync_store.dart';
import 'package:fitness_exercise_application/features/workout/data/repositories/workout_repository_impl.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/account_delete_dialog.dart';
import 'helpers/native_isar_library.dart';

UserProfileModel profile([double weight = 70]) => UserProfileModel(
  id: 'profile-a',
  userId: 'A',
  weightKg: weight,
  heightCm: 175,
  legacyAge: 30,
  gender: 'male',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

class _EmptyRefreshWorkouts extends WorkoutList {
  @override
  Future<List<WorkoutSession>> build() async => [];
}

class _Auth extends Fake implements GoTrueClient {
  String? owner = 'A';
  int signOuts = 0;
  int verifications = 0;
  bool emptyVerification = false;
  String token = 'synthetic';
  Object? verificationError;
  Completer<UserResponse>? verificationGate;
  @override
  Future<UserResponse> getUser([String? jwt]) async {
    verifications++;
    if (verificationGate != null) return verificationGate!.future;
    if (verificationError != null) throw verificationError!;
    return emptyVerification
        ? UserResponse.fromJson({})
        : UserResponse.fromJson(currentUser?.toJson() ?? {});
  }

  final events = StreamController<AuthState>.broadcast();
  @override
  Stream<AuthState> get onAuthStateChange => events.stream;
  @override
  User? get currentUser => owner == null
      ? null
      : User(
          id: owner!,
          appMetadata: {},
          userMetadata: {},
          aud: 'authenticated',
          createdAt: '2026-01-01T00:00:00Z',
        );
  @override
  Session? get currentSession => currentUser == null
      ? null
      : Session(accessToken: token, tokenType: 'bearer', user: currentUser!);
  @override
  Future<void> signOut({SignOutScope scope = SignOutScope.local}) async {
    signOuts++;
    owner = null;
    events.add(AuthState(AuthChangeEvent.signedOut, null));
  }
}

class _Client extends SupabaseClient {
  final fakeAuth = _Auth();
  _Client({http.Client? transport})
    : super(
        'https://example.invalid',
        'synthetic',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        accessToken: () async => null,
        httpClient:
            transport ??
            MockClient(
              (request) async => http.Response(
                'null',
                200,
                request: request,
                headers: {'content-type': 'application/json'},
              ),
            ),
      );
  @override
  GoTrueClient get auth => fakeAuth;
}

class _Local extends UserProfileLocalDataSource {
  UserProfileModel? value = profile();
  bool failDelete = false;
  _Local() : super(DatabaseHelper.instance);
  @override
  Future<bool> hasProfile(String id) async => value != null;
  @override
  Future<UserProfileModel?> getProfile(String id) async => value;
  @override
  Future<void> cacheProfile(UserProfileModel p) async {
    value = p;
  }

  @override
  Future<void> insertProfile(UserProfileModel p) async => value = p;
  @override
  Future<void> updateProfile(UserProfileModel p) async => value = p;
  @override
  Future<Future<void> Function()> captureProfileRollback(String id) async {
    final previous = value;
    return () async {
      value = previous;
    };
  }

  @override
  Future<void> deleteProfile(String id) async {
    if (failDelete) throw StateError('disk');
    value = null;
  }
}

class _Remote extends UserProfileRemoteDataSource {
  Object? fetchError;
  Object? saveError;
  @override
  Future<void> updateProfile(UserProfileModel profile) async {
    if (saveError != null) throw saveError!;
  }

  @override
  Future<void> createProfile(UserProfileModel profile) =>
      updateProfile(profile);
  Completer<UserProfileModel?>? readGate;
  int reads = 0;
  Completer<void>? deletionGate;
  int deletions = 0;
  final _Client client;
  _Remote(this.client) : super(client);
  @override
  Future<UserProfileModel?> getProfile(String id) async {
    reads++;
    if (fetchError != null) throw fetchError!;
    return readGate == null ? null : await readGate!.future;
  }

  @override
  Future<void> deleteAllUserData(String id) async {
    deletions++;
    await deletionGate?.future;
  }

  @override
  Future<void> signOutIfCurrentUser(String id) async {
    if (client.fakeAuth.owner == id) await client.fakeAuth.signOut();
  }
}

class _Db extends Fake implements Database {
  final rows = <String, List<Map<String, Object?>>>{};
  bool failDelete = false;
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
  }) async => [
    for (final row in rows[table] ?? [])
      if (whereArgs == null || row['user_id'] == whereArgs.first)
        Map<String, Object?>.from(row),
  ];
  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table == 'user_profile' &&
        conflictAlgorithm == ConflictAlgorithm.replace) {
      rows[table]?.removeWhere((row) => row['user_id'] == values['user_id']);
    }
    (rows[table] ??= []).add(Map.of(values));
    return 1;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    if (failDelete) throw StateError('database disk I/O failure');
    final r = rows[table] ?? [];
    final before = r.length;
    r.removeWhere(
      (row) =>
          whereArgs == null ||
          row['user_id'] == whereArgs.first ||
          row['operation_key'] == whereArgs.first,
    );
    return before - r.length;
  }

  @override
  Future<void> close() async {}
}

class _Factory extends Fake implements SqfliteDatabaseFactory {
  final _Db db;
  _Factory(this.db);
  @override
  Future<String> getDatabasesPath() async => '/synthetic';
  @override
  Future<Database> openDatabase(
    String path, {
    OpenDatabaseOptions? options,
  }) async => db;
}

WorkoutSession workout([String owner = 'A']) => WorkoutSession(
  id: 'pending-$owner',
  userId: owner,
  activityType: 'walking',
  startedAt: DateTime.utc(2026),
  endedAt: DateTime.utc(2026, 1, 1, 0, 1),
  durationSec: 60,
  movingTimeSec: 60,
  distanceKm: .1,
  steps: 100,
  avgSpeedKmh: 6,
  caloriesKcal: 5,
  mode: 'outdoor',
  createdAt: DateTime.utc(2026),
);

class _WorkoutRemote extends WorkoutRemoteDataSource {
  _WorkoutRemote(super.client);
  Object? error;
  @override
  Future<List<WorkoutSession>> getSessionsByUser(String id) async {
    if (error != null) throw error!;
    return [];
  }

  @override
  Future<void> saveSession(WorkoutSession session) async {
    if (error != null) throw error!;
  }
}

class _ObservedProfileRemote extends UserProfileRemoteDataSource {
  _ObservedProfileRemote(super.client);
  Object? handledError;
  final settled = Completer<void>();
  @override
  Future<void> handleSessionError(
    Object error,
    String userId, {
    Future<void> Function(String)? onDeleted,
  }) async {
    handledError = error;
    try {
      await super.handleSessionError(error, userId, onDeleted: onDeleted);
    } finally {
      settled.complete();
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late _Db db;
  var serverUserDeleted = false;
  String? serverProfileWriteCode = '23503';
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUpAll(() async {
    databaseFactory = _Factory(_Db());
    directory = await Directory.systemTemp.createTemp('aetron-q1-isar-');
    messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
    await initializeBundledIsar();
    await LocalDB.init();
    expect(Isar.getInstance()!.directory, directory.path);
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.invalid',
      publishableKey: 'synthetic',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        autoRefreshToken: false,
      ),
      httpClient: MockClient((request) async {
        final deleted = request.url.path.endsWith('/user') && serverUserDeleted;
        final profileWrite =
            request.url.path.contains('/rest/') &&
            (request.method == 'PATCH' || request.method == 'POST');
        return http.Response(
          jsonEncode(
            deleted
                ? {'code': 'user_not_found', 'msg': 'User not found'}
                : profileWrite
                ? serverProfileWriteCode == null
                      ? null
                      : {
                          'code': serverProfileWriteCode,
                          'message': 'user_profiles auth.users foreign key',
                          'details': null,
                          'hint': null,
                        }
                : _Auth().currentUser!.toJson(),
          ),
          deleted
              ? 403
              : profileWrite && serverProfileWriteCode != null
              ? (serverProfileWriteCode == '23503' ? 409 : 406)
              : 200,
          headers: {
            'content-type': 'application/json',
            'x-supabase-api-version': '2024-01-01',
          },
          request: request,
        );
      }),
    );
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DatabaseHelper.instance.close();
    db = _Db();
    databaseFactory = _Factory(db);
    _Local().beginVerifiedLifecycle('A');
    _Local().beginVerifiedLifecycle('B');
    expect(await LocalDB.clearAllForUser('A'), isTrue);
    expect(await LocalDB.clearAllForUser('B'), isTrue);
    expect(await LocalDB.clearAllForUser('local_user'), isTrue);
  });
  tearDownAll(() async {
    await DatabaseHelper.instance.close();
    await Isar.getInstance()?.close();
    messenger.setMockMethodCallHandler(channel, null);
    await directory.delete(recursive: true);
    await Supabase.instance.dispose();
  });
  Future<void> settle({bool Function()? until}) async {
    if (until == null) {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      return;
    }
    final deadline = DateTime.now().add(const Duration(seconds: 2));
    while (!until() && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  for (final error in <Object>[
    const SocketException('offline'),
    TimeoutException('offline'),
    http.ClientException('offline'),
    AuthRetryableFetchException(message: 'offline', statusCode: '401'),
  ]) {
    test(
      'Q6 transport error ${error.runtimeType} never verifies or revokes',
      () async {
        final c = _Client();
        addTearDown(c.dispose);
        c.fakeAuth.verificationError = const AuthApiException(
          'User not found',
          code: 'user_not_found',
          statusCode: '403',
        );
        var purges = 0;
        await SessionRevocationGuard(
          c.auth,
          onDeleted: (_) async {
            purges++;
          },
        ).rethrowIfRevoked(error, 'A');
        expect(c.fakeAuth.verifications, 0);
        expect(c.fakeAuth.signOuts, 0);
        expect(purges, 0);
      },
    );
  }
  for (final replacement in ['B', 'same owner new token']) {
    test(
      'Q6 delayed empty-profile verification preserves $replacement',
      () async {
        final c = _Client();
        addTearDown(c.dispose);
        c.fakeAuth.verificationGate = Completer<UserResponse>();
        var purges = 0;
        final verification = SessionRevocationGuard(
          c.auth,
          onDeleted: (_) async {
            purges++;
          },
        ).verifyActiveSession('A');
        if (replacement == 'B') {
          c.fakeAuth.owner = 'B';
        } else {
          c.fakeAuth.token = 'new-token';
        }
        c.fakeAuth.verificationGate!.completeError(
          const AuthApiException(
            'User from sub claim in JWT does not exist',
            statusCode: '403',
          ),
        );
        await verification;
        expect(purges, 0);
        expect(c.fakeAuth.signOuts, 0);
      },
    );
  }
  test('Q6 live auth null result is never proof of deletion', () async {
    final c = _Client();
    addTearDown(c.dispose);
    c.fakeAuth.emptyVerification = true;
    var purges = 0;
    final guard = SessionRevocationGuard(
      c.auth,
      onDeleted: (_) async {
        purges++;
      },
    );
    await guard.verifyActiveSession('A');
    await guard.rethrowIfRevoked(
      const PostgrestException(message: 'No row', code: 'PGRST116'),
      'A',
    );
    expect(c.fakeAuth.verifications, 2);
    expect(c.fakeAuth.signOuts, 0);
    expect(purges, 0);
  });
  test(
    'Q6 terminal auth failure signs out without purging when deletion is unproven',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      c.fakeAuth.verificationError = const AuthApiException(
        'Expired JWT',
        statusCode: '401',
      );
      var purges = 0;
      await expectLater(
        SessionRevocationGuard(
          c.auth,
          onDeleted: (_) async {
            purges++;
          },
        ).verifyActiveSession('A'),
        throwsA(
          isA<SessionRevokedException>().having(
            (e) => e.userDeleted,
            'deleted',
            false,
          ),
        ),
      );
      expect(c.fakeAuth.signOuts, 1);
      expect(purges, 0);
    },
  );

  group('Q6 HTTP 200 empty profile', () {
    for (final code in <String?>['user_not_found', null]) {
      test(
        'deleted account code=$code purges all owner stores and revokes',
        () async {
          final c = _Client();
          addTearDown(c.dispose);
          c.fakeAuth.verificationError = AuthApiException(
            'User from sub claim in JWT does not exist',
            statusCode: '403',
            code: code,
          );
          final local = UserProfileLocalDataSource(
            DatabaseHelper.instance,
            database: db,
          );
          await local.insertProfile(profile());
          await LocalDB.saveSession(
            LocalWorkout.fromEntity(workout(), isSynced: false),
          );
          await LocalDB.saveSession(
            LocalWorkout.fromEntity(workout('B'), isSynced: false),
          );
          final pending = PendingWorkoutSyncStore(DatabaseHelper.instance);
          await pending.enqueueDeleteSession(
            userId: 'A',
            sessionId: 'delete-a',
          );
          await pending.enqueueDeleteSession(
            userId: 'B',
            sessionId: 'delete-b',
          );
          final notifications = NotificationStateStore();
          await notifications.markWorkoutReminderSentToday(userId: 'A');
          await notifications.markWorkoutReminderSentToday(userId: 'B');
          final repo = UserProfileRepositoryImpl(
            local,
            UserProfileRemoteDataSource(c),
          );
          await expectLater(
            repo.fetchRemote('A'),
            throwsA(
              isA<SessionRevokedException>()
                  .having((e) => e.userId, 'owner', 'A')
                  .having((e) => e.userDeleted, 'deleted', true),
            ),
          );
          expect(c.fakeAuth.verifications, 1);
          expect(c.fakeAuth.signOuts, 1);
          expect(await repo.getLocal('A'), isNull);
          expect(await local.getProfile('A'), isNull);
          expect(await LocalDB.getSessionsByUser('A'), isEmpty);
          expect(await LocalDB.getSessionsByUser('B'), hasLength(1));
          expect(await pending.listForUser('A'), isEmpty);
          expect(await pending.listForUser('B'), hasLength(1));
          expect(
            notifications.isWorkoutReminderSentToday(userId: 'A'),
            isFalse,
          );
          expect(notifications.isWorkoutReminderSentToday(userId: 'B'), isTrue);
        },
      );
    }
    test('living new user remains signed in without a profile', () async {
      final c = _Client();
      addTearDown(c.dispose);
      final local = _Local()..value = null;
      final repo = UserProfileRepositoryImpl(
        local,
        UserProfileRemoteDataSource(c),
      );
      expect(await repo.fetchRemote('A'), isNull);
      expect(c.fakeAuth.verifications, 1);
      expect(c.fakeAuth.owner, 'A');
      expect(c.fakeAuth.signOuts, 0);
    });
    for (final error in <Object>[
      const SocketException('offline'),
      TimeoutException('offline'),
      http.ClientException('offline'),
      AuthRetryableFetchException(message: 'offline'),
      UnimplementedError('minimal auth fake'),
    ]) {
      test(
        'verification $error preserves cached profile and session',
        () async {
          final c = _Client();
          addTearDown(c.dispose);
          c.fakeAuth.verificationError = error;
          final local = _Local();
          final repo = UserProfileRepositoryImpl(
            local,
            UserProfileRemoteDataSource(c),
          );
          expect(await repo.fetchRemote('A'), isNull);
          expect(c.fakeAuth.verifications, 1);
          expect(c.fakeAuth.signOuts, 0);
          expect(local.value?.weightKg, 70);
        },
      );
    }
    for (final lifecycle in ['hasProfile', 'getProfile']) {
      test(
        'cached $lifecycle revokes deleted owner in background on relaunch',
        () async {
          final c = _Client();
          addTearDown(c.dispose);
          c.fakeAuth.verificationError = const AuthApiException(
            'User from sub claim in JWT does not exist',
            statusCode: '403',
          );
          final local = _Local();
          final repo = UserProfileRepositoryImpl(
            local,
            UserProfileRemoteDataSource(c),
          );
          if (lifecycle == 'hasProfile') {
            expect(await repo.hasProfile('A'), isTrue);
          } else {
            expect((await repo.getProfile('A'))?.weightKg, 70);
          }
          await settle();
          expect(c.fakeAuth.signOuts, 1);
          expect(local.value, isNull);
        },
      );
    }
  });

  for (final code in ['PGRST116', '406']) {
    test('Q6 profile update $code verifies deleted owner and purges', () async {
      final c = _Client();
      addTearDown(c.dispose);
      c.fakeAuth.verificationError = const AuthApiException(
        'User from sub claim in JWT does not exist',
        statusCode: '403',
      );
      final local = _Local();
      final repo = UserProfileRepositoryImpl(
        local,
        _Remote(c)
          ..saveError = PostgrestException(
            message: 'No profile rows',
            code: code,
          ),
      );
      await expectLater(
        repo.updateProfile(profile(80).toEntity()),
        throwsA(
          isA<SessionRevokedException>().having(
            (e) => e.userDeleted,
            'deleted',
            true,
          ),
        ),
      );
      expect(c.fakeAuth.verifications, 1);
      expect(c.fakeAuth.signOuts, 1);
      expect(local.value, isNull);
    });
  }
  test(
    'Q6 HTTP 200 zero-row update verifies deleted owner and purges',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      c.fakeAuth.verificationError = const AuthApiException(
        'User from sub claim in JWT does not exist',
        statusCode: '403',
      );
      final local = _Local();
      final repo = UserProfileRepositoryImpl(
        local,
        UserProfileRemoteDataSource(c),
      );
      await expectLater(
        repo.updateProfile(profile(80).toEntity()),
        throwsA(
          isA<SessionRevokedException>().having(
            (e) => e.userDeleted,
            'deleted',
            true,
          ),
        ),
      );
      expect(c.fakeAuth.verifications, 1);
      expect(c.fakeAuth.signOuts, 1);
      expect(local.value, isNull);
    },
  );

  test(
    'R01 cached hasProfile stays fast but revoked owner is signed out and purged',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      const deletedError = AuthApiException(
        'User not found',
        statusCode: '403',
        code: 'user_not_found',
      );
      c.fakeAuth.verificationError = deletedError;
      final local = _Local();
      final remote = _Remote(c)..fetchError = deletedError;
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(workout(), isSynced: false),
      );
      final repo = UserProfileRepositoryImpl(local, remote);
      expect(await repo.hasProfile('A'), isTrue);
      await settle(
        until: () => c.fakeAuth.currentUser == null && local.value == null,
      );
      expect(remote.reads, 1);
      expect(c.fakeAuth.currentUser, isNull);
      expect(local.value, isNull);
      expect(await LocalDB.getSessionById('pending-A'), isNull);
    },
  );

  test(
    'R01 offline cached hasProfile does not wait for a stalled GET',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      final remote = _Remote(c)..readGate = Completer<UserProfileModel?>();
      final repo = UserProfileRepositoryImpl(_Local(), remote);
      expect(
        await repo.hasProfile('A').timeout(const Duration(seconds: 1)),
        isTrue,
      );
      expect(c.fakeAuth.signOuts, 0);
      remote.readGate!.complete(null);
      await settle();
    },
  );

  for (final error in <Object>[
    const AuthApiException('JWT invalid', statusCode: '401', code: 'bad_jwt'),
    const PostgrestException(message: 'JWT invalid', code: 'PGRST301'),
    const PostgrestException(message: 'JWT expired', code: '401'),
  ]) {
    test(
      'R02 background profile GET terminalizes ${error.runtimeType} $error',
      () async {
        final c = _Client();
        addTearDown(c.dispose);
        c.fakeAuth.verificationError = const AuthApiException(
          'JWT invalid',
          statusCode: '401',
          code: 'bad_jwt',
        );
        final repo = UserProfileRepositoryImpl(
          _Local(),
          _Remote(c)..fetchError = error,
        );
        expect(await repo.getProfile('A'), isNotNull);
        await settle();
        expect(c.fakeAuth.signOuts, 1);
      },
    );
  }

  test(
    'Q6R stale T1 terminal error does not sign out refreshed valid T2 session',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      c.fakeAuth.token = 'token-T2-refreshed';
      final local = _Local();
      final remote = _Remote(c)
        ..fetchError = const PostgrestException(
          message: 'JWT expired',
          code: 'PGRST301',
        );
      final repo = UserProfileRepositoryImpl(local, remote);
      expect(await repo.getProfile('A'), isNotNull);
      await settle();
      expect(c.fakeAuth.verifications, 1);
      expect(c.fakeAuth.signOuts, 0);
      expect(c.fakeAuth.currentUser?.id, 'A');
      expect(local.value, isNotNull);
    },
  );

  test(
    'Q6R stale T1 deleted-message error does not purge refreshed valid T2 session',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      c.fakeAuth.token = 'token-T2-refreshed';
      final local = _Local();
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(workout(), isSynced: false),
      );
      final remote = _Remote(c)
        ..fetchError = const AuthApiException(
          'User from sub claim in JWT does not exist',
          statusCode: '403',
        );
      final repo = UserProfileRepositoryImpl(local, remote);
      expect(await repo.hasProfile('A'), isTrue);
      await settle();
      expect(c.fakeAuth.verifications, 1);
      expect(c.fakeAuth.signOuts, 0);
      expect(c.fakeAuth.currentUser?.id, 'A');
      expect(local.value, isNotNull);
      expect(await LocalDB.getSessionById('pending-A'), isNotNull);
    },
  );

  test(
    'R02 BUG-M1-01 save FK verifies deleted user then signs out and cleans owner',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      c.fakeAuth.verificationError = const AuthApiException(
        'User not found',
        code: 'user_not_found',
        statusCode: '403',
      );
      final local = _Local();
      final repo = UserProfileRepositoryImpl(
        local,
        _Remote(c)
          ..saveError = const PostgrestException(
            message: 'user_profiles auth.users foreign key',
            code: '23503',
          ),
      );
      await expectLater(
        repo.saveRemote(profile().toEntity()),
        throwsA(isA<SessionRevokedException>()),
      );
      expect(c.fakeAuth.currentUser, isNull);
      expect(local.value, isNull);
    },
  );

  test(
    'R02 endpoint 403 and FK with a valid server user never revoke',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      for (final code in ['403', '23503', '42501']) {
        await SessionRevocationGuard(c.auth).rethrowIfRevoked(
          PostgrestException(
            message: 'permission or relation failure',
            code: code,
          ),
          'A',
        );
      }
      expect(c.fakeAuth.signOuts, 0);
    },
  );

  test(
    'R02 delayed auth verification cannot sign out newly logged-in B',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      c.fakeAuth.verificationGate = Completer<UserResponse>();
      final action = SessionRevocationGuard(c.auth).rethrowIfRevoked(
        const PostgrestException(message: 'JWT invalid', code: 'PGRST301'),
        'A',
      );
      c.fakeAuth.owner = 'B';
      c.fakeAuth.verificationGate!.completeError(
        const AuthApiException(
          'User not found',
          statusCode: '403',
          code: 'user_not_found',
        ),
      );
      await action;
      expect(c.fakeAuth.owner, 'B');
      expect(c.fakeAuth.signOuts, 0);
    },
  );

  test('R03 late GET cannot restore memory after account deletion', () async {
    final c = _Client();
    addTearDown(c.dispose);
    final local = _Local();
    final remote = _Remote(c)..readGate = Completer<UserProfileModel?>();
    final repo = UserProfileRepositoryImpl(local, remote);
    await repo.getProfile('A');
    await repo.deleteAccount('A');
    remote.readGate!.complete(profile(91));
    await settle();
    expect(local.value, isNull);
    expect(await repo.getLocal('A'), isNull);
  });

  test(
    'R03 explicit fetched entity and optimistic rollback cannot cross deletion epoch',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      final local = UserProfileLocalDataSource(
        DatabaseHelper.instance,
        database: db,
      );
      final remote = _Remote(c)..readGate = Completer<UserProfileModel?>();
      final repo = UserProfileRepositoryImpl(local, remote);
      final response = repo.fetchRemote('A');
      remote.readGate!.complete(profile());
      final stale = (await response)!;
      final write = await local.writeOptimistically(profile(80), create: true);
      await repo.deleteAccount('A');
      await repo.cacheLocal(stale);
      await write.rollback();
      expect(db.rows['user_profile'], isEmpty);
      expect(await local.getProfile('A'), isNull);
    },
  );

  test('R04 SQLite delete I/O failure is propagated', () async {
    db.failDelete = true;
    final local = UserProfileLocalDataSource(
      DatabaseHelper.instance,
      database: db,
    );
    await expectLater(local.deleteProfile('A'), throwsStateError);
  });

  testWidgets('Q6 Profile refresh awaits empty-profile server verification', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await Supabase.instance.client.auth.recoverSession(
        jsonEncode({
          'access_token': 'synthetic',
          'token_type': 'bearer',
          'user': _Auth().currentUser!.toJson(),
        }),
      );
    });
    final c = (await tester.runAsync(() async => _Client()))!;
    addTearDown(() => tester.runAsync(c.dispose));
    c.fakeAuth.verificationGate = Completer<UserResponse>();
    final local = _Local();
    final remote = _Remote(c);
    final repository = UserProfileRepositoryImpl(
      local,
      remote,
      clearWorkouts: (_) async => true,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(c),
          currentUserIdProvider.overrideWithValue('A'),
          userProfileRepositoryProvider.overrideWithValue(repository),
          currentUserProfileProvider.overrideWithValue(
            AsyncData(profile().toEntity()),
          ),
          workoutListProvider.overrideWith(_EmptyRefreshWorkouts.new),
        ],
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    var completed = false;
    unawaited(
      tester
          .widget<KineticPullToRefresh>(find.byType(KineticPullToRefresh))
          .onRefresh()
          .whenComplete(() {
            completed = true;
          }),
    );
    await tester.pump();
    expect(remote.reads, 1);
    expect(c.fakeAuth.verifications, 1);
    expect(
      completed,
      isFalse,
      reason: 'Refresh must await the live server, not only SQLite',
    );
    c.fakeAuth.verificationGate!.completeError(
      const AuthApiException(
        'User from sub claim in JWT does not exist',
        statusCode: '403',
      ),
    );
    for (var attempt = 0; attempt < 100 && !completed; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      await tester.pump();
    }
    expect(completed, isTrue);
    expect(c.fakeAuth.signOuts, 1);
    expect(local.value, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  for (final writeCode in <String?>['23503', 'PGRST116', '406', null]) {
    testWidgets(
      'BUG-M1-01 deleted-account save $writeCode exits profile editor to auth route',
      (tester) async {
        await tester.runAsync(() async {
          await Supabase.instance.client.auth.recoverSession(
            jsonEncode({
              'access_token': 'synthetic',
              'token_type': 'bearer',
              'user': {
                ..._Auth().currentUser!.toJson(),
                'user_metadata': {'display_name': 'Athlete'},
              },
            }),
          );
        });
        serverUserDeleted = true;
        serverProfileWriteCode = writeCode;
        await tester.runAsync(() async {
          await expectLater(
            Supabase.instance.client.auth.getUser(),
            throwsA(
              isA<AuthApiException>().having(
                (error) => error.code,
                'code',
                'user_not_found',
              ),
            ),
          );
        });
        final local = _Local();
        final remote = _ObservedProfileRemote(Supabase.instance.client);
        final repository = UserProfileRepositoryImpl(
          local,
          remote,
          clearWorkouts: (_) async => true,
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              userProfileRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              theme: KineticTheme.lightTheme,
              routes: {
                AppRouteNames.auth: (_) =>
                    const Scaffold(body: Text('Login root')),
              },
              home: ProfileSetupScreen(existingProfile: profile().toEntity()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final save = find.byWidgetPredicate(
          (widget) =>
              widget is KineticButton &&
              (widget.label == 'Update profile' ||
                  widget.label == 'Cập nhật hồ sơ'),
        );
        expect(save, findsOneWidget);
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();
        for (
          var attempt = 0;
          attempt < 100 && !remote.settled.isCompleted;
          attempt++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(
          remote.handledError,
          writeCode == null
              ? isA<ProfileUpdateRowMissingError>()
              : isA<PostgrestException>().having(
                  (error) => error.code,
                  'code',
                  writeCode == '23503' ? '409' : '406',
                ),
        );
        expect(remote.settled.isCompleted, isTrue);
        expect(Supabase.instance.client.auth.currentUser, isNull);
        expect(find.byType(ProfileSetupScreen), findsNothing);
        expect(find.text('Login root'), findsOneWidget);
        expect(
          find.text('Could not save your profile. Please try again.'),
          findsNothing,
        );
        expect(local.value, isNull);
        serverUserDeleted = false;
        serverProfileWriteCode = '23503';
      },
    );
  }

  test(
    'R03 a verified new lifecycle cannot accept an older explicit GET entity',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      final local = UserProfileLocalDataSource(
        DatabaseHelper.instance,
        database: db,
      );
      final remote = _Remote(c)..readGate = Completer<UserProfileModel?>();
      final repository = UserProfileRepositoryImpl(local, remote);
      final future = repository.fetchRemote('A');
      remote.readGate!.complete(profile(91));
      final stale = (await future)!;
      await repository.deleteAccount('A');
      c.fakeAuth.owner = 'A';
      await repository.createProfile(profile(72).toEntity());
      await UserProfileRepositoryImpl(local, remote).cacheLocal(stale);
      expect((await local.getProfile('A'))!.weightKg, 72);
    },
  );

  test(
    'R05 false workout purge produces partial cleanup receipt and can retry without RPC',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      final remote = _Remote(c);
      var available = false;
      final repo = UserProfileRepositoryImpl(
        _Local(),
        remote,
        clearWorkouts: (_) async => available,
      );
      await expectLater(
        repo.deleteAccount('A'),
        throwsA(isA<AccountCleanupException>()),
      );
      expect(c.fakeAuth.currentUser, isNull);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'account_cleanup.pending.A',
        ),
        isTrue,
      );
      available = true;
      await repo.deleteAccount('A');
      expect(remote.deletions, 1);
      expect(
        (await SharedPreferences.getInstance()).containsKey(
          'account_cleanup.pending.A',
        ),
        isFalse,
      );
    },
  );

  test('R06 deletion clears pending sync A and preserves B', () async {
    final store = PendingWorkoutSyncStore(DatabaseHelper.instance);
    await store.enqueueDeleteSession(userId: 'A', sessionId: 'pending-a');
    await store.enqueueDeleteSession(userId: 'B', sessionId: 'pending-b');
    final c = _Client();
    addTearDown(c.dispose);
    await UserProfileRepositoryImpl(_Local(), _Remote(c)).deleteAccount('A');
    expect(await store.listForUser('A'), isEmpty);
    expect((await store.listForUser('B')).single.sessionId, 'pending-b');
  });

  test(
    'R08 workout refresh 401 and sync errors terminate the owner session',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      c.fakeAuth.verificationError = const AuthApiException(
        'JWT invalid',
        statusCode: '401',
        code: 'bad_jwt',
      );
      final remote = _WorkoutRemote(c)
        ..error = const PostgrestException(
          message: 'JWT invalid',
          code: 'PGRST301',
        );
      final repo = WorkoutRepositoryImpl(
        remote,
        RawTrackingRemoteDataSource(c),
        WorkoutProcessingRemoteDataSource(c),
        c,
      );
      await expectLater(
        repo.fetchSessionsRemote('A'),
        throwsA(isA<SessionRevokedException>()),
      );
      expect(c.fakeAuth.currentUser, isNull);
      c.fakeAuth.owner = 'A';
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(workout(), isSynced: false),
      );
      await expectLater(
        repo.syncPendingData(),
        throwsA(isA<SessionRevokedException>()),
      );
      expect(c.fakeAuth.currentUser, isNull);
      expect((await LocalDB.getSessionById('pending-A'))!.isSynced, isFalse);
    },
  );

  test(
    'Negative control: network offline preserves auth, profile and unsynced workouts',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      final local = _Local();
      final profileRepo = UserProfileRepositoryImpl(
        local,
        _Remote(c)..fetchError = const SocketException('offline'),
      );
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(workout(), isSynced: false),
      );
      await profileRepo.getProfile('A');
      final remote = _WorkoutRemote(c)
        ..error = const SocketException('offline');
      final repo = WorkoutRepositoryImpl(
        remote,
        RawTrackingRemoteDataSource(c),
        WorkoutProcessingRemoteDataSource(c),
        c,
      );
      await repo.syncPendingData();
      await settle();
      expect(c.fakeAuth.signOuts, 0);
      expect(local.value, isNotNull);
      expect((await LocalDB.getSessionById('pending-A'))!.isSynced, isFalse);
    },
  );

  for (final language in [AppLanguage.en, AppLanguage.vi]) {
    testWidgets(
      'R10 stalled deletion overlay times out safely ${language.name}',
      (tester) async {
        final gate = Completer<void>();
        var finished = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: KineticTheme.lightTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => unawaited(
                    runAccountDeleteFlow(
                      context: context,
                      language: language,
                      onDelete: () => gate.future,
                      deleteTimeout: const Duration(seconds: 2),
                      onDeleted: () => finished++,
                    ),
                  ),
                  child: const Text('Delete'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(
            language == AppLanguage.vi ? 'Xác nhận xóa' : 'Confirm Delete',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.text(
            language == AppLanguage.vi
                ? 'Đang xóa tài khoản...'
                : 'Deleting account...',
          ),
          findsNothing,
        );
        expect(
          find.textContaining(
            language == AppLanguage.vi ? 'hết thời gian chờ' : 'timed out',
          ),
          findsOneWidget,
        );
        expect(finished, 0);
        gate.complete();
        await tester.pumpAndSettle();
        expect(finished, 0);
      },
    );
  }

  test(
    'R12 avatar storage 403 propagates and prevents all-data-deleted claim',
    () async {
      var rpcCalls = 0;
      final c = _Client(
        transport: MockClient((request) async {
          if (request.url.path.contains('/storage/')) {
            return http.Response(
              jsonEncode({
                'error': 'forbidden',
                'message': 'storage denied',
                'statusCode': '403',
              }),
              403,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
          rpcCalls++;
          return http.Response(
            'null',
            200,
            headers: {
              'content-type': 'application/json',
              'x-supabase-api-version': '2024-01-01',
            },
          );
        }),
      );
      addTearDown(c.dispose);
      await expectLater(
        UserProfileRemoteDataSource(c).deleteAllUserData('A'),
        throwsA(isA<StorageException>()),
      );
      expect(rpcCalls, 0);
      expect(c.fakeAuth.currentUser, isNotNull);
    },
  );

  test('R16 deletion removes only owner notification metadata', () async {
    final store = NotificationStateStore();
    await store.markAchievementSentToday(userId: 'A');
    await store.markAchievementSentToday(userId: 'B');
    final c = _Client();
    addTearDown(c.dispose);
    await UserProfileRepositoryImpl(_Local(), _Remote(c)).deleteAccount('A');
    expect(store.isAchievementSentToday(userId: 'A'), isFalse);
    expect(store.isAchievementSentToday(userId: 'B'), isTrue);
  });

  test(
    'R19 native raw-before-checkpoint cleanup survives owner-cache loss and restart',
    () async {
      for (final owner in ['A', 'B']) {
        final id = 'raw-before-checkpoint-$owner';
        LocalDB.bindRawSessionOwner(id, owner);
        await LocalDB.saveRawGpsPoint(
          LocalGPSPoint()
            ..sessionId = id
            ..timestamp = DateTime.utc(2026)
            ..latitude = 10
            ..longitude = 106
            ..confidence = 'high',
        );
        await LocalDB.saveRawStepInterval(
          LocalStepInterval()
            ..sessionId = id
            ..intervalStart = DateTime.utc(2026)
            ..intervalEnd = DateTime.utc(2026, 1, 1, 0, 0, 1)
            ..stepsCount = 1,
        );
      }
      expect(await LocalDB.getSessionById('raw-before-checkpoint-A'), isNull);
      expect(
        [
          (await LocalDB.getPointsForSession('raw-before-checkpoint-A')).length,
          (await LocalDB.getStepIntervalsForSession(
            'raw-before-checkpoint-A',
          )).length,
        ],
        [1, 1],
      );
      LocalDB.forgetRawOwnerCache();
      await Isar.getInstance()!.close();
      await LocalDB.init();
      expect(await LocalDB.clearAllForUser('A'), isTrue);
      expect(
        [
          (await LocalDB.getPointsForSession('raw-before-checkpoint-A')).length,
          (await LocalDB.getStepIntervalsForSession(
            'raw-before-checkpoint-A',
          )).length,
        ],
        [0, 0],
      );
      expect(
        [
          (await LocalDB.getPointsForSession('raw-before-checkpoint-B')).length,
          (await LocalDB.getStepIntervalsForSession(
            'raw-before-checkpoint-B',
          )).length,
        ],
        [1, 1],
      );
    },
  );

  test(
    'R19 claimed guest raw markers move to the new owner without cross-owner deletion',
    () async {
      const id = 'claimed-guest';
      LocalDB.bindRawSessionOwner(id, 'local_user');
      await LocalDB.saveRawStepInterval(
        LocalStepInterval()
          ..sessionId = id
          ..intervalStart = DateTime.utc(2026)
          ..intervalEnd = DateTime.utc(2026, 1, 1, 0, 0, 1)
          ..stepsCount = 1,
      );
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(workout('local_user').copyWith(id: id)),
      );
      expect(await LocalDB.claimGuestWorkouts('B'), 1);
      expect(await LocalDB.clearAllForUser('local_user'), isTrue);
      expect((await LocalDB.getStepIntervalsForSession(id)).length, 1);
      expect(await LocalDB.clearAllForUser('B'), isTrue);
      expect(await LocalDB.getStepIntervalsForSession(id), isEmpty);
    },
  );
  test(
    'Q4 failed offline deletion preserves an accessible profile lifecycle',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      final local = _Local();
      final remote = _DeletionFailureRemote(
        c,
        const SocketException('offline synthetic'),
      );
      remote.readGate = Completer<UserProfileModel?>();
      final repo = UserProfileRepositoryImpl(local, remote);
      final staleGet = repo.fetchRemote('A');
      final staleWrite = await local.writeOptimistically(
        profile(80),
        create: true,
      );
      await expectLater(
        repo.deleteAccount('A'),
        throwsA(isA<SocketException>()),
      );
      expect(c.fakeAuth.owner, 'A');
      expect(await repo.getLocal('A'), isNotNull);
      remote.readGate!.complete(profile(91));
      expect(await staleGet, isNull);
      remote.readGate = null;
      expect(await repo.hasProfile('A'), isTrue);
      await repo.updateProfile(profile(74).toEntity());
      await staleWrite.rollback();
      expect((await repo.getLocal('A'))!.weightKg, 74);
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout()));
      expect(await LocalDB.getSessionById('pending-A'), isNotNull);
    },
  );

  test(
    'Q4 in-flight workout cache cannot resurrect data after account purge',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      final cleared = Completer<void>();
      final release = Completer<void>();
      final profileRepo = UserProfileRepositoryImpl(
        _Local(),
        _Remote(c),
        clearWorkouts: (owner) async {
          final result = await LocalDB.clearAllForUser(owner);
          cleared.complete();
          await release.future;
          return result;
        },
      );
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout('B')));
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout('local_user')));
      final delete = profileRepo.deleteAccount('A');
      await cleared.future;
      final workouts = WorkoutRepositoryImpl(
        WorkoutRemoteDataSource(c),
        RawTrackingRemoteDataSource(c),
        WorkoutProcessingRemoteDataSource(c),
        c,
      );
      await workouts.cacheSessionLocal(workout(), isSynced: false);
      release.complete();
      await delete;
      expect(c.fakeAuth.owner, isNull);
      expect(await LocalDB.getSessionById('pending-A'), isNull);
      expect(await LocalDB.getSessionById('pending-B'), isNotNull);
      expect(await LocalDB.getSessionById('pending-local_user'), isNotNull);
    },
  );
  for (final error in <Object>[
    const SocketException('offline'),
    http.ClientException('connection unavailable'),
  ]) {
    test(
      'B2 definite transport failure restores new writes for ${error.runtimeType}',
      () async {
        final c = _Client();
        addTearDown(c.dispose);
        final local = UserProfileLocalDataSource(
          DatabaseHelper.instance,
          database: db,
        );
        await local.insertProfile(profile());
        final repo = UserProfileRepositoryImpl(
          local,
          _DeletionFailureRemote(c, error),
        );
        final oldEpoch = local.lifecycleEpoch('A');
        await expectLater(repo.deleteAccount('A'), throwsA(same(error)));
        expect(local.lifecycleEpoch('A'), greaterThan(oldEpoch));
        expect(await repo.hasProfile('A'), isTrue);
        await repo.createProfile(profile(74).toEntity());
        expect((await repo.getLocal('A'))!.weightKg, 74);
        expect(LocalDB.isOwnerDeletionFenced('A'), isFalse);
        expect(c.fakeAuth.owner, 'A');
      },
    );
  }

  test(
    'B2 avatar 403 before RPC restores profile and workout lifecycle',
    () async {
      var rpcCalls = 0;
      final c = _Client(
        transport: MockClient((request) async {
          if (request.url.path.contains('/storage/')) {
            return http.Response(
              jsonEncode({
                'error': 'forbidden',
                'message': 'storage denied',
                'statusCode': '403',
              }),
              403,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
          if (request.url.path.contains('/rpc/')) rpcCalls++;
          return http.Response(
            'null',
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(c.dispose);
      final repo = UserProfileRepositoryImpl(
        _Local(),
        UserProfileRemoteDataSource(c),
      );
      await expectLater(
        repo.deleteAccount('A'),
        throwsA(isA<StorageException>()),
      );
      expect(rpcCalls, 0);
      expect(await repo.getLocal('A'), isNotNull);
      expect(await repo.hasProfile('A'), isTrue);
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout()));
      expect(await LocalDB.getSessionById('pending-A'), isNotNull);
      expect(c.fakeAuth.owner, 'A');
    },
  );

  test(
    'B2 ambiguous timeout keeps temporary profile and workout fences',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      final local = _Local();
      final repo = UserProfileRepositoryImpl(
        local,
        _DeletionFailureRemote(c, TimeoutException('unknown server outcome')),
      );
      await expectLater(
        repo.deleteAccount('A'),
        throwsA(isA<TimeoutException>()),
      );
      expect(local.isDeleted('A'), isFalse);
      expect(local.isDeletionFenced('A'), isTrue);
      expect(await repo.getLocal('A'), isNull);
      expect(await repo.hasProfile('A'), isFalse);
      expect(LocalDB.isOwnerDeletionFenced('A'), isTrue);
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout()));
      expect(await LocalDB.getSessionById('pending-A'), isNull);
      expect(c.fakeAuth.owner, 'A');
    },
  );

  for (final active in <String?>[null, 'B']) {
    test(
      'B1 native owner A checkpoint survives auth $active without remote IO or B visibility',
      () async {
        var requests = 0;
        final c = _Client(
          transport: MockClient((request) async {
            requests++;
            return http.Response(
              '[]',
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }),
        );
        addTearDown(c.dispose);
        c.fakeAuth.owner = active;
        final repo = WorkoutRepositoryImpl(
          WorkoutRemoteDataSource(c),
          RawTrackingRemoteDataSource(c),
          WorkoutProcessingRemoteDataSource(c),
          c,
        );
        final RecordingCheckpointLocalStore store = repo;
        final checkpoint = workout().copyWith(
          routeMatchMetricsJson: '{"recording_checkpoint":true}',
        );
        await store.cacheRecordingCheckpointLocal(checkpoint, ownerUserId: 'A');
        expect((await LocalDB.getSessionById(checkpoint.id))!.userId, 'A');
        expect(
          LocalDB.isRecordingCheckpoint(
            (await LocalDB.getSessionById(checkpoint.id))!,
          ),
          isTrue,
        );
        final pending = PendingWorkoutSyncStore(DatabaseHelper.instance);
        expect(await pending.listForUser('A'), isEmpty);
        expect(await pending.listForUser('B'), isEmpty);
        expect(requests, 0);
        c.fakeAuth.owner = 'B';
        expect(await repo.getSessionsLocal('B'), isEmpty);
        expect(await repo.getSessionById(checkpoint.id), isNull);
        await repo.syncPendingData();
        expect(requests, 0);
      },
    );
  }

  test(
    'B1 owner port rejects empty, mismatched and colliding owners and drops deletion-fenced A',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      c.fakeAuth.owner = 'B';
      final repo = WorkoutRepositoryImpl(
        WorkoutRemoteDataSource(c),
        RawTrackingRemoteDataSource(c),
        WorkoutProcessingRemoteDataSource(c),
        c,
      );
      await expectLater(
        repo.cacheRecordingCheckpointLocal(workout(), ownerUserId: ' '),
        throwsArgumentError,
      );
      await expectLater(
        repo.cacheRecordingCheckpointLocal(workout(), ownerUserId: 'B'),
        throwsArgumentError,
      );
      await LocalDB.saveSession(
        LocalWorkout.fromEntity(workout('B').copyWith(id: 'collision')),
      );
      await expectLater(
        repo.cacheRecordingCheckpointLocal(
          workout().copyWith(id: 'collision'),
          ownerUserId: 'A',
        ),
        throwsStateError,
      );
      final local = _Local();
      local.beginDeletion('A');
      await repo.cacheRecordingCheckpointLocal(workout(), ownerUserId: 'A');
      expect(await LocalDB.getSessionById('pending-A'), isNull);
      local.commitDeletion('A');
      await repo.cacheRecordingCheckpointLocal(workout(), ownerUserId: 'A');
      expect(await LocalDB.getSessionById('pending-A'), isNull);
      expect((await LocalDB.getSessionById('collision'))!.userId, 'B');
    },
  );

  test(
    'B3 native queued summary, hydration, GPS and steps cannot survive owner purge',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      const id = 'late-raw-A';
      LocalDB.bindRawSessionOwner(id, 'A');
      final entered = Completer<void>();
      final release = Completer<void>();
      final busy = Isar.getInstance()!.writeTxn(() async {
        entered.complete();
        await release.future;
      });
      await entered.future;
      final saving = LocalDB.saveSession(
        LocalWorkout.fromEntity(workout().copyWith(id: id)),
      );
      final gps = LocalDB.saveRawGpsPoint(
        LocalGPSPoint()
          ..sessionId = id
          ..timestamp = DateTime.utc(2026)
          ..latitude = 10
          ..longitude = 106
          ..confidence = 'high',
      );
      final steps = LocalDB.saveRawStepInterval(
        LocalStepInterval()
          ..sessionId = id
          ..intervalStart = DateTime.utc(2026)
          ..intervalEnd = DateTime.utc(2026, 1, 1, 0, 0, 1)
          ..stepsCount = 1,
      );
      final deletion = UserProfileRepositoryImpl(
        _Local(),
        _Remote(c),
      ).deleteAccount('A');
      await settle();
      release.complete();
      await Future.wait([busy, saving, gps, steps, deletion]);
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout()));
      await LocalDB.syncRemoteSessions([workout()], forUserId: 'A');
      await LocalDB.saveRawGpsPoint(
        LocalGPSPoint()
          ..sessionId = id
          ..timestamp = DateTime.utc(2026)
          ..latitude = 10
          ..longitude = 106
          ..confidence = 'high',
      );
      await LocalDB.saveRawStepInterval(
        LocalStepInterval()
          ..sessionId = id
          ..intervalStart = DateTime.utc(2026)
          ..intervalEnd = DateTime.utc(2026, 1, 1, 0, 0, 1)
          ..stepsCount = 1,
      );
      expect(await LocalDB.getSessionsByUser('A'), isEmpty);
      expect(await LocalDB.getPointsForSession(id), isEmpty);
      expect(await LocalDB.getStepIntervalsForSession(id), isEmpty);
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout('B')));
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout('local_user')));
      expect((await LocalDB.getSessionsByUser('B')).length, 1);
      expect((await LocalDB.getSessionsByUser('local_user')).length, 1);
    },
  );

  test(
    'S1 automatic restart sweep retries every local store and preserves owner B',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      final local = UserProfileLocalDataSource(
        DatabaseHelper.instance,
        database: db,
      );
      await local.insertProfile(profile());
      await local.insertProfile(
        UserProfileModel.fromEntity(profile().toEntity().copyWith(userId: 'B')),
      );
      final pending = PendingWorkoutSyncStore(DatabaseHelper.instance);
      await pending.enqueueDeleteSession(userId: 'A', sessionId: 'delete-A');
      await pending.enqueueDeleteSession(userId: 'B', sessionId: 'delete-B');
      final notifications = NotificationStateStore();
      await notifications.markAchievementSentToday(userId: 'A');
      await notifications.markAchievementSentToday(userId: 'B');
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout()));
      await LocalDB.saveSession(LocalWorkout.fromEntity(workout('B')));
      final remote = _Remote(c);
      final failedRepo = UserProfileRepositoryImpl(
        local,
        remote,
        clearWorkouts: (_) async => false,
      );
      await failedRepo.getLocal('B');
      db.failDelete = true;
      await expectLater(
        failedRepo.deleteAccount('A'),
        throwsA(isA<AccountCleanupException>()),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('account_cleanup.pending.A'), isTrue);
      expect(await LocalDB.getSessionById('pending-A'), isNotNull);
      expect(c.fakeAuth.owner, isNull);
      db.failDelete = false;
      c.fakeAuth.owner = 'B';
      await notifications.markAchievementSentToday(userId: 'A');
      await Isar.getInstance()!.close();
      await LocalDB.init();
      final restarted = UserProfileRepositoryImpl(
        UserProfileLocalDataSource(DatabaseHelper.instance, database: db),
        remote,
        notificationStateStore: notifications,
      );
      expect(await restarted.getLocal('B'), isNotNull);
      expect(prefs.containsKey('account_cleanup.pending.A'), isFalse);
      expect(await restarted.getLocal('A'), isNull);
      expect(
        db.rows['user_profile']!.where((row) => row['user_id'] == 'A'),
        isEmpty,
      );
      expect(await LocalDB.getSessionById('pending-A'), isNull);
      expect(await LocalDB.getSessionById('pending-B'), isNotNull);
      expect(await pending.listForUser('A'), isEmpty);
      expect((await pending.listForUser('B')).single.sessionId, 'delete-B');
      expect(notifications.isAchievementSentToday(userId: 'A'), isFalse);
      expect(notifications.isAchievementSentToday(userId: 'B'), isTrue);
      expect(c.fakeAuth.owner, 'B');
      expect(remote.deletions, 1);
    },
  );
  test(
    'B2 optimistic admission before a failed delete cannot enter the restored epoch',
    () async {
      final c = _Client();
      addTearDown(c.dispose);
      final local = _DelayedCaptureLocal();
      final repo = UserProfileRepositoryImpl(
        local,
        _DeletionFailureRemote(c, const SocketException('offline')),
      );
      await repo.getLocal('A');
      final pending = local.writeOptimistically(profile(80), create: true);
      await local.entered.future;
      await expectLater(
        repo.deleteAccount('A'),
        throwsA(isA<SocketException>()),
      );
      final rejected = expectLater(pending, throwsStateError);
      local.release.complete();
      await rejected;
      expect(local.value!.weightKg, 70);
      await repo.updateProfile(profile(74).toEntity());
      expect((await repo.getLocal('A'))!.weightKg, 74);
    },
  );

  test(
    'B2 RPC response loss remains fenced even when transport throws SocketException',
    () async {
      var rpcCalls = 0;
      final c = _Client(
        transport: MockClient((request) async {
          if (request.url.path.contains('/storage/')) {
            return http.Response(
              '[]',
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
          rpcCalls++;
          throw const SocketException(
            'RPC response lost after server admission',
          );
        }),
      );
      addTearDown(c.dispose);
      final repo = UserProfileRepositoryImpl(
        _Local(),
        UserProfileRemoteDataSource(c),
      );
      await expectLater(
        repo.deleteAccount('A'),
        throwsA(isA<SocketException>()),
      );
      expect(rpcCalls, 1);
      expect(await repo.getLocal('A'), isNull);
      expect(LocalDB.isOwnerDeletionFenced('A'), isTrue);
      expect(c.fakeAuth.owner, 'A');
    },
  );
}

class _DeletionFailureRemote extends _Remote {
  _DeletionFailureRemote(super.client, this.error);
  final Object error;
  @override
  Future<void> deleteAllUserData(String id) async => throw error;
}

class _DelayedCaptureLocal extends _Local {
  final entered = Completer<void>();
  final release = Completer<void>();
  bool delay = true;
  @override
  Future<Future<void> Function()> captureProfileRollback(String id) async {
    final rollback = await super.captureProfileRollback(id);
    if (delay) {
      delay = false;
      entered.complete();
      await release.future;
    }
    return rollback;
  }
}
