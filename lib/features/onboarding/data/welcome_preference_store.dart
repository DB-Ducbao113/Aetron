import 'package:shared_preferences/shared_preferences.dart';

const kWelcomeSeenPrefKey = 'aetron_welcome_seen_v1';

bool? readWelcomeSeen(SharedPreferences prefs) =>
    prefs.getBool(kWelcomeSeenPrefKey);

Future<bool> writeWelcomeSeen(SharedPreferences prefs) =>
    prefs.setBool(kWelcomeSeenPrefKey, true);
