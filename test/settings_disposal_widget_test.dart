// Existing transitive test interface; no production dependency is added.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'package:fitness_exercise_application/features/settings/presentation/screens/settings_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class DelayedWriteStore extends InMemorySharedPreferencesStore {
  DelayedWriteStore() : super.empty();
  final started = Completer<void>();
  final release = Completer<void>();
  String target = 'flutter.settings.notifications.enabled';
  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (key == target) {
      if (!started.isCompleted) started.complete();
      await release.future;
    }
    return super.setValue(valueType, key, value);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'exiting Settings during preference write does not access disposed ref or schedule',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final platform = DelayedWriteStore();
      SharedPreferencesStorePlatform.instance = platform;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: SettingsScreen())),
      );
      await tester.pumpAndSettle();
      final notification = find.byType(CupertinoSwitch).first;
      await tester.ensureVisible(notification);
      await tester.pumpAndSettle();
      await tester.tap(notification);
      await tester.pump();
      expect(platform.started.isCompleted, isTrue);
      await tester.pumpWidget(const SizedBox());
      platform.release.complete();
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'exiting Settings during unit write avoids disposed provider effects',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final platform = DelayedWriteStore()
        ..target = 'flutter.settings.units.metric';
      SharedPreferencesStorePlatform.instance = platform;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: SettingsScreen())),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('KM / H'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Imperial System'));
      await tester.pumpAndSettle();
      expect(platform.started.isCompleted, isTrue);
      await tester.pumpWidget(const SizedBox());
      platform.release.complete();
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
}
