// ignore_for_file: depend_on_referenced_packages
import 'package:fitness_exercise_application/app/app.dart';
import 'package:fitness_exercise_application/core/providers/local_date_provider.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/app/notification_navigation.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/forgot/reset_password_form_card.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_screen_body.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_validators.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/shell_minimize_dock_host.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:image_picker/image_picker.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/storage/database_helper.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_sanitizer.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/local/user_profile_local_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/models/user_profile_model.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_form_controller.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_sticky_action_dock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'kinetic_goal_screen_test.dart' as goals;

String source(String path) => File(path).readAsStringSync();
User owner() => User(
  id: 'owner',
  appMetadata: {},
  userMetadata: {},
  aud: 'authenticated',
  createdAt: '2026-01-01T00:00:00Z',
);
UserProfile profile() => UserProfile(
  id: 'profile',
  userId: 'owner',
  weightKg: 70,
  heightCm: 175,
  dateOfBirth: DateTime(1995, 3, 17),
  gender: 'male',
  createdAt: DateTime(2020),
  updatedAt: DateTime(2021),
  avatarUrl: 'old-avatar',
);
UserGoal goal([double target = 42]) => UserGoal(
  id: 'goal',
  userId: 'owner',
  goalType: GoalType.distance,
  targetValue: target,
  period: GoalPeriod.monthly,
  createdAt: DateTime(2020),
  updatedAt: DateTime(2026),
);

class Auth extends Fake implements GoTrueClient {
  Auth({User? user}) : _user = user ?? owner();

  final User _user;
  late final Session _session = Session(
    accessToken: 'token-${_user.id}',
    tokenType: 'bearer',
    user: _user,
  );

  @override
  User get currentUser => _user;

  @override
  Session get currentSession => _session;
}

class Client extends SupabaseClient {
  Client(MockClient transport)
    : super(
        'https://example.invalid',
        'key',
        httpClient: transport,
        accessToken: () async => null,
      );
  final Auth _auth = Auth();
  @override
  GoTrueClient get auth => _auth;
}

class Local extends UserProfileLocalDataSource {
  Local(this.value) : super(DatabaseHelper.instance);
  UserProfileModel? value;
  @override
  Future<Future<void> Function()> captureProfileRollback(String userId) async {
    final previous = value;
    return () async {
      value = previous;
    };
  }

  @override
  Future<UserProfileModel?> getProfile(String userId) async => value;
  @override
  Future<void> insertProfile(UserProfileModel profile) async {
    value = profile;
  }

  @override
  Future<void> updateProfile(UserProfileModel profile) async {
    value = profile;
  }

  @override
  Future<void> deleteProfile(String userId) async {
    value = null;
  }

  @override
  Future<bool> hasProfile(String userId) async => value != null;
}

class Remote extends UserProfileRemoteDataSource {
  Remote(super.client);
  @override
  Future<void> createProfile(UserProfileModel profile) async =>
      throw const SocketException('offline');
  @override
  Future<void> updateProfile(UserProfileModel profile) async =>
      throw const SocketException('offline');
}

class DelayedGoal extends goals.FakeUserGoalNotifier {
  DelayedGoal(Future<UserGoal?> future) {
    state = const AsyncLoading();
    future.then(
      (value) {
        if (mounted) state = AsyncData(value);
      },
      onError: (Object e, StackTrace s) {
        if (mounted) state = AsyncError(e, s);
      },
    );
  }
}

class NavAuth extends Fake implements GoTrueClient {
  Session? session;
  final events = StreamController<AuthState>.broadcast();
  @override
  Session? get currentSession => session;
  @override
  User? get currentUser => session?.user;
  @override
  Stream<AuthState> get onAuthStateChange => events.stream;
}

class NavClient extends Fake implements SupabaseClient {
  final authStub = NavAuth();
  @override
  GoTrueClient get auth => authStub;
}

class Picker extends ImagePicker {
  int calls = 0;
  Object? error;
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    calls++;
    if (error != null) throw error!;
    return null;
  }
}

class Workouts extends WorkoutList {
  @override
  Future<List<WorkoutSession>> build() async => [];
}

