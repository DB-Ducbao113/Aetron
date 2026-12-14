import 'dart:async';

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
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: const NotificationLifecycleObserver(child: AuthWrapper()),
      routes: {
        AppRouteNames.auth: (_) => const AuthWrapper(),
        AppRouteNames.login: (_) => const LoginScreen(),
        AppRouteNames.register: (_) => const RegisterScreen(),
        AppRouteNames.main: (_) => const MainShell(),
        AppRouteNames.activity: (_) =>
            const MainShell(initialIndex: activityTabIndex),
        AppRouteNames.analytics: (_) =>
            const MainShell(initialIndex: analyticsTabIndex),
        AppRouteNames.notificationSettings: (_) =>
            const NotificationSettingsScreen(),
        AppRouteNames.goal: (_) => const GoalScreen(),
      },
    );
  }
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
      _refreshNotificationSchedules();
      unawaited(_syncWorkoutEvidenceOnResume());
    }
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
    try {
      final settings = await ref.read(notificationSettingsProvider.future);
      final osAllowed = await NotificationService.instance
          .areNotificationsAllowed();
      if (!mounted) return;

      final lang = ref.read(appLanguageProvider);
      final workouts = ref.read(workoutListProvider).valueOrNull ?? [];
      final activeGoal = ref.read(userGoalProvider).valueOrNull;
      final streak = ref.read(streakProvider).currentStreak;
      final useMetric = ref.read(metricUnitsPreferenceProvider).value ?? true;

      await NotificationScheduler.refreshSchedules(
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
        activeGoal: activeGoal,
        currentStreak: streak,
        useMetricUnits: useMetric,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
