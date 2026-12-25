// The platform store is an existing transitive test interface.
// ignore_for_file: depend_on_referenced_packages
import 'package:fitness_exercise_application/features/onboarding/data/welcome_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class FailFirstRead extends InMemorySharedPreferencesStore {
  FailFirstRead() : super.empty();
  int reads = 0;
  @override
  Future<Map<String, Object>> getAll() async {
    if (++reads == 1) throw StateError('read failure');
    return super.getAll();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'missing defaults false and persisted flag is read on re-entry',
    () async {
      const store = SharedWelcomePreferenceStore();
      expect(await store.wasSeen(), isFalse);
      await store.markSeen();
      expect(await store.wasSeen(), isTrue);
      expect(
        (await SharedPreferences.getInstance()).getBool(kWelcomeSeenPrefKey),
        isTrue,
      );
    },
  );
  test('read failure falls back and completion retries storage', () async {
    final platform = FailFirstRead();
    SharedPreferencesStorePlatform.instance = platform;
    const store = SharedWelcomePreferenceStore();
    expect(await store.wasSeen(), isFalse);
    await store.markSeen();
    expect(await store.wasSeen(), isTrue);
    expect(platform.reads, greaterThanOrEqualTo(2));
  });
}
