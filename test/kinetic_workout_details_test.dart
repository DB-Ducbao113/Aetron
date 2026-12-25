import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_hero_distance.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_grid.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_route_full_map_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_delete_dialog.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_header.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_route_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_splits_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_route_recap_components.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestViLanguageNotifier extends AppLanguageNotifier {
  _TestViLanguageNotifier() : super() {
    state = AppLanguage.vi;
  }
}

class _TestLanguageNotifier extends AppLanguageNotifier {
  _TestLanguageNotifier(AppLanguage language) {
    state = language;
  }
}

class _ControlledDeleteList extends WorkoutList {
  Completer<void> pending = Completer<void>();
  int deleteCalls = 0;

  @override
  Future<List<WorkoutSession>> build() async => [];

  @override
  Future<void> deleteWorkout(String workoutId) {
    deleteCalls++;
    return pending.future;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'vi'});
  });
  Widget buildTestable(Widget child) {
    return MaterialApp(
      theme: KineticTheme.darkTheme,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );
  }

  final mockWorkoutSession = WorkoutSession(
    id: 'ws-details-1',
    userId: 'user-1',
    activityType: 'running',
    startedAt: DateTime(2023, 10, 15, 6, 30),
    endedAt: DateTime(2023, 10, 15, 7, 30),
    durationSec: 3600,
    movingTimeSec: 3400,
    distanceKm: 10.5,
    steps: 8500,
    avgSpeedKmh: 10.5,
    caloriesKcal: 680,
    mode: 'outdoor',
    createdAt: DateTime(2023, 10, 15, 7, 31),
    gpsAnalysis: const WorkoutGpsAnalysis(
      validityFlag: WorkoutValidityFlag.verified,
      restDurationSec: 200,
    ),
    lapSplits: const [
      WorkoutLapSplit(
        index: 1,
        distanceKm: 1.0,
        durationSeconds: 340,
        paceMinPerKm: 5.67,
      ),
      WorkoutLapSplit(
        index: 2,
        distanceKm: 1.0,
        durationSeconds: 330,
        paceMinPerKm: 5.50,
      ),
    ],
  );

  testWidgets(
    'details keeps distance and metrics in one card at every layout',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final size in const [
        Size(320, 568),
        Size(390, 844),
        Size(844, 390),
        Size(1024, 768),
      ]) {
        tester.view.physicalSize = size;
        for (final scale in [1.0, 1.6, 2.0]) {
          for (final language in AppLanguage.values) {
            for (final theme in [
              KineticTheme.lightTheme,
              KineticTheme.darkTheme,
            ]) {
              await tester.pumpWidget(
                ProviderScope(
                  key: UniqueKey(),
                  overrides: [
                    currentUserIdProvider.overrideWithValue('user-1'),
                    appLanguageProvider.overrideWith(
                      (_) => _TestLanguageNotifier(language),
                    ),
                    metricUnitsPreferenceProvider.overrideWith(
                      (_) async => true,
                    ),
                    workoutProvider(
                      'ws-details-1',
                    ).overrideWith((_) async => mockWorkoutSession),
                    workoutRoutePresentationProvider(
                      'ws-details-1',
                    ).overrideWith(
                      (_) async => const WorkoutRoutePresentation(
                        routePoints: [],
                        routeSegments: [],
                        source: 'empty',
                        matchStatus: 'none',
                      ),
                    ),
                  ],
                  child: MaterialApp(
                    theme: theme,
                    builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(textScaler: TextScaler.linear(scale)),
                      child: child!,
                    ),
                    home: const WorkoutDetailsScreen(
                      workoutId: 'ws-details-1',
                      showMapTiles: false,
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();
              final grid = find.byType(KineticSummaryTelemetryGrid);
              final hero = find.byType(KineticSummaryHeroDistance);
              expect(find.descendant(of: grid, matching: hero), findsOneWidget);
              expect(
                find.ancestor(of: hero, matching: find.byType(KineticCard)),
                findsOneWidget,
              );
              expect(
                find.descendant(of: hero, matching: find.byType(KineticCard)),
                findsNothing,
              );
              expect(
                find.descendant(
                  of: grid,
                  matching: find.byType(KineticHairline),
                ),
                findsOneWidget,
              );
              expect(
                find.byKey(const ValueKey('summary-hero-validity-badge')),
                findsNothing,
              );
              expect(find.text('10.50'), findsOneWidget);
              expect(
                tester.takeException(),
                isNull,
                reason: '$size / $scale / $language',
              );
            }
          }
        }
      }
    },
  );

  for (final language in AppLanguage.values) {
    for (final validity in WorkoutValidityFlag.values) {
      testWidgets('details hides hero validity for $language / $validity', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final workout = mockWorkoutSession.copyWith(
          gpsAnalysis: WorkoutGpsAnalysis(validityFlag: validity),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserIdProvider.overrideWithValue('user-1'),
              appLanguageProvider.overrideWith(
                (_) => _TestLanguageNotifier(language),
              ),
              metricUnitsPreferenceProvider.overrideWith((_) async => true),
              workoutProvider(
                'ws-details-1',
              ).overrideWith((_) async => workout),
              workoutRoutePresentationProvider('ws-details-1').overrideWith(
                (_) async => const WorkoutRoutePresentation(
                  routePoints: [],
                  routeSegments: [],
                  source: 'empty',
                  matchStatus: 'none',
                ),
              ),
            ],
            child: const MaterialApp(
              home: WorkoutDetailsScreen(
                workoutId: 'ws-details-1',
                showMapTiles: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final hero = find.byType(KineticSummaryHeroDistance);
        expect(hero, findsOneWidget);
        expect(
          find.byKey(const ValueKey('summary-hero-validity-badge')),
          findsNothing,
        );
        for (final text in [
          'Validated',
          'Partial',
          'Unverified',
          'Một phần',
          'Đã xác minh',
          'Chưa xác minh',
          'Measurements could not be confirmed.',
          'Some measurements are incomplete.',
          'Một số chỉ số chưa đầy đủ.',
          'Chưa thể xác nhận các chỉ số.',
        ]) {
          expect(
            find.descendant(of: hero, matching: find.text(text)),
            findsNothing,
          );
        }
        expect(
          find.byKey(const ValueKey('workout-eligibility-banner-pending')),
          findsOneWidget,
        );
      });
    }
  }

  group('KineticDetailsTopBar Widget Tests', () {
    testWidgets('renders title, archive label, and responds to actions', (
      tester,
    ) async {
      bool backTapped = false;
      bool deleteTapped = false;

      await tester.pumpWidget(
        buildTestable(
          KineticDetailsTopBar(
            currentLang: AppLanguage.vi,
            onBack: () => backTapped = true,
            onDelete: () => deleteTapped = true,
          ),
        ),
      );

      expect(find.text('AETRON ARCHIVE'), findsNothing);
      expect(find.text('Chi tiết buổi tập'), findsOneWidget);
      expect(find.bySemanticsLabel('Quay lại'), findsOneWidget);
      expect(find.bySemanticsLabel('Xóa buổi tập'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Quay lại'));
      await tester.pump();
      expect(backTapped, isTrue);

      await tester.tap(find.bySemanticsLabel('Xóa buổi tập'));
      await tester.pump();
      expect(deleteTapped, isTrue);
    });
  });

  group('KineticDetailsHeader Widget Tests', () {
    testWidgets('renders clean sport header without validity pill clutter', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestable(
          KineticDetailsHeader(
            workout: mockWorkoutSession,
            dateLabel: 'Chủ Nhật, 15/10/2023',
            currentLang: AppLanguage.vi,
          ),
        ),
      );

      expect(find.text('Chạy bộ'), findsOneWidget);
      expect(find.text('Chủ Nhật, 15/10/2023'), findsOneWidget);
      expect(find.text('Hợp lệ'), findsNothing);
      expect(find.text('Cảnh báo'), findsNothing);
      expect(find.text('Không hợp lệ'), findsNothing);
      expect(find.byIcon(Icons.directions_run_rounded), findsOneWidget);
    });

    testWidgets('hides internal flagged segment banners from user header', (
      tester,
    ) async {
      final flaggedWorkout = mockWorkoutSession.copyWith(
        gpsAnalysis: WorkoutGpsAnalysis(
          validityFlag: WorkoutValidityFlag.partial,
          flaggedSegments: [
            WorkoutFlaggedSegment(
              startTimestamp: DateTime(2023, 10, 15, 6, 35),
              endTimestamp: DateTime(2023, 10, 15, 6, 36),
              distanceM: 500,
              durationSec: 30,
              paceSecPerKm: 60,
              avgSpeedMs: 16.6,
              avgAccuracy: 5,
              status: WorkoutSegmentStatus.suspicious,
              reason: 'Tốc độ bất thường tương tự phương tiện cơ giới',
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        buildTestable(
          KineticDetailsHeader(
            workout: flaggedWorkout,
            dateLabel: 'Chủ Nhật, 15/10/2023',
            currentLang: AppLanguage.vi,
          ),
        ),
      );

      expect(find.text('Chạy bộ'), findsOneWidget);
      expect(find.text('Cảnh báo'), findsNothing);
      expect(
        find.text('Tốc độ bất thường tương tự phương tiện cơ giới'),
        findsNothing,
      );
    });

    testWidgets(
      'renders sport header without dateLabel when dateLabel is null',
      (tester) async {
        await tester.pumpWidget(
          buildTestable(
            KineticDetailsHeader(
              workout: mockWorkoutSession,
              currentLang: AppLanguage.vi,
            ),
          ),
        );

        expect(find.text('Chạy bộ'), findsOneWidget);
        expect(find.text('Hợp lệ'), findsNothing);
        expect(find.byIcon(Icons.directions_run_rounded), findsOneWidget);
        expect(find.textContaining('Thứ'), findsNothing);
        expect(find.textContaining('Chủ Nhật'), findsNothing);
      },
    );
  });

  group('KineticDetailsRouteCard Widget Tests', () {
    testWidgets('renders empty state when points < 2', (tester) async {
      await tester.pumpWidget(
        buildTestable(
          const KineticDetailsRouteCard(
            routePoints: [],
            activityType: 'running',
            currentLang: AppLanguage.vi,
          ),
        ),
      );

      expect(find.text('Không có dữ liệu bản đồ'), findsOneWidget);
      expect(
        find.text('Các chỉ số luyện tập của buổi này vẫn được lưu đầy đủ.'),
        findsOneWidget,
      );
      expect(find.textContaining('telemetry'), findsNothing);
    });

    testWidgets('offers a clear full-map action without technical GPS labels', (
      tester,
    ) async {
      var openedFullMap = false;
      await tester.pumpWidget(
        buildTestable(
          KineticDetailsRouteCard(
            routePoints: const [
              LatLng(10.7769, 106.7009),
              LatLng(10.7780, 106.7020),
            ],
            activityType: 'running',
            currentLang: AppLanguage.vi,
            onViewFullMap: () => openedFullMap = true,
            showMapTiles: false,
          ),
        ),
      );

      expect(find.text('Xem toàn bản đồ'), findsOneWidget);
      expect(find.text('AETRON GPS'), findsNothing);
      expect(find.textContaining('points'), findsNothing);
      expect(find.textContaining('điểm GPS'), findsNothing);
      expect(find.text('LỘ TRÌNH'), findsNothing);

      await tester.tap(find.text('Xem toàn bản đồ'));
      expect(openedFullMap, isTrue);
    });
  });

  group('WorkoutRouteFullMapScreen Widget Tests', () {
    testWidgets('shows the whole-route controls with an interactive map', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [currentUserIdProvider.overrideWithValue('user-1')],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const WorkoutRouteFullMapScreen(
              routePoints: [
                LatLng(10.7769, 106.7009),
                LatLng(10.7780, 106.7020),
              ],
              activityType: 'running',
              currentLang: AppLanguage.vi,
              showMapTiles: false,
            ),
          ),
        ),
      );

      expect(find.text('Toàn bộ cung đường'), findsOneWidget);
      expect(find.text('Kéo để khám phá · Chụm để thu phóng'), findsOneWidget);
      expect(find.bySemanticsLabel('Quay lại'), findsOneWidget);
      expect(find.text('LỘ TRÌNH ĐÃ GHI'), findsNothing);

      final map = tester.widget<WorkoutRoutePreviewMap>(
        find.byType(WorkoutRoutePreviewMap),
      );
      expect(map.interactive, isTrue);
      expect(map.footerText, isNull);
    });
  });

  group('KineticDetailsSplitsCard Widget Tests', () {
    testWidgets('renders splits breakdown table and lap indicators', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestable(
          KineticDetailsSplitsCard(
            lapSplits: mockWorkoutSession.lapSplits,
            useMetricUnits: true,
            currentLang: AppLanguage.vi,
          ),
        ),
      );

      expect(find.text('Phân tách cự ly'), findsOneWidget);
      expect(find.text('Km 1'), findsOneWidget);
      expect(find.text('Km 2'), findsOneWidget);
      expect(find.text('2 chặng'), findsOneWidget);
    });
  });

  group('KineticDetailsDeleteDialog Widget Tests', () {
    testWidgets('renders delete confirmation and invokes onConfirm', (
      tester,
    ) async {
      bool deleteConfirmed = false;

      await tester.pumpWidget(
        buildTestable(
          KineticDetailsDeleteDialog(
            currentLang: AppLanguage.vi,
            onConfirm: () => deleteConfirmed = true,
          ),
        ),
      );

      expect(find.text('Xóa buổi tập'), findsOneWidget);
      expect(find.textContaining('Bạn có chắc chắn muốn xóa'), findsOneWidget);
      expect(find.text('Hủy'), findsOneWidget);
      expect(find.text('Xóa'), findsOneWidget);

      await tester.tap(find.text('Xóa'));
      await tester.pump();
      expect(deleteConfirmed, isTrue);
    });
  });

  test('details raw sensor observations are field-only and never credited', () {
    final session = mockWorkoutSession.copyWith(
      steps: 10,
      routeMatchMetricsJson:
          '{"motion_validation":{"accepted_steps":10,"rejected_steps":8,"uncertain_steps":6}}',
    );
    final data = WorkoutTelemetryResolver.fromSession(
      session,
      useMetricUnits: true,
      currentLang: AppLanguage.en,
    );
    expect(data.stepsValue, '10');
    expect(
      data.sensorStepsSubtitle,
      kFieldBenchmarkMode ? 'Sensor steps: 24' : null,
    );
    for (final metadata in [
      '{"motion_validation":{"accepted_steps":10,"rejected_steps":-8,"uncertain_steps":6}}',
      '{"motion_validation":{"accepted_steps":10,"rejected_steps":"8","uncertain_steps":6}}',
    ]) {
      final invalid = WorkoutTelemetryResolver.fromSession(
        session.copyWith(routeMatchMetricsJson: metadata),
        useMetricUnits: true,
        currentLang: AppLanguage.en,
      );
      expect(invalid.sensorStepsSubtitle, isNull);
      expect(invalid.stepsValue, '10');
    }
  });

  testWidgets(
    'single GPS observation supports the full-map path without a line',
    (tester) async {
      await tester.pumpWidget(
        buildTestable(
          KineticDetailsRouteCard(
            routePoints: const [LatLng(10, 106)],
            activityType: 'walking',
            currentLang: AppLanguage.en,
            showMapTiles: false,
            onViewFullMap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('View full map'), findsOneWidget);
      expect(find.byKey(const ValueKey('route-observation-dot')), findsNothing);
      expect(find.byKey(const ValueKey('route-start-anchor')), findsOneWidget);
      expect(find.byKey(const ValueKey('route-end-anchor')), findsNothing);
      final markers = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
      expect(markers.markers, hasLength(1));
      expect(markers.markers.single.point, const LatLng(10, 106));
      final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
      expect(layer.polylines, isEmpty);
    },
  );
  group('KineticDetailsTelemetryListCard Widget Tests', () {
    testWidgets(
      'keeps recorded GPS zero kcal before and after sync and never fabricates 62 kcal',
      (tester) async {
        for (final (metadata, caloriesValue, expectUnit) in [
          ('{"distance_selection_policy":"recorded_gps_distance"}', '0', true),
          (
            '{"client_research_summary":{"audit":{"distance_selection_policy":"recorded_gps_distance"}}}',
            '0',
            true,
          ),
          ('{}', '—', false),
        ]) {
          await tester.pumpWidget(
            buildTestable(
              KineticDetailsTelemetryListCard(
                workout: mockWorkoutSession.copyWith(
                  distanceKm: 1,
                  caloriesKcal: 0,
                  routeMatchMetricsJson: metadata,
                ),
                useMetricUnits: true,
                currentLang: AppLanguage.vi,
              ),
            ),
          );

          expect(find.text('62 kcal'), findsNothing);
          expect(find.text('62'), findsNothing);
          expect(find.text(caloriesValue), findsWidgets);
          expect(find.text('kcal'), expectUnit ? findsOneWidget : findsNothing);
        }
      },
    );

    testWidgets('renders all telemetry rows and excludes environment field', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestable(
          KineticDetailsTelemetryListCard(
            workout: mockWorkoutSession,
            useMetricUnits: true,
            currentLang: AppLanguage.vi,
          ),
        ),
      );

      expect(find.text('Thời gian di chuyển'), findsOneWidget);
      expect(find.text('Nhịp độ TB'), findsOneWidget);
      expect(find.text('Calo'), findsOneWidget);
      expect(find.text('680'), findsOneWidget);
      expect(find.text('Số bước'), findsOneWidget);
      expect(find.text('8,500'), findsOneWidget);
      expect(find.text('Chi tiết ghi nhận'), findsOneWidget);

      await tester.tap(find.text('Chi tiết ghi nhận'));
      await tester.pumpAndSettle();

      expect(find.text('Quãng đường'), findsOneWidget);
      expect(find.text('10.50 km'), findsOneWidget);
      expect(find.text('Thời gian'), findsOneWidget);
      expect(find.text('1h 0m'), findsOneWidget);
      expect(find.text('Guồng chân'), findsOneWidget);
      expect(find.text('150 spm'), findsOneWidget);
      expect(find.text('Thời gian đứng yên'), findsOneWidget);
      expect(find.text('Thời gian nghỉ'), findsNothing);
      expect(find.text('Tốc độ trung bình'), findsNothing);

      expect(find.text('Môi trường'), findsNothing);
      expect(find.text('Ngoài trời'), findsNothing);
      expect(find.text('Trong nhà'), findsNothing);
      expect(find.text('Environment'), findsNothing);
    });

    testWidgets('adapts telemetry for cycling (hides steps, shows speed)', (
      tester,
    ) async {
      final cyclingWorkout = mockWorkoutSession.copyWith(
        activityType: 'cycling',
        steps: 0,
      );

      await tester.pumpWidget(
        buildTestable(
          KineticDetailsTelemetryListCard(
            workout: cyclingWorkout,
            useMetricUnits: true,
            currentLang: AppLanguage.vi,
          ),
        ),
      );

      expect(find.text('Số bước'), findsNothing);
      expect(find.text('Guồng chân'), findsNothing);
      expect(find.text('Tốc độ TB'), findsOneWidget);
      expect(find.text('Môi trường'), findsNothing);

      await tester.tap(find.text('Chi tiết ghi nhận'));
      await tester.pumpAndSettle();
      expect(find.text('Guồng chân'), findsNothing);
    });
  });

  group('Full WorkoutDetailsScreen Integration Test', () {
    Future<void> openDeleteDetails(
      WidgetTester tester,
      _ControlledDeleteList workouts,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('user-1'),
            appLanguageProvider.overrideWith((_) => _TestViLanguageNotifier()),
            workoutListProvider.overrideWith(() => workouts),
            workoutProvider(
              'ws-details-1',
            ).overrideWith((ref) async => mockWorkoutSession),
            workoutRoutePresentationProvider('ws-details-1').overrideWith(
              (ref) async => const WorkoutRoutePresentation(
                routePoints: [],
                routeSegments: [],
                source: 'empty',
                matchStatus: 'none',
              ),
            ),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Consumer(
              builder: (context, ref, _) {
                // The actual retained History screen observes this provider.
                ref.watch(workoutListProvider);
                return Scaffold(
                  body: Column(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const WorkoutDetailsScreen(
                              workoutId: 'ws-details-1',
                              showMapTiles: false,
                            ),
                          ),
                        ),
                        child: const Text('History root'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const Scaffold(
                              body: Text('Other page is active'),
                            ),
                          ),
                        ),
                        child: const Text('Open other page'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('History root'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Xóa buổi tập'));
      await tester.pumpAndSettle();
    }

    VoidCallback queuedConfirmation(WidgetTester tester) => tester
        .widget<KineticButton>(
          find.ancestor(
            of: find.text('Xóa'),
            matching: find.byType(KineticButton),
          ),
        )
        .onPressed!;

    testWidgets('duplicate queued delete confirmation only deletes once', (
      tester,
    ) async {
      final workouts = _ControlledDeleteList();
      await openDeleteDetails(tester, workouts);
      final confirm = queuedConfirmation(tester);
      // Model two queued native callbacks before the dismiss animation settles.
      confirm();
      confirm();
      await tester.pumpAndSettle();
      expect(workouts.deleteCalls, 1);
      expect(find.byType(WorkoutDetailsScreen), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Xóa buổi tập'));
      await tester.pumpAndSettle();
      expect(find.byType(KineticDetailsDeleteDialog), findsNothing);
      workouts.pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('History root'), findsOneWidget);
      expect(find.byType(WorkoutDetailsScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cancel consumes confirmation and allows a fresh delete', (
      tester,
    ) async {
      final workouts = _ControlledDeleteList();
      await openDeleteDetails(tester, workouts);
      final staleConfirm = queuedConfirmation(tester);
      await tester.tap(find.text('Hủy'));
      staleConfirm();
      await tester.pumpAndSettle();
      expect(workouts.deleteCalls, 0);
      expect(find.byType(WorkoutDetailsScreen), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Xóa buổi tập'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      expect(workouts.deleteCalls, 1);
      workouts.pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('History root'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('late delete completion never pops another page', (
      tester,
    ) async {
      final workouts = _ControlledDeleteList();
      await openDeleteDetails(tester, workouts);
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      expect(workouts.deleteCalls, 1);
      await tester.tap(find.bySemanticsLabel('Quay lại'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open other page'));
      await tester.pumpAndSettle();
      workouts.pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('Other page is active'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('owner change cancellation never reports deletion success', (
      tester,
    ) async {
      final workouts = _ControlledDeleteList();
      await openDeleteDetails(tester, workouts);
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      workouts.pending.completeError(WorkoutMutationCancelled());
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutDetailsScreen), findsOneWidget);
      expect(find.text('Đã xóa buổi tập'), findsNothing);
      expect(find.text('Đã hủy xóa do tài khoản thay đổi.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('failed delete keeps details and releases the retry guard', (
      tester,
    ) async {
      final workouts = _ControlledDeleteList();
      await openDeleteDetails(tester, workouts);
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      workouts.pending.completeError(StateError('controlled failure'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutDetailsScreen), findsOneWidget);
      expect(find.textContaining('controlled failure'), findsNothing);
      expect(
        find.text('Không thể xóa buổi tập. Vui lòng thử lại.'),
        findsOneWidget,
      );
      workouts.pending = Completer<void>();
      await tester.tap(find.bySemanticsLabel('Xóa buổi tập'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      expect(workouts.deleteCalls, 2);
      workouts.pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('History root'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders all details sections when workout data loads', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('user-1'),
            appLanguageProvider.overrideWith((_) => _TestViLanguageNotifier()),
            workoutProvider(
              'ws-details-1',
            ).overrideWith((ref) async => mockWorkoutSession),
            workoutRoutePresentationProvider('ws-details-1').overrideWith(
              (ref) async => const WorkoutRoutePresentation(
                routePoints: [],
                routeSegments: [],
                source: 'empty',
                matchStatus: 'none',
              ),
            ),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
          ],
          child: const MaterialApp(
            home: WorkoutDetailsScreen(
              workoutId: 'ws-details-1',
              showMapTiles: false,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('AETRON ARCHIVE'), findsNothing);
      expect(find.text('Chi tiết buổi tập'), findsOneWidget);
      expect(
        find.text('Đã lưu buổi tập. Đang kiểm tra để tính thành tích.'),
        findsOneWidget,
      );
      expect(find.text('Chạy bộ'), findsOneWidget);
      // Header has no date label
      expect(find.textContaining('Chủ Nhật'), findsNothing);
      expect(find.text('Không có dữ liệu bản đồ'), findsOneWidget);
      expect(find.text('10.50'), findsOneWidget);
      expect(find.text('KM'), findsOneWidget);
      expect(find.text('Chi tiết ghi nhận'), findsOneWidget);
      expect(find.text('Nhịp độ TB'), findsOneWidget);
      expect(find.text('Môi trường'), findsNothing);
      expect(find.text('Phân tách cự ly'), findsOneWidget);
      expect(find.bySemanticsLabel('Chia sẻ buổi tập'), findsOneWidget);
    });
  });
}
