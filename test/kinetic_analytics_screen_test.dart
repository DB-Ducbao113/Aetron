import 'selection_test_actions.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_activity_mix_bento.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_analytics_header.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_key_telemetry_bento.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_performance_story_bento.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_recovery_guidance_card.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget buildTestable(Widget child) {
    return ProviderScope(
      child: MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  final mockWorkouts = [
    WorkoutSession(
      id: 'ws-1',
      userId: 'user-1',
      activityType: 'cycling',
      startedAt: DateTime.now().subtract(const Duration(days: 1)),
      endedAt: DateTime.now().subtract(const Duration(days: 1)),
      durationSec: 3600,
      distanceKm: 25.5,
      steps: 0,
      avgSpeedKmh: 25.5,
      caloriesKcal: 520,
      mode: 'outdoor',
      routeMatchMetricsJson:
          '{"achievement_eligibility":{"version":1,"authority":"server","status":"legacy"}}',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    WorkoutSession(
      id: 'ws-2',
      userId: 'user-1',
      activityType: 'running',
      startedAt: DateTime.now().subtract(const Duration(days: 2)),
      endedAt: DateTime.now().subtract(const Duration(days: 2)),
      durationSec: 1800,
      distanceKm: 5.2,
      steps: 4200,
      avgSpeedKmh: 10.4,
      caloriesKcal: 310,
      mode: 'outdoor',
      routeMatchMetricsJson:
          '{"achievement_eligibility":{"version":1,"authority":"server","status":"legacy"}}',
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
    WorkoutSession(
      id: 'ws-3',
      userId: 'user-1',
      activityType: 'walking',
      startedAt: DateTime.now().subtract(const Duration(days: 3)),
      endedAt: DateTime.now().subtract(const Duration(days: 3)),
      durationSec: 2400,
      distanceKm: 3.1,
      steps: 3800,
      avgSpeedKmh: 4.6,
      caloriesKcal: 140,
      mode: 'indoor',
      routeMatchMetricsJson:
          '{"achievement_eligibility":{"version":1,"authority":"server","status":"legacy"}}',
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
  ];

  group('Kinetic Analytics Header Tests', () {
    testWidgets('renders title and handles period switching', (tester) async {
      TimePeriod? selected;

      await tester.pumpWidget(
        buildTestable(
          KineticAnalyticsHeader(
            selectedPeriod: TimePeriod.week,
            onPeriodChanged: (p) => selected = p,
            isOffline: false,
            isVi: true,
          ),
        ),
      );

      expect(find.text('Phân tích'), findsOneWidget);
      expect(find.text('NHỊP ĐIỆU VẬN ĐỘNG'), findsNothing);
      expect(find.text('Hiệu suất'), findsOneWidget);
      expect(find.text('7 ngày qua'), findsOneWidget);
      expect(find.text('30 ngày qua'), findsOneWidget);
      expect(find.text('Năm nay'), findsOneWidget);

      await tapSelectionItem(tester, find.text('30 ngày qua'));
      await tester.pump();

      expect(selected, equals(TimePeriod.month));
    });
  });

  group('Kinetic Performance Story Bento Tests', () {
    for (final isVi in [false, true]) {
      testWidgets('chart uses local workout dates, not upload dates ($isVi)', (
        tester,
      ) async {
        final uploadedAt = DateTime(2026, 12, 6, 18).toUtc();
        await tester.pumpWidget(
          buildTestable(
            KineticPerformanceStoryBento(
              workouts: [
                mockWorkouts.first.copyWith(
                  startedAt: DateTime(2026, 11, 30, 0, 30).toUtc(),
                  createdAt: uploadedAt,
                  distanceKm: 40,
                ),
                mockWorkouts.last.copyWith(
                  startedAt: DateTime(2026, 12, 6, 10).toUtc(),
                  createdAt: uploadedAt,
                  distanceKm: 20,
                ),
              ],
              period: TimePeriod.week,
              currentDistanceKm: 60,
              previousDistanceKm: 0,
              useMetricUnits: true,
              isVi: isVi,
            ),
          ),
        );

        expect(find.text('40.0 km'), findsOneWidget);
        expect(
          find.text(
            isVi
                ? 'Ngày bùng nổ: T2 (67% khối lượng)'
                : 'Peak Day: Mon (67% volume)',
          ),
          findsOneWidget,
        );
        expect(find.text('60.0'), findsOneWidget);
        expect(find.text('60.0 km'), findsNothing);
      });

      for (final period in TimePeriod.values) {
        testWidgets('chart footer describes ${period.name} total ($isVi)', (
          tester,
        ) async {
          await tester.pumpWidget(
            buildTestable(
              KineticPerformanceStoryBento(
                workouts: [mockWorkouts.first],
                period: period,
                currentDistanceKm: 25.5,
                previousDistanceKm: 0,
                useMetricUnits: true,
                isVi: isVi,
              ),
            ),
          );

          final expected = switch (period) {
            TimePeriod.week => isVi ? 'Tổng 7 ngày' : '7-Day Total',
            TimePeriod.month => isVi ? 'Tổng 30 ngày' : '30-Day Total',
            TimePeriod.year => isVi ? 'Tổng năm' : 'Year Total',
          };
          expect(find.text(expected), findsOneWidget);
          if (period != TimePeriod.week) {
            expect(
              find.text(isVi ? 'Tổng 7 ngày' : '7-Day Total'),
              findsNothing,
            );
          }
        });
      }
    }

    for (final isVi in [false, true]) {
      final emptyMessage = isVi
          ? 'Chưa ghi nhận hoạt động trong giai đoạn này. Hãy chọn một môn tập và bắt đầu ngay hôm nay!'
          : 'No workouts tracked yet in this timeframe. Pick a sport and lace up!';
      testWidgets(
        'four saved zero-distance sessions never imply measured training volume ($isVi)',
        (tester) async {
          final zeroOnly = [
            for (var i = 0; i < 4; i++)
              mockWorkouts.first.copyWith(
                id: 'zero-only-$i',
                startedAt: DateTime.now().subtract(const Duration(hours: 1)),
                distanceKm: 0,
              ),
          ];
          await tester.pumpWidget(
            buildTestable(
              KineticPerformanceStoryBento(
                workouts: zeroOnly,
                period: TimePeriod.week,
                currentDistanceKm: 0,
                previousDistanceKm: 5,
                useMetricUnits: true,
                isVi: isVi,
              ),
            ),
          );
          expect(find.text(emptyMessage), findsNothing);
          expect(
            find.textContaining(
              isVi
                  ? 'Giai đoạn này đã ghi nhận 4 buổi tập.'
                  : 'Sessions recorded in this timeframe: 4.',
            ),
            findsOneWidget,
          );
          expect(
            find.textContaining(
              isVi
                  ? 'Khối lượng tập luyện được phân bổ'
                  : 'Training volume evenly distributed',
            ),
            findsNothing,
            reason:
                'Zero or unavailable GPS distance cannot support a claim of distributed volume',
          );
          expect(
            find.textContaining('-100%'),
            findsNothing,
            reason: 'Unknown current distance cannot support a 100% decline',
          );
          expect(
            find.text('0.0'),
            findsNothing,
            reason:
                'Missing-distance sessions must not show a numeric zero in the hero',
          );
          expect(find.text('—'), findsOneWidget);
        },
      );
      testWidgets(
        'four uneven positive sessions never imply equal training volume ($isVi)',
        (tester) async {
          final skewed = [
            for (var i = 0; i < 4; i++)
              mockWorkouts.first.copyWith(
                id: 'skewed-$i',
                startedAt: DateTime.now().subtract(const Duration(hours: 1)),
                distanceKm: i == 0 ? 4.0 : 0.1,
              ),
          ];
          await tester.pumpWidget(
            buildTestable(
              KineticPerformanceStoryBento(
                workouts: skewed,
                period: TimePeriod.week,
                currentDistanceKm: 4.3,
                previousDistanceKm: 0,
                useMetricUnits: true,
                isVi: isVi,
              ),
            ),
          );
          expect(
            find.textContaining(
              isVi
                  ? 'Khối lượng tập luyện được phân bổ đều đặn'
                  : 'Training volume evenly distributed',
            ),
            findsNothing,
            reason: 'One 4km session and three 0.1km sessions are unequal',
          );
        },
      );
      for (final distance in [0.0, 0.06, 0.099]) {
        testWidgets(
          'saved short activity $distance keeps its narrative ($isVi)',
          (tester) async {
            await tester.pumpWidget(
              buildTestable(
                KineticPerformanceStoryBento(
                  workouts: [mockWorkouts.first.copyWith(distanceKm: distance)],
                  period: TimePeriod.week,
                  currentDistanceKm: distance,
                  previousDistanceKm: 0,
                  useMetricUnits: true,
                  isVi: isVi,
                ),
              ),
            );
            expect(find.text(emptyMessage), findsNothing);
            expect(
              find.textContaining(
                distance == 0
                    ? (isVi
                          ? 'Giai đoạn này đã ghi nhận 1 buổi tập.'
                          : 'Sessions recorded in this timeframe: 1.')
                    : (isVi
                          ? 'qua 1 buổi tập hiệu quả.'
                          : 'across 1 structured sessions.'),
              ),
              findsOneWidget,
            );
          },
        );
      }
      testWidgets('empty activity narrative is retained ($isVi)', (
        tester,
      ) async {
        await tester.pumpWidget(
          buildTestable(
            KineticPerformanceStoryBento(
              workouts: const [],
              period: TimePeriod.week,
              currentDistanceKm: 0,
              previousDistanceKm: 0,
              useMetricUnits: true,
              isVi: isVi,
            ),
          ),
        );
        expect(find.text(emptyMessage), findsOneWidget);
      });
    }

    testWidgets(
      'renders dynamic narrative and 7-day slender bars with peak day',
      (tester) async {
        await tester.pumpWidget(
          buildTestable(
            KineticPerformanceStoryBento(
              workouts: mockWorkouts,
              period: TimePeriod.week,
              currentDistanceKm: 33.8,
              previousDistanceKm: 26.0,
              useMetricUnits: true,
              isVi: true,
            ),
          ),
        );

        // Hero distance: 33.8 km
        expect(find.text('33.8'), findsOneWidget);
        expect(find.text('km'), findsOneWidget);
        // Percentage comparison: (33.8 - 26) / 26 = +30%
        expect(find.text('+30% so với trước'), findsOneWidget);
        // Week day indicators
        expect(find.text('T2'), findsOneWidget);
        expect(find.text('CN'), findsOneWidget);
      },
    );
  });

  group('Kinetic Key Telemetry Bento Tests', () {
    testWidgets(
      'distance and session credit survive unavailable calories and time',
      (tester) async {
        final session = mockWorkouts[1].copyWith(
          routeMatchMetricsJson:
              '{"achievement_eligibility":{"version":1,"authority":"server","status":"valid","evidence":{"credit_contract":{"version":1,"distance":true,"duration":false,"steps":false,"calories":false,"workout":true,"personal_records":false,"distance_km":5.2,"duration_sec":null,"steps_count":null,"calories_kcal":null}}}}',
        );
        await tester.pumpWidget(
          buildTestable(
            KineticKeyTelemetryBento(
              workouts: [session],
              useMetricUnits: true,
              isVi: true,
            ),
          ),
        );
        expect(find.text('5.2'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);
        expect(find.text('310'), findsNothing);
        expect(find.text('00:00'), findsOneWidget);
      },
    );

    testWidgets('renders 4 endurance telemetry cards correctly', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestable(
          KineticKeyTelemetryBento(
            workouts: mockWorkouts,
            useMetricUnits: true,
            isVi: true,
          ),
        ),
      );

      // Distance: 25.5 + 5.2 + 3.1 = 33.8
      expect(find.text('33.8'), findsOneWidget);
      expect(find.text('KM'), findsOneWidget);
      // Calories: 520 + 310 + 140 = 970
      expect(find.text('970'), findsOneWidget);
      // Sessions: 3
      expect(find.text('3'), findsOneWidget);
      expect(find.text('buổi'), findsOneWidget);
    });
  });

  group('Kinetic Activity Mix Bento Tests', () {
    testWidgets(
      'renders 3 core disciplines (Cycling, Running, Walking) without gym',
      (tester) async {
        await tester.pumpWidget(
          buildTestable(
            KineticActivityMixBento(
              workouts: mockWorkouts,
              useMetricUnits: true,
              isVi: true,
            ),
          ),
        );

        expect(find.text('Cơ cấu môn tập'), findsOneWidget);
        expect(find.text('Đạp xe'), findsOneWidget);
        expect(find.text('Chạy bộ'), findsOneWidget);
        expect(find.text('Đi bộ'), findsOneWidget);

        // Verify Gym / Bodybuilding is absent
        expect(find.text('Gym'), findsNothing);
        expect(find.text('Thể hình'), findsNothing);
      },
    );
  });

  group('Kinetic Recovery Guidance Card Tests', () {
    testWidgets('renders adaptive strain evaluation and CTA button', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestable(
          KineticRecoveryGuidanceCard(workouts: mockWorkouts, isVi: true),
        ),
      );

      expect(find.text('Chỉ dẫn hồi phục'), findsOneWidget);
      expect(find.text('Lên lịch đi bộ nhẹ'), findsOneWidget);
    });

    testWidgets('CTA selects Activity without pushing a standalone screen', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: KineticRecoveryGuidanceCard(
                workouts: mockWorkouts,
                isVi: true,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Lên lịch đi bộ nhẹ'));
      await tester.pump();

      expect(container.read(mainTabControllerProvider), activityTabIndex);
      expect(find.byType(KineticRecoveryGuidanceCard), findsOneWidget);
    });
  });
}
