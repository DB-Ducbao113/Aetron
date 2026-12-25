import 'dart:io';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/activity/presentation/screens/activity_screen.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/screens/calendar_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_range_tabs.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_sport_filter.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/screens/home_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Vi extends AppLanguageNotifier {
  _Vi() {
    state = AppLanguage.vi;
  }
}

class _PrivateGeo extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.deniedForever;
}

class _PrivateWorkouts extends WorkoutList {
  int refreshes = 0;
  @override
  Future<List<WorkoutSession>> build() async {
    final now = DateTime.now();
    WorkoutSession item(String id, String sport) => WorkoutSession(
      id: id,
      userId: 'fixture',
      activityType: sport,
      startedAt: now.subtract(const Duration(hours: 1)),
      endedAt: now,
      durationSec: 3600,
      distanceKm: 5,
      steps: 5000,
      avgSpeedKmh: 5,
      caloriesKcal: 300,
      mode: 'outdoor',
      createdAt: now,
      routeMatchMetricsJson:
          '{"achievement_eligibility":{"version":1,"status":"legacy","authority":"server"}}',
    );
    return [item('run-fixture', 'running'), item('cycle-fixture', 'cycling')];
  }

  @override
  Future<void> refresh() async {
    refreshes++;
  }
}

class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _OfflineClient();
}

class _OfflineClient implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      throw const SocketException('Offline private test');
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('private actual caller screens, reversal, cancel and release', (
    tester,
  ) async {
    final previousHttp = HttpOverrides.current;
    final previousGeo = GeolocatorPlatform.instance;
    HttpOverrides.global = _NoNetwork();
    GeolocatorPlatform.instance = _PrivateGeo();
    addTearDown(() {
      HttpOverrides.global = previousHttp;
      GeolocatorPlatform.instance = previousGeo;
    });
    SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'vi'});
    final workouts = _PrivateWorkouts();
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
    const expectedTheme = String.fromEnvironment('CORE_EXPECT_BRIGHTNESS');
    const expectedWidth = String.fromEnvironment('CORE_EXPECT_WIDTH');
    const expectedHeight = String.fromEnvironment('CORE_EXPECT_HEIGHT');
    const expectedScale = String.fromEnvironment('CORE_EXPECT_SCALE');
    expect(['light', 'dark'], contains(expectedTheme));
    final width = double.tryParse(expectedWidth);
    final height = double.tryParse(expectedHeight);
    final scale = double.tryParse(expectedScale);
    expect(width, isNotNull);
    expect(height, isNotNull);
    expect(scale, isNotNull);

    void verifyScreenContext(Finder screen, String name) {
      expect(screen, findsOneWidget);
      final context = tester.element(screen);
      final media = MediaQuery.of(context);
      final actualTheme = Theme.of(context).brightness.name;
      final actualScale = media.textScaler.scale(16) / 16;
      debugPrint(
        'CORE_ACTUAL_CONTEXT $name brightness=$actualTheme '
        'viewport=${media.size.width}x${media.size.height} '
        'textScaleAt16=$actualScale',
      );
      expect(actualTheme, expectedTheme);
      expect(media.size.width, closeTo(width!, 0.01));
      expect(media.size.height, closeTo(height!, 0.01));
      expect(actualScale, closeTo(scale!, 0.01));
    }

    Future<void> checkpoint(String name) async {
      if (const bool.fromEnvironment('CORE_CALLER_AUTO_ACK')) return;
      final support = await getApplicationSupportDirectory();
      final ack = File('${support.path}/aetron_core_callers_$name.ack');
      if (await ack.exists()) {
        await ack.delete();
      }
      debugPrint('CORE_CHECKPOINT $name ACK ${ack.path}');
      final until = DateTime.now().add(const Duration(seconds: 30));
      while (!await ack.exists()) {
        if (DateTime.now().isAfter(until)) {
          throw StateError('Capture acknowledgement timed out for $name');
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await ack.delete();
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: KineticTheme.lightTheme.copyWith(platform: TargetPlatform.iOS),
          darkTheme: KineticTheme.darkTheme.copyWith(
            platform: TargetPlatform.iOS,
          ),
          themeMode: ThemeMode.system,
          builder: (context, child) => Stack(
            children: [
              child!,
              const Positioned(
                top: 0,
                left: 0,
                child: IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black87,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      child: Text(
                        '© AETRON',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          home: const MainShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    verifyScreenContext(find.byType(HomeScreen), 'HomeScreen');
    await checkpoint('home-shell');
    await tester.tap(find.text('Lịch sử'));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarScreen), findsOneWidget);
    verifyScreenContext(find.byType(CalendarScreen), 'CalendarScreen');
    await checkpoint('history-range');
    Finder range(String text) => find.descendant(
      of: find.byType(KineticHistoryRangeTabs),
      matching: find.text(text),
    );
    final a = tester.getCenter(range('Tất cả'));
    final b = tester.getCenter(range('Tuần'));
    final c = tester.getCenter(range('Tháng'));
    final priorRefreshes = workouts.refreshes;
    final drag = await tester.startGesture(a);
    await tester.pump();
    await checkpoint('drag-start');
    await drag.moveTo(c);
    await tester.pump();
    expect(container.read(historyRangeProvider), HistoryRange.all);
    expect(workouts.refreshes, priorRefreshes);
    await checkpoint('drag-forward');
    await drag.moveTo(b);
    await tester.pump();
    expect(container.read(historyRangeProvider), HistoryRange.all);
    await checkpoint('drag-reverse');
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(container.read(historyRangeProvider), HistoryRange.all);
    await checkpoint('drag-cancel');
    final release = await tester.startGesture(a);
    await release.moveTo(c);
    await tester.pump();
    await release.moveTo(b);
    await tester.pump();
    expect(container.read(historyRangeProvider), HistoryRange.all);
    await release.up();
    await tester.pumpAndSettle();
    expect(container.read(historyRangeProvider), HistoryRange.week);
    await checkpoint('drag-release');
    await tester.ensureVisible(find.byType(KineticHistorySportFilter));
    await tester.pumpAndSettle();
    await checkpoint('history-sport');
    await tester.tap(find.byIcon(CupertinoIcons.plus));
    await tester.pumpAndSettle();
    expect(find.byType(ActivityScreen), findsOneWidget);
    verifyScreenContext(find.byType(ActivityScreen), 'ActivityScreen');
    await checkpoint('activity-sports');
    await tester.tap(find.text('Phân tích'));
    await tester.pumpAndSettle();
    expect(find.byType(StatsScreen), findsOneWidget);
    verifyScreenContext(find.byType(StatsScreen), 'StatsScreen');
    await checkpoint('analytics-period');
  });
}
