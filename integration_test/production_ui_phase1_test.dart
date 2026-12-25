import 'dart:math' as math;
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_streak_details_sheet.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Language extends AppLanguageNotifier {
  _Language(this.language) {
    state = language;
  }
  final AppLanguage language;
}

class _Workouts extends WorkoutList {
  _Workouts(this.count, this.complete);
  final int count;
  final bool complete;
  @override
  Future<List<WorkoutSession>> build() async {
    final now = DateTime.now();
    return [
      for (var i = 0; i < count; i++)
        (() {
          final date = DateTime(
            now.year,
            now.month,
            now.day - i - (complete ? 0 : 1),
          );
          return WorkoutSession(
            id: 'fixture-$i',
            userId: 'fixture',
            activityType: 'walking',
            startedAt: date,
            endedAt: date.add(const Duration(minutes: 10)),
            durationSec: 600,
            distanceKm: 1,
            steps: 1000,
            avgSpeedKmh: 6,
            caloriesKcal: 40,
            mode: 'outdoor',
            createdAt: date,
            routeMatchMetricsJson:
                '{"achievement_eligibility":{"version":1,"status":"legacy","authority":"server"}}',
          );
        })(),
    ];
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('private synthetic production UI states and drag', (
    tester,
  ) async {
    Future<void> checkpoint(String name) async {
      debugPrint('CHECKPOINT $name');
      await Future<void>.delayed(const Duration(seconds: 2));
    }

    for (final fixture in [
      (0, false, AppLanguage.vi),
      (7, true, AppLanguage.vi),
      (365, false, AppLanguage.vi),
      (7, false, AppLanguage.en),
    ]) {
      final (count, complete, language) = fixture;
      SharedPreferences.setMockInitialValues({
        kAppLanguagePrefKey: language.name,
      });
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('$count-$complete-$language'),
          overrides: [
            appLanguageProvider.overrideWith((_) => _Language(language)),
            workoutListProvider.overrideWith(() => _Workouts(count, complete)),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: KineticTheme.lightTheme,
            darkTheme: KineticTheme.darkTheme,
            themeMode: ThemeMode.system,
            builder: (context, child) => Stack(
              children: [
                child!,
                Positioned(
                  bottom: 4,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: ColoredBox(
                        color: Colors.black87,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          child: MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.0,
                            child: const Text(
                              '© 2026 AETRON · NO UNAUTHORIZED COPYING',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            home: Scaffold(
              body: Center(
                child: Builder(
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
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          language == AppLanguage.vi ? 'ngày liên tiếp' : 'days streak',
        ),
        findsOneWidget,
      );
      await checkpoint(
        'streak-$count-${complete ? 'complete' : 'incomplete'}-${language.name}',
      );
      if (count == 365) {
        final today = DateTime.now();
        final months = (today.year - 2024) * 12 + today.month - 2;
        final previous = find.byTooltip(
          language == AppLanguage.vi ? 'Tháng trước' : 'Previous month',
        );
        await tester.ensureVisible(previous);
        await tester.pumpAndSettle();
        for (var i = 0; i < months; i++) {
          await tester.tap(previous);
          await tester.pump();
        }
        expect(find.text('29'), findsOneWidget);
        await checkpoint('streak-leap-vi');
      }
      final scroll = find
          .descendant(
            of: find.byType(KineticStreakDetailsSheet),
            matching: find.byType(SingleChildScrollView),
          )
          .first;
      await tester.drag(scroll, const Offset(0, -260));
      await tester.pumpAndSettle();
      await checkpoint('streak-middle-$count-${language.name}');
      if (count == 365) {
        final calendar = find
            .descendant(
              of: find.byType(KineticStreakDetailsSheet),
              matching: find.byType(SingleChildScrollView),
            )
            .last;
        await tester.ensureVisible(calendar);
        await tester.pumpAndSettle();
        await checkpoint('streak-calendar-left-vi');
        await tester.drag(calendar, const Offset(-1500, 0));
        await tester.pumpAndSettle();
        await checkpoint('streak-calendar-right-vi');
        for (final day in ['1', '29']) {
          final date = find.text(day);
          expect(date, findsOneWidget);
          await tester.ensureVisible(date);
          await tester.pumpAndSettle();
          await checkpoint('streak-calendar-day-$day-vi');
        }
      }
      await tester.ensureVisible(
        find.byKey(const ValueKey('streak-workout-action')),
      );
      await tester.pumpAndSettle();
      await tester.drag(scroll, const Offset(0, -1500));
      await tester.pumpAndSettle();
      await checkpoint('streak-bottom-$count-${language.name}');
      await tester.tap(find.byKey(const ValueKey('streak-workout-action')));
      await tester.pumpAndSettle();
      expect(find.byType(KineticStreakDetailsSheet), findsNothing);
      expect(
        ProviderScope.containerOf(
          tester.element(find.text('Open')),
        ).read(mainTabControllerProvider),
        activityTabIndex,
      );
    }
    var selected = 'a';
    var commitCount = 0;
    var feedbackCount = 0;
    var category = 'all';
    var themeChoice = 'dark';
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: KineticTheme.lightTheme,
        darkTheme: KineticTheme.darkTheme,
        themeMode: ThemeMode.system,
        home: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      update = setState;
                      final rowHeight = math.max(
                        60.0,
                        MediaQuery.textScalerOf(context).scale(16) * 1.5,
                      );
                      final categoryWidth = math.max(
                        110.0,
                        MediaQuery.textScalerOf(context).scale(16) * 3.2,
                      );
                      return ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          const Text('Điều hướng'),
                          KineticDragSelection<String>(
                            snapshot: SelectionSnapshot(
                              items: const [
                                SelectionItem(id: 'a', label: 'Alpha'),
                                SelectionItem(id: 'b', label: 'Beta'),
                                SelectionItem(id: 'c', label: 'Gamma'),
                              ],
                              visualMatchIds: {selected},
                              lensAnchorId: selected,
                            ),
                            onCommit: (id) {
                              commitCount++;
                              update(() => selected = id);
                            },
                            feedback: () => feedbackCount++,
                            notifySameValue: true,
                            itemBuilder: (context, view) => SizedBox(
                              key: view.layoutKey,
                              width: 90,
                              height: rowHeight,
                              child: Center(child: Text(view.id.toUpperCase())),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text('Danh mục'),
                          SizedBox(
                            height: rowHeight,
                            child: KineticDragSelection<String>(
                              scrollable: true,
                              snapshot: SelectionSnapshot(
                                items: const [
                                  SelectionItem(id: 'all', label: 'Tất cả'),
                                  SelectionItem(
                                    id: 'distance',
                                    label: 'Quãng đường',
                                  ),
                                  SelectionItem(id: 'time', label: 'Thời gian'),
                                  SelectionItem(
                                    id: 'habit',
                                    label: 'Thói quen',
                                  ),
                                ],
                                visualMatchIds: {category},
                                lensAnchorId: category,
                              ),
                              onCommit: (id) => update(() => category = id),
                              feedback: () {},
                              notifySameValue: true,
                              itemBuilder: (context, view) => SizedBox(
                                key: view.layoutKey,
                                width: categoryWidth,
                                height: rowHeight,
                                child: Center(
                                  child: Text(switch (view.id) {
                                    'all' => 'All',
                                    'distance' => 'Km',
                                    'time' => 'Time',
                                    _ => 'Day',
                                  }),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text('Giao diện'),
                          SizedBox(
                            height: rowHeight * 2.2,
                            child: KineticDragSelection<String>(
                              axis: Axis.vertical,
                              scrollable: true,
                              snapshot: SelectionSnapshot(
                                items: const [
                                  SelectionItem(id: 'dark', label: 'Tối'),
                                  SelectionItem(id: 'light', label: 'Sáng'),
                                  SelectionItem(
                                    id: 'system',
                                    label: 'Hệ thống',
                                  ),
                                ],
                                visualMatchIds: {themeChoice},
                                lensAnchorId: themeChoice,
                              ),
                              onCommit: (id) => update(() => themeChoice = id),
                              feedback: () {},
                              notifySameValue: true,
                              itemBuilder: (context, view) => SizedBox(
                                key: view.layoutKey,
                                width: 240,
                                height: rowHeight,
                                child: Center(child: Text(view.id)),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1,
                  child: const Text(
                    '© 2026 AETRON · NO UNAUTHORIZED COPYING',
                    style: TextStyle(fontSize: 9),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await checkpoint('selection-start');
    final a = tester.getCenter(find.text('A'));
    final b = tester.getCenter(find.text('B'));
    final c = tester.getCenter(find.text('C'));
    binding.shouldPropagateDevicePointerEvents = true;
    final view = binding.renderViews.first;
    Offset global(Offset local) => binding.localToGlobal(local, view);
    void down(int pointer, Offset point) => binding.handlePointerEventForSource(
      PointerDownEvent(
        pointer: pointer,
        viewId: view.flutterView.viewId,
        position: global(point),
      ),
    );
    void move(int pointer, Offset from, Offset to) =>
        binding.handlePointerEventForSource(
          PointerMoveEvent(
            pointer: pointer,
            viewId: view.flutterView.viewId,
            position: global(to),
            delta: global(to) - global(from),
          ),
        );
    void up(int pointer, Offset point) => binding.handlePointerEventForSource(
      PointerUpEvent(
        pointer: pointer,
        viewId: view.flutterView.viewId,
        position: global(point),
      ),
    );
    void cancel(int pointer, Offset point) =>
        binding.handlePointerEventForSource(
          PointerCancelEvent(
            pointer: pointer,
            viewId: view.flutterView.viewId,
            position: global(point),
          ),
        );
    debugPrint('SYNTHETIC POINTER INPUT; no physical touch: a=$a b=$b c=$c');
    final lens = find.byKey(const ValueKey('kinetic-selection-lens')).first;
    final initialLens = tester.getRect(lens);
    down(40, a);
    move(40, a, b);
    await tester.pump();
    cancel(40, b);
    await tester.pumpAndSettle();
    expect(selected, 'a');
    expect(commitCount, 0);
    expect(tester.getRect(lens), initialLens);
    await checkpoint('selection-cancel');
    feedbackCount = 0;
    down(41, a);
    await tester.pump(const Duration(milliseconds: 650));
    await checkpoint('selection-hold');
    move(41, a, c);
    await tester.pump();
    expect(feedbackCount, 2);
    await checkpoint('selection-forward');
    move(41, c, b);
    await tester.pump();
    expect(feedbackCount, 3);
    await checkpoint('selection-reverse');
    up(41, b);
    await tester.pumpAndSettle();
    expect(selected, 'b');
    expect(commitCount, 1);
    expect(feedbackCount, 3);
    debugPrint('SYNTHETIC logical feedback crossings=$feedbackCount');
    await checkpoint('selection-commit');
    await tester.ensureVisible(find.text('All'));
    await tester.pumpAndSettle();
    final categoryStart = tester.getCenter(find.text('All'));
    final categoryTarget = tester.getCenter(find.text('Km'));
    down(42, categoryStart);
    move(42, categoryStart, categoryTarget);
    await tester.pump();
    await checkpoint('selection-scroll-horizontal');
    up(42, categoryTarget);
    await tester.pumpAndSettle();
    expect(category, 'distance');
    await tester.ensureVisible(find.text('dark'));
    await tester.pumpAndSettle();
    final verticalStart = tester.getCenter(find.text('dark'));
    final verticalTarget = tester.getCenter(find.text('light'));
    down(43, verticalStart);
    move(43, verticalStart, verticalTarget);
    await tester.pump();
    await checkpoint('selection-scroll-vertical');
    up(43, verticalTarget);
    await tester.pumpAndSettle();
    expect(themeChoice, 'light');
    binding.shouldPropagateDevicePointerEvents = false;
    await checkpoint('selection-final');
  });
}
