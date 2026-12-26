import 'dart:async';
import 'dart:ui' as ui;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/screens/calendar_screen.dart';
import 'package:fitness_exercise_application/features/home/presentation/screens/home_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_permission_coordinator.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_screen_body.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Workouts extends WorkoutList {
  _Workouts(this.pending);
  final Completer<void> pending;
  @override
  Future<List<WorkoutSession>> build() async => [];
  @override
  Future<void> refresh() => pending.future;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
    'Settings shows a skeleton during pull and reveals refreshed content',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pending = Completer<void>();
      final primary = ScrollController();
      final secondary = ScrollController();
      final name = ValueNotifier('Initial Athlete');
      addTearDown(primary.dispose);
      addTearDown(secondary.dispose);
      addTearDown(name.dispose);
      void noop() {}
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentAvatarDisplayProvider.overrideWithValue(
              const AvatarDisplayState(),
            ),
          ],
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: ValueListenableBuilder<String>(
              valueListenable: name,
              builder: (context, value, _) => SettingsScreenBody(
                lang: AppLanguage.en,
                themeMode: ThemeMode.light,
                displayName: value,
                email: null,
                hasAuthenticatedUser: true,
                useMetricUnits: true,
                permissions: const SettingsPermissionSnapshot(loading: false),
                appVersion: null,
                cacheSizeLabel: null,
                isClearingCache: false,
                isPermissionBusy: false,
                isAccountBusy: false,
                scrolled: false,
                primaryController: primary,
                secondaryController: secondary,
                onRefresh: () async {
                  await pending.future;
                  name.value = 'Refreshed Athlete';
                },
                onEditName: noop,
                onLanguageTap: noop,
                onUnitsTap: noop,
                onThemeTap: noop,
                onRemindersTap: noop,
                onNotificationPermissionTap: noop,
                onCameraPermissionTap: noop,
                onPhotosPermissionTap: noop,
                onLocationPermissionTap: noop,
                onClearCacheTap: noop,
                onPrivacyTap: noop,
                onTermsTap: noop,
                onSecurityTap: noop,
                onSignOutTap: noop,
                onDeleteAccountTap: noop,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Initial Athlete'), findsOneWidget);
      expect(find.byType(KineticSettingsSkeletonView), findsNothing);
      await tester.drag(
        find.byType(KineticPullToRefresh),
        const Offset(0, 250),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(KineticSettingsSkeletonView), findsOneWidget);
      expect(find.byType(KineticShimmerHost), findsOneWidget);
      expect(find.byType(KineticActivitySpinner), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      pending.complete();
      await tester.pumpAndSettle();
      expect(find.byType(KineticSettingsSkeletonView), findsNothing);
      expect(find.text('Refreshed Athlete'), findsOneWidget);
    },
  );
  for (final (theme, expected) in [
    (KineticTheme.lightTheme, const Color(0xFFDCE1EA)),
    (KineticTheme.darkTheme, const Color(0xFF2C2C2E)),
  ]) {
    testWidgets(
      'static gray box has the expected ${theme.brightness.name} tone',
      (tester) async {
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Center(
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: const SizedBox(
                    width: 80,
                    height: 30,
                    child: KineticSkeletonBox(borderRadius: 0),
                  ),
                ),
              ),
            ),
          ),
        );
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(boundaryKey),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          final pixel = (15 * image.width + 40) * 4;
          expect(
            bytes.sublist(pixel, pixel + 4),
            [
              expected.r * 255,
              expected.g * 255,
              expected.b * 255,
              255,
            ].map((v) => v.round()).toList(),
          );
          image.dispose();
        });
      },
    );
  }
  for (final nestedSafeArea in [false, true]) {
    testWidgets('refresh overlay respects top inset: nested=$nestedSafeArea', (
      tester,
    ) async {
      final pending = Completer<void>();
      final refresh = KineticPullToRefresh(
        onRefresh: () => pending.future,
        refreshingOverlayBuilder: (_) => KineticSkeleton.home(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [Text('Content')],
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(top: 50),
            ),
            child: Scaffold(
              body: nestedSafeArea
                  ? SafeArea(bottom: false, child: refresh)
                  : refresh,
            ),
          ),
        ),
      );
      await tester.drag(
        find.byType(KineticPullToRefresh),
        const Offset(0, 250),
      );
      await tester.pump(const Duration(milliseconds: 200));
      final circle = find
          .descendant(
            of: find.byType(KineticHomeSkeletonView),
            matching: find.byType(KineticSkeletonCircle),
          )
          .first;
      expect(tester.getTopLeft(circle).dy, 66);
      pending.complete();
      await tester.pumpAndSettle();
    });
  }
  testWidgets('fast refresh retains overlay for the minimum duration', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KineticPullToRefresh(
            onRefresh: () async {},
            refreshingOverlayBuilder: (_) => KineticSkeleton.home(isVi: false),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [Text('Content')],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(KineticHomeSkeletonView), findsNothing);
    await tester.drag(find.byType(KineticPullToRefresh), const Offset(0, 250));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(KineticHomeSkeletonView), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(KineticHomeSkeletonView), findsNothing);
    expect(find.text('Content'), findsOneWidget);
  });
  for (final size in [
    const Size(375, 667),
    const Size(390, 844),
    const Size(430, 932),
  ]) {
    for (final theme in [KineticTheme.lightTheme, KineticTheme.darkTheme]) {
      testWidgets('skeleton layouts fit $size in ${theme.brightness.name}', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        for (final skeleton in [
          KineticSkeleton.home(isVi: false),
          KineticSkeleton.calendar(isVi: false),
          KineticSkeleton.analytics(isVi: false),
          KineticSkeleton.profile(isVi: false),
          KineticSkeleton.settings(isVi: false),
          KineticSkeleton.activity(isVi: false),
          KineticSkeleton.workoutDetails(isVi: false),
          KineticSkeleton.achievements(isVi: false),
          KineticSkeleton.goal(isVi: false),
          KineticSkeleton.summary(isVi: false),
          KineticSkeleton.welcome(isVi: false),
          KineticSkeleton.setupFlow(isVi: false),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(body: skeleton),
            ),
          );
          await tester.pump();
          expect(find.byType(KineticSkeletonBox), findsWidgets);
          expect(find.byType(KineticActivitySpinner), findsNothing);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(find.byType(CupertinoActivityIndicator), findsNothing);
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
  for (final (name, screen, skeleton) in <(String, Widget, Type)>[
    ('Home', const HomeScreen(showMapTiles: false), KineticHomeSkeletonView),
    ('Analytics', const StatsScreen(), KineticAnalyticsSkeletonView),
    ('Profile', const ProfileScreen(), KineticProfileSkeletonView),
  ]) {
    testWidgets('$name shows skeleton during explicit pull', (tester) async {
      final pending = Completer<void>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue(null),
            currentUserProfileProvider.overrideWithValue(const AsyncData(null)),
            currentAvatarDisplayProvider.overrideWithValue(
              const AvatarDisplayState(),
            ),
            appLanguageProvider.overrideWith(
              (ref) => AppLanguageNotifier()..state = AppLanguage.en,
            ),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
            appConnectionProvider.overrideWith((ref) => Stream.value(true)),
            workoutListProvider.overrideWith(() => _Workouts(pending)),
          ],
          child: MaterialApp(theme: KineticTheme.lightTheme, home: screen),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(skeleton), findsNothing);
      await tester.drag(
        find.byType(KineticPullToRefresh),
        const Offset(0, 250),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(skeleton), findsOneWidget);
      expect(find.byType(KineticShimmerHost), findsWidgets);
      expect(find.byType(KineticActivitySpinner), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      pending.complete();
      await tester.pumpAndSettle();
      expect(find.byType(skeleton), findsNothing);
    });
  }

  testWidgets('failed refresh removes overlay and permits a second pull', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KineticPullToRefresh(
            minimumRefreshDuration: Duration.zero,
            refreshingOverlayBuilder: (_) => KineticSkeleton.home(isVi: false),
            onRefresh: () async {
              calls++;
              throw StateError('offline');
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [Text('Content')],
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 2; i++) {
      await tester.drag(
        find.byType(KineticPullToRefresh),
        const Offset(0, 250),
      );
      await tester.pumpAndSettle();
      expect(find.byType(KineticHomeSkeletonView), findsNothing);
      expect(find.text('Content'), findsOneWidget);
    }
    expect(calls, 2);
  });
  testWidgets(
    'History shows skeleton during explicit pull and restores content',
    (tester) async {
      final pending = Completer<void>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLanguageProvider.overrideWith(
              (ref) => AppLanguageNotifier()..state = AppLanguage.en,
            ),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
            appConnectionProvider.overrideWith((ref) => Stream.value(true)),
            workoutListProvider.overrideWith(() => _Workouts(pending)),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const CalendarScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(KineticCalendarSkeletonView), findsNothing);
      await tester.drag(
        find.byType(KineticPullToRefresh),
        const Offset(0, 250),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(KineticCalendarSkeletonView), findsOneWidget);
      expect(find.byType(KineticShimmerHost), findsOneWidget);
      expect(find.byType(KineticActivitySpinner), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      pending.complete();
      await tester.pumpAndSettle();
      expect(find.byType(KineticCalendarSkeletonView), findsNothing);
    },
  );
  testWidgets(
    'pull-to-refresh without custom overlay shows non-spinning shimmer bar',
    (tester) async {
      final pending = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: KineticPullToRefresh(
              semanticsLabel: 'Refreshing',
              onRefresh: () => pending.future,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [Text('Items')],
              ),
            ),
          ),
        ),
      );
      await tester.drag(
        find.byType(KineticPullToRefresh),
        const Offset(0, 250),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byKey(const ValueKey('refresh-shimmer-bar')), findsOneWidget);
      expect(find.byType(KineticLoadingIndicator), findsOneWidget);
      expect(find.byType(KineticActivitySpinner), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(CupertinoActivityIndicator), findsNothing);
      pending.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('refresh-shimmer-bar')), findsNothing);
      expect(find.text('Items'), findsOneWidget);
    },
  );
  testWidgets('all skeleton views fit 320x640 at 2.0x text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final skeleton in [
      KineticSkeleton.home(isVi: true),
      KineticSkeleton.calendar(isVi: true),
      KineticSkeleton.analytics(isVi: true),
      KineticSkeleton.profile(isVi: true),
      KineticSkeleton.settings(isVi: true),
      KineticSkeleton.activity(isVi: true),
      KineticSkeleton.workoutDetails(isVi: true),
      KineticSkeleton.achievements(isVi: true),
      KineticSkeleton.goal(isVi: true),
      KineticSkeleton.summary(isVi: true),
      KineticSkeleton.welcome(isVi: true),
      KineticSkeleton.setupFlow(isVi: true),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
              disableAnimations: true,
            ),
            child: Scaffold(body: skeleton),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });
}
