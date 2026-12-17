import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_calorie_calculator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_live_metric_tile.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_mini_metric_column.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_metrics_hud.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final origin = DateTime.utc(2026);
  final profile = UserProfile(
    id: 'synthetic-profile',
    userId: 'synthetic-user',
    weightKg: 70,
    heightCm: 170,
    gender: 'male',
    createdAt: origin,
    updatedAt: origin,
  );

  WorkoutSessionState supported(String activity, int seconds) {
    final accounting = WorkoutMotionAccounting();
    final speed = activity == 'Walking'
        ? 1.4
        : activity == 'Running'
        ? 3.0
        : 5.0;
    accounting.changeLane('gps', origin, elapsedActiveUs: 0);
    for (var second = 0; second <= seconds; second++) {
      final at = origin.add(Duration(seconds: second));
      if (second > 0) {
        accounting.addGpsMovementTick(at, elapsedActiveUs: second * 1000000);
      }
      accounting.recordGpsAnchor(
        at,
        at,
        elapsedActiveUs: second * 1000000,
        distanceMeters: second == 0 ? 0 : speed,
        canSupportMotion: true,
      );
    }
    final result = const StandardRecordCalorieCalculator().calculateDisclosure(
      profile: profile,
      activityType: activity,
      distanceMeters: seconds * speed,
      durationSec: seconds,
      movingDurationSec: seconds,
      previousCalories: 0,
      coverage: accounting.buildSnapshot(
        elapsedActiveUs: seconds * 1000000,
        manualPausedUs: 0,
      ),
      requiresGpsTracking: true,
      hasDistanceLedger: true,
      gpsDistanceMeters: seconds * speed,
    );
    return WorkoutSessionState(
      status: RecordingState.active,
      activityType: activity,
      trackingMode: 'outdoor',
      caloriesBurned: result.value,
      liveCaloriesAvailable: result.available,
      liveCaloriesLessThanOne: result.lessThanOne,
    );
  }

  for (final activity in ['Walking', 'Running', 'Cycling']) {
    for (final mini in [false, true]) {
      testWidgets(
        '$activity disclosure survives ${mini ? 'mini' : 'HUD'} updates',
        (tester) async {
          Future<void> render(
            WorkoutSessionState state,
            String expected,
          ) async {
            final calories = state.liveCaloriesAvailable == false
                ? null
                : state.caloriesBurned;
            final child = mini
                ? KineticMiniMetricsCard(
                    distanceMeters: 0,
                    durationSeconds: 0,
                    speedKmh: 0,
                    avgSpeedKmh: 0,
                    calories: calories,
                    caloriesLessThanOne: state.liveCaloriesLessThanOne,
                    activityType: activity,
                    useMetricUnits: true,
                    isVi: false,
                    statusText: activity,
                    gpsLabel: 'GPS',
                    gpsColor: Colors.green,
                    onExpand: () {},
                  )
                : KineticLiveMetricsHud(
                    distanceMeters: 0,
                    durationSeconds: 0,
                    movingTimeSeconds: 0,
                    speedKmh: 0,
                    avgSpeedKmh: 0,
                    calories: calories,
                    caloriesLessThanOne: state.liveCaloriesLessThanOne,
                    stepCount: 0,
                    activityType: activity,
                    useMetricUnits: true,
                    isVi: false,
                  );
            await tester.pumpWidget(
              MaterialApp(
                theme: KineticTheme.darkTheme,
                home: Scaffold(body: SingleChildScrollView(child: child)),
              ),
            );
            final tile = find.byWidgetPredicate(
              (widget) =>
                  widget is KineticLiveMetricTile &&
                      widget.label == 'Calories' ||
                  widget is KineticMiniMetricColumn &&
                      widget.label == 'Calories',
            );
            expect(
              find.descendant(of: tile, matching: find.text(expected)),
              findsOneWidget,
            );
            if (expected != '<1') {
              expect(
                find.descendant(of: tile, matching: find.text('<1')),
                findsNothing,
              );
            }
          }

          final subOne = supported(activity, 2);
          expect(subOne.liveCaloriesAvailable, isTrue);
          expect(subOne.liveCaloriesLessThanOne, isTrue);
          await render(subOne, '<1');
          await render(subOne.copyWith(caloriesBurned: 1), '<1');
          await render(subOne.copyWith(liveCaloriesAvailable: false), '—');
          await render(
            subOne.copyWith(caloriesBurned: 0, liveCaloriesLessThanOne: false),
            '0',
          );
          final positive = supported(activity, 60);
          expect(positive.caloriesBurned, greaterThan(1));
          expect(positive.liveCaloriesLessThanOne, isFalse);
          await render(positive, '${positive.caloriesBurned}');
        },
      );
    }
  }
}
