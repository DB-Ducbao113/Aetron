import 'dart:io';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/activity/presentation/screens/activity_screen.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_start_sheet.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_top_bar.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:fitness_exercise_application/features/home/presentation/screens/home_screen.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/goal_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_setup_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/notification_settings_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/settings_screen.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/summary/workout_summary_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;

class _Language extends AppLanguageNotifier {
  _Language(AppLanguage language) {
    state = language;
  }
}

// The fixtures exercise populated UI without Supabase, Isar or map tile IO.
final _profile = UserProfile(
  id: 'responsive-profile',
  userId: 'responsive-user',
  weightKg: 70,
  heightCm: 175,
  legacyAge: 28,
  gender: 'male',
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

WorkoutSession _workout(String sport) => WorkoutSession(
  id: 'responsive-$sport',
  userId: 'responsive-user',
  activityType: sport,
  startedAt: DateTime.now().subtract(const Duration(hours: 2)),
  endedAt: DateTime.now().subtract(const Duration(hours: 1)),
  durationSec: 3600,
  movingTimeSec: 3400,
  distanceKm: 10.5,
  steps: sport == 'cycling' ? 0 : 8500,
  avgSpeedKmh: 10.5,
  caloriesKcal: 680,
  mode: 'outdoor',
  createdAt: DateTime.now(),
  gpsAnalysis: const WorkoutGpsAnalysis(
    validityFlag: WorkoutValidityFlag.verified,
  ),
  lapSplits: const [
    WorkoutLapSplit(
      index: 1,
      distanceKm: 1,
      durationSeconds: 340,
      paceMinPerKm: 5.67,
    ),
    WorkoutLapSplit(
      index: 2,
      distanceKm: 1,
      durationSeconds: 330,
      paceMinPerKm: 5.5,
    ),
  ],
);

class _Workouts extends WorkoutList {
  @override
  Future<List<WorkoutSession>> build() async => [
    _workout('running'),
    _workout('walking'),
    _workout('cycling'),
  ];
}

typedef _Scenario = ({String name, Size size, double scale});

const _scenarios = <_Scenario>[
  (name: 'compact', size: Size(320, 568), scale: 1),
  (name: 'standard', size: Size(390, 844), scale: 1),
  (name: 'landscape', size: Size(844, 390), scale: 1),
  (name: 'tablet', size: Size(1024, 768), scale: 1),
  (name: 'compact accessible', size: Size(320, 568), scale: 1.6),
  (name: 'standard accessible', size: Size(390, 844), scale: 1.6),
  (name: 'landscape accessible', size: Size(844, 390), scale: 1.6),
  (name: 'tablet accessible', size: Size(1024, 768), scale: 1.6),
  (name: 'compact largest', size: Size(320, 568), scale: 2),
];

Widget _harness(Widget screen, AppLanguage language, double scale) =>
    ProviderScope(
      overrides: [
        appLanguageProvider.overrideWith((_) => _Language(language)),
        appConnectionProvider.overrideWith((_) => Stream.value(true)),
        currentUserIdProvider.overrideWithValue(null),
        metricUnitsPreferenceProvider.overrideWith((_) async => true),
        workoutListProvider.overrideWith(_Workouts.new),
        workoutProvider(
          'responsive-running',
        ).overrideWith((_) async => _workout('running')),
        workoutRoutePresentationProvider.overrideWith(
          (_, id) async =>
              WorkoutRoutePresentation.fromWorkout(_workout('running')),
        ),
        userGoalProvider.overrideWith((_) => UserGoalNotifier(null)),
        currentUserProfileProvider.overrideWithValue(AsyncData(_profile)),
        currentAvatarDisplayProvider.overrideWithValue(
          const AvatarDisplayState(),
        ),
        recoverableInterruptedSessionProvider.overrideWith((_) async => null),
      ],
      child: MaterialApp(
        theme: KineticTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: screen,
      ),
    );

Future<void> _checkScrollableContent(WidgetTester tester) async {
  // Traverse every vertical pane, including lazy children in tablet split views.
  // Bounded pumps support screens with intentionally repeating animations.
  final panes = tester
      .stateList<ScrollableState>(find.byType(Scrollable))
      .where((s) => axisDirectionToAxis(s.axisDirection) == Axis.vertical)
      .toList();
  for (final pane in panes) {
    for (var i = 0; i < 30; i++) {
      final position = pane.position;
      if (position.pixels >= position.maxScrollExtent) break;
      final next = (position.pixels + position.viewportDimension * .7).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      position.jumpTo(next);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }
    expect(
      pane.position.extentAfter,
      lessThan(1),
      reason: 'End of pane must be reachable',
    );
    pane.position.jumpTo(pane.position.minScrollExtent);
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    tz_data.initializeTimeZones();
    // Real bundled fonts catch text fitting defects hidden by the Ahem test font.
    final body = FontLoader('BeVietnamPro');
    for (final weight in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ]) {
      body.addFont(
        Future.value(
          ByteData.sublistView(
            await File('fonts/BeVietnamPro-$weight.ttf').readAsBytes(),
          ),
        ),
      );
    }
    await body.load();
    final display = FontLoader('SpaceGrotesk')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            await File('fonts/SpaceGrotesk-Variable.ttf').readAsBytes(),
          ),
        ),
      );
    await display.load();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Aetron',
      packageName: 'app.aetron',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  final screens = <String, Widget Function()>{
    'Activity': () => const ActivityScreen(showMapTiles: false),
    'Summary': () => WorkoutSummaryScreen(
      sessionId: 'responsive-running',
      activityType: 'running',
      trackingMode: 'outdoor',
      durationSeconds: 3600,
      movingTimeSeconds: 3400,
      distanceMeters: 10500,
      avgSpeedKmh: 10.5,
      calories: 680,
      steps: 8500,
      lapSplits: _workout('running').lapSplits,
    ),
    'Details': () => WorkoutDetailsScreen(
      workoutId: 'responsive-running',
      initialWorkout: _workout('running'),
      showMapTiles: false,
    ),
    'Home': () => const HomeScreen(showMapTiles: false),
    'Analytics': () => const StatsScreen(),
    'Profile': () => const ProfileScreen(),
    'ProfileSetup': () => ProfileSetupScreen(existingProfile: _profile),
    'Goal': () => const GoalScreen(),
    'Settings': () => const SettingsScreen(),
    'NotificationSettings': () => const NotificationSettingsScreen(),
  };

  for (final language in AppLanguage.values) {
    for (final scenario in _scenarios) {
      for (final screen in screens.entries) {
        testWidgets(
          '${screen.key} ${language.name} ${scenario.name} ${scenario.size} text ${scenario.scale}',
          (tester) async {
            SharedPreferences.setMockInitialValues({
              kAppLanguagePrefKey: language.name,
            });
            tester.view.physicalSize = scenario.size * 2;
            tester.view.devicePixelRatio = 2;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });
            await tester.pumpWidget(
              _harness(screen.value(), language, scenario.scale),
            );
            await tester.pump();
            await tester.pump(const Duration(seconds: 1));
            expect(
              ProviderScope.containerOf(
                tester.element(find.byType(MaterialApp)),
              ).read(appLanguageProvider),
              language,
            );
            expect(tester.takeException(), isNull);
            expect(find.byType(ErrorWidget), findsNothing);
            if (screen.key == 'Activity') {
              final sheet = find.byType(ActivityStartSheet);
              expect(tester.getSize(sheet).width, lessThanOrEqualTo(420));
              for (final sport in ['running', 'walking', 'cycling']) {
                final control = find.byKey(Key('sport-pill-$sport'));
                final labels = find.descendant(
                  of: control,
                  matching: find.byType(RichText),
                );
                for (final label in labels.evaluate()) {
                  final paragraph = label.renderObject! as RenderParagraph;
                  expect(
                    paragraph.didExceedMaxLines,
                    isFalse,
                    reason: '$sport selector must remain readable',
                  );
                }
              }
              final top = find.byType(ActivityTopBar);
              if (top.evaluate().isNotEmpty) {
                expect(
                  tester.getRect(sheet).top,
                  greaterThanOrEqualTo(tester.getRect(top).bottom),
                  reason: 'Start sheet must not cover GPS and sport controls',
                );
              }
            }
            if (scenario.name.startsWith('tablet')) {
              expect(
                KineticAdaptiveLayout.resolve(
                  size: scenario.size,
                  viewPadding: EdgeInsets.zero,
                ).posture,
                KineticPosture.regularSidebar,
              );
              for (final card in find.byType(KineticCard).evaluate()) {
                expect(
                  (card.renderObject! as RenderBox).size.width,
                  lessThanOrEqualTo(720),
                  reason: 'Wide content must stay constrained',
                );
              }
            }
            await _checkScrollableContent(tester);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
