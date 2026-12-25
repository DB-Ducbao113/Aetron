import 'dart:ui' show Tristate;

import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_performance_story_bento.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutSession savedWorkout(String id, DateTime date, double kilometers) {
  return WorkoutSession(
    id: id,
    userId: 'qa-stats05',
    activityType: 'walking',
    mode: 'outdoor',
    // These historical UI fixtures have an explicit grandfathered server decision.
    routeMatchMetricsJson:
        '{"achievement_eligibility":{"version":1,"status":"legacy","authority":"server"}}',
    startedAt: date,
    endedAt: date.add(const Duration(minutes: 12)),
    createdAt: date,
    durationSec: 720,
    movingTimeSec: 600,
    distanceKm: kilometers,
    avgSpeedKmh: 2,
    steps: 0,
    caloriesKcal: 0,
  );
}

Widget bentoApp({
  required List<WorkoutSession> workouts,
  TimePeriod period = TimePeriod.week,
  bool isVi = false,
  bool useMetricUnits = true,
  bool reduceMotion = false,
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) {
  return MaterialApp(
    theme: brightness == Brightness.dark
        ? KineticTheme.darkTheme
        : KineticTheme.lightTheme,
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduceMotion,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: SingleChildScrollView(
          child: KineticPerformanceStoryBento(
            workouts: workouts,
            period: period,
            currentDistanceKm: workouts.fold<double>(
              0,
              (sum, session) => sum + session.distanceKm,
            ),
            previousDistanceKm: 0,
            useMetricUnits: useMetricUnits,
            isVi: isVi,
          ),
        ),
      ),
    ),
  );
}

