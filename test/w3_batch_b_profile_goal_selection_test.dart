import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_category_filter_tabs.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/personal_records.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/personal_records_trophy_wall.dart';
import 'package:flutter/services.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/achievements_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/goal_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_setup_screen.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'kinetic_goal_screen_test.dart' as goal_harness;
import 'package:flutter_test/flutter_test.dart';
import 'selection_test_actions.dart';

class _CountingUnitStore extends InMemorySharedPreferencesStore {
  _CountingUnitStore() : super.withData({'flutter.$kMetricUnitsPrefKey': true});
  final writes = <Object>[];
  @override
  Future<bool> setValue(String valueType, String key, Object value) {
    if (key == 'flutter.$kMetricUnitsPrefKey') writes.add(value);
    return super.setValue(valueType, key, value);
  }
}

Future<void> _verifyCallerMatrix<T>(
  WidgetTester tester,
  Finder Function() findGroup,
  List<Object?> haptics, {
  required int sameCallbacks,
  required int tapHaptics,
}) async {
  final commits = <T>[];
  ValueChanged<T>? baseCallback;
  ValueChanged<T>? installedCallback;
  Future<void> instrument() async {
    final group = findGroup();
    await tester.ensureVisible(group);
    await tester.pump(const Duration(milliseconds: 500));
    final element = tester.element(group) as StatefulElement;
    final original = element.widget as KineticDragSelection<T>;
    if (!identical(original.onCommit, installedCallback)) {
      baseCallback = original.onCommit;
    }
    installedCallback = (value) {
      commits.add(value);
      baseCallback!(value);
    };
    tester.binding.buildOwner!.buildScope(element, () {
      element.update(
        KineticDragSelection<T>(
          key: original.key,
          snapshot: original.snapshot,
          onCommit: installedCallback!,
          feedback: original.feedback,
          notifySameValue: original.notifySameValue,
          itemBuilder: original.itemBuilder,
          axis: original.axis,
          scrollable: original.scrollable,
          commitFeedback: original.commitFeedback,
          isSameValue: original.isSameValue,
        ),
      );
    });
    await tester.pump();
  }

  Finder controls() => find.descendant(
    of: findGroup(),
    matching: find.byType(FocusableActionDetector),
  );
  int selectedIndex() {
    final selection = tester.widget<KineticDragSelection<T>>(findGroup());
    return selection.snapshot.items.indexWhere(
      (item) => item.id == selection.snapshot.lensAnchorId,
    );
  }

  await tester.ensureVisible(findGroup());
  await tester.pump(const Duration(milliseconds: 500));
  if (selectedIndex() < 0) {
    await tester.tap(controls().first.hitTestable());
    await tester.pump(const Duration(milliseconds: 500));
  }
  await instrument();
  final initial = selectedIndex();
  expect(initial, greaterThanOrEqualTo(0));
  haptics.clear();
  expect(controls().at(initial).hitTestable(), findsOneWidget);
  await tester.tap(controls().at(initial).hitTestable());
  await tester.pump(const Duration(milliseconds: 500));
  expect(commits.length, sameCallbacks);
  expect(haptics.length, sameCallbacks == 0 ? 0 : tapHaptics);
  await instrument();
  final next = initial == 0 ? 1 : 0;
  haptics.clear();
  expect(controls().at(next).hitTestable(), findsOneWidget);
  await tester.tap(controls().at(next).hitTestable());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
  expect(commits.length, sameCallbacks + 1);
  expect(haptics.length, tapHaptics);
  expect(selectedIndex(), next);
  await instrument();
  final anchor = selectedIndex();
  final adjacent = anchor == 0 ? 1 : 0;
  haptics.clear();
  final drag = await tester.startGesture(
    tester.getCenter(controls().at(anchor)),
  );
  await tester.pump(const Duration(milliseconds: 600));
  await drag.moveTo(tester.getCenter(controls().at(adjacent)));
  await tester.pump();
  expect(haptics, ['HapticFeedbackType.selectionClick']);
  await drag.moveTo(tester.getCenter(controls().at(anchor)));
  await tester.pump();
  expect(haptics, [
    'HapticFeedbackType.selectionClick',
    'HapticFeedbackType.selectionClick',
  ]);
  await drag.cancel();
  await tester.pump(const Duration(milliseconds: 500));
  expect(haptics.length, 2);
  expect(commits.length, sameCallbacks + 1);
  expect(selectedIndex(), anchor);
}

