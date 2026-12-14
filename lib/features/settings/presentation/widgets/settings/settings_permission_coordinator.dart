import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_runtime_env.dart';
import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

const SettingsPermissionSnapshot _kDefaultDeniedSnapshot =
    SettingsPermissionSnapshot(
      notificationStatus: PermissionStatus.denied,
      cameraStatus: PermissionStatus.denied,
      locationStatus: PermissionStatus.denied,
      photosStatus: PermissionState.notDetermined,
      notificationsEnabled: false,
      loading: false,
    );

@immutable
class SettingsPermissionSnapshot {
  const SettingsPermissionSnapshot({
    this.notificationStatus = PermissionStatus.denied,
    this.cameraStatus = PermissionStatus.denied,
    this.locationStatus = PermissionStatus.denied,
    this.photosStatus = PermissionState.notDetermined,
    this.notificationsEnabled = true,
    this.loading = true,
  });

  final PermissionStatus notificationStatus;
  final PermissionStatus cameraStatus;
  final PermissionStatus locationStatus;
  final PermissionState photosStatus;
  final bool notificationsEnabled;
  final bool loading;

  bool get isNotificationGranted =>
      notificationStatus.isGranted || notificationStatus.isLimited;

  bool get isNotificationActive =>
      notificationsEnabled && isNotificationGranted;

  bool get isCameraGranted => cameraStatus.isGranted || cameraStatus.isLimited;

  bool get isPhotosGranted => photosStatus.hasAccess;

  bool get isLocationGranted =>
      locationStatus.isGranted || locationStatus.isLimited;

  SettingsPermissionSnapshot copyWith({
    bool? notificationsEnabled,
    bool? loading,
  }) => SettingsPermissionSnapshot(
    notificationStatus: notificationStatus,
    cameraStatus: cameraStatus,
    locationStatus: locationStatus,
    photosStatus: photosStatus,
    notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    loading: loading ?? this.loading,
  );
}

Future<PermissionStatus> _readNotificationStatus() async {
  try {
    final osState = await NotificationService.instance.getOsPermissionState();
    return switch (osState) {
      NotificationOsPermissionState.granted => PermissionStatus.granted,
      NotificationOsPermissionState.denied =>
        PermissionStatus.permanentlyDenied,
      NotificationOsPermissionState.notDetermined => PermissionStatus.denied,
    };
  } catch (_) {
    return PermissionStatus.denied;
  }
}

Future<PermissionStatus> _readCameraStatus() async {
  try {
    return await Permission.camera.status;
  } catch (_) {
    return PermissionStatus.denied;
  }
}

Future<PermissionStatus> _readLocationStatus() async {
  try {
    final geoPerm = await Geolocator.checkPermission();
    if (geoPerm == LocationPermission.always ||
        geoPerm == LocationPermission.whileInUse) {
      return PermissionStatus.granted;
    }
    if (geoPerm == LocationPermission.deniedForever) {
      return PermissionStatus.permanentlyDenied;
    }
    return PermissionStatus.denied;
  } catch (_) {
    try {
      return await Permission.locationWhenInUse.status;
    } catch (_) {
      return PermissionStatus.denied;
    }
  }
}

Future<PermissionState> _readPhotosStatus() async {
  try {
    return await PhotoManager.getPermissionState(
      requestOption: const PermissionRequestOption(
        iosAccessLevel: IosAccessLevel.readWrite,
      ),
    );
  } catch (_) {
    try {
      return switch (await Permission.photos.status) {
        PermissionStatus.granted => PermissionState.authorized,
        PermissionStatus.limited => PermissionState.limited,
        _ => PermissionState.denied,
      };
    } catch (_) {
      return PermissionState.denied;
    }
  }
}

Future<SettingsPermissionSnapshot> loadSettingsPermissions() async {
  if (kIsWeb || NotificationService.instance.shouldBypassOsBridgeInTest) {
    return _kDefaultDeniedSnapshot;
  }
  final notifStatus = await _readNotificationStatus();
  final camStatus = isFlutterTest
      ? PermissionStatus.denied
      : await _readCameraStatus();
  final locStatus = isFlutterTest
      ? PermissionStatus.denied
      : await _readLocationStatus();
  final photoState = isFlutterTest
      ? PermissionState.notDetermined
      : await _readPhotosStatus();
  final notifGranted = notifStatus.isGranted || notifStatus.isLimited;
  final prefs = await SharedPreferences.getInstance();
  final userPref = prefs.getBool(kNotificationsPrefKey) ?? true;
  return SettingsPermissionSnapshot(
    notificationStatus: notifStatus,
    cameraStatus: camStatus,
    locationStatus: locStatus,
    photosStatus: photoState,
    notificationsEnabled: notifGranted && userPref,
    loading: false,
  );
}

