import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/achievements_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/goal_screen.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/summary/workout_summary_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_activity_spinner.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_loading_indicator.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton.dart';
import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void _expectNoSpinners() {
  expect(find.byType(KineticActivitySpinner), findsNothing);
  expect(find.byType(CircularProgressIndicator), findsNothing);
  expect(find.byType(CupertinoActivityIndicator), findsNothing);
}

class PendingWorkouts extends WorkoutList {
  @override
  Future<List<WorkoutSession>> build() =>
      Completer<List<WorkoutSession>>().future;
}

class PendingGoal extends UserGoalNotifier {
  PendingGoal() : super(null) {
    state = const AsyncValue.loading();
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
  tearDownAll(() async => Supabase.instance.dispose());
  for (final language in AppLanguage.values) {
    final vi = language == AppLanguage.vi;
    for (final screen in [
      'gate',
      'resource',
      'goal',
      'summary',
      'achievements',
    ]) {
      testWidgets('$screen loading semantics ${language.name}', (tester) async {
        SharedPreferences.setMockInitialValues({
          kAppLanguagePrefKey: language.name,
        });
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWithValue('owner'),
            userGoalProvider.overrideWith((_) => PendingGoal()),
            workoutListProvider.overrideWith(PendingWorkouts.new),
            workoutProvider(
              'pending',
            ).overrideWith((_) => Completer<WorkoutSession?>().future),
          ],
        );
        addTearDown(container.dispose);
        await container
            .read(appLanguageProvider.notifier)
            .setLanguage(language);
        final Widget view;
        final String expected;
        switch (screen) {
          case 'gate':
            view = const WelcomeGate();
            expected = vi ? 'Đang tải nội dung' : 'Loading content';
          case 'resource':
            view = ResourceLoadingScreen(onComplete: () {});
            expected = vi ? 'Đang tải nội dung' : 'Loading content';
          case 'goal':
            view = const GoalScreen();
            expected = vi ? 'Đang tải mục tiêu' : 'Loading goal';
          case 'summary':
            view = const WorkoutSummaryScreen(
              sessionId: 'pending',
              activityType: 'walking',
              trackingMode: 'indoor',
              durationSeconds: 0,
              movingTimeSeconds: 0,
              distanceMeters: 0,
              avgSpeedKmh: 0,
              calories: 0,
            );
            expected = vi ? 'Đang tải buổi tập' : 'Loading workout';
          default:
            view = const AchievementsScreen();
            expected = vi ? 'Đang tải thành tích' : 'Loading achievements';
        }
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(home: view),
          ),
        );
        expect(find.bySemanticsLabel(expected), findsOneWidget);
        _expectNoSpinners();
        handle.dispose();
      });
    }
  }

  testWidgets('pending summary shows loading without exposing scalars', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('owner'),
          workoutProvider(
            'pending',
          ).overrideWith((_) => Completer<WorkoutSession?>().future),
        ],
        child: const MaterialApp(
          home: WorkoutSummaryScreen(
            sessionId: 'pending',
            activityType: 'walking',
            trackingMode: 'indoor',
            durationSeconds: 999,
            movingTimeSeconds: 999,
            distanceMeters: 999999,
            avgSpeedKmh: 999,
            calories: 999,
          ),
        ),
      ),
    );
    expect(find.byType(KineticWorkoutSummarySkeletonView), findsOneWidget);
    expect(find.byType(KineticShimmerHost), findsOneWidget);
    _expectNoSpinners();
    expect(find.text('999'), findsNothing);
  });
  testWidgets('summary failure shows generic error without workout data', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('owner'),
          appConnectionProvider.overrideWith((_) => Stream.value(false)),
          workoutProvider('missing').overrideWith((_) async => null),
        ],
        child: const MaterialApp(
          home: WorkoutSummaryScreen(
            sessionId: 'missing',
            activityType: 'walking',
            trackingMode: 'indoor',
            durationSeconds: 999,
            movingTimeSeconds: 999,
            distanceMeters: 999999,
            avgSpeedKmh: 999,
            calories: 999,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.byType(KineticWorkoutSummarySkeletonView), findsNothing);
    _expectNoSpinners();
    expect(find.text('999'), findsNothing);
  });
  testWidgets('summary immediately hides loading on owner switch', (
    tester,
  ) async {
    final owner = StateProvider<String?>((_) => 'owner');
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => ref.watch(owner)),
        workoutProvider(
          'pending',
        ).overrideWith((_) => Completer<WorkoutSession?>().future),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: WorkoutSummaryScreen(
            sessionId: 'pending',
            activityType: 'walking',
            trackingMode: 'indoor',
            durationSeconds: 999,
            movingTimeSeconds: 999,
            distanceMeters: 999999,
            avgSpeedKmh: 999,
            calories: 999,
          ),
        ),
      ),
    );
    expect(find.byType(KineticWorkoutSummarySkeletonView), findsOneWidget);
    expect(find.byType(KineticShimmerHost), findsOneWidget);
    _expectNoSpinners();
    container.read(owner.notifier).state = 'other';
    await tester.pump();
    expect(find.byType(KineticWorkoutSummarySkeletonView), findsNothing);
    _expectNoSpinners();
    expect(find.text('999'), findsNothing);
  });
  testWidgets('initial achievements load shows skeleton without spinner', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workoutListProvider.overrideWith(PendingWorkouts.new),
          currentUserIdProvider.overrideWithValue('owner'),
        ],
        child: const MaterialApp(home: AchievementsScreen()),
      ),
    );
    expect(find.byType(KineticAchievementsSkeletonView), findsOneWidget);
    expect(find.byType(KineticShimmerHost), findsOneWidget);
    _expectNoSpinners();
  });
  testWidgets('initial goal load shows skeleton without spinner', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [userGoalProvider.overrideWith((_) => PendingGoal())],
        child: const MaterialApp(home: GoalScreen()),
      ),
    );
    expect(find.byType(KineticGoalSkeletonView), findsOneWidget);
    expect(find.byType(KineticShimmerHost), findsOneWidget);
    _expectNoSpinners();
    expect(
      tester.widget<KineticButton>(find.byType(KineticButton)).onPressed,
      isNull,
    );
  });
  testWidgets('inline shimmer indicator survives reduce motion changes', (
    tester,
  ) async {
    Widget view(bool reduce) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: const Center(child: KineticLoadingIndicator(color: Colors.blue)),
      ),
    );
    await tester.pumpWidget(view(false));
    await tester.pumpWidget(view(true));
    await tester.pumpWidget(view(false));
    expect(tester.takeException(), isNull);
  });
}
