import 'dart:async';

import 'package:fitness_exercise_application/features/auth/presentation/helpers/auth_wrapper_helpers.dart';

import 'package:fitness_exercise_application/app/notification_navigation.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/local_date_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/register_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/goal_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/notification_settings_screen.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/core/services/notification_scheduler.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/notification_settings_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      navigatorKey: aetronNavigatorKey,
      title: 'Aetron',
      theme: KineticTheme.lightTheme,
      darkTheme: KineticTheme.darkTheme,
      highContrastTheme: KineticTheme.highContrastLightTheme,
      highContrastDarkTheme: KineticTheme.highContrastDarkTheme,
      themeMode: themeMode,
      debugShowCheckedModeBanner: false,
      scrollBehavior: const KineticScrollBehavior(),
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return NativeAccessibilityScope(
          notifier: NativeLiquidGlass.accessibilityNotifier,
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              systemNavigationBarContrastEnforced: false,
            ),
            child: NotificationLifecycleObserver(
              child: AuthNavigatorBoundary(
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      },
      home: const AuthWrapper(),
      routes: {
        AppRouteNames.auth: (_) => const AuthWrapper(),
        AppRouteNames.login: (_) => const LoginScreen(),
        AppRouteNames.register: (_) => const RegisterScreen(),
        AppRouteNames.main: (_) => const AuthWrapper(),
        AppRouteNames.activity: (_) => const AuthenticatedAppRoute(
          child: MainShell(initialIndex: activityTabIndex),
        ),
        AppRouteNames.analytics: (_) => const AuthenticatedAppRoute(
          child: MainShell(initialIndex: analyticsTabIndex),
        ),
        AppRouteNames.notificationSettings: (_) =>
            const AuthenticatedAppRoute(child: NotificationSettingsScreen()),
        AppRouteNames.goal: (_) =>
            const AuthenticatedAppRoute(child: GoalScreen()),
      },
    );
  }
}

/// Applies to the root navigator even when AuthWrapper is below a pushed route.
class AuthNavigatorBoundary extends ConsumerWidget {
  const AuthNavigatorBoundary({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<String?>(currentUserIdProvider, (previous, next) {
      if (previous != null && previous != next) {
        closeAuthPrivateRoutes();
      }
    });
    return child;
  }
}

class AuthenticatedAppRoute extends ConsumerWidget {
  const AuthenticatedAppRoute({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(currentUserIdProvider) == null ? const AuthWrapper() : child;
}

class NotificationLifecycleObserver extends ConsumerStatefulWidget {
  const NotificationLifecycleObserver({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NotificationLifecycleObserver> createState() =>
      _NotificationLifecycleObserverState();
}

class _NotificationLifecycleObserverState
    extends ConsumerState<NotificationLifecycleObserver>
    with WidgetsBindingObserver {
  int _refreshEpoch = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _refreshNotificationSchedules(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshOnResume());
      unawaited(_syncWorkoutEvidenceOnResume());
    }
  }

  Future<void> _refreshOnResume() async {
    await NotificationService.instance.refreshLocalTimezone();
    if (!mounted) return;
    ref.read(localDateProvider.notifier).refresh();
    await _refreshNotificationSchedules();
  }

  Future<void> _syncWorkoutEvidenceOnResume() async {
    try {
      await ref.read(workoutRepositoryProvider).syncPendingData();
      if (mounted) ref.invalidate(workoutListProvider);
    } catch (error) {
      debugPrint('[Workout][ResumeSync] Failed: ${error.runtimeType}');
    }
  }

  Future<void> _refreshNotificationSchedules() async {
    final epoch = ++_refreshEpoch;
    try {
      final auth = ref.read(supabaseClientProvider).auth;
      final userId = auth.currentSession?.user.id;
      if (userId == null) {
        await NotificationScheduler.invalidateAndCancelForAuthChange();
        return;
      }
      final settings = await ref.read(notificationSettingsProvider.future);
      if (!mounted ||
          epoch != _refreshEpoch ||
          auth.currentSession?.user.id != userId) {
        return;
      }
      final osAllowed = await NotificationService.instance
          .areNotificationsAllowed();
      if (!mounted ||
          epoch != _refreshEpoch ||
          auth.currentSession?.user.id != userId) {
        return;
      }

      final lang = ref.read(appLanguageProvider);
      final workoutState = ref.read(workoutListProvider);
      final hasLoadedWorkouts =
          !workoutState.isLoading &&
          !workoutState.hasError &&
          workoutState.hasValue;
      final workouts = workoutState.valueOrNull ?? [];
      final activeGoal = ref.read(userGoalProvider).valueOrNull;
      final streak = ref.read(streakProvider).currentStreak;
      final useMetric = ref.read(metricUnitsPreferenceProvider).value ?? true;

      await NotificationScheduler.refreshSchedules(
        userId: userId,
        isAuthenticated: true,
        notificationsEnabled: settings.notificationsEnabled && osAllowed,
        workoutRemindersEnabled: settings.workoutRemindersEnabled,
        morningReminderTime: settings.morningTime,
        goalProgressEnabled: settings.goalProgressEnabled,
        eveningCheckInEnabled: settings.eveningCheckInEnabled,
        eveningCheckInTime: settings.eveningTime,
        achievementEnabled: settings.achievementEnabled,
        streakRemindersEnabled: settings.streakRemindersEnabled,
        inactivityRemindersEnabled: settings.inactivityRemindersEnabled,
        quietHoursEnabled: settings.quietHoursEnabled,
        quietHoursStart: settings.quietHoursStart,
        quietHoursEnd: settings.quietHoursEnd,
        lang: lang,
        workouts: workouts,
        hasLoadedWorkouts: hasLoadedWorkouts,
        activeGoal: activeGoal,
        currentStreak: streak,
        useMetricUnits: useMetric,
      );
    } catch (_) {
      if (mounted && epoch == _refreshEpoch) {
        await NotificationScheduler.invalidateAndCancelForAuthChange();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AuthState>>(authStateChangesProvider, (
      previous,
      next,
    ) {
      ++_refreshEpoch;
      final event = next.valueOrNull;
      if (event == null ||
          event.session?.user.id != previous?.valueOrNull?.session?.user.id) {
        unawaited(NotificationScheduler.invalidateAndCancelForAuthChange());
      }
      if (event == null) return;
      if (event.event == AuthChangeEvent.signedOut) {
        clearPendingNotificationDestination(
          ProviderScope.containerOf(context, listen: false),
        );
      }
      unawaited(_refreshNotificationSchedules());
    });
    ref.listen(workoutListProvider, (_, next) {
      unawaited(_refreshNotificationSchedules());
    });
    ref.listen(userGoalProvider, (_, next) {
      unawaited(_refreshNotificationSchedules());
    });
    return widget.child;
  }
}
