import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/workout_environment_badge.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_bottom_panel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_control_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_metrics_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_workout_stop_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget buildTestable(Widget child, {ThemeData? theme}) {
    return MaterialApp(
      theme: theme ?? KineticTheme.darkTheme,
      home: Scaffold(body: Center(child: child)),
    );
  }

  group('W14 clean record status', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(
        url: 'http://127.0.0.1:9',
        publishableKey: 'qa-placeholder',
        authOptions: const FlutterAuthClientOptions(
          localStorage: EmptyLocalStorage(),
        ),
      );
    });
    tearDownAll(() async => Supabase.instance.dispose());
    testWidgets('unknown source shows activity without an explainer', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestable(
          KineticLiveTopBar(
            activityType: 'running',
            isOutdoor: false,
            isGpsWeak: false,
            distanceSource: 'unavailable',
            environmentHint: 'unknown',
            isPaused: false,
            isLargeMetricsMode: false,
            isVi: false,
            onToggleMetricsMode: () {},
          ),
        ),
      );
      expect(find.text('Running'), findsOneWidget);
      expect(find.textContaining('Detecting'), findsNothing);
      expect(find.textContaining('No distance'), findsNothing);
      await tester.tap(find.text('Running'));
      await tester.pumpAndSettle();
      expect(find.text('Recording status'), findsNothing);
    });

    testWidgets('normal utility row has no environment badge', (tester) async {
      expect(kFieldBenchmarkMode, isFalse);
      await tester.pumpWidget(
        ProviderScope(
          child: buildTestable(
            RecordMapUtilityRow(
              isVi: false,
              hasTileError: false,
              onLocatePressed: () {},
              showLocate: false,
            ),
          ),
        ),
      );
      expect(find.byType(WorkoutEnvironmentBadge), findsNothing);
      expect(find.textContaining('Determining'), findsNothing);
      expect(find.textContaining('Đang xác định'), findsNothing);
    });
  });

  group('KineticLiveTopBar Widget Tests', () {
    for (final (source, label) in [
      ('step_fallback', 'Pedometer'),
      ('unavailable', 'No distance'),
    ]) {
      testWidgets(
        '$source displays measurement source without claiming Indoor',
        (tester) async {
          await tester.pumpWidget(
            buildTestable(
              KineticLiveTopBar(
                activityType: 'running',
                isOutdoor: false,
                distanceSource: source,
                isGpsWeak: true,
                isPaused: false,
                isLargeMetricsMode: false,
                isVi: false,
                onToggleMetricsMode: () {},
              ),
            ),
          );
          expect(find.bySemanticsLabel(label), findsOneWidget);
          expect(find.text('Indoor'), findsNothing);
        },
      );
    }
    testWidgets('renders running label and handles view mode toggle', (
      tester,
    ) async {
      bool toggled = false;

      await tester.pumpWidget(
        buildTestable(
          KineticLiveTopBar(
            activityType: 'running',
            isOutdoor: true,
            isGpsWeak: false,
            isPaused: false,
            isLargeMetricsMode: false,
            isVi: true,
            onToggleMetricsMode: () => toggled = true,
          ),
        ),
      );

      expect(find.text('Đang chạy bộ'), findsOneWidget);
      expect(find.bySemanticsLabel('GPS Mạnh'), findsOneWidget);
      expect(find.text('Số liệu lớn'), findsOneWidget);

      await tester.tap(find.text('Số liệu lớn'));
      await tester.pump();

      expect(toggled, isTrue);
    });

    testWidgets(
      'renders active Cycling without an autonomous pause indicator',
      (tester) async {
        await tester.pumpWidget(
          buildTestable(
            KineticLiveTopBar(
              activityType: 'cycling',
              isOutdoor: true,
              isGpsWeak: false,
              isPaused: false,
              isLargeMetricsMode: true,
              isVi: true,
              onToggleMetricsMode: () {},
            ),
          ),
        );

        expect(find.text('Tự động dừng'), findsNothing);
        expect(find.text('Xem bản đồ'), findsOneWidget);
      },
    );
  });

  group('KineticLiveMetricsHud Widget Tests', () {
    for (final compact in [true, false]) {
      testWidgets('live metrics expose readable values and units ($compact)', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();

        try {
          final child = compact
              ? const KineticMiniMetricsCard(
                  distanceMeters: 2540,
                  durationSeconds: 754,
                  speedKmh: 12.5,
                  avgSpeedKmh: 11.8,
                  calories: 182,
                  activityType: 'running',
                  useMetricUnits: true,
                  isVi: false,
                  statusText: 'Running',
                  gpsLabel: 'GPS Good',
                  gpsColor: Colors.green,
                )
              : const KineticLiveMetricsHud(
                  distanceMeters: 2540,
                  durationSeconds: 754,
                  movingTimeSeconds: 740,
                  speedKmh: 12.5,
                  avgSpeedKmh: 11.8,
                  calories: 182,
                  stepCount: 1000,
                  cadenceSpm: 168,
                  activityType: 'running',
                  useMetricUnits: true,
                  isVi: false,
                  isLargeMetricsMode: true,
                );
          await tester.pumpWidget(
            buildTestable(SingleChildScrollView(child: child)),
          );
          expect(
            tester
                .getSemantics(find.bySemanticsLabel(RegExp(r'^Distance')))
                .getSemanticsData()
                .value,
            '2.54 KM',
          );
          expect(
            tester
                .getSemantics(find.bySemanticsLabel(RegExp(r'^Time')))
                .getSemanticsData()
                .value,
            compact ? '12:34' : '12:34, Moving: 12:20',
          );
          expect(
            tester
                .getSemantics(find.bySemanticsLabel(RegExp(r'^Calories')))
                .getSemanticsData()
                .value,
            '182 kcal',
          );
          if (!compact) {
            expect(
              tester
                  .getSemantics(find.bySemanticsLabel(RegExp(r'^Live Pace')))
                  .getSemanticsData()
                  .value,
              contains('Avg: 5:05/km'),
            );
            expect(
              tester
                  .getSemantics(find.bySemanticsLabel(RegExp(r'^Steps')))
                  .getSemanticsData()
                  .value,
              '1000 steps, 168 spm',
            );
            expect(find.textContaining('168 spm'), findsOneWidget);
          }
        } finally {
          semantics.dispose();
        }
      });
    }

    testWidgets('renders hero distance, speed, pace, and time correctly', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestable(
          const SingleChildScrollView(
            child: KineticLiveMetricsHud(
              distanceMeters: 5240,
              durationSeconds: 1540,
              movingTimeSeconds: 1500,
              speedKmh: 12.5,
              avgSpeedKmh: 12.2,
              calories: 340,
              stepCount: 4200,
              activityType: 'running',
              useMetricUnits: true,
              isVi: true,
              isLargeMetricsMode: false,
            ),
          ),
        ),
      );

      // 5240m = 5.24 km
      expect(find.text('5.24'), findsOneWidget);
      expect(find.text('KM'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'Qu.*')), findsOneWidget);

      // Running secondary row shows Pace
      expect(find.text('Nhịp độ tức thì'), findsOneWidget);
      expect(find.text('Thời gian'), findsOneWidget);
      expect(find.text('Calo'), findsOneWidget);
      expect(find.text('Bước chân'), findsOneWidget);
      expect(find.text('4200'), findsOneWidget);
      expect(find.text('Tốc độ TB'), findsNothing);
    });

    testWidgets('renders cycling cadence/speed correctly without step count', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestable(
          const SingleChildScrollView(
            child: KineticLiveMetricsHud(
              distanceMeters: 15800,
              durationSeconds: 2400,
              movingTimeSeconds: 2350,
              speedKmh: 24.8,
              avgSpeedKmh: 23.5,
              calories: 450,
              stepCount: 0,
              activityType: 'cycling',
              useMetricUnits: true,
              isVi: true,
              isLargeMetricsMode: false,
            ),
          ),
        ),
      );

      expect(find.text('15.80'), findsOneWidget);
      expect(find.text('Tốc độ tức thì'), findsOneWidget);
      // Cycling does not render step count
      expect(find.text('Bước chân'), findsNothing);
      expect(find.text('Tốc độ TB'), findsOneWidget);
      expect(find.text('23.5'), findsOneWidget);
    });
  });

  group('KineticLiveControlDock Widget Tests', () {
    testWidgets('renders pause/resume and triggers callbacks', (tester) async {
      bool pauseResumed = false;
      bool stopped = false;
      bool lockToggled = false;

      await tester.pumpWidget(
        buildTestable(
          KineticLiveControlDock(
            isPaused: false,
            isLocked: false,
            isSaving: false,
            canToggle: true,
            isVi: true,
            onPauseResume: () => pauseResumed = true,
            onStop: () => stopped = true,
            onToggleLock: () => lockToggled = true,
          ),
        ),
      );

      expect(find.text('Tạm dừng'), findsOneWidget);

      await tester.tap(find.text('Tạm dừng'));
      await tester.pump();
      expect(pauseResumed, isTrue);

      await tester.tap(find.byIcon(BladeIcon.iconDataFor(BladeIconName.flag)));
      await tester.pump();
      expect(stopped, isTrue);

      await tester.tap(find.byIcon(BladeIcon.iconDataFor(BladeIconName.lock)));
      await tester.pump();
      expect(lockToggled, isTrue);
    });

    testWidgets(
      'renders streamlined dock in paused state with correct semantics and labels',
      (tester) async {
        await tester.pumpWidget(
          buildTestable(
            KineticLiveControlDock(
              isPaused: true,
              isLocked: true,
              isSaving: false,
              canToggle: true,
              isVi: true,
              onPauseResume: () {},
              onStop: () {},
              onToggleLock: () {},
            ),
          ),
        );

        // In paused state, hero button label is TIẾP TỤC
        expect(find.text('Tiếp tục'), findsOneWidget);
        expect(
          find.byIcon(BladeIcon.iconDataFor(BladeIconName.lock)),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Tiếp tục bài tập'), findsOneWidget);
        expect(find.bySemanticsLabel('Mở khóa màn hình'), findsOneWidget);
        expect(find.bySemanticsLabel('Kết thúc bài tập'), findsOneWidget);
      },
    );
  });

  group('KineticMiniMetricsCard Widget Tests', () {
    testWidgets('renders 4 core telemetry metrics and responds to tap', (
      tester,
    ) async {
      bool expanded = false;

      await tester.pumpWidget(
        buildTestable(
          KineticMiniMetricsCard(
            distanceMeters: 2540,
            durationSeconds: 754,
            speedKmh: 12.5,
            avgSpeedKmh: 11.8,
            calories: 182,
            activityType: 'running',
            useMetricUnits: true,
            isVi: true,
            statusText: 'ĐANG CHẠY BỘ',
            gpsLabel: 'GPS Tốt',
            gpsColor: const Color(0xFF16A34A),
            onExpand: () => expanded = true,
          ),
        ),
      );

      // Distance (2.54 KM)
      expect(find.text('2.54'), findsOneWidget);
      expect(find.text('KM'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'Qu.*')), findsOneWidget);

      // Time (12:34)
      expect(find.text('12:34'), findsOneWidget);
      expect(find.text('Thời gian'), findsOneWidget);

      // Calories (182 kcal)
      expect(find.text('182'), findsOneWidget);
      expect(find.text('Calo'), findsOneWidget);

      // Tap card triggers onExpand
      await tester.tap(find.text('2.54'));
      await tester.pump();
      expect(expanded, isTrue);
    });
  });

  testWidgets('stop confirmation exposes one actionable label per button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        buildTestable(
          const KineticWorkoutStopSheet(
            distanceMeters: 500,
            durationSeconds: 60,
            caloriesBurned: 0,
            speedKmh: 30,
            activityType: 'cycling',
            useMetricUnits: true,
            isVi: false,
          ),
        ),
      );
      for (final label in ['Finish & save session', 'Continue workout']) {
        expect(find.bySemanticsLabel(label), findsOneWidget);
        expect(find.bySemanticsLabel('$label\n$label'), findsNothing);
      }
    } finally {
      handle.dispose();
    }
  });

  group('KineticWorkoutStopSheet Widget Tests', () {
    testWidgets(
      'renders confirmation title, quick telemetry bento and actions in Vietnamese',
      (tester) async {
        await tester.pumpWidget(
          buildTestable(
            const KineticWorkoutStopSheet(
              distanceMeters: 3450,
              durationSeconds: 1245,
              caloriesBurned: 240,
              speedKmh: 10.0,
              activityType: 'running',
              useMetricUnits: true,
              isVi: true,
            ),
          ),
        );

        expect(find.text('Bạn có chắc chắn muốn dừng?'), findsOneWidget);
        expect(find.text('Quãng đường'), findsOneWidget);
        expect(find.text('3.45'), findsOneWidget);
        expect(find.text('KM'), findsOneWidget);
        expect(find.text('Thời gian'), findsOneWidget);
        expect(find.text('20:45'), findsOneWidget);
        expect(find.text('Tiếp tục tập luyện'), findsOneWidget);
        expect(find.text('Kết thúc & lưu bài tập'), findsOneWidget);
      },
    );

    testWidgets('renders in English and works with light theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestable(
          const KineticWorkoutStopSheet(
            distanceMeters: 5000,
            durationSeconds: 1800,
            caloriesBurned: 350,
            speedKmh: 12.0,
            activityType: 'cycling',
            useMetricUnits: false,
            isVi: false,
          ),
          theme: KineticTheme.lightTheme,
        ),
      );

      expect(find.text('Finish this workout?'), findsOneWidget);
      expect(find.text('Distance'), findsOneWidget);
      expect(find.text('MI'), findsOneWidget);
      expect(find.text('Continue workout'), findsOneWidget);
      expect(find.text('Finish & save session'), findsOneWidget);

      final titleWidget = tester.widget<Text>(
        find.text('Finish this workout?'),
      );
      expect(titleWidget.style?.color != Colors.white, isTrue);
    });
  });
}
