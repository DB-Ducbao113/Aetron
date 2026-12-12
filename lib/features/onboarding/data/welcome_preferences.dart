import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kWelcomeSeenPrefKey = 'aetron_welcome_seen_v1';

abstract interface class WelcomePreferenceStore {
  Future<bool> wasSeen();
  Future<void> markSeen();
}

final welcomePreferenceStoreProvider = Provider<WelcomePreferenceStore>(
  (ref) => const SharedWelcomePreferenceStore(),
);

class SharedWelcomePreferenceStore implements WelcomePreferenceStore {
  const SharedWelcomePreferenceStore({
    this.load = SharedPreferences.getInstance,
  });

  final Future<SharedPreferences> Function() load;

  @override
  Future<bool> wasSeen() async {
    try {
      final prefs = await load();
      return prefs.getBool(kWelcomeSeenPrefKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> markSeen() async {
    final prefs = await load();
    await prefs.setBool(kWelcomeSeenPrefKey, true);
  }
}
