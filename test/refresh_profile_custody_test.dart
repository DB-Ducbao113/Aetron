import 'dart:async';
import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/domain/repositories/user_profile_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/local/user_profile_local_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/models/user_profile_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

class _Database extends Fake implements Database {
  Completer<void>? gate;
  bool fail = false;

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    await gate?.future;
    if (fail) throw StateError('physical insert failed');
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
    await gate?.future;
    if (fail) throw StateError('physical update failed');
    return 1;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    await gate?.future;
    if (fail) throw StateError('physical delete failed');
    return 1;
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
  }) async => throw StateError('query unavailable');
}

class _Helper extends Fake implements DatabaseHelper {
  _Helper(this.db);
  final Database db;
  @override
  Future<Database> get database async => db;
}

UserProfileModel _profile(String owner, double weight) => UserProfileModel(
  id: owner,
  userId: owner,
  weightKg: weight,
  heightCm: 175,
  gender: 'male',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

class _MemoryLocal extends UserProfileLocalDataSource {
  _MemoryLocal() : super(DatabaseHelper.instance);
  final values = <String, UserProfileModel>{};
  Completer<void>? gate;
  bool fail = false;
  Completer<void>? readGate;
  @override
  Future<UserProfileModel?> getProfile(String id) async => values[id];
  @override
  Future<UserProfileModel?> readDurableProfile(String id) async {
    await readGate?.future;
    return values[id];
  }

  @override
  Future<bool> hasProfile(String id) async => values.containsKey(id);
  @override
  Future<void> insertProfile(UserProfileModel model) async {
    await gate?.future;
    if (fail) throw StateError('write failed');
    values[model.userId] = model;
  }
}

class _Remote extends UserProfileRemoteDataSource {
  _Remote(super.client);
  UserProfileModel? result;
  Completer<UserProfileModel?>? gate;
  @override
  Future<UserProfileModel?> getProfile(String id) async =>
      gate == null ? result : await gate!.future;
}

class _SwitchAuth extends Fake implements GoTrueClient {
  Session session = _session('owner-a');
  final events = StreamController<AuthState>.broadcast(sync: true);
  @override
  Session get currentSession => session;
  @override
  User get currentUser => session.user;
  @override
  Stream<AuthState> get onAuthStateChange => events.stream;
  void switchTo(String owner) {
    session = _session(owner);
    events.add(AuthState(AuthChangeEvent.signedIn, session));
  }
}

class _SwitchClient extends Fake implements SupabaseClient {
  final fakeAuth = _SwitchAuth();
  @override
  GoTrueClient get auth => fakeAuth;
  @override
  Future<void> dispose() async {}
}

class _AvatarRemote extends UserProfileRemoteDataSource {
  _AvatarRemote(super.client);
  final gate = Completer<void>();
  final started = Completer<void>();
  @override
  Future<void> updateAvatarUrl(String userId, String? url) {
    if (!started.isCompleted) started.complete();
    return gate.future;
  }

  @override
  Future<void> deleteAvatarObject(String userId, {String? avatarUrl}) async {}
}

class _AvatarRepository extends Fake implements UserProfileRepository {
  final cached = <UserProfile>[];
  @override
  Future<void> cacheLocal(UserProfile profile) async => cached.add(profile);
}

Session _session(String id) => Session(
  accessToken: 'synthetic',
  tokenType: 'bearer',
  user: User(
    id: id,
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pending SQLite commit cannot update the fallback cache', () async {
    final db = _Database();
    final local = UserProfileLocalDataSource(_Helper(db));
    await local.insertProfile(_profile('pending-owner', 70));
    db.gate = Completer<void>();
    final write = local.insertProfile(_profile('pending-owner', 80));
    await Future<void>.delayed(Duration.zero);
    expect((await local.getProfile('pending-owner'))?.weightKg, 70);
    db.gate!.complete();
    await write;
    expect((await local.getProfile('pending-owner'))?.weightKg, 80);
  });

  test(
    'SQLite failure surfaces and leaves the previous cache intact',
    () async {
      final db = _Database();
      final local = UserProfileLocalDataSource(_Helper(db));
      await local.insertProfile(_profile('failed-owner', 70));
      db.fail = true;
      await expectLater(
        local.insertProfile(_profile('failed-owner', 80)),
        throwsA(isA<StateError>()),
      );
      expect((await local.getProfile('failed-owner'))?.weightKg, 70);
    },
  );
  test('failed update and delete retain the last committed fallback', () async {
    final db = _Database();
    final local = UserProfileLocalDataSource(_Helper(db));
    await local.insertProfile(_profile('update-owner', 70));
    db.fail = true;
    await expectLater(
      local.updateProfile(_profile('update-owner', 80)),
      throwsA(isA<StateError>()),
    );
    expect((await local.getProfile('update-owner'))?.weightKg, 70);
    await expectLater(
      local.deleteProfile('update-owner'),
      throwsA(isA<StateError>()),
    );
    expect((await local.getProfile('update-owner'))?.weightKg, 70);
  });

  test('physical custody read never substitutes a memory fallback', () async {
    final db = _Database();
    final local = UserProfileLocalDataSource(_Helper(db));
    await local.insertProfile(_profile('read-owner', 70));
    await expectLater(
      local.readDurableProfile('read-owner'),
      throwsA(isA<StateError>()),
    );
    expect((await local.getProfile('read-owner'))?.weightKg, 70);
  });
  test('foreign remote entity is rejected without writing', () async {
    final client = SupabaseClient('https://example.invalid', 'key');
    addTearDown(client.dispose);
    final local = _MemoryLocal();
    final remote = _Remote(client)..result = _profile('owner-b', 80);
    final session = _session('owner-a');
    final sampler = LiveDataViewSampler(() => session, () => 'owner-a');
    final repo = UserProfileRepositoryImpl(
      local,
      remote,
      sampler: sampler,
      lane: SharedOwnerDomainLane(sampler),
    );
    await expectLater(
      repo.fetchRemote('owner-a'),
      throwsA(isA<ProfileCustodyException>()),
    );
    expect(local.values, isEmpty);
  });

  test(
    'remote publication waits for durable commit and separates failure',
    () async {
      final client = SupabaseClient('https://example.invalid', 'key');
      addTearDown(client.dispose);
      final db = _Database();
      final local = UserProfileLocalDataSource(_Helper(db));
      await local.insertProfile(_profile('owner-a', 70));
      final remote = _Remote(client)..result = _profile('owner-a', 80);
      final session = _session('owner-a');
      final sampler = LiveDataViewSampler(() => session, () => 'owner-a');
      final lane = SharedOwnerDomainLane(sampler);
      final repo = UserProfileRepositoryImpl(
        local,
        remote,
        sampler: sampler,
        lane: lane,
      );
      expect((await repo.getLocal('owner-a'))!.weightKg, 70);
      db.gate = Completer<void>();
      final op = lane.beginRead(
        sampler.sample('owner-a')!,
        RefreshDomain.profile,
      );
      final pending = repo.refreshProfile(op);
      await Future<void>.delayed(Duration.zero);
      expect((await repo.getLocal('owner-a'))!.weightKg, 70);
      db.gate!.complete();
      final success = await pending;
      expect(success.persistence, PersistOutcome.committed);
      expect(success.profile!.weightKg, 80);
      remote.result = _profile('owner-a', 90);
      db.fail = true;
      final failure = await repo.refreshProfile(
        lane.beginRead(sampler.sample('owner-a')!, RefreshDomain.profile),
      );
      expect(failure.fetch, FetchOutcome.success);
      expect(failure.persistence, PersistOutcome.quarantined);
      expect(failure.profile!.weightKg, 80);
      await expectLater(
        repo.getLocal('owner-a'),
        throwsA(isA<ProfileCustodyException>()),
      );
      final blocked = await repo.refreshProfile(
        lane.beginRead(sampler.sample('owner-a')!, RefreshDomain.profile),
      );
      expect(blocked.fetch, FetchOutcome.unavailable);
      expect(blocked.persistence, PersistOutcome.quarantined);
    },
  );

  test('A to B to A rejects delayed first session', () async {
    final client = SupabaseClient('https://example.invalid', 'key');
    addTearDown(client.dispose);
    final local = _MemoryLocal();
    final remote = _Remote(client)..gate = Completer<UserProfileModel?>();
    var session = _session('owner-a');
    var owner = 'owner-a';
    final sampler = LiveDataViewSampler(() => session, () => owner);
    final lane = SharedOwnerDomainLane(sampler);
    final repo = UserProfileRepositoryImpl(
      local,
      remote,
      sampler: sampler,
      lane: lane,
    );
    final pending = repo.fetchRemote(owner);
    owner = 'owner-b';
    session = _session(owner);
    sampler.onSdkEvent();
    owner = 'owner-a';
    session = _session(owner);
    sampler.onSdkEvent();
    remote.gate!.complete(_profile(owner, 80));
    await expectLater(pending, throwsA(isA<ProfileCustodyException>()));
    expect(local.values, isEmpty);
  });

  test('superseded fetch error cannot overwrite a newer mutation', () async {
    final client = SupabaseClient('https://example.invalid', 'key');
    addTearDown(client.dispose);
    final local = _MemoryLocal();
    final remote = _Remote(client)..gate = Completer<UserProfileModel?>();
    final session = _session('owner-a');
    final sampler = LiveDataViewSampler(() => session, () => 'owner-a');
    final lane = SharedOwnerDomainLane(sampler);
    final repo = UserProfileRepositoryImpl(
      local,
      remote,
      sampler: sampler,
      lane: lane,
    );
    final pending = repo.fetchRemote('owner-a');
    await Future<void>.delayed(Duration.zero);
    await repo.cacheLocal(_profile('owner-a', 90).toEntity());
    remote.gate!.completeError(StateError('superseded'));
    await expectLater(pending, throwsA(isA<ProfileCustodyException>()));
    expect((await repo.getLocal('owner-a'))!.weightKg, 90);
  });

  test(
    'quarantine reconciles physical custody independently for each owner',
    () async {
      final client = SupabaseClient('https://example.invalid', 'key');
      addTearDown(client.dispose);
      final local = _MemoryLocal()
        ..values['owner-a'] = _profile('owner-a', 70)
        ..values['owner-b'] = _profile('owner-b', 60);
      var owner = 'owner-a';
      var session = _session(owner);
      final sampler = LiveDataViewSampler(() => session, () => owner);
      final lane = SharedOwnerDomainLane(sampler);
      final repo = UserProfileRepositoryImpl(
        local,
        _Remote(client),
        sampler: sampler,
        lane: lane,
      );
      final op = lane.beginMutation(
        sampler.sample(owner)!,
        RefreshDomain.profile,
      );
      expect(
        await lane.admitWrite(op, () async => PersistOutcome.unknown),
        PersistOutcome.quarantined,
      );
      expect(
        await lane.readEligible(op, () async => local.values[owner]),
        isNull,
      );
      owner = 'owner-b';
      session = _session(owner);
      sampler.onSdkEvent();
      expect((await repo.getLocal(owner))!.weightKg, 60);
      owner = 'owner-a';
      session = _session(owner);
      sampler.onSdkEvent();
      expect((await repo.getLocal(owner))!.weightKg, 70);
      expect(lane.isQuarantined(owner, RefreshDomain.profile), isFalse);
    },
  );

  test('app provider coordinates profile refresh', () async {
    final client = SupabaseClient('https://example.invalid', 'key');
    addTearDown(client.dispose);
    final session = _session('owner-a');
    final sampler = LiveDataViewSampler(() => session, () => 'owner-a');
    final lane = SharedOwnerDomainLane(sampler);
    final repo = UserProfileRepositoryImpl(
      _MemoryLocal(),
      _Remote(client)..result = _profile('owner-a', 80),
      sampler: sampler,
      lane: lane,
    );
    final container = ProviderContainer(
      overrides: [
        workoutRefreshHandlerProvider.overrideWithValue(null),
        refreshDataViewSamplerProvider.overrideWithValue(sampler),
        refreshOwnerDomainLaneProvider.overrideWithValue(lane),
        userProfileRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    final result = await container
        .read(appRefreshCoordinatorProvider)
        .refresh('owner-a');
    expect(result.outcome, CycleOutcome.complete);
    expect(
      result.domains[RefreshDomain.profile]!.publication,
      PublishOutcome.remote,
    );
  });
  test('reconciliation cannot overwrite a newer mutation', () async {
    final client = SupabaseClient('https://example.invalid', 'key');
    addTearDown(client.dispose);
    final local = _MemoryLocal()..values['owner-a'] = _profile('owner-a', 70);
    final session = _session('owner-a');
    final sampler = LiveDataViewSampler(() => session, () => 'owner-a');
    final lane = SharedOwnerDomainLane(sampler);
    final repo = UserProfileRepositoryImpl(
      local,
      _Remote(client),
      sampler: sampler,
      lane: lane,
    );
    final first = lane.beginMutation(
      sampler.sample('owner-a')!,
      RefreshDomain.profile,
    );
    expect(
      await lane.admitWrite(first, () async => PersistOutcome.unknown),
      PersistOutcome.quarantined,
    );
    local.readGate = Completer<void>();
    final staleRead = repo.getLocal('owner-a');
    await Future<void>.delayed(Duration.zero);
    final mutation = repo.cacheLocal(_profile('owner-a', 90).toEntity());
    local.readGate!.complete();
    await expectLater(staleRead, throwsA(isA<ProfileCustodyException>()));
    await mutation;
    expect(local.values['owner-a']!.weightKg, 90);
    expect((await repo.getLocal('owner-a'))!.weightKg, 90);
  });

  test('avatar completion from A1 cannot publish into B or A2', () async {
    final client = _SwitchClient();
    addTearDown(client.dispose);
    addTearDown(client.fakeAuth.events.close);
    final remote = _AvatarRemote(client);
    final repo = _AvatarRepository();
    final profile = _profile(
      'owner-a',
      70,
    ).toEntity().copyWith(avatarUrl: 'avatar-a');
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(client),
        currentUserProfileProvider.overrideWithValue(AsyncData(profile)),
        userProfileRemoteDataSourceProvider.overrideWithValue(remote),
        userProfileRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    final operation = container
        .read(avatarUploadProvider.notifier)
        .removeAvatar();
    await remote.started.future.timeout(const Duration(seconds: 2));
    client.fakeAuth.switchTo('owner-b');
    await Future<void>.delayed(Duration.zero);
    expect(container.read(avatarUploadProvider).hasAvatarUrlOverride, isFalse);
    await container.read(avatarUploadProvider.notifier).removeAvatar();
    expect(container.read(avatarUploadProvider).errorMessage, isNotNull);
    client.fakeAuth.switchTo('owner-a');
    await Future<void>.delayed(Duration.zero);
    remote.gate.completeError(StateError('delayed A1 error'));
    await operation;
    expect(container.read(avatarUploadProvider).errorMessage, isNull);
    expect(container.read(avatarUploadProvider).hasAvatarUrlOverride, isFalse);
    expect(repo.cached, isEmpty);
  });
}