void main() {
  final monday = DateTime(2026, 12, 7, 8, 45);
  final sunday = DateTime(2026, 12, 13, 18, 30);
  final precise = 0.183248787453134;

  testWidgets('Monday and Sunday taps show exact saved distances', (
    tester,
  ) async {
    await tester.pumpWidget(
      bentoApp(
        workouts: [
          savedWorkout('monday', monday, precise),
          savedWorkout('sunday', sunday, 2.25),
        ],
      ),
    );
    expect(find.byKey(const Key('stats05-selected-day-detail')), findsNothing);

    await tester.ensureVisible(find.text('Mon'));
    await tester.tap(find.text('Mon'));
    await tester.pump();
    expect(find.text('Mon · $precise km'), findsOneWidget);
    expect(
      find.byKey(const Key('stats05-selected-day-detail')),
      findsOneWidget,
    );

    await tester.tap(find.text('Sun'));
    await tester.pump();
    expect(find.text('Sun · 2.25 km'), findsOneWidget);
    expect(find.text('Mon · $precise km'), findsNothing);
  });

  testWidgets('missing days and empty periods respond with honest zero', (
    tester,
  ) async {
    await tester.pumpWidget(
      bentoApp(workouts: [savedWorkout('monday-zero', monday, 0)]),
    );
    await tester.tap(find.text('Tue'));
    await tester.pump();
    expect(find.text('Tue · 0 km'), findsOneWidget);

    await tester.pumpWidget(bentoApp(workouts: const []));
    await tester.pump();
    await tester.tap(find.text('Sun'));
    await tester.pump();
    expect(find.text('Sun · 0 km'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('month and year aggregate saved workouts for repeated weekdays', (
    tester,
  ) async {
    final firstMonday = DateTime(2026, 11, 30, 9);
    await tester.pumpWidget(
      bentoApp(
        period: TimePeriod.month,
        workouts: [
          savedWorkout('first-monday', firstMonday, 1.125),
          savedWorkout('second-monday', monday, 0.25),
        ],
      ),
    );
    await tester.tap(find.text('Mon'));
    await tester.pump();
    expect(find.text('Mon · 1.375 km'), findsOneWidget);

    await tester.pumpWidget(
      bentoApp(
        period: TimePeriod.year,
        workouts: [savedWorkout('year-monday', monday, 7.125)],
      ),
    );
    await tester.pump();
    expect(find.text('Mon · 1.375 km'), findsNothing);
    await tester.tap(find.text('Mon'));
    await tester.pump();
    expect(find.text('Mon · 7.125 km'), findsOneWidget);
  });

  testWidgets(
    'Vietnamese and imperial labels follow selected period and units',
    (tester) async {
      await tester.pumpWidget(
        bentoApp(
          isVi: true,
          useMetricUnits: false,
          workouts: [savedWorkout('sunday', sunday, 2.25)],
        ),
      );
      await tester.tap(find.text('CN'));
      await tester.pump();
      final converted = WorkoutFormatters.kmToMi(2.25).toString();
      expect(find.text('CN · $converted mi'), findsOneWidget);
    },
  );

  testWidgets('imperial peak tag converts the saved km value to miles', (
    tester,
  ) async {
    await tester.pumpWidget(
      bentoApp(
        workouts: [savedWorkout('monday-mile', monday, 1.609344)],
        useMetricUnits: false,
      ),
    );
    expect(find.text('1.0 mi'), findsOneWidget);
    expect(find.text('1.6 mi'), findsNothing);
  });

  testWidgets('multiple sessions on one local date keep their full sum', (
    tester,
  ) async {
    await tester.pumpWidget(
      bentoApp(
        workouts: [
          savedWorkout('first', monday, 0.125),
          savedWorkout('second', monday.add(const Duration(hours: 1)), 0.1875),
        ],
      ),
    );
    await tester.tap(find.text('Mon'));
    await tester.pump();
    expect(find.text('Mon · 0.3125 km'), findsOneWidget);
  });

  testWidgets(
    'selected value converts with units and clears on period change',
    (tester) async {
      final sessions = [savedWorkout('monday-distance', monday, 1.609344)];
      await tester.pumpWidget(bentoApp(workouts: sessions));
      await tester.tap(find.text('Mon'));
      await tester.pump();
      expect(find.text('Mon · 1.609344 km'), findsOneWidget);

      await tester.pumpWidget(
        bentoApp(workouts: sessions, useMetricUnits: false),
      );
      await tester.pump();
      expect(find.text('Mon · 1.0 mi'), findsOneWidget);

      await tester.pumpWidget(
        bentoApp(
          workouts: sessions,
          period: TimePeriod.month,
          useMetricUnits: false,
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const Key('stats05-selected-day-detail')),
        findsNothing,
      );
      await tester.tap(find.text('Mon'));
      await tester.pump();
      expect(find.text('Mon · 1.0 mi'), findsOneWidget);
    },
  );

  testWidgets('small dark viewport can scroll to and select Sunday', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      bentoApp(
        brightness: Brightness.dark,
        textScale: 1.6,
        workouts: [savedWorkout('sunday', sunday, 0.0625)],
      ),
    );

    await tester.ensureVisible(find.text('Sun'));
    await tester.pump();
    await tester.tap(find.text('Sun'));
    await tester.pump();
    expect(find.text('Sun · 0.0625 km'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all weekday hit targets exceed 48dp at a narrow width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2.625;
    tester.view.physicalSize = const Size(840, 1890); // 320dp viewport
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      bentoApp(workouts: [savedWorkout('sunday-target', sunday, 0.0625)]),
    );

    final horizontalViewport = find.byWidgetPredicate(
      (widget) =>
          widget is SingleChildScrollView &&
          widget.scrollDirection == Axis.horizontal,
    );
    expect(horizontalViewport, findsOneWidget);

    for (var day = 0; day < 7; day++) {
      final finder = find.byKey(Key('stats05-weekday-$day'));
      expect(finder, findsOneWidget);
      await tester.ensureVisible(finder);
      await tester.pump();
      // The semantics surface, not the slender painted bar, is clickable.
      expect(tester.getSize(finder).width, greaterThanOrEqualTo(50));
      expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
      final visibleTarget = tester
          .getRect(finder)
          .intersect(tester.getRect(horizontalViewport));
      // Unlike getSize alone, viewport intersection rejects clipped edges.
      // Native accessibility bounds still require a separate device retest.
      expect(visibleTarget.width, greaterThanOrEqualTo(48));
      expect(visibleTarget.height, greaterThanOrEqualTo(48));
    }

    final sundayTarget = find.byKey(const Key('stats05-weekday-6'));
    await tester.tap(sundayTarget);
    await tester.pump();
    expect(find.text('Sun · 0.0625 km'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'weekday bars expose tappable selected semantics and reduce motion',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        bentoApp(
          workouts: [savedWorkout('monday', monday, precise)],
          reduceMotion: true,
          textScale: 1.8,
        ),
      );

      final mondayFinder = find.byKey(const Key('stats05-weekday-0'));
      expect(mondayFinder, findsOneWidget);
      var node = tester.getSemantics(mondayFinder);
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(node.flagsCollection.isSelected, Tristate.isFalse);

      // The test view owns this semantics tree; rootPipelineOwner is separate.
      // ignore: deprecated_member_use
      tester.binding.pipelineOwner.semanticsOwner!.performAction(
        node.id,
        SemanticsAction.tap,
      );
      await tester.pump();
      expect(find.text('Mon · $precise km'), findsOneWidget);
      node = tester.getSemantics(mondayFinder);
      expect(node.flagsCollection.isSelected, Tristate.isTrue);
      expect(node.label, contains(precise.toString()));

      final animations = tester.widgetList<AnimatedFractionallySizedBox>(
        find.byType(AnimatedFractionallySizedBox),
      );
      expect(animations, hasLength(7));
      for (final animation in animations) {
        expect(animation.duration, Duration.zero);
      }
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
}
