import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';

/// Whitelisted application routes for notification payloads.
String? notificationRouteName(String payload) => switch (payload) {
  'open_activity' => AppRouteNames.activity,
  'open_goal' => AppRouteNames.goal,
  'open_analytics' => AppRouteNames.analytics,
  'open_notification_settings' => AppRouteNames.notificationSettings,
  _ => null,
};

void navigateFromNotification(String payload) {
  final navigator = aetronNavigatorKey.currentState;
  if (navigator == null) return;
  final route = notificationRouteName(payload);
  if (route == null) return;
  navigator.pushNamed<void>(route);
}
