import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/settings/presentation/settings_permission_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import 'package:photo_manager/photo_manager.dart';

class FakePlatform extends Fake implements SettingsPermissionPlatform {
  final events = <String>[];
  bool bypass = false;
  bool allowed = false;
  bool skip = true;
  bool throwRead = false;
  bool throwLocation = false;
  bool throwPhotos = false;
  NotificationOsPermissionState os =
      NotificationOsPermissionState.notDetermined;
  @override
  bool get bypassNotifications => bypass;
  @override
  bool get skipHardware => skip;
  @override
  Future<NotificationOsPermissionState> notificationState() async {
    events.add('status');
    if (throwRead) throw StateError('failed status');
    return os;
  }

  @override
  Future<bool> requestNotification() async {
    events.add('request');
    return allowed;
  }

  @override
  Future<PermissionStatus> cameraStatus() async {
    events.add('camera-status');
    return PermissionStatus.denied;
  }

  @override
  Future<LocationPermission> locationStatus() async {
    events.add('location-status');
    if (throwLocation) throw StateError('location failed');
    return LocationPermission.denied;
  }

  @override
  Future<PermissionState> photosStatus() async {
    events.add('photos-status');
    if (throwPhotos) throw StateError('photos failed');
    return PermissionState.denied;
  }

  @override
  Future<PermissionStatus> fallbackLocationStatus() async {
    events.add('location-fallback');
    return PermissionStatus.restricted;
  }

  @override
  Future<PermissionStatus> fallbackPhotosStatus() async {
    events.add('photos-fallback');
    return PermissionStatus.limited;
  }

  @override
  Future<PermissionStatus> requestCamera() async {
    events.add('camera-request');
    return PermissionStatus.denied;
  }

  @override
  Future<LocationPermission> requestLocation() async {
    events.add('location-request');
    return LocationPermission.denied;
  }

  @override
  Future<PermissionState> requestPhotos() async {
    events.add('photos-request');
    return PermissionState.denied;
  }

  @override
  Future<void> openSettings() async {
    events.add('app-settings');
  }

  @override
  Future<void> openNotificationSettings() async {
    events.add('settings');
  }
}

void main() {
  late FakePlatform platform;
  late SettingsPermissionController controller;
  late List<String> events;
  var mounted = true;
  var failPref = false;
  setUp(() {
    platform = FakePlatform();
    events = platform.events;
    mounted = true;
    failPref = false;
    controller = SettingsPermissionController(
      platform: platform,
      isMounted: () => mounted,
      publish: (change) {
        events.add('publish');
        change();
      },
      readNotifications: () async {
        events.add('read');
        if (failPref) throw StateError('preferences failed');
        return null;
      },
      writeMetricUnits: (value) async {
        events.add('metric:$value');
      },
      writeNotifications: (value) async {
        events.add('write:$value');
      },
    );
  });
  test('test bypass enable writes false and disable does nothing', () async {
    platform.bypass = true;
    await controller.toggleNotification(true);
    await controller.toggleNotification(false);
    expect(events, ['publish', 'write:false']);
  });
  test('denied enable opens settings and refreshes without write', () async {
    platform.os = NotificationOsPermissionState.denied;
    await controller.toggleNotification(true);
    expect(events, ['status', 'settings', 'status', 'read', 'publish']);
    expect(controller.notification, PermissionStatus.permanentlyDenied);
  });
  test(
    'request denial refreshes before writing false and opening settings',
    () async {
      await controller.toggleNotification(true);
      expect(events, [
        'status',
        'request',
        'status',
        'read',
        'publish',
        'publish',
        'write:false',
        'settings',
      ]);
    },
  );
  test('request granted is persisted after refresh publication', () async {
    platform.allowed = true;
    await controller.toggleNotification(true);
    expect(events, [
      'status',
      'request',
      'status',
      'read',
      'publish',
      'publish',
      'write:true',
    ]);
  });
  test('real disable only opens settings', () async {
    await controller.toggleNotification(false);
    expect(events, ['settings']);
  });
  test('unmounted refresh does not publish', () async {
    mounted = false;
    await controller.refresh();
    expect(events, ['status']);
    expect(controller.loading, isTrue);
  });
  for (final kind in ['camera', 'photos', 'location']) {
    test('$kind denial requests, refreshes, then opens settings', () async {
      platform.skip = false;
      switch (kind) {
        case 'camera':
          await controller.toggleCamera(true);
        case 'photos':
          await controller.togglePhotos(true);
        case 'location':
          await controller.toggleLocation(true);
      }
      expect(events.first, '$kind-request');
      expect(
        events.indexOf('publish'),
        greaterThan(events.indexOf('$kind-request')),
      );
      expect(events.last, 'app-settings');
    });
  }
  test('status exception never becomes a grant', () async {
    platform.throwRead = true;
    await controller.refresh();
    expect(controller.notification, PermissionStatus.denied);
    expect(controller.notificationsEnabled, isFalse);
  });
  test(
    'refresh preference failure preserves statuses and clears loading',
    () async {
      controller.camera = PermissionStatus.granted;
      failPref = true;
      await controller.refresh();
      expect(controller.camera, PermissionStatus.granted);
      expect(controller.loading, isFalse);
    },
  );
  test(
    'location and photos status errors use existing typed fallbacks',
    () async {
      platform.skip = false;
      platform.throwLocation = true;
      platform.throwPhotos = true;
      await controller.refresh();
      expect(controller.location, PermissionStatus.restricted);
      expect(controller.photos, PermissionState.authorized);
      expect(
        events,
        containsAllInOrder([
          'location-status',
          'location-fallback',
          'photos-status',
          'photos-fallback',
          'publish',
        ]),
      );
    },
  );
  test('metric change publishes before persistence', () async {
    await controller.setMetricUnits(false);
    expect(events, ['publish', 'metric:false']);
    expect(controller.useMetricUnits, isFalse);
  });
}
