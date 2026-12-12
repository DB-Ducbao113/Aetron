import 'dart:async';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/settings/presentation/settings_permission_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class DeferredPlatform extends Fake implements SettingsPermissionPlatform {
  final request = Completer<bool>();
  final events = <String>[];
  @override
  bool get bypassNotifications => false;
  @override
  bool get skipHardware => true;
  @override
  Future<NotificationOsPermissionState> notificationState() async {
    events.add('status');
    return NotificationOsPermissionState.notDetermined;
  }

  @override
  Future<bool> requestNotification() {
    events.add('request');
    return request.future;
  }

  @override
  Future<void> openNotificationSettings() async {
    events.add('settings');
  }
}

void main() {
  test(
    'dispose while preference read is pending prevents state publication',
    () async {
      final platform = DeferredPlatform();
      var mounted = true;
      final read = Completer<bool?>();
      final started = Completer<void>();
      final events = <String>[];
      final controller = SettingsPermissionController(
        platform: platform,
        isMounted: () => mounted,
        publish: (_) => events.add('publish'),
        readNotifications: () {
          started.complete();
          return read.future;
        },
        writeNotifications: (_) async {},
        writeMetricUnits: (_) async {},
      );
      final work = controller.refresh();
      await started.future;
      mounted = false;
      read.complete(true);
      await work;
      expect(events, isEmpty);
    },
  );
  test(
    'dispose during OS request prevents publication, writes and settings intent',
    () async {
      final platform = DeferredPlatform();
      var mounted = true;
      final events = <String>[];
      final controller = SettingsPermissionController(
        platform: platform,
        isMounted: () => mounted,
        publish: (_) => events.add('publish'),
        readNotifications: () async {
          events.add('read');
          return true;
        },
        writeNotifications: (_) async {
          events.add('write');
        },
        writeMetricUnits: (_) async {},
      );
      final work = controller.toggleNotification(true);
      await Future<void>.delayed(Duration.zero);
      expect(platform.events, ['status', 'request']);
      mounted = false;
      platform.request.complete(false);
      await work;
      expect(events, isEmpty);
      expect(platform.events, ['status', 'request']);
    },
  );
  test(
    'dispose during rejected write prevents later settings intent',
    () async {
      final platform = DeferredPlatform();
      var mounted = true;
      final writing = Completer<void>();
      final started = Completer<void>();
      final controller = SettingsPermissionController(
        platform: platform,
        isMounted: () => mounted,
        publish: (f) => f(),
        readNotifications: () async => false,
        writeNotifications: (_) {
          started.complete();
          return writing.future;
        },
        writeMetricUnits: (_) async {},
      );
      final work = controller.toggleNotification(true);
      await Future<void>.delayed(Duration.zero);
      platform.request.complete(false);
      await started.future;
      mounted = false;
      writing.complete();
      await work;
      expect(platform.events, isNot(contains('settings')));
    },
  );
}
