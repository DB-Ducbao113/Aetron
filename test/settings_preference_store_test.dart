import 'package:fitness_exercise_application/features/settings/presentation/settings_preference_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'missing values stay nullable and schedule defaults remain unchanged',
    () async {
      final store = SharedSettingsPreferences();
      await store.load();
      final initial = store.readBoth();
      expect(initial.notifications, isNull);
      expect(initial.metric, isNull);
      await store.writeNotifications(true);
      final schedule = store.notificationSettings(true);
      expect(schedule.workoutRemindersEnabled, isTrue);
      expect(schedule.morningTime, '08:00');
      expect(schedule.eveningTime, '20:00');
      expect(schedule.quietHoursStart, '22:00');
      expect(schedule.quietHoursEnd, '07:00');
      expect(await store.readNotifications(), isTrue);
      await store.writeMetricUnits(false);
      expect(await store.readMetricUnits(), isFalse);
    },
  );
}