void main() {
  for (final family in ['achievements', 'goal', 'profile']) {
    testWidgets('per-caller same changed cancel and reversal matrix $family', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final haptics = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              haptics.add(call.arguments);
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      if (family == 'achievements') {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: KineticTheme.darkTheme,
              home: const AchievementsScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await _verifyCallerMatrix<int>(
          tester,
          () => find.byType(KineticDragSelection<int>).first,
          haptics,
          sameCallbacks: 1,
          tapHaptics: 1,
        );
        await _verifyCallerMatrix<int>(
          tester,
          () => find.byType(KineticDragSelection<int>).last,
          haptics,
          sameCallbacks: 1,
          tapHaptics: 1,
        );
      } else if (family == 'goal') {
        await tester.pumpWidget(
          goal_harness.createGoalScreenTestHarness(language: AppLanguage.en),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await _verifyCallerMatrix<GoalType>(
          tester,
          () => find.byType(KineticDragSelection<GoalType>),
          haptics,
          sameCallbacks: 0,
          tapHaptics: 1,
        );
        await _verifyCallerMatrix<GoalPeriod>(
          tester,
          () => find.byType(KineticDragSelection<GoalPeriod>),
          haptics,
          sameCallbacks: 0,
          tapHaptics: 1,
        );
        await _verifyCallerMatrix<String>(
          tester,
          () => find.byType(KineticDragSelection<String>),
          haptics,
          sameCallbacks: 1,
          tapHaptics: 1,
        );
      } else {
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: ProfileSetupScreen())),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await _verifyCallerMatrix<bool>(
          tester,
          () => find.byType(KineticDragSelection<bool>),
          haptics,
          sameCallbacks: 1,
          tapHaptics: 0,
        );
        await _verifyCallerMatrix<String>(
          tester,
          () => find.byType(KineticDragSelection<String>),
          haptics,
          sameCallbacks: 1,
          tapHaptics: 0,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'badge same changed and cancelled reversal count commits and haptics',
    (tester) async {
      final commits = <BadgeCategory>[];
      final ticks = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              ticks.add(call.arguments);
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      var selected = BadgeCategory.all;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => KineticCategoryFilterTabs(
                selectedCategory: selected,
                currentLang: AppLanguage.en,
                onSelectCategory: (value) {
                  commits.add(value);
                  setState(() => selected = value);
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final group = find.byType(KineticDragSelection<BadgeCategory>);
      final options = find.descendant(
        of: group,
        matching: find.byType(FocusableActionDetector),
      );
      await tester.tap(options.first.hitTestable());
      await tester.pumpAndSettle();
      expect(commits, [BadgeCategory.all]);
      expect(ticks, ['HapticFeedbackType.selectionClick']);
      ticks.clear();
      final gesture = await tester.startGesture(
        tester.getCenter(options.first),
      );
      await gesture.moveTo(tester.getCenter(options.at(2)));
      await tester.pump();
      await gesture.moveTo(tester.getCenter(options.at(1)));
      await tester.pump();
      expect(ticks, hasLength(3));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(commits, [BadgeCategory.all]);
      ticks.clear();
      await tester.tap(options.at(1).hitTestable());
      await tester.pumpAndSettle();
      expect(commits, [BadgeCategory.all, BadgeCategory.milestone]);
      expect(ticks, ['HapticFeedbackType.selectionClick']);
    },
  );
  for (final family in ['profile', 'goal', 'achievements']) {
    testWidgets(
      'light 390x844 actual $family selectors have targets and focus',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({});
        final Widget app = family == 'goal'
            ? goal_harness.createGoalScreenTestHarness(
                theme: KineticTheme.lightTheme,
              )
            : ProviderScope(
                child: MaterialApp(
                  theme: KineticTheme.lightTheme,
                  home: family == 'profile'
                      ? const ProfileSetupScreen()
                      : const AchievementsScreen(),
                ),
              );
        await tester.pumpWidget(app);
        await tester.pump(const Duration(milliseconds: 350));
        final groups = family == 'profile'
            ? [
                find.byType(KineticDragSelection<bool>),
                find.byType(KineticDragSelection<String>),
              ]
            : family == 'goal'
            ? [
                find.byType(KineticDragSelection<GoalType>),
                find.byType(KineticDragSelection<GoalPeriod>),
                find.byType(KineticDragSelection<String>),
              ]
            : [
                find.byType(KineticDragSelection<int>),
                find.byType(KineticDragSelection<BadgeCategory>),
              ];
        for (final group in groups) {
          expect(group, findsOneWidget);
          await checkSelectionTargetsAndFocus(tester, group);
          final actions = find.descendant(
            of: group,
            matching: find.byType(FocusableActionDetector),
          );
          final focusIndex = List.generate(actions.evaluate().length, (i) {
            final probe = find
                .descendant(
                  of: actions.at(i),
                  matching: find.byType(ExcludeSemantics),
                )
                .first;
            return Focus.of(tester.element(probe)).hasPrimaryFocus;
          }).indexOf(true);
          expect(focusIndex, greaterThanOrEqualTo(0));
          final dynamic before = tester.widget(group);
          final Object expectedId = before.snapshot.items[focusIndex].id;
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump(const Duration(milliseconds: 350));
          expect(group, findsOneWidget);
          final dynamic after = tester.widget(group);
          expect(after.snapshot.lensAnchorId, expectedId);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'profile units same and changed selections count writes and convert once',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = _CountingUnitStore();
      SharedPreferencesStorePlatform.instance = store;
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: ProfileSetupScreen())),
      );
      await tester.pumpAndSettle();
      Finder field(String hint) => find.byWidgetPredicate(
        (widget) => widget is TextField && widget.decoration?.hintText == hint,
      );
      await tester.ensureVisible(field('kg'));
      await tester.enterText(field('kg'), '70');
      await tester.ensureVisible(field('cm'));
      await tester.enterText(field('cm'), '170');
      final selector = find.byType(KineticDragSelection<bool>);
      await tester.ensureVisible(selector);
      await tester.pumpAndSettle();
      final controls = find.descendant(
        of: selector,
        matching: find.byType(FocusableActionDetector),
      );
      await tester.tap(controls.first.hitTestable());
      await tester.pumpAndSettle();
      expect(store.writes, isEmpty);
      expect(tester.widget<TextField>(field('kg')).controller!.text, '70');
      await tester.tap(controls.last.hitTestable());
      await tester.pumpAndSettle();
      expect(store.writes, [false]);
      expect(tester.widget<TextField>(field('lb')).controller!.text, '154.3');
      expect(tester.widget<TextField>(field('ft')).controller!.text, '5');
      await tester.tap(controls.last.hitTestable());
      await tester.pumpAndSettle();
      expect(store.writes, [false]);
      expect(tester.widget<TextField>(field('lb')).controller!.text, '154.3');
    },
  );
  testWidgets('actual goal controls expose all three drag selections', (
    tester,
  ) async {
    await tester.pumpWidget(goal_harness.createGoalScreenTestHarness());
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(KineticDragSelection<GoalType>), findsOneWidget);
    expect(find.byType(KineticDragSelection<GoalPeriod>), findsOneWidget);
    expect(find.byType(KineticDragSelection<String>), findsOneWidget);
  });
  testWidgets('actual setup exposes unit and gender drag selections', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: ProfileSetupScreen())),
    );
    await tester.pumpAndSettle();
    expect(find.byType(KineticDragSelection<bool>), findsOneWidget);
    expect(find.byType(KineticDragSelection<String>), findsOneWidget);
  });
  testWidgets('actual achievements exposes fixed drag selection', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const AchievementsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(KineticDragSelection<int>), findsOneWidget);
  });
  testWidgets(
    'goal drag previews and cancellation never save, then changed commit resets',
    (tester) async {
      final notifier = goal_harness.FakeUserGoalNotifier();
      final ticks = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') ticks.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        goal_harness.createGoalScreenTestHarness(
          goalNotifier: notifier,
          language: AppLanguage.en,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final selector = find.byType(KineticDragSelection<GoalType>);
      await tester.ensureVisible(selector);
      await tester.pump();
      final items = find.descendant(
        of: selector,
        matching: find.byType(FocusableActionDetector),
      );
      expect(items, findsNWidgets(3));
      final a = tester.getCenter(items.at(0));
      final b = tester.getCenter(items.at(1));
      final c = tester.getCenter(items.at(2));
      final gesture = await tester.startGesture(a);
      await gesture.moveTo(c);
      await tester.pump();
      await gesture.moveTo(b);
      await tester.pump();
      expect(
        tester
            .widget<KineticDragSelection<GoalType>>(selector)
            .snapshot
            .lensAnchorId,
        GoalType.distance,
      );
      expect(notifier.savedGoal, isNull);
      expect(ticks.length, 3);
      await gesture.cancel();
      await tester.pump();
      expect(
        tester
            .widget<KineticDragSelection<GoalType>>(selector)
            .snapshot
            .lensAnchorId,
        GoalType.distance,
      );
      expect(notifier.savedGoal, isNull);
      ticks.clear();
      final same = await tester.startGesture(a);
      await same.up();
      await tester.pump();
      expect(ticks, isEmpty);
      final changed = await tester.startGesture(b);
      await changed.up();
      await tester.pump();
      expect(
        tester
            .widget<KineticDragSelection<GoalType>>(selector)
            .snapshot
            .lensAnchorId,
        GoalType.workouts,
      );
      expect(ticks.length, 1);
      expect(notifier.savedGoal, isNull);
    },
  );

  testWidgets(
    'goal preset snapshot follows exact tolerance and Save is independent',
    (tester) async {
      final notifier = goal_harness.FakeUserGoalNotifier();
      await tester.pumpWidget(
        goal_harness.createGoalScreenTestHarness(
          goalNotifier: notifier,
          language: AppLanguage.en,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final selector = find.byType(KineticDragSelection<String>);
      await tester.ensureVisible(selector);
      await tester.pump();
      final before = tester
          .widget<KineticDragSelection<String>>(selector)
          .snapshot;
      expect(before.visualMatchIds, isEmpty);
      expect(before.lensAnchorId, isNull);
      final items = find.descendant(
        of: selector,
        matching: find.byType(FocusableActionDetector),
      );
      final target = tester.getCenter(items.first);
      final gesture = await tester.startGesture(target);
      expect(notifier.savedGoal, isNull);
      await gesture.up();
      await tester.pump();
      final after = tester
          .widget<KineticDragSelection<String>>(selector)
          .snapshot;
      expect(after.visualMatchIds, {'starter'});
      expect(after.lensAnchorId, 'starter');
      expect(notifier.savedGoal, isNull);
    },
  );

  testWidgets(
    'setup unit preview does not persist and tap commits preference',
    (tester) async {
      SharedPreferences.setMockInitialValues({kMetricUnitsPrefKey: true});
      final ticks = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') ticks.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: ProfileSetupScreen())),
      );
      await tester.pumpAndSettle();
      final selector = find.byType(KineticDragSelection<bool>);
      await tester.ensureVisible(selector);
      await tester.pumpAndSettle();
      final items = find.descendant(
        of: selector,
        matching: find.byType(FocusableActionDetector),
      );
      final gesture = await tester.startGesture(tester.getCenter(items.first));
      await gesture.moveTo(tester.getCenter(items.last));
      await tester.pump();
      expect(
        (await SharedPreferences.getInstance()).getBool(kMetricUnitsPrefKey),
        true,
      );
      expect(ticks.length, 1);
      await gesture.cancel();
      await tester.pump();
      expect(
        (await SharedPreferences.getInstance()).getBool(kMetricUnitsPrefKey),
        true,
      );
      ticks.clear();
      final tap = await tester.startGesture(tester.getCenter(items.last));
      await tap.up();
      await tester.pumpAndSettle();
      expect(
        (await SharedPreferences.getInstance()).getBool(kMetricUnitsPrefKey),
        false,
      );
      expect(ticks, isEmpty);
    },
  );

  for (final width in [320.0, 390.0]) {
    for (final direction in TextDirection.values) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'actual selectors meet target size width=$width direction=$direction scale=$scale',
          (tester) async {
            tester.view.physicalSize = Size(width * 2, 1800 * 2);
            tester.view.devicePixelRatio = 2;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });
            SharedPreferences.setMockInitialValues({});
            Widget wrap(Widget child, {bool goal = false}) => ProviderScope(
              key: UniqueKey(),
              overrides: [
                if (goal)
                  userGoalProvider.overrideWith(
                    (ref) => goal_harness.FakeUserGoalNotifier(),
                  ),
              ],
              child: MaterialApp(
                theme: KineticTheme.darkTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                    disableAnimations: true,
                  ),
                  child: Directionality(
                    textDirection: direction,
                    child: child!,
                  ),
                ),
                home: child,
              ),
            );
            void targets(Finder selection, int count) {
              final found = find.descendant(
                of: selection,
                matching: find.byType(FocusableActionDetector),
              );
              expect(found, findsNWidgets(count));
              for (var i = 0; i < count; i++) {
                final size = tester.getSize(found.at(i));
                expect(size.width, greaterThanOrEqualTo(44));
                expect(size.height, greaterThanOrEqualTo(44));
              }
            }

            await tester.pumpWidget(wrap(const ProfileSetupScreen()));
            await tester.pumpAndSettle();
            targets(find.byType(KineticDragSelection<bool>), 2);
            targets(find.byType(KineticDragSelection<String>), 2);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(wrap(const GoalScreen(), goal: true));
            await tester.pump(const Duration(milliseconds: 300));
            targets(find.byType(KineticDragSelection<GoalType>), 3);
            targets(find.byType(KineticDragSelection<GoalPeriod>), 2);
            targets(find.byType(KineticDragSelection<String>), 4);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(wrap(const AchievementsScreen()));
            await tester.pumpAndSettle();
            targets(find.byType(KineticDragSelection<int>), 2);
            targets(find.byType(KineticDragSelection<BadgeCategory>), 6);
            expect(tester.takeException(), isNull);
            final view = find.byType(KineticDragSelection<int>);
            await tester.ensureVisible(view);
            await tester.pumpAndSettle();
            final options = find.descendant(
              of: view,
              matching: find.byType(FocusableActionDetector),
            );
            final tap = await tester.startGesture(
              tester.getCenter(options.last),
            );
            await tap.up();
            await tester.pumpAndSettle();
            final groups = find.byType(KineticDragSelection<int>);
            expect(groups, findsNWidgets(2));
            targets(groups.last, 3);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  for (final sample in [
    (20.49, true, true),
    (20.5, true, false),
    (20.51, true, false),
    (20.0, false, true),
  ]) {
    testWidgets('preset strict tolerance and units $sample', (tester) async {
      final now = DateTime(2026);
      final goal = UserGoal(
        id: 'goal',
        userId: 'user',
        goalType: GoalType.distance,
        targetValue: sample.$1,
        period: GoalPeriod.weekly,
        createdAt: now,
        updatedAt: now,
      );
      final notifier = goal_harness.FakeUserGoalNotifier(goal);
      await tester.pumpWidget(
        goal_harness.createGoalScreenTestHarness(
          goalNotifier: notifier,
          language: AppLanguage.en,
          useMetric: sample.$2,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final snapshot = tester
          .widget<KineticDragSelection<String>>(
            find.byType(KineticDragSelection<String>),
          )
          .snapshot;
      expect(snapshot.visualMatchIds, sample.$3 ? {'starter'} : <String>{});
      expect(snapshot.lensAnchorId, sample.$3 ? 'starter' : null);
      expect(notifier.savedGoal, isNull);
    });
  }

  testWidgets(
    'badge unselected drag scrolls, held unselected drag commits only on release',
    (tester) async {
      final commits = <BadgeCategory>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 280,
                child: KineticCategoryFilterTabs(
                  selectedCategory: BadgeCategory.all,
                  currentLang: AppLanguage.en,
                  onSelectCategory: commits.add,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final group = find.byType(KineticDragSelection<BadgeCategory>);
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: group, matching: find.byType(Scrollable)).first,
      );
      final unselected = tester.getCenter(find.text('Milestones'));
      final ordinary = await tester.startGesture(unselected);
      await ordinary.moveBy(const Offset(-35, 0));
      await tester.pump();
      await ordinary.moveBy(const Offset(-40, 0));
      await tester.pump();
      await ordinary.up();
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThan(0));
      expect(commits, isEmpty);
      scrollable.position.jumpTo(0);
      await tester.pumpAndSettle();
      final held = await tester.startGesture(
        tester.getCenter(find.text('Milestones')),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await held.moveTo(tester.getCenter(find.text('Streak')));
      await tester.pump();
      expect(commits, isEmpty);
      await held.up();
      await tester.pumpAndSettle();
      expect(commits, [BadgeCategory.streak]);
    },
  );

  testWidgets(
    'badge keyboard focus paints and Enter activates once without commit haptic on focus',
    (tester) async {
      final commits = <BadgeCategory>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 300,
                child: KineticCategoryFilterTabs(
                  selectedCategory: BadgeCategory.all,
                  currentLang: AppLanguage.en,
                  onSelectCategory: commits.add,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final items = find.descendant(
        of: find.byType(KineticDragSelection<BadgeCategory>),
        matching: find.byType(FocusableActionDetector),
      );
      final probe = find
          .descendant(of: items.at(1), matching: find.byType(ExcludeSemantics))
          .first;
      for (
        var i = 0;
        i < 20 && !Focus.of(tester.element(probe)).hasPrimaryFocus;
        i++
      ) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(Focus.of(tester.element(probe)).hasPrimaryFocus, isTrue);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('kinetic-selection-focus')),
        findsOneWidget,
      );
      expect(commits, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(commits, [BadgeCategory.milestone]);
    },
  );

  testWidgets('achievement view and record filters commit after reversal', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final ticks = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') ticks.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const AchievementsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    var groups = find.byType(KineticDragSelection<int>);
    await tester.ensureVisible(groups.first);
    await tester.pumpAndSettle();
    var controls = find.descendant(
      of: groups.first,
      matching: find.byType(FocusableActionDetector),
    );
    final view = await tester.startGesture(tester.getCenter(controls.first));
    await view.moveTo(tester.getCenter(controls.last));
    await tester.pump();
    expect(
      tester
          .widget<KineticDragSelection<int>>(groups.first)
          .snapshot
          .lensAnchorId,
      0,
    );
    await view.up();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<KineticDragSelection<int>>(groups.first)
          .snapshot
          .lensAnchorId,
      1,
    );
    expect(ticks.length, 1);
    groups = find.byType(KineticDragSelection<int>);
    expect(groups, findsNWidgets(2));
    await tester.ensureVisible(groups.last);
    await tester.pumpAndSettle();
    controls = find.descendant(
      of: groups.last,
      matching: find.byType(FocusableActionDetector),
    );
    ticks.clear();
    final drag = await tester.startGesture(tester.getCenter(controls.at(0)));
    await drag.moveTo(tester.getCenter(controls.at(2)));
    await tester.pump();
    await drag.moveTo(tester.getCenter(controls.at(1)));
    await tester.pump();
    expect(
      tester
          .widget<KineticDragSelection<int>>(groups.last)
          .snapshot
          .lensAnchorId,
      0,
    );
    expect(ticks.length, 3);
    await drag.up();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<KineticDragSelection<int>>(groups.last)
          .snapshot
          .lensAnchorId,
      1,
    );
    expect(ticks.length, 3);
  });

  testWidgets('goal period and presets retain previews until commit', (
    tester,
  ) async {
    final notifier = goal_harness.FakeUserGoalNotifier();
    final ticks = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') ticks.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      goal_harness.createGoalScreenTestHarness(
        goalNotifier: notifier,
        language: AppLanguage.en,
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final period = find.byType(KineticDragSelection<GoalPeriod>);
    await tester.ensureVisible(period);
    await tester.pump();
    var controls = find.descendant(
      of: period,
      matching: find.byType(FocusableActionDetector),
    );
    var drag = await tester.startGesture(tester.getCenter(controls.first));
    await drag.moveTo(tester.getCenter(controls.last));
    await tester.pump();
    await drag.moveTo(tester.getCenter(controls.first));
    await tester.pump();
    expect(
      tester
          .widget<KineticDragSelection<GoalPeriod>>(period)
          .snapshot
          .lensAnchorId,
      GoalPeriod.weekly,
    );
    expect(ticks.length, 2);
    await drag.up();
    await tester.pump();
    expect(ticks.length, 2);
    expect(notifier.savedGoal, isNull);
    final preset = find.byType(KineticDragSelection<String>);
    await tester.ensureVisible(preset);
    await tester.pump();
    controls = find.descendant(
      of: preset,
      matching: find.byType(FocusableActionDetector),
    );
    ticks.clear();
    drag = await tester.startGesture(tester.getCenter(controls.at(0)));
    await drag.moveTo(tester.getCenter(controls.at(2)));
    await tester.pump();
    await drag.moveTo(tester.getCenter(controls.at(1)));
    await tester.pump();
    expect(
      tester.widget<KineticDragSelection<String>>(preset).snapshot.lensAnchorId,
      isNull,
    );
    expect(ticks.length, 3);
    expect(notifier.savedGoal, isNull);
    await drag.up();
    await tester.pump();
    expect(
      tester.widget<KineticDragSelection<String>>(preset).snapshot.lensAnchorId,
      'pro',
    );
    expect(ticks.length, 3);
    expect(notifier.savedGoal, isNull);
  });

  testWidgets(
    'gender tap has no commit haptic and hold cancellation preserves value',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final ticks = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') ticks.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: ProfileSetupScreen())),
      );
      await tester.pumpAndSettle();
      final selector = find.byType(KineticDragSelection<String>);
      await tester.ensureVisible(selector);
      await tester.pumpAndSettle();
      final controls = find.descendant(
        of: selector,
        matching: find.byType(FocusableActionDetector),
      );
      final held = await tester.startGesture(tester.getCenter(controls.first));
      await tester.pump(const Duration(milliseconds: 600));
      await held.moveTo(tester.getCenter(controls.last));
      await tester.pump();
      expect(
        tester
            .widget<KineticDragSelection<String>>(selector)
            .snapshot
            .lensAnchorId,
        'male',
      );
      expect(ticks.length, 1);
      await held.cancel();
      await tester.pump();
      expect(
        tester
            .widget<KineticDragSelection<String>>(selector)
            .snapshot
            .lensAnchorId,
        'male',
      );
      ticks.clear();
      final tap = await tester.startGesture(tester.getCenter(controls.last));
      await tap.up();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<KineticDragSelection<String>>(selector)
            .snapshot
            .lensAnchorId,
        'female',
      );
      expect(ticks, isEmpty);
    },
  );

  testWidgets(
    'badge vertical drag yields to parent and held edge scroll stays bounded',
    (tester) async {
      final commits = <BadgeCategory>[];
      final outer = ScrollController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                height: 220,
                child: ListView(
                  controller: outer,
                  children: [
                    const SizedBox(height: 50),
                    KineticCategoryFilterTabs(
                      selectedCategory: BadgeCategory.all,
                      currentLang: AppLanguage.en,
                      onSelectCategory: commits.add,
                    ),
                    const SizedBox(height: 800),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      var drag = await tester.startGesture(
        tester.getCenter(find.text('Milestones')),
      );
      await drag.moveBy(const Offset(0, -30));
      await tester.pump();
      await drag.moveBy(const Offset(0, -60));
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(outer.offset, greaterThan(0));
      expect(commits, isEmpty);
      outer.jumpTo(0);
      await tester.pumpAndSettle();
      final group = find.byType(KineticDragSelection<BadgeCategory>);
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: group, matching: find.byType(Scrollable)).first,
      );
      drag = await tester.startGesture(
        tester.getCenter(find.text('Milestones')),
      );
      await tester.pump(const Duration(milliseconds: 600));
      final rect = tester.getRect(group);
      await drag.moveTo(Offset(rect.right - 3, rect.center.dy));
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      expect(scrollable.position.pixels, greaterThan(0));
      expect(
        scrollable.position.pixels,
        lessThanOrEqualTo(scrollable.position.maxScrollExtent),
      );
      expect(commits, isEmpty);
      await drag.cancel();
      await tester.pump();
      expect(commits, isEmpty);
    },
  );

  testWidgets(
    'populated trophy labels, values and detail action survive 320pt 2x',
    (tester) async {
      tester.view.physicalSize = const Size(640, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      SingleRecordItem item(
        String id,
        String title, {
        double? value,
        int? duration,
      }) => SingleRecordItem(
        id: id,
        titleVi: title,
        titleEn: title,
        category: 'distance',
        numericValue: value,
        durationSec: duration,
        achievedAt: DateTime(2026, 12, 12),
        isUnlocked: true,
        unlockHintVi: 'hint',
        unlockHintEn: 'hint',
      );
      final records = DetailedPersonalRecords(
        best1k: item('pr_1k', 'Fastest 1K', duration: 300),
        best5k: item('pr_5k', 'Fastest 5K', duration: 1500),
        best10k: item('pr_10k', 'Fastest 10K', duration: 3000),
        best21k: item('pr_21k', 'Half-Marathon (21.1K)', duration: 7000),
        longestDistance: item(
          'pr_longest_dist',
          'Longest Distance',
          value: 1234.5,
        ),
        fastestPace: item('pr_fastest_pace', 'Top Pace', value: 10),
        maxCalories: item('pr_max_cal', 'Max Calorie Burn', value: 1234),
        longestDuration: item(
          'pr_longest_dur',
          'Longest Duration',
          duration: 7200,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: PersonalRecordsTrophyWall(
                records: records,
                useMetricUnits: true,
                currentLang: AppLanguage.en,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Half-Marathon (21.1K)'), findsOneWidget);
      expect(find.textContaining('1234'), findsWidgets);
      final title = find.text('Half-Marathon (21.1K)');
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('badge lens drag commits only on release', (tester) async {
    final commits = <BadgeCategory>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: KineticCategoryFilterTabs(
              selectedCategory: BadgeCategory.all,
              currentLang: AppLanguage.en,
              onSelectCategory: commits.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final start = tester.getCenter(
      find.text(BadgeCategory.all.label(AppLanguage.en)),
    );
    final end = tester.getCenter(
      find.text(BadgeCategory.milestone.label(AppLanguage.en)),
    );
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(end);
    await tester.pump();
    expect(commits, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(commits, [BadgeCategory.milestone]);
  });
}
