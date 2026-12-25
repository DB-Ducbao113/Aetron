import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/app/bootstrap.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:fitness_exercise_application/features/onboarding/data/welcome_preferences.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_globe_orbit_screen.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_draw_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _TrackingBootstrap extends AppBootstrapService {
  _TrackingBootstrap(super.ref, this.hydratedUsers);

  final List<String> hydratedUsers;

  @override
  Future<void> hydrateUser(String userId) async {
    hydratedUsers.add(userId);
  }
}

class _TrackingWorkoutList extends WorkoutList {
  _TrackingWorkoutList(this.onBuild);

  final VoidCallback onBuild;

  @override
  Future<List<WorkoutSession>> build() async {
    onBuild();
    return const <WorkoutSession>[];
  }
}

class _MemoryWelcomeStore implements WelcomePreferenceStore {
  @override
  Future<void> markSeen() async {}

  @override
  Future<bool> wasSeen() async => false;
}

class _MemoryGotrueStorage extends GotrueAsyncStorage {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _values[key];

  @override
  Future<void> removeItem({required String key}) async => _values.remove(key);

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _values[key] = value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testUserId = 'startup-preload-user';
  final sessionPayload = jsonEncode(<String, Object>{
    'access_token': 'synthetic-startup-token',
    'token_type': 'bearer',
    'user': <String, Object>{
      'id': testUserId,
      'aud': 'authenticated',
      'created_at': '2026-01-01T00:00:00Z',
      'app_metadata': <String, Object>{'provider': 'google'},
      'user_metadata': <String, Object>{},
    },
  });

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'synthetic-publishable-key',
      authOptions: FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        pkceAsyncStorage: _MemoryGotrueStorage(),
      ),
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kAppLanguagePrefKey: 'vi',
    });
    await Supabase.instance.client.auth.recoverSession(sessionPayload);
  });

  tearDownAll(() async => Supabase.instance.dispose());

  testWidgets(
    'preloads hasUserProfileProvider, hydrateUser, and workoutListProvider in parallel with splash and skips a second globe when data finishes first',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var profileCalls = 0;
      var workoutBuilds = 0;
      final hydratedUsers = <String>[];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            hasUserProfileProvider(testUserId).overrideWith((ref) async {
              profileCalls++;
              return false;
            }),
            appBootstrapServiceProvider.overrideWith(
              (ref) => _TrackingBootstrap(ref, hydratedUsers),
            ),
            workoutListProvider.overrideWith(
              () => _TrackingWorkoutList(() => workoutBuilds++),
            ),
            welcomePreferenceStoreProvider.overrideWithValue(
              _MemoryWelcomeStore(),
            ),
          ],
          child: const MaterialApp(home: AuthWrapper()),
        ),
      );
      await tester.pump();

      // Frame 0: still on logo draw splash, yet all three preloads already started.
      expect(find.byType(AetronLogoDrawScreen), findsOneWidget);
      expect(profileCalls, 1);
      expect(hydratedUsers, <String>[testUserId]);
      expect(workoutBuilds, 1);

      // Advance through logo draw (1.5s + hold) into the single startup globe.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(find.byType(AetronGlobeOrbitScreen), findsOneWidget);

      // Finish the startup globe (1.4s + hold) and confirm direct transition
      // with zero second globe and zero redundant workout invalidation.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(find.byType(AetronGlobeOrbitScreen), findsNothing);
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(workoutBuilds, 1);
    },
  );

  for (final lang in <String>['vi', 'en']) {
    testWidgets(
      'keeps the same AetronGlobeOrbitScreen with localized subtitle when network is slower than splash ($lang)',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          kAppLanguagePrefKey: lang,
        });
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final profileCompleter = Completer<bool>();
        final hydratedUsers = <String>[];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              hasUserProfileProvider(
                testUserId,
              ).overrideWith((ref) => profileCompleter.future),
              appBootstrapServiceProvider.overrideWith(
                (ref) => _TrackingBootstrap(ref, hydratedUsers),
              ),
              workoutListProvider.overrideWith(
                () => _TrackingWorkoutList(() {}),
              ),
              welcomePreferenceStoreProvider.overrideWithValue(
                _MemoryWelcomeStore(),
              ),
            ],
            child: const MaterialApp(home: AuthWrapper()),
          ),
        );
        await tester.pump();

        // Advance past logo draw into startup globe.
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 400));
        }
        expect(find.byType(AetronGlobeOrbitScreen), findsOneWidget);
        final initialGlobeState = tester.state(
          find.byType(AetronGlobeOrbitScreen),
        );

        // Advance well past the 1.4s startup globe completion while network is still pending.
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 400));
        }

        // Exact same globe instance stays mounted with the localized subtitle.
        expect(find.byType(AetronGlobeOrbitScreen), findsOneWidget);
        expect(
          identical(
            tester.state(find.byType(AetronGlobeOrbitScreen)),
            initialGlobeState,
          ),
          isTrue,
        );
        final expectedSubtitle = lang == 'vi'
            ? 'Đang tải dữ liệu của bạn...'
            : 'Loading your data...';
        expect(find.text(expectedSubtitle), findsOneWidget);

        // Once slow network resolves, immediately leave the globe.
        profileCompleter.complete(false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(AetronGlobeOrbitScreen), findsNothing);
        expect(find.byType(WelcomeScreen), findsOneWidget);
      },
    );
  }
}
