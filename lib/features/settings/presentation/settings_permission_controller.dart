import 'dart:io';

import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';

abstract interface class SettingsPermissionPlatform {
  bool get bypassNotifications;
  bool get skipHardware;
  Future<NotificationOsPermissionState> notificationState();
  Future<bool> requestNotification();
  Future<void> openNotificationSettings();
  Future<PermissionStatus> cameraStatus();
  Future<LocationPermission> locationStatus();
  Future<PermissionState> photosStatus();
  Future<PermissionStatus> fallbackLocationStatus();
  Future<PermissionStatus> fallbackPhotosStatus();
  Future<PermissionStatus> fallbackLocationRequest();
  Future<PermissionStatus> requestCamera();
  Future<LocationPermission> requestLocation();
  Future<PermissionState> requestPhotos();
  Future<void> openSettings();
}

final class NativeSettingsPermissionPlatform
    implements SettingsPermissionPlatform {
  const NativeSettingsPermissionPlatform();
  @override
  bool get bypassNotifications =>
      NotificationService.instance.shouldBypassOsBridgeInTest;
  @override
  bool get skipHardware => Platform.environment.containsKey('FLUTTER_TEST');
  @override
  Future<NotificationOsPermissionState> notificationState() =>
      NotificationService.instance.getOsPermissionState();
  @override
  Future<bool> requestNotification() =>
      NotificationService.instance.requestPermissions();
  @override
  Future<void> openNotificationSettings() async {
    await NotificationService.instance.openNotificationSettings();
  }

  @override
  Future<PermissionStatus> cameraStatus() => Permission.camera.status;
  @override
  Future<LocationPermission> locationStatus() => Geolocator.checkPermission();
  @override
  Future<PermissionState> photosStatus() => PhotoManager.getPermissionState(
    requestOption: const PermissionRequestOption(
      iosAccessLevel: IosAccessLevel.readWrite,
    ),
  );
  @override
  Future<PermissionStatus> fallbackLocationStatus() =>
      Permission.locationWhenInUse.status;
  @override
  Future<PermissionStatus> fallbackPhotosStatus() => Permission.photos.status;
  @override
  Future<PermissionStatus> fallbackLocationRequest() =>
      Permission.locationWhenInUse.request();
  @override
  Future<PermissionStatus> requestCamera() => Permission.camera.request();
  @override
  Future<LocationPermission> requestLocation() =>
      Geolocator.requestPermission();
  @override
  Future<PermissionState> requestPhotos() =>
      PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          iosAccessLevel: IosAccessLevel.readWrite,
        ),
      );
  @override
  Future<void> openSettings() async {
    await openAppSettings();
  }
}

/// State and ordering for existing permission behavior; platform outcomes stay typed.
final class SettingsPermissionController {
  SettingsPermissionController({
    required this.platform,
    required this.isMounted,
    required this.publish,
    required this.readNotifications,
    required this.writeNotifications,
    required this.writeMetricUnits,
  });
  final SettingsPermissionPlatform platform;
  final bool Function() isMounted;
  final void Function(VoidCallback) publish;
  final Future<bool?> Function() readNotifications;
  final Future<void> Function(bool) writeNotifications;
  final Future<void> Function(bool) writeMetricUnits;
  PermissionStatus notification = PermissionStatus.denied;
  PermissionStatus camera = PermissionStatus.denied;
  PermissionStatus location = PermissionStatus.denied;
  PermissionState photos = PermissionState.notDetermined;
  bool loading = true;
  bool notificationsEnabled = true;
  bool useMetricUnits = true;

  Future<void> setMetricUnits(bool value) async {
    if (!isMounted()) return;
    publish(() {
      useMetricUnits = value;
    });
    await writeMetricUnits(value);
  }

  Future<void> setNotifications(bool value) async {
    if (!isMounted()) return;
    publish(() {
      notificationsEnabled = value;
    });
    await writeNotifications(value);
  }

  bool get notificationGranted =>
      notification.isGranted || notification.isLimited;

