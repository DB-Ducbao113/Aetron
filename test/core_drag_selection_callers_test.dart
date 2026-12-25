import 'selection_test_actions.dart';
import 'dart:ui' show Tristate;
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/screens/calendar_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/daily_workout_list.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/activity/presentation/screens/activity_screen.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_analytics_header.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_range_tabs.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_sport_filter.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestWorkouts extends WorkoutList {
  int refreshes = 0;
  @override
  Future<List<WorkoutSession>> build() async {
    final now = DateTime.now();
    WorkoutSession session(String id, String type) => WorkoutSession(
      id: id,
      userId: 'fixture',
      activityType: type,
      startedAt: now.subtract(const Duration(hours: 1)),
      endedAt: now,
      durationSec: 3600,
      distanceKm: 5,
      steps: 5000,
      avgSpeedKmh: 5,
      caloriesKcal: 300,
      mode: 'outdoor',
      createdAt: now,
    );
    return [
      session('run-fixture', 'running'),
      session('cycle-fixture', 'cycling'),
    ];
  }

  @override
  Future<void> refresh() async {
    refreshes++;
  }
}

class _Lang extends AppLanguageNotifier {
  _Lang(AppLanguage value) {
    state = value;
  }
}

class _CountingGeo extends GeolocatorPlatform {
  _CountingGeo(this.enabled);
  final bool enabled;
  int checks = 0;
  int settingsOpens = 0;
  @override
  Future<bool> isLocationServiceEnabled() async => enabled;
  @override
  Future<LocationPermission> checkPermission() async {
    checks++;
    return enabled
        ? LocationPermission.whileInUse
        : LocationPermission.deniedForever;
  }

  @override
  Future<bool> openLocationSettings() async {
    settingsOpens++;
    return true;
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => Position(
    latitude: 0,
    longitude: 0,
    timestamp: DateTime(2026),
    accuracy: 12,
    altitude: 0,
    altitudeAccuracy: 1,
    heading: 0,
    headingAccuracy: 1,
    speed: 0,
    speedAccuracy: 1,
  );
}

class _FakeGeo extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.deniedForever;
}

class _Vi extends AppLanguageNotifier {
  _Vi() {
    state = AppLanguage.vi;
  }
}

