import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_actions_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_permission_coordinator.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SettingsHardwarePermission { camera, photos, location }

Future<void> dispatchHardwarePermission({
  required SettingsHardwarePermission kind,
  required SettingsPermissionSnapshot snapshot,
  required Future<SettingsPermissionSnapshot?> Function() refresh,
  required bool Function() isMounted,
}) => switch (kind) {
  SettingsHardwarePermission.camera => requestOrOpenCameraPermission(
    currentlyGranted: snapshot.isCameraGranted,
    refresh: refresh,
    isMounted: isMounted,
  ),
  SettingsHardwarePermission.photos => requestOrOpenPhotoPermission(
    currentlyGranted: snapshot.isPhotosGranted,
    refresh: refresh,
    isMounted: isMounted,
  ),
  SettingsHardwarePermission.location => requestOrOpenLocationPermission(
    currentlyGranted: snapshot.isLocationGranted,
    refresh: refresh,
    isMounted: isMounted,
  ),
};

Future<void> dispatchNotificationPermission({
  required BuildContext context,
  required SettingsPermissionSnapshot snapshot,
  required bool useMetricUnits,
  required Future<SettingsPermissionSnapshot?> Function() refresh,
  required ValueChanged<bool> onLocalToggle,
  required bool Function() isMounted,
}) {
  final container = ProviderScope.containerOf(context, listen: false);
  return requestOrOpenNotificationPermission(
    currentlyGranted: snapshot.isNotificationGranted,
    refresh: refresh,
    isMounted: isMounted,
    setEnabled: (enabled) async {
      onLocalToggle(enabled);
      await persistSettingsNotificationsEnabled(
        container: container,
        value: enabled,
        useMetricUnits: useMetricUnits,
      );
    },
  );
}

Future<String?> loadInstalledSettingsVersion() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return '${info.version} (${info.buildNumber})';
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Version lookup skipped: ${error.runtimeType}');
    }
    return null;
  }
}

Future<SettingsPermissionSnapshot?> fetchSettingsPermissionsSafe() async {
  try {
    return await loadSettingsPermissions();
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Permission load failed: ${error.runtimeType}');
    }
    return null;
  }
}

Future<({bool notificationsEnabled, bool useMetricUnits})>
readSettingsLocalPrefs({
  required bool fallbackNotifications,
  required bool fallbackMetric,
}) async {
  final prefs = await SharedPreferences.getInstance();
  return (
    notificationsEnabled:
        prefs.getBool(kNotificationsPrefKey) ?? fallbackNotifications,
    useMetricUnits: prefs.getBool(kMetricUnitsPrefKey) ?? fallbackMetric,
  );
}
