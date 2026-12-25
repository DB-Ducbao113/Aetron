import 'dart:io';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_performance_story_bento.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_your_week_bento.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('BeVietnamPro');
    for (final weight in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ]) {
      final bytes = await File('fonts/BeVietnamPro-$weight.ttf').readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });

  final workout = WorkoutSession(
    id: 'qa014-cycling',
    userId: 'qa014-isolated',
    activityType: 'cycling',
    startedAt: DateTime(2026, 11, 1, 9, 36),
    endedAt: DateTime(2026, 11, 1, 10, 6),
    createdAt: DateTime(2026, 12, 6),
    durationSec: 1800,
    movingTimeSec: 1800,
    distanceKm: 3,
    steps: 0,
    avgSpeedKmh: 6,
    caloriesKcal: 180,
    mode: 'outdoor',
    // These historical UI fixtures have an explicit grandfathered server decision.
    routeMatchMetricsJson:
        '{"achievement_eligibility":{"version":1,"status":"legacy","authority":"server"}}',
  );

  Future<void> showComponent(
    WidgetTester tester,
    Widget child, {
    required double width,
    required double scale,
  }) async {
    tester.view.physicalSize = Size(width, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final isVi in [false, true]) {
    for (final (width, scale) in [(402.0, 2.35), (360.0, 2.35), (402.0, 1.0)]) {
      testWidgets('weekly goal fits $width at $scale ($isVi)', (tester) async {
        var adjustments = 0;
        await showComponent(
          tester,
          KineticYourWeekBento(
            weeklyDistanceKm: 60,
            workoutCount: 40,
            targetDistanceKm: 50,
            dateRangeText: 'QA014',
            activeWeekdays: const {1, 7},
            onSetGoalTap: () => adjustments++,
            isVi: isVi,
          ),
          width: width,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(
          find.text(isVi ? 'Mục tiêu tuần' : 'Weekly goal'),
          findsOneWidget,
        );
        final adjust = find.text(isVi ? 'Điều chỉnh' : 'Adjust');
        await tester.ensureVisible(adjust);
        await tester.tap(adjust);
        expect(adjustments, 1);
      });

      testWidgets('details telemetry fits $width at $scale ($isVi)', (
        tester,
      ) async {
        await showComponent(
          tester,
          KineticDetailsTelemetryListCard(
            workout: workout,
            useMetricUnits: true,
            currentLang: isVi ? AppLanguage.vi : AppLanguage.en,
          ),
          width: width,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('6.0'), findsOneWidget);
        expect(find.text('km/h'), findsOneWidget);
        expect(find.text(isVi ? 'Tốc độ TB' : 'Avg Speed'), findsOneWidget);
      });

      testWidgets('chart labels fit $width at $scale ($isVi)', (tester) async {
        await showComponent(
          tester,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: KineticPerformanceStoryBento(
              workouts: [workout.copyWith(distanceKm: 180)],
              period: TimePeriod.year,
              currentDistanceKm: 180,
              previousDistanceKm: 160,
              useMetricUnits: true,
              isVi: isVi,
            ),
          ),
          width: width,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        final label = find.text('180.0 km');
        final paragraph = tester.renderObject<RenderParagraph>(label);
        final text = tester.widget<Text>(label);
        final painter = TextPainter(
          text: TextSpan(text: text.data, style: text.style),
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.linear(scale),
          maxLines: 1,
        )..layout();
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.size.height, greaterThanOrEqualTo(painter.height));
        expect(paragraph.textScaler.scale(12), closeTo(12 * scale, 0.01));
        await tester.ensureVisible(label);
        final viewport = tester.getRect(
          find
              .ancestor(of: label, matching: find.byType(SingleChildScrollView))
              .first,
        );
        final badge = tester.getRect(label);
        expect(badge.left, greaterThanOrEqualTo(viewport.left));
        expect(badge.right, lessThanOrEqualTo(viewport.right));
        final monday = tester.renderObject<RenderParagraph>(
          find.text(isVi ? 'T2' : 'Mon'),
        );
        expect(
          monday
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: isVi ? 2 : 3),
              )
              .map((box) => box.top)
              .toSet()
              .length,
          1,
          reason: 'Weekday names must not wrap mid-word',
        );
      });
    }
  }
}
