import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String? _destinationBeforeNavigator;

final pendingNotificationDestinationProvider = StateProvider<String?>((_) {
  final route = _destinationBeforeNavigator;
  _destinationBeforeNavigator = null;
  return route;
});

/// Whitelisted application routes for notification payloads.
String? notificationRouteName(String payload) => switch (payload) {
  'open_activity' => AppRouteNames.activity,
  'open_goal' => AppRouteNames.goal,
  'open_analytics' => AppRouteNames.analytics,
  'open_notification_settings' => AppRouteNames.notificationSettings,
  _ => null,
};

void clearPendingNotificationDestination(ProviderContainer container) {
  _destinationBeforeNavigator = null;
  container.read(pendingNotificationDestinationProvider.notifier).state = null;
}

bool notificationUserIsReady(ProviderContainer container) {
  try {
    final auth = container.read(supabaseClientProvider).auth;
    final user = auth.currentSession?.user;
    if (user == null) return false;
    final profile = container.read(hasUserProfileProvider(user.id));
    return !profile.isLoading &&
        !profile.hasError &&
        profile.valueOrNull == true;
  } catch (_) {
    return false;
  }
}

void navigateFromNotification(String payload, {ProviderContainer? container}) {
  final route = notificationRouteName(payload);
  if (route == null) return;
  final navigator = aetronNavigatorKey.currentState;
  if (navigator == null) {
    if (container != null) {
      container.read(pendingNotificationDestinationProvider.notifier).state =
          route;
    } else {
      _destinationBeforeNavigator = route;
    }
    return;
  }
  container ??= ProviderScope.containerOf(navigator.context, listen: false);
  if (!notificationUserIsReady(container)) {
    container.read(pendingNotificationDestinationProvider.notifier).state =
        route;
    navigator.pushNamedAndRemoveUntil<void>(AppRouteNames.auth, (_) => false);
    return;
  }
  _destinationBeforeNavigator = null;
  container.read(pendingNotificationDestinationProvider.notifier).state = null;
  navigator.pushNamed<void>(route);
}

void consumePendingNotificationDestination(ProviderContainer container) {
  final route =
      container.read(pendingNotificationDestinationProvider) ??
      _destinationBeforeNavigator;
  final navigator = aetronNavigatorKey.currentState;
  if (route == null ||
      navigator == null ||
      !notificationUserIsReady(container)) {
    return;
  }
  _destinationBeforeNavigator = null;
  container.read(pendingNotificationDestinationProvider.notifier).state = null;
  navigator.pushNamed<void>(route);
}
