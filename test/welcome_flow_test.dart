// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/app/bootstrap.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_globe_orbit_screen.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_top_bar.dart'
    show WelcomeBackButton;
import 'package:fitness_exercise_application/features/onboarding/data/welcome_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeBootstrap extends Fake implements AppBootstrapService {
  @override
  Future<void> hydrateUser(String userId) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'qa-placeholder',
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/logout')) {
          return http.Response('{}', 200);
        }
        return http.Response('{}', 503);
      }),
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
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDownAll(() async => Supabase.instance.dispose());

  Future<void> pumpGate(
    WidgetTester tester, {
    WelcomePreferenceStore? store,
    Future<bool> Function()? profileCheck,
  }) async {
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
          ).overrideWith((ref) => profileCheck?.call() ?? Future.value(false)),
          appBootstrapServiceProvider.overrideWith((ref) => FakeBootstrap()),
          if (store != null)
            welcomePreferenceStoreProvider.overrideWithValue(store),
        ],
        child: const MaterialApp(home: AuthWrapper()),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> advance(WidgetTester tester) async {
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
  }

  void page(int n) => expect(find.text('0$n / 04'), findsOneWidget);

  for (final lang in ['en', 'vi']) {
    testWidgets('profile error hides diagnostics and retry recovers in $lang', (
      tester,
    ) async {
      const sentinel = 'sentinel_profile_error_746921';
      SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: lang});
      var calls = 0;
      final semantics = tester.ensureSemantics();
      await pumpGate(
        tester,
        profileCheck: () async {
          if (++calls == 1) throw StateError(sentinel);
          return false;
        },
      );
      expect(find.textContaining(sentinel), findsNothing);
      expect(find.bySemanticsLabel(RegExp(sentinel)), findsNothing);
      expect(
        find.text(lang == 'vi' ? 'Lỗi đồng bộ hồ sơ' : 'Profile sync error'),
        findsOneWidget,
      );
      expect(
        find.text(lang == 'vi' ? 'Đăng xuất' : 'Sign out'),
        findsOneWidget,
      );
      await tester.tap(find.text(lang == 'vi' ? 'Thử lại' : 'Retry'));
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(calls, greaterThanOrEqualTo(2));
      expect(find.byType(WelcomeScreen), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets('backward swipe on the first page stays on the first page', (
    tester,
  ) async {
    await pumpGate(tester);
    page(1);
    expect(find.byType(WelcomeBackButton), findsNothing);
    expect(find.byType(BackButton), findsNothing);
    await tester.drag(find.byType(PageView), const Offset(330, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    page(1);
    expect(find.byType(WelcomeBackButton), findsNothing);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets(
    'four pages: Next, Back, swipe, completion and persisted re-entry',
    (tester) async {
      await pumpGate(tester);
      page(1);
      expect(find.byType(WelcomeBackButton), findsNothing);
      await advance(tester);
      page(2);
      await advance(tester);
      page(3);
      await advance(tester);
      page(4);
      await tester.tap(find.byType(WelcomeBackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      page(3);
      await tester.drag(find.byType(PageView), const Offset(-330, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      page(4);
      await tester.tap(find.text('Get started'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AetronGlobeOrbitScreen), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
        isTrue,
      );
      await tester.pumpWidget(const SizedBox());
      await pumpGate(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(WelcomeScreen), findsNothing);
    },
  );

  testWidgets('Back and swipe traverse the existing pages', (tester) async {
    await pumpGate(tester);
    for (var i = 1; i < 4; i++) {
      await advance(tester);
    }
    for (var target = 3; target >= 1; target--) {
      await tester.tap(find.byType(WelcomeBackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      page(target);
    }
    for (var target = 2; target <= 4; target++) {
      await tester.drag(find.byType(PageView), const Offset(-330, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      page(target);
    }
    for (var target = 3; target >= 1; target--) {
      await tester.drag(find.byType(PageView), const Offset(330, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      page(target);
    }
  });

  for (var startPage = 1; startPage <= 4; startPage++) {
    testWidgets('Skip on page $startPage persists completion', (tester) async {
      await pumpGate(tester);
      for (var i = 1; i < startPage; i++) {
        await advance(tester);
      }
      page(startPage);
      await tester.tap(find.text('Skip'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AetronGlobeOrbitScreen), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
        isTrue,
      );
    });
  }

  testWidgets(
    'failed preferences read falls back to existing flow and retries persistence',
    (tester) async {
      var reads = 0;
      final store = SharedWelcomePreferenceStore(
        load: () async {
          if (++reads == 1) {
            throw StateError('injected preferences read failure');
          }
          return SharedPreferences.getInstance();
        },
      );
      await pumpGate(tester, store: store);
      expect(reads, greaterThanOrEqualTo(1));
      debugPrint(
        'QA read failure: welcome=${find.byType(WelcomeScreen).evaluate().length}, spinner=${find.byType(CircularProgressIndicator).evaluate().length}',
      );
      expect(
        find.byType(WelcomeScreen),
        findsOneWidget,
        reason: 'REQ-04 requires existing Welcome on read failure',
      );
      page(1);
      await tester.tap(find.text('Skip'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AetronGlobeOrbitScreen), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
        isTrue,
      );
      expect(reads, greaterThanOrEqualTo(2));
    },
  );
  testWidgets('failed preference read then final Next retries persistence', (
    tester,
  ) async {
    var reads = 0;
    final store = SharedWelcomePreferenceStore(
      load: () async {
        if (++reads == 1) throw StateError('injected preferences read failure');
        return SharedPreferences.getInstance();
      },
    );
    await pumpGate(tester, store: store);
    for (var i = 1; i < 4; i++) {
      await advance(tester);
    }
    page(4);
    await tester.tap(find.text('Get started'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AetronGlobeOrbitScreen), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
      isTrue,
    );
    expect(reads, greaterThanOrEqualTo(2));
  });
  testWidgets('profile error sign out clears the session through mocked auth', (
    tester,
  ) async {
    await pumpGate(
      tester,
      profileCheck: () async => throw StateError('synthetic'),
    );
    expect(Supabase.instance.client.auth.currentSession, isNotNull);
    await tester.tap(find.text('Sign out'));
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(Supabase.instance.client.auth.currentSession, isNull);
  });
}
