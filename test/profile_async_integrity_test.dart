// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/local/user_profile_local_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/models/user_profile_model.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/domain/repositories/user_profile_repository.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends Fake implements GoTrueClient {
  String userId = 'owner-a';
  Session? _session;

  @override
  Session get currentSession {
    if (_session?.user.id != userId) {
      _session = Session(
        accessToken: 'synthetic',
        tokenType: 'bearer',
        user: currentUser,
      );
    }
    return _session!;
  }

  @override
  Stream<AuthState> get onAuthStateChange => const Stream.empty();

  @override
  User get currentUser => User(
    id: userId,
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  );
}

class _Client extends SupabaseClient {
  final fakeAuth = _Auth();
  _Client()
    : super(
        'https://example.invalid',
        'test-key',
        httpClient: MockClient(
          (_) async => throw StateError('Unexpected network'),
        ),
        accessToken: () async => null,
      );
  @override
  GoTrueClient get auth => fakeAuth;
}

class _Local extends UserProfileLocalDataSource {
  bool exists = false;
  _Local() : super(DatabaseHelper.instance);
  @override
  Future<bool> hasProfile(String userId) async => exists;
  @override
  Future<UserProfileModel?> readDurableProfile(String userId) async => null;
}

class _Remote extends UserProfileRemoteDataSource {
  Object? fetchError;
  Object? updateError;
  Completer<void>? updateGate;
  int updates = 0;
  _Remote(super.client);
  @override
  Future<UserProfileModel?> getProfile(String userId) async {
    if (fetchError != null) throw fetchError!;
    return null;
  }

  @override
  Future<void> updateAvatarUrl(String userId, String? avatarUrl) async {
    updates++;
    await updateGate?.future;
    if (updateError != null) throw updateError!;
  }

  @override
  Future<void> deleteAvatarObject(String userId, {String? avatarUrl}) async {}
}

class _Repository extends Fake implements UserProfileRepository {
  final cached = <UserProfile>[];
  @override
  Future<void> cacheLocal(UserProfile profile) async {
    cached.add(profile);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'profile lookup preserves network failure for error/retry routing',
    () async {
      final client = _Client();
      addTearDown(client.dispose);
      final remote = _Remote(client)
        ..fetchError = const SocketException('offline');
      final sampler = LiveDataViewSampler(
        () => client.auth.currentSession,
        () => client.auth.currentUser?.id,
      );
      final repository = UserProfileRepositoryImpl(
        _Local(),
        remote,
        sampler: sampler,
        lane: SharedOwnerDomainLane(sampler),
      );
      await expectLater(
        repository.hasProfile('owner-a'),
        throwsA(isA<SocketException>()),
      );
      remote.fetchError = null;
      expect(await repository.hasProfile('owner-a'), isFalse);
    },
  );

  test('language initialization can finish after disposal', () async {
    final notifier = AppLanguageNotifier();
    notifier.dispose();
    await Future<void>.delayed(Duration.zero);
  });

  final profile = UserProfile(
    id: 'profile-a',
    userId: 'owner-a',
    weightKg: 70,
    heightCm: 175,
    legacyAge: 30,
    gender: 'male',
    avatarUrl: 'owner-a/avatar.jpg',
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  ProviderContainer container(
    _Client client,
    _Remote remote,
    _Repository repository,
  ) => ProviderContainer(
    overrides: [
      supabaseClientProvider.overrideWithValue(client),
      currentUserProfileProvider.overrideWithValue(AsyncData(profile)),
      userProfileRemoteDataSourceProvider.overrideWithValue(remote),
      userProfileRepositoryProvider.overrideWithValue(repository),
    ],
  );

  test(
    'avatar completion after provider disposal does not touch dead Ref/state',
    () async {
      final client = _Client();
      addTearDown(client.dispose);
      final remote = _Remote(client)..updateGate = Completer<void>();
      final scope = container(client, remote, _Repository());
      final notifier = scope.read(avatarUploadProvider.notifier);
      final operation = notifier.removeAvatar();
      await Future<void>.delayed(Duration.zero);
      scope.dispose();
      remote.updateGate!.complete();
      await expectLater(operation, completes);
    },
  );

  test(
    'failed avatar removal preserves prior display and reports failure',
    () async {
      final client = _Client();
      addTearDown(client.dispose);
      final remote = _Remote(client)
        ..updateError = const PostgrestException(message: 'offline');
      final repository = _Repository();
      final scope = container(client, remote, repository);
      addTearDown(scope.dispose);
      await scope.read(avatarUploadProvider.notifier).removeAvatar();
      final state = scope.read(avatarUploadProvider);
      expect(state.errorMessage, isNotNull);
      expect(state.resolveAvatarUrl(profile.avatarUrl), profile.avatarUrl);
      expect(repository.cached, isEmpty);
    },
  );

  test('duplicate avatar actions share the in-flight operation', () async {
    final client = _Client();
    addTearDown(client.dispose);
    final remote = _Remote(client)..updateGate = Completer<void>();
    final scope = container(client, remote, _Repository());
    addTearDown(scope.dispose);
    final notifier = scope.read(avatarUploadProvider.notifier);
    final first = notifier.removeAvatar();
    final second = notifier.removeAvatar();
    await Future<void>.delayed(Duration.zero);
    remote.updateGate!.complete();
    await Future.wait([first, second]);
    expect(remote.updates, 1);
  });
}
