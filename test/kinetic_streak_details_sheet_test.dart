import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/current_date_provider.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_streak_details_sheet.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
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
    testWidgets('renders cleanly in dark mode with calendar, metrics and CTA', (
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
            calendarNowProvider.overrideWithValue(() => DateTime(2026, 12, 28)),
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

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      expect(find.text('Aetron Streak'), findsOneWidget);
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

      expect(find.text('Tháng 12, 2026'), findsOneWidget);
      expect(find.text('T2'), findsOneWidget);
      expect(find.text('CN'), findsOneWidget);

      expect(find.text('Kỷ lục tốt nhất'), findsOneWidget);
      expect(find.text('12 ngày'), findsOneWidget);
      expect(find.text('Mốc tiếp theo'), findsOneWidget);
      expect(find.text('7 ngày'), findsOneWidget);

      expect(find.byType(KineticButton), findsOneWidget);
      expect(
        find.byKey(const ValueKey('streak-workout-action')),
        findsOneWidget,
      );
      expect(find.text('Bắt đầu tập để giữ chuỗi'), findsOneWidget);
    });

    testWidgets('renders seamlessly in light mode with month navigation', (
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
            calendarNowProvider.overrideWithValue(() => DateTime(2024, 3, 15)),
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

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data == '15' &&
              widget.style?.fontSize == 72,
        ),
        findsOneWidget,
      );
      expect(find.text('Tháng 3, 2024'), findsOneWidget);
      expect(find.text('30 ngày'), findsOneWidget);

      await tester.tap(find.byTooltip('Tháng trước'));
      await tester.pumpAndSettle();
      expect(find.text('Tháng 2, 2024'), findsOneWidget);
      expect(find.text('29'), findsOneWidget);
    });

    testWidgets('CTA closes the sheet and selects Activity in the shell', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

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

      await tester.ensureVisible(
        find.byKey(const ValueKey('streak-workout-action')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('streak-workout-action')));
      await tester.pumpAndSettle();

      expect(container.read(mainTabControllerProvider), activityTabIndex);
      expect(find.byType(KineticStreakDetailsSheet), findsNothing);
    });
  });
}
