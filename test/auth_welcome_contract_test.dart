import 'dart:convert';
import 'dart:async';
import 'package:fitness_exercise_application/app/bootstrap.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:fitness_exercise_application/features/onboarding/data/welcome_preferences.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/athlete_setup_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeBootstrap extends Fake implements AppBootstrapService {
  @override
  Future<void> hydrateUser(String userId) async {}
}

class FakeWelcomeStore implements WelcomePreferenceStore {
  bool seen = false;
  bool failWrite = false;
  int writes = 0;
  Completer<void>? pending;
  @override
  Future<bool> wasSeen() async => seen;
  @override
  Future<void> markSeen() async {
    writes++;
    if (pending != null) await pending!.future;
    if (failWrite) throw StateError('write failure');
    seen = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'qa-placeholder',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
      ),
    );
    await Supabase.instance.client.auth.recoverSession(
      jsonEncode({
        'access_token': 'synthetic',
        'token_type': 'bearer',
        'user': {
          'id': 'welcome-test-user',
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z',
          'app_metadata': {'provider': 'google'},
          'user_metadata': {},
        },
      }),
    );
  });
  tearDownAll(() async => Supabase.instance.dispose());
  testWidgets(
    'active auth route displays Welcome and tolerates a failed completion write',
    (tester) async {
      final store = FakeWelcomeStore()
        ..failWrite = true
        ..pending = Completer<void>();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConnectionProvider.overrideWith((_) => Stream.value(true)),
            hasUserProfileProvider(
              'welcome-test-user',
            ).overrideWith((ref) async => false),
            appBootstrapServiceProvider.overrideWith((ref) => FakeBootstrap()),
            welcomePreferenceStoreProvider.overrideWithValue(store),
          ],
          child: const MaterialApp(home: AuthWrapper()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(find.byType(WelcomeScreen), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pump();
      await tester.tap(find.text('Skip'), warnIfMissed: false);
      await tester.pump();
      expect(store.writes, 1);
      store.pending!.complete();
      await tester.pump();
      expect(store.seen, isFalse);
      for (
        var i = 0;
        i < 20 && find.byType(WelcomeScreen).evaluate().isNotEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(WelcomeScreen), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConnectionProvider.overrideWith((_) => Stream.value(true)),
            hasUserProfileProvider(
              'welcome-test-user',
            ).overrideWith((ref) async => false),
            appBootstrapServiceProvider.overrideWith((ref) => FakeBootstrap()),
            welcomePreferenceStoreProvider.overrideWithValue(store),
          ],
          child: const MaterialApp(home: AuthWrapper()),
        ),
      );
      await tester.pump();
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(find.byType(WelcomeScreen), findsOneWidget);
    },
  );
  testWidgets(
    'same AuthWrapper state reloads seen preference on account re-entry',
    (tester) async {
      final store = FakeWelcomeStore();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConnectionProvider.overrideWith((_) => Stream.value(true)),
            hasUserProfileProvider(
              'welcome-test-user',
            ).overrideWith((ref) async => false),
            hasUserProfileProvider(
              'welcome-second-user',
            ).overrideWith((ref) async => false),
            appBootstrapServiceProvider.overrideWith((ref) => FakeBootstrap()),
            welcomePreferenceStoreProvider.overrideWithValue(store),
          ],
          child: const MaterialApp(home: AuthWrapper()),
        ),
      );
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(find.byType(WelcomeScreen), findsOneWidget);
      final originalState = tester.state(find.byType(AuthWrapper));
      await tester.tap(find.text('Skip'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(store.writes, 1);
      expect(store.seen, isTrue);
      expect(find.byType(AthleteSetupFlow), findsOneWidget);
      await Supabase.instance.client.auth.recoverSession(
        jsonEncode({
          'access_token': 'synthetic-second',
          'token_type': 'bearer',
          'user': {
            'id': 'welcome-second-user',
            'aud': 'authenticated',
            'created_at': '2026-01-01T00:00:00Z',
            'app_metadata': {'provider': 'google'},
            'user_metadata': {},
          },
        }),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(
        identical(tester.state(find.byType(AuthWrapper)), originalState),
        isTrue,
      );
      expect(find.byType(WelcomeScreen), findsNothing);
      expect(find.byType(AthleteSetupFlow), findsOneWidget);
      expect(store.writes, 1);
    },
  );
}