Future<void> requestOrOpenNotificationPermission({
  required bool currentlyGranted,
  required Future<SettingsPermissionSnapshot?> Function() refresh,
  required Future<void> Function(bool enabled) setEnabled,
  required bool Function() isMounted,
}) async {
  if (kIsWeb) {
    return;
  }
  final isTestBlocked = NotificationService.instance.shouldBypassOsBridgeInTest;
  if (currentlyGranted) {
    if (!isTestBlocked) {
      await NotificationService.instance.openNotificationSettings();
    }
    return;
  }
  if (isTestBlocked) {
    await setEnabled(false);
    return;
  }
  final osBefore = await NotificationService.instance.getOsPermissionState();
  if (osBefore == NotificationOsPermissionState.denied) {
    if (!isMounted()) {
      return;
    }
    await NotificationService.instance.openNotificationSettings();
    await refresh();
    return;
  }
  final allowed = await NotificationService.instance.requestPermissions();
  final updated = await refresh();
  final nowGranted = allowed || (updated?.isNotificationGranted ?? false);
  if (nowGranted) {
    await setEnabled(true);
    return;
  }
  await setEnabled(false);
  if (!isMounted()) {
    return;
  }
  await NotificationService.instance.openNotificationSettings();
}

Future<void> requestOrOpenCameraPermission({
  required bool currentlyGranted,
  required Future<SettingsPermissionSnapshot?> Function() refresh,
  required bool Function() isMounted,
}) async {
  if (kIsWeb) {
    return;
  }
  if (currentlyGranted) {
    if (!isFlutterTest) {
      await openAppSettings();
    }
    return;
  }
  PermissionStatus status = PermissionStatus.denied;
  if (!isFlutterTest) {
    try {
      status = await Permission.camera.request();
    } catch (_) {
      status = PermissionStatus.denied;
    }
  }
  await refresh();
  if (!status.isGranted && !status.isLimited && isMounted() && !isFlutterTest) {
    await openAppSettings();
  }
}

Future<void> requestOrOpenPhotoPermission({
  required bool currentlyGranted,
  required Future<SettingsPermissionSnapshot?> Function() refresh,
  required bool Function() isMounted,
}) async {
  if (kIsWeb) return;
  if (currentlyGranted) {
    if (!isFlutterTest) {
      final current = await _readPhotosStatus();
      if (current == PermissionState.limited) {
        await PhotoManager.presentLimited(type: RequestType.image);
        await refresh();
        return;
      }
      await openAppSettings();
    }
    return;
  }
  PermissionState status = PermissionState.denied;
  if (!isFlutterTest) {
    try {
      status = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          iosAccessLevel: IosAccessLevel.readWrite,
        ),
      );
    } catch (_) {
      status = PermissionState.denied;
    }
  }
  await refresh();
  if (!status.hasAccess && isMounted() && !isFlutterTest) {
    await openAppSettings();
  }
}

Future<LocationPermission> _requestLocationGeoPermission() async {
  try {
    return await Geolocator.requestPermission();
  } catch (_) {
    try {
      final status = await Permission.locationWhenInUse.request();
      return (status.isGranted || status.isLimited)
          ? LocationPermission.whileInUse
          : LocationPermission.denied;
    } catch (_) {
      return LocationPermission.denied;
    }
  }
}

Future<void> requestOrOpenLocationPermission({
  required bool currentlyGranted,
  required Future<SettingsPermissionSnapshot?> Function() refresh,
  required bool Function() isMounted,
}) async {
  if (kIsWeb) {
    return;
  }
  if (currentlyGranted) {
    if (!isFlutterTest) {
      await openAppSettings();
    }
    return;
  }
  final geoPerm = isFlutterTest
      ? LocationPermission.denied
      : await _requestLocationGeoPermission();
  await refresh();
  final granted =
      geoPerm == LocationPermission.always ||
      geoPerm == LocationPermission.whileInUse;
  if (!granted && isMounted() && !isFlutterTest) {
    await openAppSettings();
  }
}