  Future<void> refresh() async {
    if (platform.bypassNotifications) {
      if (!isMounted()) return;
      publish(() {
        loading = false;
        notification = PermissionStatus.denied;
        camera = PermissionStatus.denied;
        location = PermissionStatus.denied;
        photos = PermissionState.notDetermined;
        notificationsEnabled = false;
      });
      return;
    }
    try {
      var notif = PermissionStatus.denied;
      try {
        notif = switch (await platform.notificationState()) {
          NotificationOsPermissionState.granted => PermissionStatus.granted,
          NotificationOsPermissionState.denied =>
            PermissionStatus.permanentlyDenied,
          NotificationOsPermissionState.notDetermined =>
            PermissionStatus.denied,
        };
      } catch (_) {}
      if (!isMounted()) return;
      var cam = PermissionStatus.denied;
      if (!platform.skipHardware) {
        try {
          cam = await platform.cameraStatus();
        } catch (_) {}
      }
      if (!isMounted()) return;
      var loc = PermissionStatus.denied;
      if (!platform.skipHardware) {
        try {
          final value = await platform.locationStatus();
          if (value == LocationPermission.always ||
              value == LocationPermission.whileInUse) {
            loc = PermissionStatus.granted;
          } else if (value == LocationPermission.deniedForever) {
            loc = PermissionStatus.permanentlyDenied;
          }
        } catch (_) {
          if (!isMounted()) return;
          try {
            loc = await platform.fallbackLocationStatus();
          } catch (_) {}
        }
      }
      if (!isMounted()) return;
      var photo = PermissionState.notDetermined;
      if (!platform.skipHardware) {
        try {
          photo = await platform.photosStatus();
        } catch (_) {
          if (!isMounted()) return;
          try {
            final p = await platform.fallbackPhotosStatus();
            photo = (p.isGranted || p.isLimited)
                ? PermissionState.authorized
                : PermissionState.denied;
          } catch (_) {
            photo = PermissionState.denied;
          }
        }
      }
      if (!isMounted()) return;
      final pref = await readNotifications() ?? true;
      if (!isMounted()) return;
      publish(() {
        notification = notif;
        camera = cam;
        location = loc;
        photos = photo;
        notificationsEnabled = (notif.isGranted || notif.isLimited) && pref;
        loading = false;
      });
    } catch (_) {
      if (!isMounted()) return;
      publish(() {
        loading = false;
      });
    }
  }

  Future<void> toggleNotification(bool value) async {
    if (!isMounted()) return;
    if (value) {
      if (platform.bypassNotifications) {
        await setNotifications(false);
        return;
      }
      final before = await platform.notificationState();
      if (!isMounted()) return;
      if (before == NotificationOsPermissionState.denied) {
        await platform.openNotificationSettings();
        if (!isMounted()) return;
        await refresh();
        return;
      }
      final allowed = await platform.requestNotification();
      if (!isMounted()) return;
      await refresh();
      if (!isMounted()) return;
      if (allowed || notificationGranted) {
        await setNotifications(true);
      } else {
        await setNotifications(false);
        if (!isMounted()) return;
        await platform.openNotificationSettings();
      }
    } else if (!platform.bypassNotifications) {
      await platform.openNotificationSettings();
    }
  }

  Future<void> toggleCamera(bool value) async {
    if (!isMounted()) return;
    if (value) {
      var status = PermissionStatus.denied;
      if (!platform.skipHardware) {
        try {
          status = await platform.requestCamera();
        } catch (_) {}
      }
      if (!isMounted()) return;
      await refresh();
      if (!status.isGranted &&
          !status.isLimited &&
          isMounted() &&
          !platform.skipHardware) {
        await platform.openSettings();
      }
    } else if (!platform.skipHardware) {
      await platform.openSettings();
    }
  }

  Future<void> togglePhotos(bool value) async {
    if (!isMounted()) return;
    if (value) {
      var status = PermissionState.denied;
      if (!platform.skipHardware) {
        try {
          status = await platform.requestPhotos();
        } catch (_) {}
      }
      if (!isMounted()) return;
      await refresh();
      if (!status.isAuth && isMounted() && !platform.skipHardware) {
        await platform.openSettings();
      }
    } else if (!platform.skipHardware) {
      await platform.openSettings();
    }
  }

  Future<void> toggleLocation(bool value) async {
    if (!isMounted()) return;
    if (value) {
      var status = LocationPermission.denied;
      if (!platform.skipHardware) {
        try {
          status = await platform.requestLocation();
        } catch (_) {
          if (!isMounted()) return;
          try {
            final p = await platform.fallbackLocationRequest();
            status = (p.isGranted || p.isLimited)
                ? LocationPermission.whileInUse
                : LocationPermission.denied;
          } catch (_) {}
        }
      }
      if (!isMounted()) return;
      await refresh();
      if (status != LocationPermission.always &&
          status != LocationPermission.whileInUse &&
          isMounted() &&
          !platform.skipHardware) {
        await platform.openSettings();
      }
    } else if (!platform.skipHardware) {
      await platform.openSettings();
    }
  }
}
