import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_top_bar.dart'
    show WelcomeBackButton;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FailFirstReadStore extends InMemorySharedPreferencesStore {
  FailFirstReadStore() : super.empty();
  int reads = 0;
  @override
  Future<Map<String, Object>> getAll() async {
    reads++;
    if (reads == 1) throw StateError('injected preferences read failure');
    return super.getAll();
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
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDownAll(() async => Supabase.instance.dispose());

  Future<void> pumpGate(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const WelcomeGate(),
          routes: {
            AppRouteNames.auth: (_) =>
                const Scaffold(body: Text('AUTH DESTINATION')),
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> advance(WidgetTester tester) async {
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
  }

  void page(int n) => expect(find.text('0$n / 04'), findsOneWidget);

  testWidgets(
    'four pages: Next, Back, swipe, completion and persisted re-entry',
    (tester) async {
      await pumpGate(tester);
      page(1);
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
      expect(find.text('AUTH DESTINATION'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
        isTrue,
      );
      await tester.pumpWidget(const SizedBox());
      await pumpGate(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('AUTH DESTINATION'), findsOneWidget);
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
      expect(find.text('AUTH DESTINATION'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
        isTrue,
      );
    });
  }

  testWidgets(
    'failed preferences read falls back to existing flow and retries persistence',
    (tester) async {
      final store = FailFirstReadStore();
      SharedPreferencesStorePlatform.instance = store;
      await pumpGate(tester);
      expect(store.reads, greaterThanOrEqualTo(1));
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
      expect(find.text('AUTH DESTINATION'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
        isTrue,
      );
      expect(store.reads, greaterThanOrEqualTo(2));
    },
  );
}
