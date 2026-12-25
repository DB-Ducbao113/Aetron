import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/activity/presentation/screens/activity_screen.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/screens/home_screen.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_streak_details_sheet.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Vi extends AppLanguageNotifier {
  _Vi() {
    state = AppLanguage.vi;
  }
}

class _FakeWorkouts extends WorkoutList {
  int refreshes = 0;
  @override
  Future<List<WorkoutSession>> build() async => [];
  @override
  Future<void> refresh() async {
    refreshes++;
    state = const AsyncData([]);
  }
}

class _FakeGeo extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.deniedForever;
}

void main() {
  testWidgets('actual Home opens Streak, dismisses and CTA selects Activity', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'vi'});
    final originalGeo = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _FakeGeo();
    addTearDown(() => GeolocatorPlatform.instance = originalGeo);
    final workouts = _FakeWorkouts();
    final container = ProviderContainer(
      overrides: [
        appLanguageProvider.overrideWith((_) => _Vi()),
        appConnectionProvider.overrideWith((_) => Stream.value(true)),
        metricUnitsPreferenceProvider.overrideWith((_) async => true),
        currentUserIdProvider.overrideWithValue(null),
        workoutListProvider.overrideWith(() => workouts),
        recoverableInterruptedSessionProvider.overrideWith((_) async => null),
        userGoalProvider.overrideWith((_) => UserGoalNotifier(null)),
        currentAvatarDisplayProvider.overrideWithValue(
          const AvatarDisplayState(),
        ),
        streakProvider.overrideWithValue(
          const StreakData(currentStreak: 3, longestStreak: 3),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KineticTheme.lightTheme.copyWith(platform: TargetPlatform.iOS),
          home: const MainShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(container.read(mainTabControllerProvider), homeTabIndex);
    final homeState = tester.state(find.byType(HomeScreen));
    final home = tester.getCenter(find.text('Trang chủ'));
    final history = tester.getCenter(find.text('Lịch sử'));
    final center = tester.getCenter(find.byIcon(CupertinoIcons.plus));
    final canceled = await tester.startGesture(home);
    await canceled.moveTo(center);
    await tester.pump();
    await canceled.moveTo(history);
    await tester.pump();
    expect(container.read(mainTabControllerProvider), homeTabIndex);
    expect(workouts.refreshes, 0);
    await canceled.cancel();
    await tester.pumpAndSettle();
    expect(container.read(mainTabControllerProvider), homeTabIndex);
    expect(workouts.refreshes, 0);
    final committed = await tester.startGesture(home);
    await committed.moveTo(center);
    await tester.pump();
    await committed.moveTo(history);
    await tester.pump();
    expect(container.read(mainTabControllerProvider), homeTabIndex);
    expect(workouts.refreshes, 0);
    await committed.up();
    await tester.pumpAndSettle();
    expect(container.read(mainTabControllerProvider), historyTabIndex);
    expect(workouts.refreshes, 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(container.read(mainTabControllerProvider), homeTabIndex);
    expect(tester.state(find.byType(HomeScreen)), same(homeState));
    await tester.tap(find.text('3 ngày'));
    await tester.pumpAndSettle();
    expect(find.byType(KineticStreakDetailsSheet), findsOneWidget);
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();
    expect(find.byType(KineticStreakDetailsSheet), findsNothing);
    expect(container.read(mainTabControllerProvider), homeTabIndex);
    await tester.tap(find.text('3 ngày'));
    await tester.pumpAndSettle();
    expect(find.byType(KineticStreakDetailsSheet), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('streak-workout-action')),
    );
    await tester.tap(find.byKey(const ValueKey('streak-workout-action')));
    await tester.pumpAndSettle();
    expect(find.byType(KineticStreakDetailsSheet), findsNothing);
    expect(container.read(mainTabControllerProvider), activityTabIndex);
    expect(find.byType(ActivityScreen), findsOneWidget);
  });
}