Future<void> dragReverse(
  WidgetTester tester,
  Finder a,
  Finder c,
  Finder b,
  void Function() assertNoEffects,
) async {
  final aPoint = tester.getCenter(a);
  final cPoint = tester.getCenter(c);
  final bPoint = tester.getCenter(b);
  final gesture = await tester.startGesture(aPoint);
  await gesture.moveTo(cPoint);
  await tester.pump();
  assertNoEffects();
  await gesture.moveTo(bPoint);
  await tester.pump();
  assertNoEffects();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  for (final kind in ['range', 'sport', 'period']) {
    testWidgets('$kind inside edges commit once only on release', (
      tester,
    ) async {
      final calls = <String>[];
      final home = switch (kind) {
        'range' => KineticHistoryRangeTabs(
          selected: HistoryRange.all,
          currentLang: AppLanguage.vi,
          onChanged: (value) => calls.add(value.name),
        ),
        'sport' => KineticHistorySportFilter(
          selected: 'all',
          currentLang: AppLanguage.vi,
          onSelected: calls.add,
        ),
        _ => KineticAnalyticsHeader(
          selectedPeriod: TimePeriod.week,
          isOffline: false,
          isVi: true,
          onPeriodChanged: (value) => calls.add(value.name),
        ),
      };
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.lightTheme,
          home: Scaffold(
            body: Center(child: SizedBox(width: 320, child: home)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final selector = find.byWidgetPredicate((w) => w is KineticDragSelection);
      final dynamic widget = tester.widget(selector);
      final items = widget.snapshot.items as List;
      for (final dynamic item in [items.first, items[1]]) {
        for (var edge = 0; edge < 4; edge++) {
          final sem = find.descendant(
            of: selector,
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.label == item.label,
            ),
          );
          final receiver = find.descendant(
            of: sem,
            matching: find.byWidgetPredicate(
              (w) => w is GestureDetector && w.onTap != null,
            ),
          );
          final rect = tester.getRect(receiver);
          expect(rect.width, greaterThanOrEqualTo(44));
          expect(rect.height, greaterThanOrEqualTo(44));
          final point = [
            Offset(rect.left + 1, rect.center.dy),
            Offset(rect.right - 1, rect.center.dy),
            Offset(rect.center.dx, rect.top + 1),
            Offset(rect.center.dx, rect.bottom - 1),
          ][edge];
          final before = calls.length;
          final pointer = await tester.startGesture(point);
          await tester.pump();
          expect(calls.length, before);
          await pointer.up();
          await tester.pumpAndSettle();
          expect(calls.length, before + 1);
          expect(calls.last, item.id.toString().split('.').last);
        }
      }
    });
  }
  testWidgets('dock A to center to History commits only History on release', (
    tester,
  ) async {
    var selected = 0;
    final calls = <int>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
        child: MaterialApp(
          theme: KineticTheme.lightTheme.copyWith(platform: TargetPlatform.iOS),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              bottomNavigationBar: AetronBottomBar(
                currentIndex: selected,
                onChanged: (id) => setState(() {
                  calls.add(id);
                  selected = id;
                }),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await dragReverse(
      tester,
      find.text('Trang chủ'),
      find.byIcon(CupertinoIcons.plus),
      find.text('Lịch sử'),
      () {
        expect(calls, isEmpty);
        expect(selected, 0);
      },
    );
    expect(calls, [2]);
    expect(selected, 2);
  });

  testWidgets('History range drag commits nearest item only on release', (
    tester,
  ) async {
    var selected = HistoryRange.all;
    final calls = <HistoryRange>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.lightTheme,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: KineticHistoryRangeTabs(
              selected: selected,
              currentLang: AppLanguage.vi,
              onChanged: (id) => setState(() {
                calls.add(id);
                selected = id;
              }),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await dragReverse(
      tester,
      find.text('Tất cả'),
      find.text('Tháng'),
      find.text('Tuần'),
      () {
        expect(calls, isEmpty);
        expect(selected, HistoryRange.all);
      },
    );
    expect(calls, [HistoryRange.week]);
  });

  testWidgets('History sport drag commits nearest item only on release', (
    tester,
  ) async {
    var selected = 'all';
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.lightTheme,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: KineticHistorySportFilter(
              selected: selected,
              currentLang: AppLanguage.vi,
              onSelected: (id) => setState(() {
                calls.add(id);
                selected = id;
              }),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await dragReverse(
      tester,
      find.text('Tất cả'),
      find.text('Đạp xe'),
      find.text('Chạy bộ'),
      () {
        expect(calls, isEmpty);
        expect(selected, 'all');
      },
    );
    expect(calls, ['running']);
  });

  testWidgets('Analytics period drag commits nearest item only on release', (
    tester,
  ) async {
    var selected = TimePeriod.week;
    final calls = <TimePeriod>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.lightTheme,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: KineticAnalyticsHeader(
              selectedPeriod: selected,
              isOffline: false,
              isVi: true,
              onPeriodChanged: (id) => setState(() {
                calls.add(id);
                selected = id;
              }),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await dragReverse(
      tester,
      find.text('7 ngày qua'),
      find.text('Năm nay'),
      find.text('30 ngày qua'),
      () {
        expect(calls, isEmpty);
        expect(selected, TimePeriod.week);
      },
    );
    expect(calls, [TimePeriod.month]);
  });

  testWidgets('Activity sport drag changes provider only on release', (
    tester,
  ) async {
    final originalGeo = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _FakeGeo();
    addTearDown(() => GeolocatorPlatform.instance = originalGeo);
    final container = ProviderContainer(
      overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: const ActivityScreen(showMapTiles: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await dragReverse(
      tester,
      find.byKey(const Key('sport-pill-running')),
      find.byKey(const Key('sport-pill-walking')),
      find.byKey(const Key('sport-pill-cycling')),
      () {
        expect(container.read(selectedActivityTypeProvider), 'running');
        expect(find.text('Bắt đầu chạy bộ'), findsOneWidget);
      },
    );
    expect(container.read(selectedActivityTypeProvider), 'cycling');
    expect(find.text('Bắt đầu đạp xe'), findsOneWidget);
  });

  for (final kind in ['range', 'sport', 'period']) {
    testWidgets('$kind same, changed, reversal, cancel and external update', (
      tester,
    ) async {
      var selected = kind == 'period' ? 'week' : 'all';
      final calls = <String>[];
      var ticks = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate' &&
              call.arguments == 'HapticFeedbackType.selectionClick') {
            ticks++;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      late StateSetter update;
      final labels = switch (kind) {
        'range' => ['Tất cả', 'Tuần', 'Tháng'],
        'sport' => ['Tất cả', 'Chạy bộ', 'Đạp xe'],
        _ => ['7 ngày qua', '30 ngày qua', 'Năm nay'],
      };
      final values = switch (kind) {
        'range' => ['all', 'week', 'month'],
        'sport' => ['all', 'running', 'cycling'],
        _ => ['week', 'month', 'year'],
      };
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.lightTheme,
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              void commit(String value) => setState(() {
                calls.add(value);
                selected = value;
              });
              return Scaffold(
                body: switch (kind) {
                  'range' => KineticHistoryRangeTabs(
                    selected: HistoryRange.values.byName(selected),
                    currentLang: AppLanguage.vi,
                    onChanged: (value) => commit(value.name),
                  ),
                  'sport' => KineticHistorySportFilter(
                    selected: selected,
                    currentLang: AppLanguage.vi,
                    onSelected: commit,
                  ),
                  _ => KineticAnalyticsHeader(
                    selectedPeriod: TimePeriod.values.byName(selected),
                    isOffline: false,
                    isVi: true,
                    onPeriodChanged: (value) => commit(value.name),
                  ),
                },
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sameTap = await tester.startGesture(
        tester.getCenter(find.text(labels[0])),
      );
      await tester.pump();
      expect(calls, isEmpty);
      expect(ticks, 0);
      await sameTap.up();
      await tester.pumpAndSettle();
      expect(calls, [values[0]]);
      expect(ticks, 1);
      calls.clear();
      ticks = 0;

      final hold = await tester.startGesture(
        tester.getCenter(find.text(labels[0])),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(calls, isEmpty);
      expect(ticks, 0);
      expect(
        tester
            .widget<AnimatedScale>(
              find.byKey(const ValueKey('kinetic-selection-scale')),
            )
            .scale,
        1.05,
      );
      await hold.up();
      await tester.pumpAndSettle();
      expect(calls, [values[0]]);
      expect(ticks, 1);
      calls.clear();
      ticks = 0;

      final changedHold = await tester.startGesture(
        tester.getCenter(find.text(labels[0])),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await changedHold.moveTo(tester.getCenter(find.text(labels[2])));
      await tester.pump();
      expect(calls, isEmpty);
      expect(ticks, 2);
      await changedHold.up();
      await tester.pumpAndSettle();
      expect(calls, [values[2]]);
      expect(ticks, 2);
      update(() => selected = values[0]);
      await tester.pumpAndSettle();
      calls.clear();
      ticks = 0;

      final aPoint = tester.getCenter(find.text(labels[0]));
      final bPoint = tester.getCenter(find.text(labels[1]));
      final cPoint = tester.getCenter(find.text(labels[2]));
      final tie = await tester.startGesture(aPoint);
      await tie.moveTo(Offset((bPoint.dx + cPoint.dx) / 2, bPoint.dy));
      await tester.pump();
      expect(calls, isEmpty);
      await tie.up();
      await tester.pumpAndSettle();
      expect(calls, [values[1]]);
      update(() => selected = values[0]);
      await tester.pumpAndSettle();
      calls.clear();
      ticks = 0;

      final canceled = await tester.startGesture(
        tester.getCenter(find.text(labels[0])),
      );
      await canceled.moveTo(tester.getCenter(find.text(labels[2])));
      await tester.pump();
      expect(calls, isEmpty);
      expect(ticks, 2);
      await canceled.cancel();
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(selected, values[0]);
      expect(ticks, 2);
      ticks = 0;

      final reverse = await tester.startGesture(
        tester.getCenter(find.text(labels[0])),
      );
      await reverse.moveTo(tester.getCenter(find.text(labels[2])));
      await tester.pump();
      await reverse.moveTo(tester.getCenter(find.text(labels[1])));
      await tester.pump();
      expect(calls, isEmpty);
      expect(ticks, 3);
      await reverse.up();
      await tester.pumpAndSettle();
      expect(calls, [values[1]]);
      expect(selected, values[1]);
      expect(ticks, 3);
      calls.clear();
      ticks = 0;

      final external = await tester.startGesture(
        tester.getCenter(find.text(labels[1])),
      );
      await external.moveTo(tester.getCenter(find.text(labels[0])));
      await tester.pump();
      expect(calls, isEmpty);
      update(() => selected = values[2]);
      await tester.pump();
      await external.up();
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(selected, values[2]);

      final paused = await tester.startGesture(
        tester.getCenter(find.text(labels[2])),
      );
      await paused.moveTo(tester.getCenter(find.text(labels[0])));
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      await paused.up();
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(selected, values[2]);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
    });
  }

  testWidgets('dock changed-only same tap and cancel have no commit haptic', (
    tester,
  ) async {
    var selected = 0, ticks = 0;
    final calls = <int>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate' &&
            call.arguments == 'HapticFeedbackType.selectionClick') {
          ticks++;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
        child: MaterialApp(
          theme: KineticTheme.lightTheme.copyWith(platform: TargetPlatform.iOS),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              bottomNavigationBar: AetronBottomBar(
                currentIndex: selected,
                changedOnly: true,
                onChanged: (id) => setState(() {
                  selected = id;
                  calls.add(id);
                }),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapSelectionItem(tester, find.text('Trang chủ'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(ticks, 0);
    final hold = await tester.startGesture(
      tester.getCenter(find.text('Trang chủ')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(calls, isEmpty);
    expect(ticks, 0);
    expect(
      tester
          .widget<AnimatedScale>(
            find.byKey(const ValueKey('kinetic-selection-scale')),
          )
          .scale,
      1.05,
    );
    await hold.up();
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(ticks, 0);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Trang chủ')),
    );
    await gesture.moveTo(tester.getCenter(find.text('Phân tích')));
    await tester.pump();
    expect(calls, isEmpty);
    expect(selected, 0);
    expect(ticks, 3);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(selected, 0);
    expect(ticks, 3);
    await tapSelectionItem(tester, find.text('Lịch sử'));
    await tester.pumpAndSettle();
    expect(calls, [2]);
    expect(ticks, 4);
    final paused = await tester.startGesture(
      tester.getCenter(find.text('Lịch sử')),
    );
    await paused.moveTo(tester.getCenter(find.text('Hồ sơ')));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    await paused.up();
    await tester.pumpAndSettle();
    expect(selected, 2);
    expect(calls, [2]);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    final center = tester.getCenter(find.byIcon(CupertinoIcons.plus));
    final analytics = tester.getCenter(find.text('Phân tích'));
    final tie = await tester.startGesture(
      tester.getCenter(find.text('Lịch sử')),
    );
    await tie.moveTo(Offset((center.dx + analytics.dx) / 2, center.dy));
    await tester.pump();
    expect(calls, [2]);
    await tie.up();
    await tester.pumpAndSettle();
    expect(selected, 1);
    expect(calls, [2, 1]);
  });

  testWidgets('Activity changed-only same tap, cancel and external update', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(834, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final originalGeo = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _FakeGeo();
    addTearDown(() => GeolocatorPlatform.instance = originalGeo);
    var ticks = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate' &&
            call.arguments == 'HapticFeedbackType.selectionClick') {
          ticks++;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final container = ProviderContainer(
      overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: KineticTheme.lightTheme,
          home: const ActivityScreen(showMapTiles: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final running = find.byKey(const Key('sport-pill-running'));
    final cycling = find.byKey(const Key('sport-pill-cycling'));
    final walking = find.byKey(const Key('sport-pill-walking'));
    await tapSelectionItem(tester, running);
    await tester.pumpAndSettle();
    expect(container.read(selectedActivityTypeProvider), 'running');
    expect(ticks, 0);
    final hold = await tester.startGesture(tester.getCenter(running));
    await tester.pump(const Duration(milliseconds: 600));
    expect(container.read(selectedActivityTypeProvider), 'running');
    expect(ticks, 0);
    expect(
      tester
          .widget<AnimatedScale>(
            find.byKey(const ValueKey('kinetic-selection-scale')),
          )
          .scale,
      1.05,
    );
    await hold.up();
    await tester.pumpAndSettle();
    expect(container.read(selectedActivityTypeProvider), 'running');
    expect(ticks, 0);
    final gesture = await tester.startGesture(tester.getCenter(running));
    await gesture.moveTo(tester.getCenter(walking));
    await tester.pump();
    expect(container.read(selectedActivityTypeProvider), 'running');
    expect(ticks, 2);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(container.read(selectedActivityTypeProvider), 'running');
    expect(ticks, 2);
    final external = await tester.startGesture(tester.getCenter(running));
    await external.moveTo(tester.getCenter(cycling));
    await tester.pump();
    container.read(selectedActivityTypeProvider.notifier).state = 'walking';
    await tester.pump();
    await external.up();
    await tester.pumpAndSettle();
    expect(container.read(selectedActivityTypeProvider), 'walking');
    expect(find.text('Bắt đầu đi bộ'), findsOneWidget);
    final paused = await tester.startGesture(tester.getCenter(walking));
    await paused.moveTo(tester.getCenter(running));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    await paused.up();
    await tester.pumpAndSettle();
    expect(container.read(selectedActivityTypeProvider), 'walking');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    final a = tester.getCenter(running);
    final b = tester.getCenter(cycling);
    debugPrint('ACTIVITY_TIE_GEOMETRY a=$a b=$b midpoint=${(a.dx + b.dx) / 2}');
    final tie = await tester.startGesture(tester.getCenter(walking));
    await tie.moveTo(Offset((a.dx + b.dx) / 2, a.dy));
    await tester.pump();
    expect(container.read(selectedActivityTypeProvider), 'walking');
    await tie.up();
    await tester.pumpAndSettle();
    expect(container.read(selectedActivityTypeProvider), 'running');
  });

  testWidgets('dock keeps navigation labels visible at 2x text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
        child: MaterialApp(
          theme: KineticTheme.lightTheme.copyWith(platform: TargetPlatform.iOS),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            bottomNavigationBar: AetronBottomBar(
              currentIndex: 0,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final label in ['Trang chủ', 'Lịch sử', 'Phân tích', 'Hồ sơ']) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
    }
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    for (final direction in TextDirection.values) {
      testWidgets(
        'Activity header keyboard focus and cancellation dark=$dark $direction',
        (tester) async {
          tester.view.physicalSize = const Size(640, 1600);
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final original = GeolocatorPlatform.instance;
          final fake = _CountingGeo(true);
          GeolocatorPlatform.instance = fake;
          addTearDown(() => GeolocatorPlatform.instance = original);
          final haptics = <String>[];
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, (call) async {
                if (call.method == 'HapticFeedback.vibrate') {
                  haptics.add('${call.arguments}');
                }
                return null;
              });
          addTearDown(
            () => TestDefaultBinaryMessengerBinding
                .instance
                .defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.platform, null),
          );
          final semantics = tester.ensureSemantics();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
              child: MaterialApp(
                theme: (dark ? KineticTheme.darkTheme : KineticTheme.lightTheme)
                    .copyWith(platform: TargetPlatform.iOS),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(2),
                    disableAnimations: true,
                  ),
                  child: Directionality(
                    textDirection: direction,
                    child: child!,
                  ),
                ),
                home: const ActivityScreen(showMapTiles: false),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          final gps = find.byKey(const Key('activity-gps-pill'));
          final recenter = find.byKey(const Key('activity-header-recenter'));
          expect(gps, findsOneWidget);
          expect(recenter, findsOneWidget);
          final node = tester.getSemantics(recenter).getSemanticsData();
          expect(node.label, 'GPS');
          expect(node.hasAction(SemanticsAction.tap), isTrue);
          expect(node.flagsCollection.isButton, isTrue);
          for (final entry in [
            (gps, const Key('activity-gps-pill-focus')),
            (recenter, const Key('activity-header-recenter-focus')),
          ]) {
            final beforeTraversal = fake.checks;
            for (
              var i = 0;
              i < 40 && find.byKey(entry.$2).evaluate().isEmpty;
              i++
            ) {
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
              await tester.pump();
            }
            expect(find.byKey(entry.$2), findsOneWidget);
            expect(fake.checks, beforeTraversal);
            final frame = tester.widget<Container>(find.byKey(entry.$2));
            final border =
                (frame.foregroundDecoration! as BoxDecoration).border!;
            expect(border.top.width, 2);
            expect(border.top.color.a, 1.0);
            final background = tester.element(entry.$1).kinetic.surface1;
            final a = border.top.color.computeLuminance();
            final b = background.computeLuminance();
            final contrast = a > b
                ? (a + 0.05) / (b + 0.05)
                : (b + 0.05) / (a + 0.05);
            debugPrint(
              'HEADER_FOCUS_TOKEN_CONTRAST dark=$dark ratio=$contrast',
            );
            expect(contrast, greaterThanOrEqualTo(3));

            final beforeKey = fake.checks;
            final keyHaptics = haptics.length;
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));
            expect(fake.checks, beforeKey + 1);
            expect(
              haptics.sublist(keyHaptics),
              entry.$1 == recenter
                  ? [
                      'HapticFeedbackType.selectionClick',
                      'HapticFeedbackType.lightImpact',
                    ]
                  : isEmpty,
            );
            final actionNode = tester.getSemantics(entry.$1);
            expect(
              actionNode.getSemanticsData().hasAction(SemanticsAction.tap),
              isTrue,
            );
            final beforeSemantic = fake.checks;
            // ignore: deprecated_member_use
            tester.binding.pipelineOwner.semanticsOwner!.performAction(
              actionNode.id,
              SemanticsAction.tap,
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));
            expect(fake.checks, beforeSemantic + 1);

            final beforeCancel = fake.checks;
            final beforeHaptics = haptics.length;
            final gesture = await tester.startGesture(
              tester.getCenter(entry.$1),
            );
            await tester.pump();
            expect(fake.checks, beforeCancel);
            await gesture.moveBy(const Offset(0, 80));
            await tester.pump();
            await gesture.up();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));
            expect(fake.checks, beforeCancel);
            expect(haptics.length, beforeHaptics);
            final cancelled = await tester.startGesture(
              tester.getCenter(entry.$1),
            );
            await cancelled.cancel();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));
            expect(fake.checks, beforeCancel);
            expect(haptics.length, beforeHaptics);
          }
          expect(tester.takeException(), isNull);
          semantics.dispose();
        },
      );
    }
  }

  for (final kind in ['dock', 'activity', 'range', 'sport', 'period']) {
    testWidgets('$kind honors RTL, 2x text and Reduce Motion', (tester) async {
      tester.view.physicalSize = const Size(640, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final originalGeo = GeolocatorPlatform.instance;
      GeolocatorPlatform.instance = _FakeGeo();
      addTearDown(() => GeolocatorPlatform.instance = originalGeo);
      var callbacks = 0;
      final labels = switch (kind) {
        'dock' => ['Trang chủ', 'Lịch sử', 'Phân tích', 'Hồ sơ'],
        'activity' => ['Chạy bộ', 'Đạp xe', 'Đi bộ'],
        'range' => ['Tất cả', 'Tuần', 'Tháng', 'Năm'],
        'sport' => ['Tất cả', 'Chạy bộ', 'Đạp xe', 'Đi bộ'],
        _ => ['7 ngày qua', '30 ngày qua', 'Năm nay'],
      };
      final widget = switch (kind) {
        'dock' => Scaffold(
          bottomNavigationBar: AetronBottomBar(
            currentIndex: 0,
            changedOnly: true,
            onChanged: (_) => callbacks++,
          ),
        ),
        'activity' => const ActivityScreen(showMapTiles: false),
        'range' => Scaffold(
          body: KineticHistoryRangeTabs(
            selected: HistoryRange.all,
            currentLang: AppLanguage.vi,
            onChanged: (_) => callbacks++,
          ),
        ),
        'sport' => Scaffold(
          body: KineticHistorySportFilter(
            selected: 'all',
            currentLang: AppLanguage.vi,
            onSelected: (_) => callbacks++,
          ),
        ),
        _ => Scaffold(
          body: KineticAnalyticsHeader(
            selectedPeriod: TimePeriod.week,
            isOffline: false,
            isVi: true,
            onPeriodChanged: (_) => callbacks++,
          ),
        ),
      };
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
          child: MaterialApp(
            theme: KineticTheme.lightTheme.copyWith(
              platform: TargetPlatform.iOS,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2),
                disableAnimations: true,
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: widget,
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in labels) {
        final matches = kind == 'activity'
            ? find.descendant(
                of: find.byKey(
                  Key(
                    'sport-pill-${switch (label) {
                      'Chạy bộ' => 'running',
                      'Đạp xe' => 'cycling',
                      _ => 'walking',
                    }}',
                  ),
                ),
                matching: find.text(label),
              )
            : find.text(label);
        expect(matches, findsOneWidget);
        expect(
          tester.renderObject<RenderParagraph>(matches).didExceedMaxLines,
          isFalse,
          reason: '$kind $label',
        );
      }
      final first = kind == 'activity'
          ? find.byKey(const Key('sport-pill-running'))
          : find.text(labels[0]);
      final hold = await tester.startGesture(tester.getCenter(first));
      await tester.pump(const Duration(milliseconds: 600));
      expect(callbacks, 0);
      expect(
        tester
            .widget<AnimatedScale>(
              find.byKey(const ValueKey('kinetic-selection-scale')),
            )
            .scale,
        1,
      );
      await hold.up();
      await tester.pumpAndSettle();
      expect(callbacks, kind == 'dock' || kind == 'activity' ? 0 : 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'real History controls commit provider and filtered list on release',
    (tester) async {
      final workouts = _TestWorkouts();
      final container = ProviderContainer(
        overrides: [
          appLanguageProvider.overrideWith((_) => _Vi()),
          appConnectionProvider.overrideWith((_) => Stream.value(true)),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
          workoutListProvider.overrideWith(() => workouts),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const CalendarScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DailyWorkoutList>(find.byType(DailyWorkoutList))
            .workouts
            .length,
        2,
      );
      Finder range(String label) => find.descendant(
        of: find.byType(KineticHistoryRangeTabs),
        matching: find.text(label),
      );
      await dragReverse(
        tester,
        range('Tất cả'),
        range('Tháng'),
        range('Tuần'),
        () {
          expect(container.read(historyRangeProvider), HistoryRange.all);
          expect(workouts.refreshes, 0);
        },
      );
      expect(container.read(historyRangeProvider), HistoryRange.week);
      expect(workouts.refreshes, 0);
      final scroll = Scrollable.of(tester.element(range('Tuần'))).position;
      final previousOffset = scroll.pixels;
      await dragSelectionItem(tester, range('Tuần'), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(scroll.pixels, greaterThan(previousOffset));
      expect(container.read(historyRangeProvider), HistoryRange.week);
      expect(workouts.refreshes, 0);
      await tester.ensureVisible(find.byType(KineticHistorySportFilter));
      await tester.pumpAndSettle();
      Finder sport(String label) => find.descendant(
        of: find.byType(KineticHistorySportFilter),
        matching: find.text(label),
      );
      await dragReverse(
        tester,
        sport('Tất cả'),
        sport('Đạp xe'),
        sport('Chạy bộ'),
        () {
          expect(container.read(historyActivityFilterProvider), 'all');
          expect(workouts.refreshes, 0);
        },
      );
      expect(container.read(historyActivityFilterProvider), 'running');
      expect(workouts.refreshes, 0);
      final displayed = tester
          .widget<DailyWorkoutList>(find.byType(DailyWorkoutList))
          .workouts;
      expect(displayed.map((e) => e.id), ['run-fixture']);
    },
  );

  testWidgets(
    'real Analytics period changes provider only after release without refresh',
    (tester) async {
      final workouts = _TestWorkouts();
      final container = ProviderContainer(
        overrides: [
          appLanguageProvider.overrideWith((_) => _Vi()),
          appConnectionProvider.overrideWith((_) => Stream.value(true)),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
          workoutListProvider.overrideWith(() => workouts),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const StatsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await dragReverse(
        tester,
        find.text('7 ngày qua'),
        find.text('Năm nay'),
        find.text('30 ngày qua'),
        () {
          expect(container.read(selectedPeriodProvider), TimePeriod.week);
          expect(workouts.refreshes, 0);
        },
      );
      expect(container.read(selectedPeriodProvider), TimePeriod.month);
      expect(workouts.refreshes, 0);
      final scroll = Scrollable.of(
        tester.element(find.text('30 ngày qua')),
      ).position;
      final beforeScroll = scroll.pixels;
      await dragSelectionItem(
        tester,
        find.text('30 ngày qua'),
        const Offset(0, -120),
      );
      await tester.pumpAndSettle();
      expect(scroll.pixels, greaterThan(beforeScroll));
      expect(container.read(selectedPeriodProvider), TimePeriod.month);
      expect(workouts.refreshes, 0);
    },
  );

  for (final width in [320.0, 390.0, 430.0]) {
    for (final direction in TextDirection.values) {
      for (final scale in [1.0, 2.0]) {
        for (final language in [AppLanguage.vi, AppLanguage.en]) {
          for (final gpsEnabled in [false, true]) {
            testWidgets(
              'Activity header $width $direction ${scale}x $language gps=$gpsEnabled',
              (tester) async {
                tester.view.physicalSize = Size(width * 2, 800 * 2);
                tester.view.devicePixelRatio = 2;
                addTearDown(tester.view.resetPhysicalSize);
                addTearDown(tester.view.resetDevicePixelRatio);
                final original = GeolocatorPlatform.instance;
                final fake = _CountingGeo(gpsEnabled);
                GeolocatorPlatform.instance = fake;
                addTearDown(() => GeolocatorPlatform.instance = original);
                await tester.pumpWidget(
                  ProviderScope(
                    overrides: [
                      appLanguageProvider.overrideWith((_) => _Lang(language)),
                    ],
                    child: MaterialApp(
                      theme: KineticTheme.lightTheme.copyWith(
                        platform: TargetPlatform.iOS,
                      ),
                      builder: (context, child) => MediaQuery(
                        data: MediaQuery.of(
                          context,
                        ).copyWith(textScaler: TextScaler.linear(scale)),
                        child: Directionality(
                          textDirection: direction,
                          child: child!,
                        ),
                      ),
                      home: const ActivityScreen(showMapTiles: false),
                    ),
                  ),
                );
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 350));
                final sport = find.byKey(const Key('activity-top-sport-pill'));
                final gps = find.byKey(const Key('activity-gps-pill'));
                final recenter = find.byWidgetPredicate(
                  (w) => w is KineticGlassIconButton && w.label == 'GPS',
                );
                expect(sport, findsOneWidget);
                expect(gps, findsOneWidget);
                expect(recenter, findsOneWidget);
                final header = [
                  sport,
                  gps,
                  recenter,
                ].map(tester.getRect).toList();
                for (final action in [gps, recenter]) {
                  final size = tester.getSize(action);
                  expect(size.width, greaterThanOrEqualTo(44));
                  expect(size.height, greaterThanOrEqualTo(44));
                }
                for (var i = 0; i < header.length; i++) {
                  expect(header[i].width, greaterThan(0));
                  expect(header[i].height, greaterThan(0));
                  for (var j = i + 1; j < header.length; j++) {
                    expect(header[i].overlaps(header[j]), isFalse);
                  }
                }
                for (final mapButton in [
                  find.byKey(const Key('activity-map-layer-btn')),
                  find.byKey(const Key('activity-recenter-btn')),
                ]) {
                  final mapRect = tester.getRect(mapButton);
                  for (final headerRect in header) {
                    expect(headerRect.overlaps(mapRect), isFalse);
                  }
                }
                for (final location in [sport, gps]) {
                  final labels = find.descendant(
                    of: location,
                    matching: find.byType(Text),
                  );
                  expect(labels, findsOneWidget);
                  expect(
                    tester
                        .renderObject<RenderParagraph>(labels)
                        .didExceedMaxLines,
                    isFalse,
                  );
                }
                final before = fake.checks;
                await tester.tap(gps);
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 350));
                expect(fake.checks, greaterThan(before));
                expect(fake.settingsOpens, gpsEnabled ? 0 : 1);
                final afterGps = fake.checks;
                final recenterAction = find
                    .byKey(const Key('activity-header-recenter'))
                    .hitTestable();
                expect(recenterAction, findsOneWidget);
                await tester.tap(recenterAction);
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 350));
                expect(fake.checks, greaterThan(afterGps));
                expect(fake.settingsOpens, gpsEnabled ? 0 : 1);
                for (final action in [gps, recenter]) {
                  final rect = tester.getRect(action);
                  final points = [
                    Offset(rect.left + 0.5, rect.center.dy),
                    Offset(rect.right - 0.5, rect.center.dy),
                    Offset(rect.center.dx, rect.top + 0.5),
                    Offset(rect.center.dx, rect.bottom - 0.5),
                  ];
                  for (final point in points) {
                    final checks = fake.checks;
                    final settings = fake.settingsOpens;
                    await tester.tapAt(point);
                    await tester.pump();
                    await tester.pump(const Duration(milliseconds: 350));
                    expect(fake.checks, checks + 1);
                    expect(
                      fake.settingsOpens,
                      settings + (action == gps && !gpsEnabled ? 1 : 0),
                    );
                  }
                }
                expect(tester.takeException(), isNull);
              },
            );
          }
        }
      }
    }
  }

  testWidgets(
    'Activity map pan and pinch remain independent of sport selection',
    (tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final originalGeo = GeolocatorPlatform.instance;
      GeolocatorPlatform.instance = _FakeGeo();
      addTearDown(() => GeolocatorPlatform.instance = originalGeo);
      final container = ProviderContainer(
        overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const ActivityScreen(showMapTiles: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      final controller = map.mapController!;
      final before = controller.camera.center;
      final pan = await tester.startGesture(const Offset(195, 180));
      await pan.moveBy(const Offset(70, 35));
      await tester.pump();
      await pan.up();
      await tester.pumpAndSettle();
      expect(controller.camera.center, isNot(before));
      expect(container.read(selectedActivityTypeProvider), 'running');
      final zoom = controller.camera.zoom;
      final first = await tester.startGesture(
        const Offset(165, 180),
        pointer: 1,
      );
      final second = await tester.startGesture(
        const Offset(225, 180),
        pointer: 2,
      );
      await first.moveBy(const Offset(-35, 0));
      await second.moveBy(const Offset(35, 0));
      await tester.pump();
      await first.up();
      await second.up();
      await tester.pumpAndSettle();
      expect(controller.camera.zoom, greaterThan(zoom));
      expect(container.read(selectedActivityTypeProvider), 'running');
      expect(find.text('Bắt đầu chạy bộ'), findsOneWidget);
    },
  );

  for (final kind in ['dock', 'activity', 'range', 'sport', 'period']) {
    testWidgets('$kind has one selected semantic item and single activation', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final originalGeo = GeolocatorPlatform.instance;
      GeolocatorPlatform.instance = _FakeGeo();
      addTearDown(() => GeolocatorPlatform.instance = originalGeo);
      final container = ProviderContainer(
        overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
      );
      addTearDown(container.dispose);
      final calls = <String>[];
      final label = switch (kind) {
        'dock' => 'Trang chủ',
        'activity' => 'Chạy bộ',
        'range' || 'sport' => 'Tất cả',
        _ => '7 ngày qua',
      };
      final target = switch (kind) {
        'dock' => 'Lịch sử',
        'activity' => 'Đạp xe',
        'range' => 'Tuần',
        'sport' => 'Chạy bộ',
        _ => '30 ngày qua',
      };
      final widget = switch (kind) {
        'dock' => Scaffold(
          bottomNavigationBar: AetronBottomBar(
            currentIndex: 0,
            changedOnly: true,
            onChanged: (v) => calls.add('$v'),
          ),
        ),
        'activity' => const ActivityScreen(showMapTiles: false),
        'range' => Scaffold(
          body: KineticHistoryRangeTabs(
            selected: HistoryRange.all,
            currentLang: AppLanguage.vi,
            onChanged: (v) => calls.add(v.name),
          ),
        ),
        'sport' => Scaffold(
          body: KineticHistorySportFilter(
            selected: 'all',
            currentLang: AppLanguage.vi,
            onSelected: calls.add,
          ),
        ),
        _ => Scaffold(
          body: KineticAnalyticsHeader(
            selectedPeriod: TimePeriod.week,
            isOffline: false,
            isVi: true,
            onPeriodChanged: (v) => calls.add(v.name),
          ),
        ),
      };
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.lightTheme.copyWith(
              platform: TargetPlatform.iOS,
            ),
            home: widget,
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Scope to the actual caller's single selector because Activity also has
      // a separate sport status label in its header.
      final selector = find.byWidgetPredicate((w) => w is KineticDragSelection);
      expect(selector, findsOneWidget);
      final chosen = find.descendant(
        of: selector,
        matching: find.bySemanticsLabel(label),
      );
      final next = find.descendant(
        of: selector,
        matching: find.bySemanticsLabel(target),
      );
      expect(chosen, findsOneWidget);
      expect(next, findsOneWidget);
      expect(
        tester
            .getSemantics(chosen)
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      expect(
        tester.getSemantics(next).getSemanticsData().flagsCollection.isSelected,
        Tristate.isFalse,
      );
      // The view pipeline owns the tested semantics nodes.
      // ignore: deprecated_member_use
      tester.binding.pipelineOwner.semanticsOwner!.performAction(
        tester.getSemantics(next).id,
        SemanticsAction.tap,
      );
      await tester.pumpAndSettle();
      if (kind == 'activity') {
        expect(container.read(selectedActivityTypeProvider), 'cycling');
      } else {
        expect(calls.length, 1);
      }
      handle.dispose();
    });
  }

  for (final kind in ['dock', 'activity', 'range', 'sport', 'period']) {
    testWidgets(
      '$kind caller keyboard activation is single and has no early effects',
      (tester) async {
        final handle = tester.ensureSemantics();
        final originalGeo = GeolocatorPlatform.instance;
        GeolocatorPlatform.instance = _FakeGeo();
        addTearDown(() => GeolocatorPlatform.instance = originalGeo);
        final container = ProviderContainer(
          overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
        );
        addTearDown(container.dispose);
        final calls = <String>[];
        final label = switch (kind) {
          'dock' => 'Trang chủ',
          'activity' => 'Chạy bộ',
          'range' || 'sport' => 'Tất cả',
          _ => '7 ngày qua',
        };
        final target = switch (kind) {
          'dock' => 'Lịch sử',
          'activity' => 'Đạp xe',
          'range' => 'Tuần',
          'sport' => 'Chạy bộ',
          _ => '30 ngày qua',
        };
        final widget = switch (kind) {
          'dock' => Scaffold(
            bottomNavigationBar: AetronBottomBar(
              currentIndex: 0,
              changedOnly: true,
              onChanged: (v) => calls.add('$v'),
            ),
          ),
          'activity' => const ActivityScreen(showMapTiles: false),
          'range' => Scaffold(
            body: KineticHistoryRangeTabs(
              selected: HistoryRange.all,
              currentLang: AppLanguage.vi,
              onChanged: (v) => calls.add(v.name),
            ),
          ),
          'sport' => Scaffold(
            body: KineticHistorySportFilter(
              selected: 'all',
              currentLang: AppLanguage.vi,
              onSelected: calls.add,
            ),
          ),
          _ => Scaffold(
            body: KineticAnalyticsHeader(
              selectedPeriod: TimePeriod.week,
              isOffline: false,
              isVi: true,
              onPeriodChanged: (v) => calls.add(v.name),
            ),
          ),
        };
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: KineticTheme.lightTheme.copyWith(
                platform: TargetPlatform.iOS,
              ),
              home: widget,
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Scope to the actual caller's single selector because Activity also has
        // a separate sport status label in its header.
        final selector = find.byWidgetPredicate(
          (w) => w is KineticDragSelection,
        );
        expect(selector, findsOneWidget);
        final chosen = find.descendant(
          of: selector,
          matching: find.bySemanticsLabel(label),
        );
        final next = find.descendant(
          of: selector,
          matching: find.bySemanticsLabel(target),
        );
        expect(chosen, findsOneWidget);
        expect(next, findsOneWidget);
        final focusProbe = find
            .descendant(of: next, matching: find.byType(ExcludeSemantics))
            .first;
        bool focusedTarget() =>
            Focus.of(tester.element(focusProbe)).hasPrimaryFocus;
        for (var i = 0; i < 40 && !focusedTarget(); i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(calls, isEmpty);
          if (kind == 'activity') {
            expect(container.read(selectedActivityTypeProvider), 'running');
          }
        }
        expect(focusedTarget(), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        if (kind == 'activity') {
          expect(container.read(selectedActivityTypeProvider), 'cycling');
        } else {
          expect(calls.length, 1);
        }
        handle.dispose();
      },
    );
  }

  for (final kind in ['dock', 'activity']) {
    testWidgets(
      '$kind held rapid reverse commits once without duplicate haptic',
      (tester) async {
        final originalGeo = GeolocatorPlatform.instance;
        GeolocatorPlatform.instance = _FakeGeo();
        addTearDown(() => GeolocatorPlatform.instance = originalGeo);
        var ticks = 0;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'HapticFeedback.vibrate' &&
                call.arguments == 'HapticFeedbackType.selectionClick') {
              ticks++;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        final container = ProviderContainer(
          overrides: [appLanguageProvider.overrideWith((_) => _Vi())],
        );
        addTearDown(container.dispose);
        final calls = <int>[];
        var selected = 0;
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: KineticTheme.lightTheme.copyWith(
                platform: TargetPlatform.iOS,
              ),
              home: kind == 'activity'
                  ? const ActivityScreen(showMapTiles: false)
                  : StatefulBuilder(
                      builder: (context, setState) => Scaffold(
                        bottomNavigationBar: AetronBottomBar(
                          currentIndex: selected,
                          changedOnly: true,
                          onChanged: (id) => setState(() {
                            calls.add(id);
                            selected = id;
                          }),
                        ),
                      ),
                    ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final a = kind == 'dock'
            ? find.text('Trang chủ')
            : find.byKey(const Key('sport-pill-running'));
        final c = kind == 'dock'
            ? find.byIcon(CupertinoIcons.plus)
            : find.byKey(const Key('sport-pill-walking'));
        final b = kind == 'dock'
            ? find.text('Lịch sử')
            : find.byKey(const Key('sport-pill-cycling'));
        final hold = await tester.startGesture(tester.getCenter(a));
        await tester.pump(const Duration(milliseconds: 600));
        expect(ticks, 0);
        await hold.moveTo(tester.getCenter(c));
        await tester.pump();
        expect(ticks, 2);
        await hold.moveTo(tester.getCenter(b));
        await tester.pump();
        expect(ticks, 3);
        expect(calls, isEmpty);
        expect(container.read(selectedActivityTypeProvider), 'running');
        await hold.up();
        await tester.pumpAndSettle();
        expect(ticks, 3);
        if (kind == 'dock') {
          expect(calls, [2]);
        } else {
          expect(container.read(selectedActivityTypeProvider), 'cycling');
        }
      },
    );
  }
}
