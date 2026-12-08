import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/goal_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/notification_settings_screen.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:flutter/material.dart';

/// Application routes for the payloads emitted by the notification service.
Widget? notificationDestination(String payload) {
  switch (payload) {
    case 'open_activity':
      return const MainShell(initialIndex: activityTabIndex);
    case 'open_goal':
      return const GoalScreen();
    case 'open_analytics':
      return const MainShell(initialIndex: analyticsTabIndex);
    case 'open_notification_settings':
      return const NotificationSettingsScreen();
    default:
      return null;
  }
}

void navigateFromNotification(String payload) {
  final navigator = aetronNavigatorKey.currentState;
  if (navigator == null) return;
  final destination = notificationDestination(payload);
  if (destination == null) return;
  navigator.push(MaterialPageRoute(builder: (_) => destination));
}
