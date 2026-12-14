import 'package:fitness_exercise_application/app/notification_navigation.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const routes = {
    'open_activity': AppRouteNames.activity,
    'open_goal': AppRouteNames.goal,
    'open_analytics': AppRouteNames.analytics,
    'open_notification_settings': AppRouteNames.notificationSettings,
  };
  for (final entry in routes.entries) {
    testWidgets('${entry.key} uses its registered named route', (tester) async {
      expect(notificationRouteName(entry.key), entry.value);
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: aetronNavigatorKey,
          home: const Scaffold(body: Text('Home')),
          routes: {
            entry.value: (context) =>
                Scaffold(body: Text(ModalRoute.of(context)!.settings.name!)),
          },
        ),
      );
      navigateFromNotification(entry.key);
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
    });
  }
  testWidgets('unknown payload does not navigate with a mounted navigator', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: aetronNavigatorKey,
        home: const Scaffold(body: Text('Home')),
      ),
    );
    for (final payload in ['', 'unknown', 'open_goal?user_id=other']) {
      expect(notificationRouteName(payload), isNull);
      navigateFromNotification(payload);
    }
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(aetronNavigatorKey.currentState!.canPop(), isFalse);
  });
  test('navigation before Navigator attachment remains a no-op', () {
    expect(() => navigateFromNotification('open_goal'), returnsNormally);
  });
}
