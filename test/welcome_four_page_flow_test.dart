import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/app/bootstrap.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/athlete_setup_flow.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The platform store is used to inject a real persistence failure.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _NoopBootstrap extends AppBootstrapService {
  _NoopBootstrap(super.ref);
  @override
  Future<void> hydrateUser(String userId) async {}
}

class _FailingWelcomeStore extends InMemorySharedPreferencesStore {
  _FailingWelcomeStore()
    : super.withData({'flutter.$kAppLanguagePrefKey': 'en'});

  int attempts = 0;

  @override
  Future<bool> setValue(String valueType, String key, Object value) {
    if (key == 'flutter.$kWelcomeSeenPrefKey') {
      attempts++;
      throw StateError('injected welcome write failure');
    }
    return super.setValue(valueType, key, value);
  }
}

class _FalseWelcomeStore extends InMemorySharedPreferencesStore {
  _FalseWelcomeStore() : super.withData({'flutter.$kAppLanguagePrefKey': 'en'});

  int attempts = 0;

  @override
  Future<bool> setValue(String valueType, String key, Object value) {
    if (key == 'flutter.$kWelcomeSeenPrefKey') {
      attempts++;
      return Future.value(false);
    }
    return super.setValue(valueType, key, value);
  }
}

Future<void> showWelcome(
  WidgetTester tester, {
  String language = 'en',
  double width = 390,
  double height = 844,
  EdgeInsets safePadding = EdgeInsets.zero,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
  bool reduceMotion = false,
  Future<void> Function()? complete,
}) async {
  SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: language});
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, height),
            padding: safePadding,
            viewPadding: safePadding,
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduceMotion,
          ),
          child: Directionality(
            textDirection: direction,
            child: WelcomeScreen(onNext: complete ?? () async {}),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> press(WidgetTester tester, Finder finder) async {
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder.hitTestable());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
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
  tearDownAll(() async => Supabase.instance.dispose());
  for (final language in ['en', 'vi']) {
    testWidgets('$language four pages and Next/Back', (tester) async {
      await showWelcome(tester, language: language);
      final next = language == 'en' ? 'Next' : 'Tiếp tục';
      final titles = language == 'en'
          ? [
              'Train smarter\nevery mile',
              'Track every route\nwith precision',
              'Clear insights\nfor progress',
              'Stay consistent\nbuild momentum',
            ]
          : [
              'Nâng tầm\nhiệu suất mỗi ngày',
              'Theo dõi lộ trình\nchính xác thời gian thực',
              'Biểu đồ\nchuyên sâu & rõ ràng',
              'Chinh phục mục tiêu\n& huy hiệu mỗi tuần',
            ];
      final eyebrows = language == 'en'
          ? [
              'Aetron Fitness',
              'GPS Route Mapping',
              'Weekly Analytics',
              'Goals & Streaks',
            ]
          : [
              'Aetron Fitness',
              'Bản đồ & GPS',
              'Phân tích tiến độ',
              'Mục tiêu & chuỗi ngày',
            ];
      final pills = language == 'en'
          ? [
              'Live tracking',
              'Live route trace',
              'Weekly trends',
              'Daily streaks',
            ]
          : [
              'GPS trực tiếp',
              'Lộ trình trực tiếp',
              'Xu hướng tuần',
              'Chuỗi tập luyện',
            ];
      final descriptions = language == 'en'
          ? [
              'Track your runs, rides, and walks with crisp live metrics, intuitive pacing splits, and clean progress views.',
              'Record outdoor runs and rides with live mapping, real-time pace splits, distance, and calories burned.',
              'Turn every workout into weekly distance trends, personal best records, and consistent training insights.',
              'Build lasting habits with daily workout streaks, weekly distance targets, and milestone badges.',
            ]
          : [
              'Theo dõi từng buổi chạy bộ, đạp xe và đi bộ với giao diện trực quan, nhịp độ rõ ràng và dữ liệu chính xác.',
              'Ghi lại trọn vẹn hành trình ngoài trời với bản đồ đường chạy, pace từng km, quãng đường và calo tiêu hao.',
              'Tổng hợp khối lượng vận động theo tuần, tháng, năm cùng kỷ lục cá nhân giúp bạn kiểm soát mục tiêu dễ dàng.',
              'Duy trì thói quen luyện tập đều đặn, hoàn thành mục tiêu tuần và mở khóa các cột mốc thành tích mới.',
            ];
      final secondaryPills = language == 'en'
          ? [
              'Ready to move',
              'Accurate GPS',
              'Personal bests',
              'Milestone badges',
            ]
          : [
              'Sẵn sàng',
              'GPS chính xác',
              'Kỷ lục cá nhân',
              'Thành tích cá nhân',
            ];
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text(descriptions[i]), findsOneWidget);
        expect(find.text(secondaryPills[i]), findsOneWidget);
        expect(find.text(eyebrows[i]), findsOneWidget);
        expect(find.text(pills[i]), findsOneWidget);
        expect(
          find.text('${(i + 1).toString().padLeft(2, '0')} / 04'),
          findsOneWidget,
        );
        expect(find.text(titles[i], findRichText: true), findsOneWidget);
        final pageDots = find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == '_PageDots',
        );
        expect(
          find.descendant(
            of: pageDots,
            matching: find.byType(AnimatedContainer),
          ),
          findsNWidgets(4),
        );
        final dots = find.descendant(
          of: pageDots,
          matching: find.byType(AnimatedContainer),
        );
        for (var dot = 0; dot < 4; dot++) {
          final size = tester.getSize(dots.at(dot));
          expect(size.width, dot == i ? 40 : 16);
        }
        expect(
          tester
              .widget<MediaQuery>(
                find
                    .ancestor(
                      of: find.byType(PageView),
                      matching: find.byType(MediaQuery),
                    )
                    .first,
              )
              .data
              .textScaler
              .scale(10),
          10,
        );

        expect(
          find.text(
            i == 3 ? (language == 'en' ? 'Get started' : 'Bắt đầu ngay') : next,
          ),
          findsOneWidget,
        );
        if (i < 3) await press(tester, find.text(next));
      }
      for (var i = 2; i >= 0; i--) {
        await press(tester, find.byKey(const ValueKey('welcome-back-action')));
        expect(
          find.text('${(i + 1).toString().padLeft(2, '0')} / 04'),
          findsOneWidget,
        );
      }
      expect(find.byType(KineticGlassIconButton), findsNothing);
    });
  }
  testWidgets('Back action hit target is at least 44 points', (tester) async {
    await showWelcome(tester);
    await press(tester, find.text('Next'));
    final size = tester.getSize(find.byType(KineticGlassIconButton));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
  });
  for (final reduceMotion in [false, true]) {
    testWidgets('iOS Back held feedback, Reduce Motion $reduceMotion', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await showWelcome(tester, reduceMotion: reduceMotion);
      await press(tester, find.text('Next'));
      await press(tester, find.text('Next'));
      final back = find.byKey(const ValueKey('welcome-back-action'));
      final scale = find.byKey(const ValueKey('welcome-back-scale'));
      AnimatedScale current() => tester.widget<AnimatedScale>(scale);
      double renderedScale() => tester
          .widget<Transform>(
            find.descendant(of: scale, matching: find.byType(Transform)).first,
          )
          .transform
          .storage[0];
      expect(current().scale, 1);
      expect(renderedScale(), closeTo(1, 0.0001));
      final cancelled = await tester.startGesture(tester.getCenter(back));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(current().scale, reduceMotion ? 1 : .96);
      expect(renderedScale(), closeTo(reduceMotion ? 1 : .96, 0.0001));
      expect(
        current().duration,
        reduceMotion ? Duration.zero : const Duration(milliseconds: 90),
      );
      await cancelled.cancel();
      await tester.pump();
      expect(current().scale, 1);
      expect(
        current().duration,
        reduceMotion ? Duration.zero : const Duration(milliseconds: 210),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(renderedScale(), closeTo(1, 0.0001));
      final released = await tester.startGesture(tester.getCenter(back));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(current().scale, reduceMotion ? 1 : .96);
      expect(renderedScale(), closeTo(reduceMotion ? 1 : .96, 0.0001));
      await released.up();
      await tester.pump();
      expect(current().scale, 1);
      await tester.pump(const Duration(milliseconds: 250));
      expect(renderedScale(), closeTo(1, 0.0001));
      debugDefaultTargetPlatformOverride = null;
    });
  }
  testWidgets(
    'Skip and Next and final CTA hit targets are at least 44 points',
    (tester) async {
      await showWelcome(tester);
      for (var i = 0; i < 4; i++) {
        final skip = tester.getSize(find.byType(TextButton));
        final action = tester.getSize(find.byType(KineticButton));
        expect(skip.width, greaterThanOrEqualTo(44));
        expect(skip.height, greaterThanOrEqualTo(44));
        expect(action.width, greaterThanOrEqualTo(44));
        expect(action.height, greaterThanOrEqualTo(44));
        if (i < 3) await press(tester, find.text('Next'));
      }
    },
  );
  testWidgets('swipes forward, backward and at both boundaries', (
    tester,
  ) async {
    await showWelcome(tester);
    Future<void> swipe(double dx) async {
      await tester.drag(find.byType(PageView), Offset(dx, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await swipe(250);
    expect(find.text('01 / 04'), findsOneWidget);
    for (var i = 2; i <= 4; i++) {
      await swipe(-250);
      expect(find.text('0$i / 04'), findsOneWidget);
    }
    await swipe(-250);
    expect(find.text('04 / 04'), findsOneWidget);
    for (var i = 3; i >= 1; i--) {
      await swipe(250);
      expect(find.text('0$i / 04'), findsOneWidget);
    }
  });
  for (final completeAtEnd in [false, true]) {
    testWidgets(
      'WelcomeGate persists and routes after ${completeAtEnd ? 'completion' : 'skip'}',
      (tester) async {
        SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'});
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: WelcomeGate())),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(WelcomeScreen), findsOneWidget);
        if (completeAtEnd) {
          for (var i = 0; i < 3; i++) {
            await press(tester, find.text('Next'));
          }
        }
        await press(tester, find.text(completeAtEnd ? 'Get started' : 'Skip'));
        expect(
          (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
          isTrue,
        );
        expect(find.byType(AuthWrapper), findsOneWidget);
        expect(find.byType(WelcomeGate), findsNothing);
      },
    );
  }
  testWidgets('re-entry: WelcomeGate uses the persisted flag', (tester) async {
    SharedPreferences.setMockInitialValues({kWelcomeSeenPrefKey: true});
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: WelcomeGate())),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(find.byType(AuthWrapper), findsOneWidget);
  });
  testWidgets(
    'real AuthWrapper sends signed-out users to Login regardless of welcome flag',
    (tester) async {
      SharedPreferences.setMockInitialValues({kWelcomeSeenPrefKey: false});
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: AuthWrapper())),
      );
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(WelcomeScreen), findsNothing);
    },
  );
  for (final reduceMotion in [false, true]) {
    testWidgets('hero animation honors disableAnimations=$reduceMotion', (
      tester,
    ) async {
      await showWelcome(tester, reduceMotion: reduceMotion);
      final hero = find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_OnboardingHero',
      );
      final animation =
          tester
                  .widget<AnimatedBuilder>(
                    find.descendant(
                      of: hero,
                      matching: find.byType(AnimatedBuilder),
                    ),
                  )
                  .animation
              as Animation<double>;
      final before = animation.value;
      await tester.pump(const Duration(milliseconds: 500));
      if (reduceMotion) {
        expect(animation.value, before);
      } else {
        expect(animation.value, isNot(before));
      }
    });
  }
  testWidgets('reduced motion navigation jumps immediately both ways', (
    tester,
  ) async {
    await showWelcome(tester, reduceMotion: true);
    await tester.tap(find.text('Next').hitTestable());
    await tester.pump();
    expect(find.text('02 / 04'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('welcome-back-action')).hitTestable(),
    );
    await tester.pump();
    expect(find.text('01 / 04'), findsOneWidget);
  });
  testWidgets('hero stops and resumes when Reduce Motion changes at runtime', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'});
    final setting = ValueNotifier(false);
    addTearDown(setting.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: setting,
            builder: (context, reduce, child) => MediaQuery(
              data: MediaQueryData(
                size: const Size(390, 844),
                disableAnimations: reduce,
              ),
              child: child!,
            ),
            child: WelcomeScreen(onNext: () async {}),
          ),
        ),
      ),
    );
    final hero = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_OnboardingHero',
    );
    final animation =
        tester
                .widget<AnimatedBuilder>(
                  find.descendant(
                    of: hero,
                    matching: find.byType(AnimatedBuilder),
                  ),
                )
                .animation
            as Animation<double>;
    await tester.pump(const Duration(milliseconds: 500));
    final initial = animation.value;
    await tester.pump(const Duration(milliseconds: 500));
    expect(animation.value, isNot(initial));
    setting.value = true;
    await tester.pump();
    final stopped = animation.value;
    await tester.pump(const Duration(milliseconds: 500));
    expect(animation.value, stopped);
    setting.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(animation.value, isNot(stopped));
  });
  testWidgets('reduced motion preserves full buttons, swipes and completion', (
    tester,
  ) async {
    var completed = 0;
    await showWelcome(
      tester,
      reduceMotion: true,
      complete: () async {
        completed++;
      },
    );
    for (var i = 2; i <= 4; i++) {
      await press(tester, find.text('Next'));
      expect(find.text('0$i / 04'), findsOneWidget);
    }
    for (var i = 3; i >= 1; i--) {
      await press(tester, find.byKey(const ValueKey('welcome-back-action')));
      expect(find.text('0$i / 04'), findsOneWidget);
    }
    await tester.drag(find.byType(PageView), const Offset(-250, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('02 / 04'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(250, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('01 / 04'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await press(tester, find.text('Next'));
    }
    await press(tester, find.text('Get started'));
    expect(completed, 1);
  });
  testWidgets('Skip still completes under reduced motion', (tester) async {
    var completed = 0;
    await showWelcome(
      tester,
      reduceMotion: true,
      complete: () async {
        completed++;
      },
    );
    await press(tester, find.text('Skip'));
    expect(completed, 1);
  });
  testWidgets('keyboard Tab focuses Next and Enter advances the page', (
    tester,
  ) async {
    await showWelcome(tester);
    bool nextHasFocus() {
      var focused = false;
      final node = FocusManager.instance.primaryFocus;
      if (node is FocusScopeNode) return false;
      final focusContext = node?.context;
      tester.element(find.text('Next')).visitAncestorElements((element) {
        if (element == focusContext) focused = true;
        return !focused;
      });
      return focused;
    }

    for (var i = 0; i < 12 && !nextHasFocus(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(nextHasFocus(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('02 / 04'), findsOneWidget);
  });
  for (final action in ['Skip', 'Back', 'Get started']) {
    testWidgets('keyboard Tab and Enter activate $action', (tester) async {
      var completed = 0;
      await showWelcome(
        tester,
        complete: () async {
          completed++;
        },
      );
      if (action == 'Back') {
        await press(tester, find.text('Next'));
      } else if (action == 'Get started') {
        for (var i = 0; i < 3; i++) {
          await press(tester, find.text('Next'));
        }
      }
      final target = action == 'Back'
          ? find.descendant(
              of: find.byType(KineticGlassIconButton),
              matching: find.byType(BladeIcon),
            )
          : find.text(action);
      bool targetHasFocus() {
        final node = FocusManager.instance.primaryFocus;
        if (node is FocusScopeNode) return false;
        var focused = false;
        tester.element(target).visitAncestorElements((element) {
          if (element == node?.context) focused = true;
          return !focused;
        });
        return focused;
      }

      for (var i = 0; i < 20 && !targetHasFocus(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(targetHasFocus(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      if (action == 'Back') {
        expect(find.text('01 / 04'), findsOneWidget);
      } else {
        expect(completed, 1);
      }
    });
  }
  testWidgets('AuthWrapper survives a welcome preference write failure', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = _FailingWelcomeStore();
    SharedPreferencesStorePlatform.instance = store;
    final messages = <String>[];
    final previousDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) messages.add(message);
    };
    addTearDown(() {
      debugPrint = previousDebugPrint;
      SharedPreferences.setMockInitialValues({});
    });
    await tester.runAsync(
      () => Supabase.instance.client.auth.setInitialSession(
        jsonEncode({
          'access_token': 'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln',
          'token_type': 'bearer',
          'user': {
            'id': 'welcome-test-user',
            'user_metadata': {'password_upgraded_v1': true},
          },
        }),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appBootstrapServiceProvider.overrideWith(
            (ref) => _NoopBootstrap(ref),
          ),
          hasUserProfileProvider(
            'welcome-test-user',
          ).overrideWith((ref) async => false),
        ],
        child: const MaterialApp(home: AuthWrapper()),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.byType(WelcomeScreen), findsOneWidget);
    await press(tester, find.text('Skip'));
    expect(store.attempts, 1);
    expect((await store.getAll())['flutter.$kWelcomeSeenPrefKey'], isNull);
    expect(
      messages.any(
        (m) => m.contains('[AuthWrapper] welcome preference write failed'),
      ),
      isTrue,
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.byType(AthleteSetupFlow), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    // Simulate the next process reading only the actual persisted store.
    final persisted = await store.getAll();
    SharedPreferences.setMockInitialValues(persisted);
    expect(
      (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
      isNull,
    );
    debugPrint = previousDebugPrint;
  });

  testWidgets(
    'AuthWrapper continues when welcome preference write returns false',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _FalseWelcomeStore();
      SharedPreferencesStorePlatform.instance = store;
      final messages = <String>[];
      final previousDebugPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) messages.add(message);
      };
      addTearDown(() {
        debugPrint = previousDebugPrint;
        SharedPreferences.setMockInitialValues({});
      });
      await tester.runAsync(
        () => Supabase.instance.client.auth.setInitialSession(
          jsonEncode({
            'access_token': 'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln',
            'token_type': 'bearer',
            'user': {
              'id': 'welcome-test-user',
              'user_metadata': {'password_upgraded_v1': true},
            },
          }),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appBootstrapServiceProvider.overrideWith(
              (ref) => _NoopBootstrap(ref),
            ),
            hasUserProfileProvider(
              'welcome-test-user',
            ).overrideWith((ref) async => false),
          ],
          child: const MaterialApp(home: AuthWrapper()),
        ),
      );
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(find.byType(WelcomeScreen), findsOneWidget);
      await press(tester, find.text('Skip'));
      expect(store.attempts, 1);
      expect((await store.getAll())['flutter.$kWelcomeSeenPrefKey'], isNull);
      expect(
        messages.any(
          (m) => m == '[AuthWrapper] welcome preference write failed',
        ),
        isTrue,
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(find.byType(AthleteSetupFlow), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      // Simulate the next process reading only the actual persisted store.
      final persisted = await store.getAll();
      SharedPreferences.setMockInitialValues(persisted);
      expect(
        (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
        isNull,
      );
      debugPrint = previousDebugPrint;
    },
  );

  for (final mode in [
    'reentry-seen',
    'skip-page-1',
    'skip-page-2',
    'skip-page-3',
    'skip-page-4',
    'complete',
  ]) {
    testWidgets('signed-in AuthWrapper $mode', (tester) async {
      final seen = mode == 'reentry-seen';
      SharedPreferences.setMockInitialValues({kWelcomeSeenPrefKey: seen});
      await tester.runAsync(
        () => Supabase.instance.client.auth.setInitialSession(
          jsonEncode({
            'access_token': 'e30.eyJleHAiOjQxMDI0NDQ4MDB9.c2ln',
            'token_type': 'bearer',
            'user': {
              'id': 'welcome-test-user',
              'user_metadata': {'password_upgraded_v1': true},
            },
          }),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appBootstrapServiceProvider.overrideWith(
              (ref) => _NoopBootstrap(ref),
            ),
            hasUserProfileProvider(
              'welcome-test-user',
            ).overrideWith((ref) async => false),
          ],
          child: const MaterialApp(home: AuthWrapper()),
        ),
      );
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      if (seen) {
        expect(find.byType(WelcomeScreen), findsNothing);
        expect(find.byType(AthleteSetupFlow), findsOneWidget);
      } else {
        expect(find.byType(WelcomeScreen), findsOneWidget);
        expect(find.text('01 / 04'), findsOneWidget);
        final advance = mode == 'complete' || mode == 'skip-page-4'
            ? 3
            : mode == 'skip-page-3'
            ? 2
            : mode == 'skip-page-2'
            ? 1
            : 0;
        for (var i = 0; i < advance; i++) {
          await press(tester, find.text('Next'));
        }
        await press(
          tester,
          find.text(mode == 'complete' ? 'Get started' : 'Skip'),
        );
        expect(
          (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
          isTrue,
        );
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(find.byType(AthleteSetupFlow), findsOneWidget);
        if (mode == 'skip-page-4') {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appBootstrapServiceProvider.overrideWith(
                  (ref) => _NoopBootstrap(ref),
                ),
                hasUserProfileProvider(
                  'welcome-test-user',
                ).overrideWith((ref) async => false),
              ],
              child: const MaterialApp(home: AuthWrapper()),
            ),
          );
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 500));
          }
          expect(find.byType(WelcomeScreen), findsNothing);
          expect(find.byType(AthleteSetupFlow), findsOneWidget);
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets('390x844 page four pills are initially visible above footer', (
    tester,
  ) async {
    await showWelcome(tester);
    for (var i = 0; i < 3; i++) {
      await press(tester, find.text('Next'));
    }
    final page = tester.getRect(find.byType(PageView));
    final action = tester.getRect(find.byType(KineticButton));
    for (final label in ['Daily streaks', 'Milestone badges']) {
      final pill = tester.getRect(find.text(label));
      expect(pill.top, greaterThanOrEqualTo(page.top));
      expect(pill.bottom, lessThanOrEqualTo(page.bottom));
      expect(pill.bottom, lessThanOrEqualTo(action.top));
    }
  });

  for (final language in ['en', 'vi']) {
    testWidgets('all welcome pills fit initial iPhone safe area $language', (
      tester,
    ) async {
      await showWelcome(
        tester,
        language: language,
        safePadding: const EdgeInsets.only(top: 47, bottom: 34),
      );
      final labels = language == 'en'
          ? [
              ['Live tracking', 'Ready to move'],
              ['Live route trace', 'Accurate GPS'],
              ['Weekly trends', 'Personal bests'],
              ['Daily streaks', 'Milestone badges'],
            ]
          : [
              ['GPS trực tiếp', 'Sẵn sàng'],
              ['Lộ trình trực tiếp', 'GPS chính xác'],
              ['Xu hướng tuần', 'Kỷ lục cá nhân'],
              ['Chuỗi tập luyện', 'Thành tích cá nhân'],
            ];
      for (var i = 0; i < labels.length; i++) {
        final body = tester.getRect(find.byType(PageView));
        for (final label in labels[i]) {
          expect(
            tester.getBottomLeft(find.text(label)).dy,
            lessThanOrEqualTo(body.bottom),
            reason: label,
          );
        }
        if (i < 3) {
          await press(
            tester,
            find.text(language == 'en' ? 'Next' : 'Tiếp tục'),
          );
        }
      }
    });
  }

  testWidgets('page four pills fit the initial iPhone safe area', (
    tester,
  ) async {
    await showWelcome(
      tester,
      safePadding: const EdgeInsets.only(top: 47, bottom: 34),
    );
    for (var i = 0; i < 3; i++) {
      await press(tester, find.text('Next'));
    }
    final body = tester.getRect(find.byType(PageView));
    for (final label in ['Daily streaks', 'Milestone badges']) {
      expect(
        tester.getBottomLeft(find.text(label)).dy,
        lessThanOrEqualTo(body.bottom),
        reason: label,
      );
    }
  });

  testWidgets('Vietnamese page four pills fit the initial iPhone safe area', (
    tester,
  ) async {
    await showWelcome(
      tester,
      language: 'vi',
      safePadding: const EdgeInsets.only(top: 47, bottom: 34),
    );
    for (var i = 0; i < 3; i++) {
      await press(tester, find.text('Tiếp tục'));
    }
    final body = tester.getRect(find.byType(PageView));
    for (final label in ['Chuỗi tập luyện', 'Thành tích cá nhân']) {
      expect(
        tester.getBottomLeft(find.text(label)).dy,
        lessThanOrEqualTo(body.bottom),
        reason: label,
      );
    }
  });
  for (final viewport in [const Size(390, 844), const Size(440, 956)]) {
    testWidgets('large welcome content is reachable with safe area $viewport', (
      tester,
    ) async {
      await showWelcome(
        tester,
        width: viewport.width,
        height: viewport.height,
        scale: 2,
        safePadding: const EdgeInsets.only(top: 47, bottom: 34),
      );
      final labels = [
        ['Live tracking', 'Ready to move'],
        ['Live route trace', 'Accurate GPS'],
        ['Weekly trends', 'Personal bests'],
        ['Daily streaks', 'Milestone badges', 'min/km'],
      ];
      for (var i = 0; i < labels.length; i++) {
        for (final label in labels[i]) {
          final target = find.text(label);
          await tester.ensureVisible(target);
          await tester.pump();
          final body = tester.getRect(find.byType(PageView));
          final rect = tester.getRect(target);
          expect(rect.top, greaterThanOrEqualTo(body.top - .01), reason: label);
          expect(
            rect.bottom,
            lessThanOrEqualTo(body.bottom + .01),
            reason: label,
          );
          if (label == 'min/km') {
            final rich = find
                .descendant(of: target, matching: find.byType(RichText))
                .first;
            final paragraph = tester.renderObject<RenderParagraph>(rich);
            final lines = paragraph
                .getBoxesForSelection(
                  const TextSelection(baseOffset: 0, extentOffset: 6),
                )
                .map((box) => box.top)
                .toSet();
            expect(lines.length, 1, reason: label);
            expect(paragraph.didExceedMaxLines, isFalse, reason: label);
          }
        }
        if (i < 3) await press(tester, find.text('Next'));
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final viewport in [const Size(390, 844), const Size(440, 956)]) {
    testWidgets(
      'Vietnamese large welcome content is reachable with safe area $viewport',
      (tester) async {
        await showWelcome(
          tester,
          language: 'vi',
          width: viewport.width,
          height: viewport.height,
          scale: 2,
          safePadding: const EdgeInsets.only(top: 47, bottom: 34),
        );
        final labels = [
          ['GPS trực tiếp', 'Sẵn sàng'],
          ['Lộ trình trực tiếp', 'GPS chính xác'],
          ['Xu hướng tuần', 'Kỷ lục cá nhân'],
          ['Chuỗi tập luyện', 'Thành tích cá nhân', 'min/km'],
        ];
        for (var i = 0; i < labels.length; i++) {
          for (final label in labels[i]) {
            final target = find.text(label);
            await tester.ensureVisible(target);
            await tester.pump();
            final body = tester.getRect(find.byType(PageView));
            final rect = tester.getRect(target);
            expect(
              rect.top,
              greaterThanOrEqualTo(body.top - .01),
              reason: label,
            );
            expect(
              rect.bottom,
              lessThanOrEqualTo(body.bottom + .01),
              reason: label,
            );
            if (label == 'min/km') {
              final rich = find
                  .descendant(of: target, matching: find.byType(RichText))
                  .first;
              final paragraph = tester.renderObject<RenderParagraph>(rich);
              final lines = paragraph
                  .getBoxesForSelection(
                    const TextSelection(baseOffset: 0, extentOffset: 6),
                  )
                  .map((box) => box.top)
                  .toSet();
              expect(lines.length, 1, reason: label);
              expect(paragraph.didExceedMaxLines, isFalse, reason: label);
            }
          }
          if (i < 3) await press(tester, find.text('Tiếp tục'));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final viewport in [const Size(390, 844), const Size(440, 956)]) {
    testWidgets('large text welcome content remains reachable at $viewport', (
      tester,
    ) async {
      await showWelcome(
        tester,
        width: viewport.width,
        height: viewport.height,
        scale: 2,
      );
      final labels = [
        ['Live tracking', 'Ready to move'],
        ['Live route trace', 'Accurate GPS'],
        ['Weekly trends', 'Personal bests'],
        ['Daily streaks', 'Milestone badges', 'min/km'],
      ];
      for (var pageIndex = 0; pageIndex < labels.length; pageIndex++) {
        for (final label in labels[pageIndex]) {
          final target = find.text(label);
          await tester.ensureVisible(target);
          await tester.pump();
          final page = tester.getRect(find.byType(PageView));
          final text = tester.getRect(target);
          expect(text.top, greaterThanOrEqualTo(page.top - .01), reason: label);
          expect(
            text.bottom,
            lessThanOrEqualTo(page.bottom + .01),
            reason: label,
          );
          expect(
            text.bottom,
            lessThanOrEqualTo(
              tester
                  .getTopLeft(
                    find.byKey(const ValueKey('welcome-large-action')),
                  )
                  .dy,
            ),
            reason: label,
          );
        }
        if (pageIndex < 3) await press(tester, find.text('Next'));
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final language in ['en', 'vi']) {
    for (final viewport in [const Size(390, 844), const Size(440, 956)]) {
      testWidgets('all welcome headings and descriptions reachable $language $viewport', (
        tester,
      ) async {
        await showWelcome(
          tester,
          language: language,
          width: viewport.width,
          height: viewport.height,
          scale: 2,
        );
        final titles = language == 'en'
            ? [
                'Train smarter\nevery mile',
                'Track every route\nwith precision',
                'Clear insights\nfor progress',
                'Stay consistent\nbuild momentum',
              ]
            : [
                'Nâng tầm\nhiệu suất mỗi ngày',
                'Theo dõi lộ trình\nchính xác thời gian thực',
                'Biểu đồ\nchuyên sâu & rõ ràng',
                'Chinh phục mục tiêu\n& huy hiệu mỗi tuần',
              ];
        final descriptions = language == 'en'
            ? [
                'Track your runs, rides, and walks with crisp live metrics, intuitive pacing splits, and clean progress views.',
                'Record outdoor runs and rides with live mapping, real-time pace splits, distance, and calories burned.',
                'Turn every workout into weekly distance trends, personal best records, and consistent training insights.',
                'Build lasting habits with daily workout streaks, weekly distance targets, and milestone badges.',
              ]
            : [
                'Theo dõi từng buổi chạy bộ, đạp xe và đi bộ với giao diện trực quan, nhịp độ rõ ràng và dữ liệu chính xác.',
                'Ghi lại trọn vẹn hành trình ngoài trời với bản đồ đường chạy, pace từng km, quãng đường và calo tiêu hao.',
                'Tổng hợp khối lượng vận động theo tuần, tháng, năm cùng kỷ lục cá nhân giúp bạn kiểm soát mục tiêu dễ dàng.',
                'Duy trì thói quen luyện tập đều đặn, hoàn thành mục tiêu tuần và mở khóa các cột mốc thành tích mới.',
              ];
        for (var i = 0; i < 4; i++) {
          for (final target in [
            find.text(titles[i], findRichText: true),
            find.text(descriptions[i]),
          ]) {
            expect(target, findsOneWidget);
            await tester.ensureVisible(target);
            await tester.pump();
            final body = tester.getRect(find.byType(PageView));
            final rect = tester.getRect(target);
            expect(rect.top, greaterThanOrEqualTo(body.top - .01));
            expect(rect.bottom, lessThanOrEqualTo(body.bottom + .01));
          }
          if (i < 3) {
            await press(
              tester,
              find.text(language == 'en' ? 'Next' : 'Tiếp tục'),
            );
          }
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final language in ['en', 'vi']) {
    for (final width in [320.0, 390.0]) {
      for (final scale in [1.0, 2.0]) {
        for (final direction in TextDirection.values) {
          testWidgets('layout $language $width $scale $direction', (
            tester,
          ) async {
            await showWelcome(
              tester,
              language: language,
              width: width,
              scale: scale,
              direction: direction,
            );
            expect(
              MediaQuery.textScalerOf(
                tester.element(find.byType(PageView)),
              ).scale(10),
              10 * scale,
            );
            // The complete language action, not merely its visual capsule,
            // owns all four edge centers and toggles in both directions.
            for (var edge = 0; edge < 4; edge++) {
              for (var toggle = 0; toggle < 2; toggle++) {
                final label = toggle == 0
                    ? language.toUpperCase()
                    : (language == 'en' ? 'VI' : 'EN');
                final action = find
                    .ancestor(
                      of: find.text(label),
                      matching: find.byType(InkWell),
                    )
                    .first;
                final rect = tester.getRect(action);
                expect(rect.width, greaterThanOrEqualTo(44));
                expect(rect.height, greaterThanOrEqualTo(44));
                final point = [
                  Offset(rect.left + 1, rect.center.dy),
                  Offset(rect.right - 1, rect.center.dy),
                  Offset(rect.center.dx, rect.top + 1),
                  Offset(rect.center.dx, rect.bottom - 1),
                ][edge];
                await tester.tapAt(point);
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 500));
                expect(
                  find.text(
                    toggle == 0
                        ? (language == 'en' ? 'VI' : 'EN')
                        : language.toUpperCase(),
                  ),
                  findsOneWidget,
                );
              }
            }
            for (var edge = 0; edge < 4; edge++) {
              await press(
                tester,
                find.text(language == 'en' ? 'Next' : 'Tiếp tục'),
              );
              final rect = tester.getRect(
                find.byKey(const ValueKey('welcome-back-action')),
              );
              expect(rect.size, const Size(44, 44));
              final point = [
                Offset(rect.left + 1, rect.center.dy),
                Offset(rect.right - 1, rect.center.dy),
                Offset(rect.center.dx, rect.top + 1),
                Offset(rect.center.dx, rect.bottom - 1),
              ][edge];
              await tester.tapAt(point);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 500));
              expect(find.text('01 / 04'), findsOneWidget);
            }
            final pills = language == 'en'
                ? [
                    ['Live tracking', 'Ready to move'],
                    ['Live route trace', 'Accurate GPS'],
                    ['Weekly trends', 'Personal bests'],
                    ['Daily streaks', 'Milestone badges'],
                  ]
                : [
                    ['GPS trực tiếp', 'Sẵn sàng'],
                    ['Lộ trình trực tiếp', 'GPS chính xác'],
                    ['Xu hướng tuần', 'Kỷ lục cá nhân'],
                    ['Chuỗi tập luyện', 'Thành tích cá nhân'],
                  ];
            for (var i = 0; i < 4; i++) {
              for (final label in [
                ...pills[i],
                i == 3
                    ? (language == 'en' ? 'Get started' : 'Bắt đầu ngay')
                    : (language == 'en' ? 'Next' : 'Tiếp tục'),
              ]) {
                final text = find.text(label);
                expect(text, findsOneWidget);
                final richFinder = find
                    .descendant(of: text, matching: find.byType(RichText))
                    .first;
                final rich = tester.widget<RichText>(richFinder);
                final size = tester.getSize(richFinder);
                final painter = TextPainter(
                  text: rich.text,
                  textDirection: direction,
                  textScaler: rich.textScaler,
                  maxLines: rich.maxLines,
                  ellipsis: rich.overflow == TextOverflow.ellipsis ? '…' : null,
                )..layout(maxWidth: size.width);
                expect(
                  painter.didExceedMaxLines,
                  isFalse,
                  reason: '$label exceeds max lines',
                );
                expect(
                  painter.height,
                  lessThanOrEqualTo(size.height + 0.01),
                  reason: '$label exceeds height',
                );
                expect(
                  painter.width,
                  lessThanOrEqualTo(size.width + 0.01),
                  reason: '$label exceeds width',
                );
                painter.dispose();
              }
              for (final finder in [
                find.byType(TextButton),
                scale == 1
                    ? find.byType(KineticButton)
                    : find.byKey(const ValueKey('welcome-large-action')),
                if (i > 0) find.byType(KineticGlassIconButton),
              ]) {
                final size = tester.getSize(finder);
                expect(size.width, greaterThanOrEqualTo(44));
                expect(size.height, greaterThanOrEqualTo(44));
              }
              if (i < 3) {
                await press(
                  tester,
                  find.text(language == 'en' ? 'Next' : 'Tiếp tục'),
                );
              }
            }
          });
        }
      }
    }
  }
}
