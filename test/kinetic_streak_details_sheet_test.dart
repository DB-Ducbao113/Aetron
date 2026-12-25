import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_streak_details_sheet.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestViLanguageNotifier extends AppLanguageNotifier {
  _TestViLanguageNotifier() : super() {
    state = AppLanguage.vi;
  }
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'vi'}),
  );
  group('KineticStreakDetailsSheet Tests', () {
    testWidgets('renders cleanly in dark mode with core metrics and CTA', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      const streakData = StreakData(currentStreak: 5, longestStreak: 12);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLanguageProvider.overrideWith((_) => _TestViLanguageNotifier()),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) =>
                          const KineticStreakDetailsSheet(streak: streakData),
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      // Open modal sheet
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      // Verify streak count and hero label
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data == '5' &&
              widget.style?.fontSize == 72,
        ),
        findsOneWidget,
      );
      expect(find.text('ngày liên tiếp'), findsOneWidget);

      // Verify week strip labels
      expect(find.text('T2'), findsOneWidget);
      expect(find.text('CN'), findsOneWidget);

      // Verify core metrics: Best streak & Next target
      expect(find.text('Kỷ lục tốt nhất'), findsOneWidget);
      expect(find.text('12 ngày'), findsOneWidget);
      expect(find.text('Mốc tiếp theo'), findsOneWidget);
      expect(
        find.text('7 ngày'),
        findsOneWidget,
      ); // calculateNextStreakTarget(5) is 7

      // Verify single primary CTA exists
      expect(
        find.byKey(const ValueKey('streak-workout-action')),
        findsOneWidget,
      );
      expect(find.text('Bắt đầu tập để giữ chuỗi'), findsOneWidget);
    });

    testWidgets('renders seamlessly in light mode with adaptive tokens', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      const streakData = StreakData(currentStreak: 15, longestStreak: 15);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLanguageProvider.overrideWith((_) => _TestViLanguageNotifier()),
          ],
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) =>
                          const KineticStreakDetailsSheet(streak: streakData),
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      // Open modal sheet in light mode
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      // Verify 15 days streak counter via hero fontSize (metricMega)
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data == '15' &&
              widget.style?.fontSize == 72,
        ),
        findsOneWidget,
      );
      expect(find.text('ngày liên tiếp'), findsOneWidget);

      // Next target for 15 is 30
      expect(find.text('30 ngày'), findsOneWidget);
    });

    testWidgets('CTA closes the sheet and selects Activity in the shell', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final haptics = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      const streakData = StreakData(currentStreak: 3, longestStreak: 5);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) =>
                          const KineticStreakDetailsSheet(streak: streakData),
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      // Tap CTA
      await tester.tap(find.byKey(const ValueKey('streak-workout-action')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(container.read(mainTabControllerProvider), activityTabIndex);
      expect(find.text('Open Sheet'), findsOneWidget);
      expect(haptics.map((call) => call.arguments), [
        'HapticFeedbackType.lightImpact',
      ]);
    });
  });
}
