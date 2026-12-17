import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:fitness_exercise_application/features/settings/presentation/screens/notification_settings_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_section.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_time_input_sheet.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/kinetic_time_presets.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.UTC);
  });

  Future<void> pumpSettings(
    WidgetTester tester, {
    bool enabled = true,
    bool permission = true,
    bool dark = false,
    String lang = 'en',
    Size size = const Size(402, 874),
    TargetPlatform platform = TargetPlatform.iOS,
  }) async {
    SharedPreferences.setMockInitialValues({
      'settings.language.code': lang,
      'settings.notifications.enabled': enabled,
      'settings.notifications.workout_reminders': enabled,
      'settings.notifications.streak_reminders': enabled,
      'settings.notifications.inactivity_reminders': enabled,
      'settings.notifications.quiet_hours': enabled,
      'settings.notifications.morning_time': '08:00',
      'settings.notifications.quiet_hours_start': '22:00',
      'settings.notifications.quiet_hours_end': '07:00',
    });
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: (dark ? KineticTheme.darkTheme : KineticTheme.lightTheme)
              .copyWith(platform: platform),
          home: NotificationSettingsScreen(osPermissionOverride: permission),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  final targets = [
    (time: '08:00', key: 'morning_time', next: '18:00'),
    (time: '22:00', key: 'quiet_hours_start', next: '20:00'),
    (time: '07:00', key: 'quiet_hours_end', next: '06:00'),
  ];

  for (final target in targets) {
    testWidgets('BUG-M1-02 iOS ${target.time} chip opens, cancels and saves', (
      tester,
    ) async {
      await pumpSettings(tester);
      final prefs = await SharedPreferences.getInstance();
      final prefKey = 'settings.notifications.${target.key}';
      await tester.ensureVisible(find.text(target.time));
      await tester.tap(find.text(target.time));
      await tester.pumpAndSettle();
      expect(find.byType(KineticTimeInputSheet), findsOneWidget);
      expect(find.text('Set time'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Confirm'), findsOneWidget);
      expect(tester.takeException(), isNull);

      Finder preset() => find.descendant(
        of: find.byType(KineticTimePresetStrip),
        matching: find.text(target.next),
      );
      await tester.ensureVisible(preset());
      await tester.tap(preset());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(KineticTimeInputSheet), findsNothing);
      expect(prefs.getString(prefKey), target.time);

      await tester.tap(find.text(target.time));
      await tester.pumpAndSettle();
      await tester.ensureVisible(preset());
      await tester.tap(preset());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(find.byType(KineticTimeInputSheet), findsNothing);
      expect(prefs.getString(prefKey), target.next);
      expect(find.text(target.next), findsOneWidget);
      for (final other in targets.where((other) => other != target)) {
        expect(
          prefs.getString('settings.notifications.${other.key}'),
          other.time,
        );
      }

      // Fresh screen reloads persisted settings, independent of its old state.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.lightTheme.copyWith(
              platform: TargetPlatform.iOS,
            ),
            home: const NotificationSettingsScreen(osPermissionOverride: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(target.next), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('daily row center opens editor after enabling all switches', (
    tester,
  ) async {
    await pumpSettings(tester, enabled: false);
    expect(find.text('08:00'), findsNothing);
    await tester.tap(find.byType(KineticToggle).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Workouts & Streak'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Quiet Mode'));
    await tester.tap(find.text('Quiet Mode'));
    await tester.pumpAndSettle();
    final row = find.widgetWithText(KineticSettingsTile, 'Daily Reminder Time');
    await tester.ensureVisible(row);
    await tester.tapAt(tester.getCenter(row));
    await tester.pumpAndSettle();
    expect(find.byType(KineticTimeInputSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'all visible time targets have actionable labels and 48px targets',
    (tester) async {
      await pumpSettings(tester);
      for (final target in targets) {
        await tester.ensureVisible(find.text(target.time));
        final pressable = find
            .ancestor(
              of: find.text(target.time),
              matching: find.byType(KineticPressable),
            )
            .first;
        final size = tester.getSize(pressable);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
        final label = target.key == 'morning_time'
            ? 'Daily Reminder Time, ${target.time}'
            : 'Quiet hours ${target.key == 'quiet_hours_start' ? 'start' : 'end'}: ${target.time}';
        expect(find.bySemanticsLabel(label), findsOneWidget);
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          matchesSemantics(
            isButton: true,
            hasTapAction: true,
            label: label,
            hasEnabledState: target.key == 'morning_time',
            isEnabled: target.key == 'morning_time',
          ),
        );
      }
    },
  );

  testWidgets('denied OS permission hides time controls', (tester) async {
    await pumpSettings(tester, permission: false);
    expect(find.text('08:00'), findsNothing);
    expect(find.text('22:00'), findsNothing);
    expect(find.text('07:00'), findsNothing);
  });

  testWidgets('iOS adjustable wheels announce and save wrapped times', (
    tester,
  ) async {
    await pumpSettings(tester);
    await tester.tap(find.text('08:00'));
    await tester.pumpAndSettle();
    final preset = find.descendant(
      of: find.byType(KineticTimePresetStrip),
      matching: find.text('22:00'),
    );
    await tester.ensureVisible(preset);
    await tester.tap(preset);
    await tester.pumpAndSettle();

    void adjust(String label, SemanticsAction action) {
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: action,
          viewId: tester.view.viewId,
          nodeId: node.id,
        ),
      );
    }

    var hour = tester.getSemantics(find.bySemanticsLabel('Hour'));
    expect(hour.value, '22');
    expect(hour.increasedValue, '23');
    expect(hour.decreasedValue, '21');
    adjust('Hour', SemanticsAction.increase);
    await tester.pumpAndSettle();
    hour = tester.getSemantics(find.bySemanticsLabel('Hour'));
    expect(hour.value, '23');
    expect(hour.increasedValue, '00');
    adjust('Hour', SemanticsAction.increase);
    await tester.pumpAndSettle();
    hour = tester.getSemantics(find.bySemanticsLabel('Hour'));
    expect(hour.value, '00');
    expect(hour.decreasedValue, '23');

    var minute = tester.getSemantics(find.bySemanticsLabel('Minute'));
    expect(minute.value, '00');
    expect(minute.decreasedValue, '59');
    adjust('Minute', SemanticsAction.decrease);
    await tester.pumpAndSettle();
    minute = tester.getSemantics(find.bySemanticsLabel('Minute'));
    expect(minute.value, '59');
    expect(minute.increasedValue, '00');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('settings.notifications.morning_time'), '00:59');
    expect(find.text('00:59'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '${platform.name} VI dark small screen opens every time control',
      (tester) async {
        await pumpSettings(
          tester,
          platform: platform,
          dark: true,
          lang: 'vi',
          size: const Size(360, 640),
        );
        for (final target in targets) {
          await tester.ensureVisible(find.text(target.time));
          await tester.tap(find.text(target.time));
          await tester.pumpAndSettle();
          expect(find.text('Cài đặt thời gian'), findsOneWidget);
          await tester.ensureVisible(find.text('Hủy'));
          await tester.tap(find.text('Hủy'));
          await tester.pumpAndSettle();
          expect(find.byType(KineticTimeInputSheet), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );
  }
}
