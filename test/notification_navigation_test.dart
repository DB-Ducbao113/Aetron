import 'package:fitness_exercise_application/app/notification_navigation.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/goal_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/notification_settings_screen.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('activity notification opens the activity tab', () {
    final destination = notificationDestination('open_activity') as MainShell;
    expect(destination.initialIndex, activityTabIndex);
  });
  test('analytics notification opens the analytics tab', () {
    final destination = notificationDestination('open_analytics') as MainShell;
    expect(destination.initialIndex, analyticsTabIndex);
  });
  test('goal and OS settings notifications preserve their screens', () {
    expect(notificationDestination('open_goal'), isA<GoalScreen>());
    expect(
      notificationDestination('open_notification_settings'),
      isA<NotificationSettingsScreen>(),
    );
  });
  test('empty and unknown payloads have no route', () {
    for (final payload in ['', 'unknown', 'open_goal?user_id=other']) {
      expect(notificationDestination(payload), isNull);
    }
  });
  test('navigation before Navigator attachment remains a no-op', () {
    expect(() => navigateFromNotification('open_goal'), returnsNormally);
  });
}
