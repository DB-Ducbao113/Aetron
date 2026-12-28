import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/current_date_provider.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_sport_filter.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_streak_details_sheet.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_discipline_selector.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_category_filter_tabs.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_gender_selector.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_unit_segmented.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_theme_selector.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FixedLanguage extends AppLanguageNotifier {
  _FixedLanguage(AppLanguage lang) {
    state = lang;
  }
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'vi'}),
  );

  testWidgets('Streak sheet CTA keeps padding at 3.2x text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(750, 1624);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLanguageProvider.overrideWith((_) => _FixedLanguage(AppLanguage.vi)),
          calendarNowProvider.overrideWithValue(() => DateTime(2026, 12, 28)),
        ],
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(3.2)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const KineticStreakDetailsSheet(
                    streak: StreakData(currentStreak: 0, longestStreak: 0),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final button = find.byKey(const ValueKey('streak-workout-action'));
    final label = find.text('Bắt đầu tập để giữ chuỗi');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();

    final buttonRect = tester.getRect(button);
    final labelRect = tester.getRect(label);
    expect(labelRect.top, greaterThanOrEqualTo(buttonRect.top + 8));
    expect(labelRect.bottom, lessThanOrEqualTo(buttonRect.bottom - 8));
  });

  testWidgets(
    'KineticSegmentedControl supports drag-to-select, cancel revert, and haptic click',
    (tester) async {
      final haptics = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: StatefulBuilder(
                  builder: (context, setState) => KineticSegmentedControl(
                    preferNativeGlass: false,
                    labels: const ['Week', 'Month', 'Year'],
                    selectedIndex: selected,
                    onChanged: (next) => setState(() => selected = next),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final week = tester.getCenter(find.text('Week'));
      final month = tester.getCenter(find.text('Month'));
      final year = tester.getCenter(find.text('Year'));

      // Drag from Week -> Year and cancel: selection stays 0.
      final cancelDrag = await tester.startGesture(week);
      await tester.pump();
      await cancelDrag.moveTo(year);
      await tester.pump();
      expect(selected, 0);
      await cancelDrag.cancel();
      await tester.pumpAndSettle();
      expect(selected, 0);

      // Drag from Week -> Year -> back to Month and release: commits 1 + haptic.
      haptics.clear();
      final drag = await tester.startGesture(week);
      await tester.pump();
      await drag.moveTo(year);
      await tester.pump();
      await drag.moveTo(month);
      await tester.pump();
      expect(selected, 0);
      await drag.up();
      await tester.pumpAndSettle();
      expect(selected, 1);
      expect(
        haptics.map((c) => c.arguments),
        contains('HapticFeedbackType.selectionClick'),
      );
    },
  );

  testWidgets('App-wide selector widgets expose KineticDragSelection', (
    tester,
  ) async {
    var sport = 'all';
    var category = BadgeCategory.all;
    var goalType = GoalType.distance;
    var metric = true;
    var gender = 'male';
    var theme = ShareCardTheme.values.first;

    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: StatefulBuilder(
              builder: (context, setState) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KineticHistorySportFilter(
                    selected: sport,
                    currentLang: AppLanguage.en,
                    onSelected: (v) => setState(() => sport = v),
                  ),
                  const SizedBox(height: 12),
                  KineticCategoryFilterTabs(
                    selectedCategory: category,
                    currentLang: AppLanguage.en,
                    onSelectCategory: (v) => setState(() => category = v),
                  ),
                  const SizedBox(height: 12),
                  GoalDisciplineSelector(
                    selectedType: goalType,
                    useMetricUnits: true,
                    isVi: false,
                    onChanged: (v) => setState(() => goalType = v),
                  ),
                  const SizedBox(height: 12),
                  ProfileUnitSegmented(
                    useMetricUnits: metric,
                    currentLang: AppLanguage.en,
                    onChanged: (v) => setState(() => metric = v),
                  ),
                  const SizedBox(height: 12),
                  ProfileGenderSelector(
                    selectedGender: gender,
                    currentLang: AppLanguage.en,
                    enabled: true,
                    onChanged: (v) => setState(() => gender = v),
                  ),
                  const SizedBox(height: 12),
                  ShareThemeSelector(
                    selected: theme,
                    isVi: false,
                    onChanged: (v) => setState(() => theme = v),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(KineticDragSelection<String>), findsNWidgets(2));
    expect(find.byType(KineticDragSelection<BadgeCategory>), findsOneWidget);
    expect(find.byType(KineticDragSelection<GoalType>), findsOneWidget);
    expect(find.byType(KineticDragSelection<bool>), findsOneWidget);
    expect(find.byType(KineticDragSelection<ShareCardTheme>), findsOneWidget);
  });
}