class SqlDatabase extends Fake implements Database, Transaction {
  Map<String, Object?>? row;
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
  }) async => row == null ? [] : [Map.of(row!)];
  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    row = Map.of(values);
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
    if (row == null) return 0;
    row!.addAll(values);
    return 1;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    row = null;
    return 1;
  }

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction txn) action, {
    bool? exclusive,
  }) => action(this);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.invalid',
      publishableKey: 'test-key',
      httpClient: MockClient(
        (request) async => http.Response(
          jsonEncode(owner().toJson()),
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        ),
      ),
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
      ),
    );
  });
  tearDownAll(() async => Supabase.instance.dispose());
  setUp(
    () => SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'vi'}),
  );

  for (final scenario in [
    (stage: 'upload', avatar: null),
    (stage: 'profile', avatar: null),
    (stage: 'upload', avatar: 'old-avatar'),
    (stage: 'profile', avatar: 'old-avatar'),
  ]) {
    final stage = scenario.stage;
    final previousAvatar = scenario.avatar;
    test(
      'R3 A1-23 failed $stage previous=$previousAvatar restores avatar preview and localized error',
      () async {
        final client = NavClient();
        client.authStub.session = Session(
          accessToken: 'test',
          tokenType: 'bearer',
          user: owner(),
        );
        addTearDown(client.authStub.events.close);
        final remote = _AvatarFailureRemote(stage);
        final container = ProviderContainer(
          overrides: [
            supabaseClientProvider.overrideWithValue(client),
            currentUserProfileProvider.overrideWithValue(
              AsyncData(profile().copyWith(avatarUrl: previousAvatar)),
            ),
            userProfileRemoteDataSourceProvider.overrideWithValue(remote),
            userProfileRepositoryProvider.overrideWithValue(
              UserProfileRepositoryImpl(Local(null), remote),
            ),
            avatarUploadProvider.overrideWith(
              (ref) => AvatarUploadNotifier(
                ref,
                picker: _BytesPicker(),
                isIOS: false,
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container
            .read(avatarUploadProvider.notifier)
            .pickAndUpload(ImageSource.gallery);
        final state = container.read(avatarUploadProvider);
        expect(state.localAvatarBytesOverride, isNull);
        expect(state.localAvatarPathOverride, isNull);
        expect(state.resolveAvatarUrl(previousAvatar), previousAvatar);
        expect(state.errorMessage, contains('Không thể'));
        expect(state.isUploading, isFalse);
        await container.read(avatarUploadProvider.notifier).removeAvatar();
        expect(
          container.read(currentAvatarDisplayProvider).hasAvatar,
          previousAvatar != null,
        );
      },
    );
  }
  for (final callbackFirst in [false, true]) {
    testWidgets(
      'R3 A1-14 cold launch survives missing Navigator and deduplicates callback=$callbackFirst',
      (tester) async {
        final plugin = _LaunchPlugin(callbackFirst);
        final service = NotificationService.forTesting(
          notifications: plugin,
          deviceTimezone: () async => 'Asia/Ho_Chi_Minh',
        );
        final client = NavClient();
        addTearDown(client.authStub.events.close);
        final container = ProviderContainer(
          overrides: [
            supabaseClientProvider.overrideWithValue(client),
            hasUserProfileProvider('owner').overrideWith((_) async => true),
          ],
        );
        addTearDown(container.dispose);
        final received = <String>[];
        await service.initialize(
          onNavigate: (payload) {
            received.add(payload);
            navigateFromNotification(payload, container: container);
          },
        );
        if (!callbackFirst) plugin.tap!(_LaunchPlugin.response);
        await service.initialize();
        expect(plugin.launchReads, 1);
        expect(received, ['open_goal']);
        expect(
          container.read(pendingNotificationDestinationProvider),
          AppRouteNames.goal,
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              navigatorKey: aetronNavigatorKey,
              home: const Text('Auth'),
              routes: {AppRouteNames.goal: (_) => const Text('Goal opened')},
            ),
          ),
        );
        consumePendingNotificationDestination(container);
        expect(
          container.read(pendingNotificationDestinationProvider),
          AppRouteNames.goal,
        );
        client.authStub.session = Session(
          accessToken: 'ready',
          tokenType: 'bearer',
          user: owner(),
        );
        await container.read(hasUserProfileProvider('owner').future);
        consumePendingNotificationDestination(container);
        await tester.pumpAndSettle();
        expect(find.text('Goal opened'), findsOneWidget);
        expect(container.read(pendingNotificationDestinationProvider), isNull);
        consumePendingNotificationDestination(container);
        expect(aetronNavigatorKey.currentState!.canPop(), isTrue);
      },
    );
  }
  test(
    'R3 A1-22 timezone refresh changes schedule location after background zone switch',
    () async {
      var name = 'Asia/Ho_Chi_Minh';
      final service = NotificationService.forTesting(
        notifications: _LaunchPlugin(false),
        deviceTimezone: () async => name,
      );
      await service.refreshLocalTimezone();
      expect(tz.local.name, name);
      name = 'America/New_York';
      await service.refreshLocalTimezone();
      expect(tz.local.name, name);
      expect(
        tz.TZDateTime(tz.local, 2026, 12, 14, 8).timeZoneOffset,
        const Duration(hours: -5),
      );
      name = 'Asia/Ho_Chi_Minh';
      await service.refreshLocalTimezone();
    },
  );
  test(
    'R3 A1-22 timezone query failure retains the previous valid zone',
    () async {
      var fail = false;
      final service = NotificationService.forTesting(
        notifications: _LaunchPlugin(false),
        deviceTimezone: () async {
          if (fail) throw PlatformException(code: 'unavailable');
          return 'Asia/Ho_Chi_Minh';
        },
      );
      await service.refreshLocalTimezone();
      fail = true;
      await service.refreshLocalTimezone();
      expect(tz.local.name, 'Asia/Ho_Chi_Minh');
    },
  );
  test('R3 A1-15 zero-row profile update throws and rolls back', () async {
    final local = Local(UserProfileModel.fromEntity(profile()));
    final client = Client(
      MockClient(
        (request) async => http.Response(
          'null',
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        ),
      ),
    );
    final repository = UserProfileRepositoryImpl(
      local,
      UserProfileRemoteDataSource(client),
    );
    await expectLater(
      repository.updateProfile(profile().copyWith(weightKg: 82)),
      throwsStateError,
    );
    expect(local.value!.weightKg, 70);
  });
  test('R3 A1-16 failed PATCH rollback preserves newer GET cache V2', () async {
    final database = SqlDatabase();
    final local = UserProfileLocalDataSource(
      DatabaseHelper.instance,
      database: database,
    );
    await local.insertProfile(UserProfileModel.fromEntity(profile()));
    final entered = Completer<void>(), release = Completer<void>();
    final client = Client(
      MockClient((request) async {
        if (request.method == 'PATCH') {
          entered.complete();
          await release.future;
          return http.Response(
            '{"message":"offline","code":"XX"}',
            500,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        return http.Response(
          jsonEncode({...database.row!, 'weight_kg': 77}),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    final repository = UserProfileRepositoryImpl(
      local,
      UserProfileRemoteDataSource(client),
    );
    final patch = repository.updateProfile(profile().copyWith(weightKg: 82));
    final failure = expectLater(patch, throwsA(isA<PostgrestException>()));
    await entered.future;
    final v2 = await repository.fetchRemote('owner');
    await repository.cacheLocal(v2!);
    release.complete();
    await failure;
    expect((await local.getProfile('owner'))!.weightKg, 77);
  });
  for (final createFirst in [false, true]) {
    for (final firstSucceeds in [false, true]) {
      for (final secondSucceeds in [false, true]) {
        for (final reverse in [false, true]) {
          for (final getV2 in [false, true]) {
            test(
              'R3b profile create=$createFirst success=$firstSucceeds/$secondSucceeds '
              'reverse=$reverse GET=$getV2 preserves confirmed cache',
              () async {
                final database = SqlDatabase();
                final local = UserProfileLocalDataSource(
                  DatabaseHelper.instance,
                  database: database,
                );
                await local.insertProfile(
                  UserProfileModel.fromEntity(profile()),
                );
                final entered = [Completer<void>(), Completer<void>()];
                final release = [Completer<void>(), Completer<void>()];
                var index = 0;
                final repository = UserProfileRepositoryImpl(
                  local,
                  UserProfileRemoteDataSource(
                    Client(
                      MockClient((request) async {
                        if (request.method == 'GET') {
                          return http.Response(
                            jsonEncode({
                              ...database.row!,
                              'weight_kg': 77,
                              'avatar_url': null,
                            }),
                            200,
                            headers: {'content-type': 'application/json'},
                            request: request,
                          );
                        }
                        final call = index++;
                        entered[call].complete();
                        await release[call].future;
                        final success = call == 0
                            ? firstSucceeds
                            : secondSucceeds;
                        return http.Response(
                          success
                              ? '{"user_id":"owner"}'
                              : '{"message":"offline","code":"XX"}',
                          success ? 200 : 500,
                          headers: {'content-type': 'application/json'},
                          request: request,
                        );
                      }),
                    ),
                  ),
                );
                Future<void> observe(Future<void> write, bool success) =>
                    success
                    ? write
                    : expectLater(write, throwsA(isA<PostgrestException>()));
                final aProfile = profile().copyWith(weightKg: 82);
                final a = observe(
                  createFirst
                      ? repository.createProfile(aProfile)
                      : repository.updateProfile(aProfile),
                  firstSucceeds,
                );
                await entered[0].future;
                final b = observe(
                  repository.updateProfile(profile().copyWith(weightKg: 90)),
                  secondSucceeds,
                );
                await entered[1].future;
                if (getV2) {
                  await repository.getProfile('owner');
                  // Wait for the actual background GET to reach the local row.
                  for (
                    var i = 0;
                    i < 50 && database.row!['weight_kg'] != 77;
                    i++
                  ) {
                    await Future<void>.delayed(Duration.zero);
                  }
                  expect(database.row!['weight_kg'], 77);
                }
                final writes = [a, b];
                final order = reverse ? [1, 0] : [0, 1];
                for (final call in order) {
                  release[call].complete();
                  await writes[call];
                }
                final expected = getV2
                    ? 77
                    : secondSucceeds
                    ? 90
                    : firstSucceeds
                    ? 82
                    : 70;
                expect((await local.getProfile('owner'))!.weightKg, expected);
                expect(database.row!['weight_kg'], expected);
              },
            );
          }
        }
      }
    }
  }
  for (final period in GoalPeriod.values) {
    test('R3 A1-21 $period progress rolls over with local date', () async {
      var date = DateTime.now();
      final container = ProviderContainer(
        overrides: [
          localDateClockProvider.overrideWithValue(() => date),
          userGoalProvider.overrideWith(
            (ref) => goals.FakeUserGoalNotifier()
              ..state = AsyncData(
                UserGoal(
                  id: 'g',
                  userId: 'owner',
                  goalType: GoalType.workouts,
                  targetValue: 10,
                  period: period,
                  createdAt: date,
                  updatedAt: date,
                ),
              ),
          ),
          workoutListProvider.overrideWith(() => _RolloverWorkouts(date)),
        ],
      );
      addTearDown(container.dispose);
      await container.read(workoutListProvider.future);
      expect(container.read(goalProgressProvider)!.current, 1);
      date = period == GoalPeriod.weekly
          ? DateTime(date.year, date.month, date.day + 8 - date.weekday)
          : DateTime(date.year, date.month + 1, 1);
      container.read(localDateProvider.notifier).refresh();
      expect(container.read(goalProgressProvider)!.current, 0);
    });
  }
  test('R3 A1-14 cold launch capture and A1-22 timezone refresh are wired', () {
    expect(
      source('lib/core/services/notification_service.dart'),
      contains('getNotificationAppLaunchDetails'),
    );
    expect(
      source('lib/core/services/notification_service.dart'),
      contains('refreshLocalTimezone'),
    );
    expect(source('lib/app/app.dart'), contains('refreshLocalTimezone'));
  });
  test(
    'S3-01 standalone recovery supplies completion and reset has auth fallback',
    () {
      expect(
        source('lib/features/auth/presentation/screens/login_screen.dart'),
        contains('onPasswordUpdated:'),
      );
      expect(
        source(
          'lib/features/auth/presentation/screens/reset_password_screen.dart',
        ),
        contains('AppRouteNames.auth'),
      );
    },
  );
  test('S3-02 observer lives outside replaceable home route', () {
    expect(
      source('lib/app/app.dart'),
      isNot(contains('home: const NotificationLifecycleObserver')),
    );
  });
  test(
    'S3-03 notification destination is queued and consumed through auth',
    () {
      expect(
        source('lib/app/notification_navigation.dart'),
        contains('hasUserProfileProvider'),
      );
      expect(
        source('lib/features/auth/presentation/screens/auth_wrapper.dart'),
        contains('pendingNotificationDestinationProvider'),
      );
      expect(source('lib/app/app.dart'), contains('currentSession'));
    },
  );
  testWidgets(
    'S3-04 delayed goal cannot save defaults and hydrates loaded target',
    (tester) async {
      goals.setLogicalViewport(tester, const Size(390, 844));
      final response = Completer<UserGoal?>();
      final notifier = DelayedGoal(response.future);
      await tester.pumpWidget(
        goals.createGoalScreenTestHarness(goalNotifier: notifier),
      );
      await tester.pump();
      expect(find.byType(KineticGoalSkeletonView), findsOneWidget);
      expect(find.byType(KineticShimmerHost), findsOneWidget);
      expect(find.byType(KineticActivitySpinner), findsNothing);
      expect(find.byType(GoalScreenBody), findsNothing);
      expect(
        tester
            .widget<GoalStickyActionDock>(find.byType(GoalStickyActionDock))
            .isBusy,
        isTrue,
      );
      response.complete(goal());
      await tester.pump();
      await tester.pump();
      final dock = tester.widget<GoalStickyActionDock>(
        find.byType(GoalStickyActionDock),
      );
      expect(dock.period, GoalPeriod.monthly);
      expect(dock.targetValue, 42);
    },
  );
  for (final operation in ['save', 'delete']) {
    for (final staleError in [false, true]) {
      test(
        'S3-05 delayed GET ${staleError ? 'error' : 'data'} cannot overwrite $operation',
        () async {
          final entered = Completer<void>();
          final response = Completer<http.Response>();
          late http.Request getRequest;
          final client = Client(
            MockClient((request) async {
              if (request.method == 'GET') {
                getRequest = request;
                if (!entered.isCompleted) entered.complete();
                return response.future;
              }
              return http.Response('', 204, request: request);
            }),
          );
          final notifier = UserGoalNotifier(client);
          addTearDown(notifier.dispose);
          await entered.future;
          if (operation == 'save') {
            await notifier.saveGoal(goal(64));
          } else {
            await notifier.deleteGoal();
          }
          response.complete(
            http.Response(
              staleError
                  ? '{}'
                  : jsonEncode({
                      ...goal(12).toMap(),
                      'id': 'old',
                      'created_at': '2020-01-01T00:00:00Z',
                    }),
              staleError ? 400 : 200,
              request: getRequest,
              headers: {'content-type': 'application/json'},
            ),
          );
          await Future<void>.delayed(Duration.zero);
          expect(notifier.state.hasError, isFalse);
          expect(
            notifier.state.valueOrNull?.targetValue,
            operation == 'save' ? 64 : null,
          );
        },
      );
    }
  }
  for (final pair in [
    (3, 3.0, false),
    (3, 4.0, true),
    (8, 2.0, true),
    (8, 3.0, false),
    (5, 12.0, false),
  ]) {
    test(
      'S3-06 builder enforces converted height bounds ${pair.$1} ft ${pair.$2} in',
      () {
        final fields = ProfileSetupFieldBundle(initialDisplayName: 'Athlete');
        addTearDown(fields.dispose);
        fields.populate(profile(), false);
        fields.heightFeet.text = '${pair.$1}';
        fields.heightInches.text = '${pair.$2}';
        UserProfile build() => fields.buildUserProfile(
          user: owner(),
          existing: profile(),
          useMetricUnits: false,
          gender: 'male',
        );
        if (pair.$3) {
          expect(build, returnsNormally);
        } else {
          expect(build, throwsFormatException);
        }
      },
    );
  }
  test('S3-07 weight and gender changes preserve exact original DOB', () {
    final old = profile();
    final fields = ProfileSetupFieldBundle(initialDisplayName: 'Athlete');
    addTearDown(fields.dispose);
    fields.populate(old, true);
    fields.weight.text = '72';
    expect(
      fields
          .buildUserProfile(
            user: owner(),
            existing: old,
            useMetricUnits: true,
            gender: 'female',
          )
          .dateOfBirth,
      old.dateOfBirth,
    );
    fields.age.text = '24';
    expect(
      fields
          .buildUserProfile(
            user: owner(),
            existing: old,
            useMetricUnits: true,
            gender: 'female',
          )
          .dateOfBirth,
      isNot(old.dateOfBirth),
    );
  });
  for (final create in [true, false]) {
    test(
      'S3-08 offline ${create ? 'create' : 'update'} rolls cache back exactly',
      () async {
        final original = create ? null : UserProfileModel.fromEntity(profile());
        final local = Local(original);
        final client = Client(MockClient((_) async => http.Response('', 204)));
        final repository = UserProfileRepositoryImpl(local, Remote(client));
        final changed = profile().copyWith(
          weightKg: 82,
          updatedAt: DateTime(2026),
        );
        await expectLater(
          create
              ? repository.createProfile(changed)
              : repository.updateProfile(changed),
          throwsA(isA<SocketException>()),
        );
        expect(local.value, original);
        expect(await local.hasProfile('owner'), !create);
      },
    );
  }
  test('S3-09 limited photos is accepted without full-access demand', () {
    final avatar = source(
      'lib/features/profile/presentation/providers/avatar_providers.dart',
    );
    expect(avatar, contains('ps.isAuth || ps == PermissionState.limited'));
    expect(avatar, isNot(contains('Cần toàn quyền truy cập ảnh')));
  });
  for (final isVi in [true, false]) {
    test(
      'S3-14 localized rate limit, network, session and unknown login errors $isVi',
      () {
        for (final raw in [
          'Too many requests',
          'Network timeout',
          'Invalid session',
          'Unrecognized safe error',
        ]) {
          final message = mapLoginAuthError(raw, isVi: isVi);
          expect(message, isNot(raw));
          expect(
            message,
            isVi ? contains(RegExp('[à-ỹ]')) : isNot(contains(RegExp('[à-ỹ]'))),
          );
        }
      },
    );
  }
  test(
    'S3-15 both languages cover all permission keys and valid plist syntax',
    () async {
      final keys = <String>{
        for (final path in [
          'ios/Runner/Info.plist',
          'ios/Runner/FieldInfo.plist',
        ])
          ...RegExp(
            r'<key>(NS\w+UsageDescription)</key>',
          ).allMatches(source(path)).map((m) => m[1]!),
      };
      final entryPattern = RegExp(r'^"[^"]+"\s*=\s*"(?:[^"\\]|\\.)*";$');
      for (final lang in ['en', 'vi']) {
        final path = 'ios/Runner/$lang.lproj/InfoPlist.strings';
        expect(File(path).existsSync(), isTrue);
        for (final key in keys) {
          expect(source(path), contains('"$key"'));
        }
        for (final rawLine in File(path).readAsLinesSync()) {
          final line = rawLine.trim();
          if (line.isEmpty || line.startsWith('//')) continue;
          expect(entryPattern.hasMatch(line), isTrue, reason: '$path: $line');
        }
        if (Platform.isMacOS) {
          final lint = await Process.run('plutil', ['-lint', path]);
          expect(lint.exitCode, 0, reason: '${lint.stdout}${lint.stderr}');
        }
      }
      if (Platform.isMacOS) {
        expect(
          (await Process.run('plutil', [
            '-lint',
            'ios/Runner.xcodeproj/project.pbxproj',
          ])).exitCode,
          0,
        );
      }
    },
  );
  test('S3-16 shell has explicit Profile scroll-to-top boundary', () {
    expect(
      source('lib/features/shell/presentation/screens/main_shell.dart'),
      contains('profileScrollController'),
    );
    expect(
      source('lib/features/profile/presentation/screens/profile_screen.dart'),
      contains('widget.scrollController'),
    );
  });
  for (final standalone in [true, false]) {
    testWidgets(
      'S3-01 password success exits ${standalone ? 'standalone login' : 'callback-free reset'}',
      (tester) async {
        await tester.runAsync(() async {
          await Supabase.instance.client.auth.recoverSession(
            jsonEncode({
              'access_token': 'synthetic',
              'token_type': 'bearer',
              'user': owner().toJson(),
            }),
          );
        });
        if (standalone) {
          // Inject the recovery event without contacting a real auth service.
          // ignore: invalid_use_of_internal_member
          Supabase.instance.client.auth.notifyAllSubscribers(
            AuthChangeEvent.passwordRecovery,
          );
        }
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: KineticTheme.darkTheme,
              home: standalone
                  ? const LoginScreen()
                  : const ResetPasswordScreen(),
              routes: {
                AppRouteNames.auth: (_) =>
                    const Scaffold(body: Text('Auth destination')),
              },
            ),
          ),
        );
        await tester.pump();
        if (standalone) {
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
        }
        final card = tester.widget<ResetPasswordFormCard>(
          find.byType(ResetPasswordFormCard),
        );
        card.passwordController.text = 'Wind!5487Quartz';
        card.confirmPasswordController.text = 'Wind!5487Quartz';
        card.onSubmit();
        await tester.pump();
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Auth destination'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets('S3-02 route replacement retains production lifecycle observer', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConnectionProvider.overrideWith((_) => Stream.value(true)),
          workoutListProvider.overrideWith(Workouts.new),
          hasUserProfileProvider('owner').overrideWith((_) async => false),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pump();
    final observer = tester.state(find.byType(NotificationLifecycleObserver));
    aetronNavigatorKey.currentState!.pushNamedAndRemoveUntil<void>(
      AppRouteNames.login,
      (_) => false,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester.state(find.byType(NotificationLifecycleObserver)),
      same(observer),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final payload in ['open_goal', 'open_activity']) {
    testWidgets('S3-03 $payload waits for authenticated profile readiness', (
      tester,
    ) async {
      final destination = notificationRouteName(payload)!;
      final client = NavClient();
      addTearDown(client.authStub.events.close);
      final profileReady = Completer<bool>();
      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(client),
          hasUserProfileProvider(
            'owner',
          ).overrideWith((_) => profileReady.future),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            navigatorKey: aetronNavigatorKey,
            home: const Text('Start'),
            routes: {
              AppRouteNames.auth: (_) => const Text('Auth gate'),
              destination: (_) => const Text('Protected goal'),
            },
          ),
        ),
      );
      navigateFromNotification(payload);
      await tester.pumpAndSettle();
      expect(find.text('Auth gate'), findsOneWidget);
      expect(find.text('Protected goal'), findsNothing);
      expect(
        container.read(pendingNotificationDestinationProvider),
        destination,
      );
      final subscription = container.listen(
        hasUserProfileProvider('owner'),
        (_, next) {},
      );
      addTearDown(subscription.close);
      client.authStub.session = Session(
        accessToken: 'synthetic',
        tokenType: 'bearer',
        user: owner(),
      );
      consumePendingNotificationDestination(container);
      await tester.pump();
      expect(find.text('Protected goal'), findsNothing);
      profileReady.complete(true);
      await tester.pump();
      consumePendingNotificationDestination(container);
      await tester.pumpAndSettle();
      expect(find.text('Protected goal'), findsOneWidget);
      expect(container.read(pendingNotificationDestinationProvider), isNull);
      consumePendingNotificationDestination(container);
      await tester.pump();
      expect(find.text('Protected goal'), findsOneWidget);
    });
  }
  testWidgets(
    'S3-03 permanent observer clears pending notification on signed-out event',
    (tester) async {
      final client = NavClient();
      addTearDown(client.authStub.events.close);
      final container = ProviderContainer(
        overrides: [supabaseClientProvider.overrideWithValue(client)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: NotificationLifecycleObserver(child: Text('App')),
          ),
        ),
      );
      await tester.pump();
      container.read(pendingNotificationDestinationProvider.notifier).state =
          AppRouteNames.goal;
      client.authStub.events.add(
        const AuthState(AuthChangeEvent.signedOut, null),
      );
      await tester.pump();
      expect(container.read(pendingNotificationDestinationProvider), isNull);
    },
  );
  testWidgets(
    'S3-04 delayed goal never overwrites edits and load error offers retry',
    (tester) async {
      goals.setLogicalViewport(tester, const Size(390, 844));
      final response = Completer<UserGoal?>();
      final notifier = DelayedGoal(response.future);
      await tester.pumpWidget(
        goals.createGoalScreenTestHarness(goalNotifier: notifier),
      );
      await tester.pump();
      expect(find.byType(KineticGoalSkeletonView), findsOneWidget);
      expect(find.byType(KineticShimmerHost), findsOneWidget);
      expect(find.byType(KineticActivitySpinner), findsNothing);
      expect(find.byType(GoalScreenBody), findsNothing);
      response.complete(goal());
      await tester.pump();
      await tester.pump();
      tester
          .widget<GoalScreenBody>(find.byType(GoalScreenBody))
          .onSelectPreset(50);
      await tester.pump();
      expect(
        tester
            .widget<GoalStickyActionDock>(find.byType(GoalStickyActionDock))
            .targetValue,
        50,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      final failure = Completer<UserGoal?>();
      final failedNotifier = DelayedGoal(failure.future);
      await tester.pumpWidget(
        goals.createGoalScreenTestHarness(goalNotifier: failedNotifier),
      );
      await tester.pump();
      failure.completeError(StateError('offline'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Không thể tải mục tiêu'), findsOneWidget);
      expect(
        tester
            .widget<GoalStickyActionDock>(find.byType(GoalStickyActionDock))
            .isBusy,
        isTrue,
      );
      tester
          .widget<KineticStatePanel>(find.byType(KineticStatePanel))
          .onRetry!();
      await tester.pump();
      await tester.pump();
      expect(find.text('Không thể tải mục tiêu'), findsNothing);
    },
  );
  test('S3-06 form uses the same converted metric boundary pairs', () {
    for (final pair in [
      (3, 3.0, false),
      (3, 4.0, true),
      (8, 2.0, true),
      (8, 3.0, false),
      (5, 11.0, true),
      (5, 11.5, false),
    ]) {
      expect(
        validateImperialHeight('${pair.$1}', '${pair.$2}', true) == null,
        pair.$3,
      );
    }
  });
  for (final language in [AppLanguage.vi, AppLanguage.en]) {
    test(
      'S3-09 limited photos reaches picker, cancel is clean, unknown error localized $language',
      () async {
        SharedPreferences.setMockInitialValues({
          kAppLanguagePrefKey: language.name,
        });
        final client = NavClient();
        client.authStub.session = Session(
          accessToken: 'synthetic',
          tokenType: 'bearer',
          user: owner(),
        );
        addTearDown(client.authStub.events.close);
        final picker = Picker();
        const channel = MethodChannel('com.fluttercandies/photo_manager');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              channel,
              (call) async => PermissionState.limited.index,
            );
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null),
        );
        final container = ProviderContainer(
          overrides: [
            supabaseClientProvider.overrideWithValue(client),
            currentUserProfileProvider.overrideWithValue(AsyncData(profile())),
            appLanguageProvider.overrideWith(
              (_) => AppLanguageNotifier()..state = language,
            ),
            avatarUploadProvider.overrideWith(
              (ref) => AvatarUploadNotifier(ref, picker: picker, isIOS: true),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container
            .read(avatarUploadProvider.notifier)
            .pickAndUpload(ImageSource.gallery);
        expect(picker.calls, 1);
        expect(container.read(avatarUploadProvider).errorMessage, isNull);
        expect(container.read(avatarUploadProvider).isUploading, isFalse);
        picker.error = StateError('Unknown plugin failure');
        await container
            .read(avatarUploadProvider.notifier)
            .pickAndUpload(ImageSource.gallery);
        expect(
          container.read(avatarUploadProvider).errorMessage,
          language == AppLanguage.vi
              ? contains('Không thể')
              : contains('Could not'),
        );
      },
    );
    test(
      'S3-14 forgot-password fallback and common errors respect $language',
      () {
        for (final raw in [
          'Too many requests',
          'Network timeout',
          'Invalid session',
          'Unrecognized error',
        ]) {
          final result = mapForgotPasswordAuthError(
            raw,
            isVi: language == AppLanguage.vi,
          );
          expect(result, isNot(raw));
          expect(
            result,
            language == AppLanguage.vi
                ? contains(RegExp('[à-ỹ]'))
                : isNot(contains(RegExp('[à-ỹ]'))),
          );
        }
      },
    );
  }
  for (final native in [false, true]) {
    testWidgets(
      'S3-16 ${native ? 'native' : 'fallback'} active Profile retap scrolls owned controller to top',
      (tester) async {
        tester.view.physicalSize = const Size(390, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appConnectionProvider.overrideWith((_) => Stream.value(true)),
              workoutListProvider.overrideWith(Workouts.new),
              recoverableInterruptedSessionProvider.overrideWith(
                (_) async => null,
              ),
              userGoalProvider.overrideWith((_) => UserGoalNotifier(null)),
              currentUserProfileProvider.overrideWithValue(
                AsyncData(profile()),
              ),
              currentAvatarDisplayProvider.overrideWithValue(
                const AvatarDisplayState(),
              ),
              metricUnitsPreferenceProvider.overrideWith((_) async => true),
            ],
            child: MaterialApp(
              theme: KineticTheme.darkTheme,
              home: const MainShell(initialIndex: 4),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final screen = tester.widget<ProfileScreen>(find.byType(ProfileScreen));
        final controller = screen.scrollController!;
        expect(controller.position.maxScrollExtent, greaterThan(0));
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pump();
        expect(controller.offset, greaterThan(0));
        final host = tester.widget<ShellMinimizeDockHost>(
          find.byType(ShellMinimizeDockHost),
        );
        if (native) {
          host.onNativeChanged(4);
        } else {
          host.onChanged(4);
        }
        await tester.pumpAndSettle();
        expect(controller.offset, 0);
      },
    );
  }

  test(
    'S3-08 real local datasource restores raw legacy row and deletes failed create',
    () async {
      final database = SqlDatabase();
      final local = UserProfileLocalDataSource(
        DatabaseHelper.instance,
        database: database,
      );
      final client = Client(
        MockClient((request) async => http.Response('', 204, request: request)),
      );
      final repository = UserProfileRepositoryImpl(local, Remote(client));
      final snapshot = <String, Object?>{
        'id': 'legacy-profile',
        'user_id': 'owner',
        'weight_kg': 70.0,
        'height_m': 1.753,
        'height_cm': 175.0,
        'age': 27,
        'date_of_birth': '1995-03-17',
        'gender': 'male',
        'avatar_url': 'old-avatar',
        'created_at': '2020-01-01T03:04:05.678Z',
        'updated_at': '2021-02-03T04:05:06.789Z',
      };
      database.row = Map.of(snapshot);
      await expectLater(
        repository.updateProfile(profile().copyWith(weightKg: 82)),
        throwsA(isA<SocketException>()),
      );
      expect(database.row, snapshot);
      expect(
        (await local.getProfile('owner'))?.updatedAt,
        DateTime.parse(snapshot['updated_at']! as String),
      );
      expect(await local.hasProfile('owner'), isTrue);
      database.row = null;
      await expectLater(
        repository.createProfile(profile()),
        throwsA(isA<SocketException>()),
      );
      expect(database.row, isNull);
      expect(await local.hasProfile('owner'), isFalse);
      expect(await local.getProfile('owner'), isNull);
    },
  );
  test('S3-07 legacy profile without DOB receives an approximate date', () {
    final old = profile().copyWith(dateOfBirth: null, legacyAge: 30);
    final fields = ProfileSetupFieldBundle(initialDisplayName: 'Athlete');
    addTearDown(fields.dispose);
    fields.populate(old, true);
    final updated = fields.buildUserProfile(
      user: owner(),
      existing: old,
      useMetricUnits: true,
      gender: 'male',
    );
    expect(updated.dateOfBirth, approximateDateOfBirth(30));
  });
  test(
    'S3-03 cached profile data cannot bypass an in-flight readiness refresh',
    () async {
      final client = NavClient();
      client.authStub.session = Session(
        accessToken: 'synthetic',
        tokenType: 'bearer',
        user: owner(),
      );
      addTearDown(client.authStub.events.close);
      Future<bool> response = Future.value(true);
      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(client),
          hasUserProfileProvider('owner').overrideWith((_) => response),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        hasUserProfileProvider('owner'),
        (_, next) {},
      );
      addTearDown(subscription.close);
      await container.read(hasUserProfileProvider('owner').future);
      expect(notificationUserIsReady(container), isTrue);
      final refresh = Completer<bool>();
      response = refresh.future;
      container.invalidate(hasUserProfileProvider('owner'));
      expect(container.read(hasUserProfileProvider('owner')).isLoading, isTrue);
      expect(notificationUserIsReady(container), isFalse);
      refresh.complete(false);
      await container.read(hasUserProfileProvider('owner').future);
      expect(notificationUserIsReady(container), isFalse);
    },
  );
}

class _RolloverWorkouts extends WorkoutList {
  _RolloverWorkouts(this.date);
  final DateTime date;
  @override
  Future<List<WorkoutSession>> build() async => [
    WorkoutSession(
      id: 'period-row',
      userId: 'owner',
      activityType: 'walking',
      startedAt: date,
      endedAt: date.add(const Duration(minutes: 10)),
      createdAt: date,
      durationSec: 600,
      distanceKm: 1,
      caloriesKcal: 30,
      steps: 1000,
      avgSpeedKmh: 6,
      mode: 'outdoor',
      routeMatchMetricsJson:
          '{"achievement_eligibility":{"version":1,"authority":"server","status":"legacy"}}',
    ),
  ];
}

class _BytesPicker extends ImagePicker {
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => XFile.fromData(
    Uint8List.fromList([255, 216, 255, 0]),
    name: 'avatar.jpg',
  );
}

class _AvatarFailureRemote extends UserProfileRemoteDataSource {
  _AvatarFailureRemote(this.stage)
    : super(
        Client(MockClient((r) async => http.Response('', 204, request: r))),
      );
  final String stage;
  @override
  Future<String> uploadAvatarBytes(String userId, Uint8List bytes) async {
    if (stage == 'upload') throw const StorageException('upload failed');
    return 'https://example.invalid/avatar.jpg';
  }

  @override
  Future<void> updateAvatarUrl(String userId, String? url) async =>
      throw const PostgrestException(message: 'profile update failed');
}

class _LaunchPlugin extends Fake implements FlutterLocalNotificationsPlugin {
  _LaunchPlugin(this.callbackFirst);
  final bool callbackFirst;
  int launchReads = 0;
  DidReceiveNotificationResponseCallback? tap;
  static const response = NotificationResponse(
    id: 101,
    payload: 'open_goal',
    notificationResponseType: NotificationResponseType.selectedNotification,
  );
  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    tap = onDidReceiveNotificationResponse;
    if (callbackFirst) tap!(response);
    return true;
  }

  @override
  Future<NotificationAppLaunchDetails?>
  getNotificationAppLaunchDetails() async {
    launchReads++;
    return const NotificationAppLaunchDetails(
      true,
      notificationResponse: response,
    );
  }
}
