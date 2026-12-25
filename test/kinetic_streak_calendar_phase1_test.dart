import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_streak_details_sheet.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Language extends AppLanguageNotifier {
  _Language(AppLanguage language) {
    state = language;
  }
}

class _Workouts extends WorkoutList {
  _Workouts(this.sessions);
  final List<WorkoutSession> sessions;
  @override
  Future<List<WorkoutSession>> build() async => sessions;
}

void main() {
  testWidgets('large text keeps workout label inside the button with padding', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'vi'});
    tester.view.physicalSize = const Size(750, 1624);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLanguageProvider.overrideWith((_) => _Language(AppLanguage.vi)),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(3.2),
            ),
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

  for (final language in [AppLanguage.vi, AppLanguage.en]) {
    for (final theme in [KineticTheme.lightTheme, KineticTheme.darkTheme]) {
      testWidgets(
        'calendar and flame-free CTA: $language ${theme.brightness}',
        (tester) async {
          SharedPreferences.setMockInitialValues({
            kAppLanguagePrefKey: language.name,
          });
          tester.view.physicalSize = const Size(1080, 2400);
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appLanguageProvider.overrideWith((_) => _Language(language)),
              ],
              child: MaterialApp(
                theme: theme,
                home: Scaffold(
                  body: Builder(
                    builder: (context) => ElevatedButton(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const KineticStreakDetailsSheet(
                          streak: StreakData(
                            currentStreak: 7,
                            longestStreak: 12,
                          ),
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
          expect(find.text('Aetron Streak'), findsOneWidget);
          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is BladeIcon && widget.name == BladeIconName.flame,
            ),
            findsNothing,
          );
          expect(
            find.byTooltip(
              language == AppLanguage.vi ? 'Tháng trước' : 'Previous month',
            ),
            findsOneWidget,
          );
          expect(
            find.byTooltip(
              language == AppLanguage.vi ? 'Tháng sau' : 'Next month',
            ),
            findsOneWidget,
          );
          expect(find.textContaining('🔥'), findsNothing);
        },
      );
    }
  }

  testWidgets('month controls cross year and reach leap February', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'});
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLanguageProvider.overrideWith((_) => _Language(AppLanguage.en)),
        ],
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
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
    final now = DateTime.now();
    final months = (now.year - 2024) * 12 + now.month - 2;
    expect(months, greaterThanOrEqualTo(0));
    for (var i = 0; i < months; i++) {
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();
    }
    expect(find.text('2/2024'), findsOneWidget);
    expect(find.text('29'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    expect(find.text('1/2024'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    expect(find.text('12/2023'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(find.text('1/2024'), findsOneWidget);
  });

  for (final count in [0, 365]) {
    testWidgets(
      'long and empty counts remain usable with enlarged text: $count',
      (tester) async {
        tester.view.physicalSize = const Size(750, 1624);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: KineticTheme.darkTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => KineticStreakDetailsSheet(
                        streak: StreakData(
                          currentStreak: count,
                          longestStreak: count,
                        ),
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
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Text &&
                widget.data == '$count' &&
                widget.style?.fontSize == 72,
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('credited today exposes today and completed and retains CTA', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'});
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final session = WorkoutSession(
      id: 'fixture',
      userId: 'fixture',
      activityType: 'walking',
      startedAt: now,
      endedAt: now.add(const Duration(minutes: 10)),
      durationSec: 600,
      distanceKm: 1,
      steps: 1000,
      avgSpeedKmh: 6,
      caloriesKcal: 40,
      mode: 'outdoor',
      createdAt: now,
      routeMatchMetricsJson:
          '{"achievement_eligibility":{"version":1,"status":"legacy","authority":"server"}}',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLanguageProvider.overrideWith((_) => _Language(AppLanguage.en)),
          workoutListProvider.overrideWith(() => _Workouts([session])),
        ],
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const KineticStreakDetailsSheet(
                    streak: StreakData(currentStreak: 7, longestStreak: 12),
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
    final label = '${now.day}/${now.month}/${now.year}, today, completed';
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.label == label,
      ),
      findsOneWidget,
    );
    expect(find.text('Continue workout'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/brand/AETRON_Mark_Light.png',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
  for (final theme in [KineticTheme.lightTheme, KineticTheme.darkTheme]) {
    testWidgets('workout CTA has readable contrast in ${theme.brightness}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'});
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: theme,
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
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      final bg = button.style!.backgroundColor!.resolve({})!;
      final fg = button.style!.foregroundColor!.resolve({})!;
      final lighter = [bg.computeLuminance(), fg.computeLuminance()]..sort();
      expect(
        (lighter.last + .05) / (lighter.first + .05),
        greaterThanOrEqualTo(4.5),
      );
    });
  }
}
