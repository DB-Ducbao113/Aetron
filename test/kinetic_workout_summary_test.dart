import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_telemetry_helpers.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_summary_body.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_share_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'dart:convert';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_consistency_feedback.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/summary/workout_summary_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_action_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_header.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_hero_distance.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_splits_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_grid.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

class _MockLanguageNotifier extends AppLanguageNotifier {
  _MockLanguageNotifier(AppLanguage lang) : super() {
    state = lang;
  }
}

void main() {
  testWidgets(
    'live Summary snapshot refreshes scalars route details and Share',
    (tester) async {
      final live = StateProvider<WorkoutSession?>((_) => null);
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWithValue('owner'),
          appConnectionProvider.overrideWith((_) => Stream.value(false)),
          workoutProvider('live').overrideWith((ref) async => ref.watch(live)),
          appLanguageProvider.overrideWith(
            (_) => _MockLanguageNotifier(AppLanguage.en),
          ),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const WorkoutSummaryScreen(
              expectedUserId: 'owner',
              sessionId: 'live',
              activityType: 'walking',
              trackingMode: 'indoor',
              durationSeconds: 60,
              movingTimeSeconds: 30,
              distanceMeters: 100,
              avgSpeedKmh: 6,
              calories: 40,
              steps: 100,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('40'), findsOneWidget);
      final updated = WorkoutSession(
        id: 'live',
        userId: 'owner',
        activityType: 'walking',
        mode: 'indoor',
        startedAt: DateTime.utc(2026, 12, 14),
        endedAt: DateTime.utc(2026, 12, 14, 0, 2),
        createdAt: DateTime.utc(2026, 12, 14),
        durationSec: 120,
        movingTimeSec: 90,
        distanceKm: .2,
        avgSpeedKmh: 8,
        steps: 200,
        caloriesKcal: 80,
      );
      final savedRoute = updated.copyWith(
        filteredRouteJson: '[[{"lat":1,"lng":1}]]',
      );
      final preview = resolveWorkoutSummaryRoutePreview(
        routePoints: const [LatLng(0, 0)],
        routeSegments: const [],
        workout: savedRoute,
      );
      expect(preview.points, const [LatLng(1, 1)]);
      expect(preview.segments, const [
        [LatLng(1, 1)],
      ]);
      expect(
        resolveWorkoutSummaryRoutePreview(
          routePoints: const [LatLng(0, 0)],
          routeSegments: const [],
          workout: updated,
        ).points,
        isEmpty,
      );
      container.read(live.notifier).state = updated;
      await tester.pumpAndSettle();
      expect(find.text('80'), findsOneWidget);
      expect(find.text('40'), findsNothing);
      final body = tester.widget<WorkoutSummaryBody>(
        find.byType(WorkoutSummaryBody),
      );
      expect(body.distanceKm, .2);
      expect(body.steps, 200);
      expect(body.durationSeconds, 120);
      expect(body.movingTimeSeconds, 90);
      expect(body.avgSpeedKmh, 8);
      expect(body.routePoints, isEmpty);
      await tester.tap(find.byIcon(BladeIcon.iconDataFor(BladeIconName.share)));
      await tester.pumpAndSettle();
      final share = tester.widget<WorkoutShareCardSheet>(
        find.byType(WorkoutShareCardSheet),
      );
      expect(share.calories, 80);
      expect(share.distanceKm, .2);
      expect(share.durationSeconds, 120);
      expect(share.steps, 200);
      expect(share.avgSpeedKmh, 8);
      expect(share.startedAt, updated.startedAt);
      Navigator.of(tester.element(find.byType(WorkoutShareCardSheet))).pop();
      await tester.pumpAndSettle();
      body.onViewDetails();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<WorkoutDetailsScreen>(find.byType(WorkoutDetailsScreen))
            .initialWorkout,
        updated,
      );
      Navigator.of(tester.element(find.byType(WorkoutDetailsScreen))).pop();
      await tester.pumpAndSettle();
      for (final rejected in [
        updated.copyWith(userId: 'other-owner'),
        updated.copyWith(id: 'another-id'),
      ]) {
        container.read(live.notifier).state = rejected;
        await tester.pumpAndSettle();
        final fallback = tester.widget<WorkoutSummaryBody>(
          find.byType(WorkoutSummaryBody),
        );
        expect(fallback.calories, 40);
        expect(fallback.distanceKm, .1);
        expect(fallback.steps, 100);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  Widget buildTestable(Widget child) {
    return MaterialApp(
      theme: KineticTheme.darkTheme,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );
  }

  test(
    'partial calorie subtitles follow support sources in both languages',
    () {
      MeasurementCoverage coverageFor(List<MovingSupportSource> sources) =>
          MeasurementCoverage(
            elapsedActiveMs: 60000,
            manualPausedMs: 0,
            supportedMovingMs: 30000,
            confirmedStationaryMs: 0,
            unknownActiveMs: 30000,
            coverageCompleteness: CoverageCompleteness.partial,
            movingAvailability: MovingAvailability.partial,
            movingSupportSources: sources,
            stationaryEvidenceBasis: StationaryEvidenceBasis.none,
            clockBasis: const CoverageClockBasis(
              captureClockMapping: CaptureClockMapping.compatibleUtcWall,
              wallClockReversalObserved: false,
            ),
            distanceTimeAlignment:
                DistanceTimeAlignment.unalignedPartialOrAggregate,
            metricAvailability: const CoverageMetricAvailability(
              distance: MetricAvailabilityStatus.available,
              avgSpeed: MetricAvailabilityStatus.available,
              avgPace: MetricAvailabilityStatus.available,
              movingSpeed: MetricAvailabilityStatus.unavailable,
              movingPace: MetricAvailabilityStatus.unavailable,
              cadence: MetricAvailabilityStatus.unavailable,
              calories: MetricAvailabilityStatus.partialEstimate,
              maxSpeed: MetricAvailabilityStatus.unavailable,
            ),
            weightKgUsed: 60,
            weightProvenance: WeightProvenance.userProfile,
            energyBasis: EnergyBasis.grossCompendium2024_1kcalPerKgH,
            metCodeUsed: '17190',
            metValueUsed: 3.5,
          );

      for (final (sources, en, vi)
          in <(List<MovingSupportSource>, String, String)>[
            (
              [MovingSupportSource.gpsAcceptedEdgeTicks],
              'Supported GPS portion only',
              'Chỉ phần GPS đủ dữ liệu',
            ),
            (
              [MovingSupportSource.nativePedometerGait],
              'Supported step portion only',
              'Chỉ tính phần có bước chân hợp lệ',
            ),
            (
              [MovingSupportSource.oakEstimatedPositiveIntervals],
              'Supported step portion only',
              'Chỉ tính phần có bước chân hợp lệ',
            ),
            (
              [MovingSupportSource.legacyStepTickerHeuristic],
              'Supported step portion only',
              'Chỉ tính phần có bước chân hợp lệ',
            ),
            (
              [
                MovingSupportSource.gpsAcceptedEdgeTicks,
                MovingSupportSource.nativePedometerGait,
              ],
              'Supported active portion only',
              'Chỉ tính phần vận động hợp lệ',
            ),
            (
              [MovingSupportSource.none],
              'Supported active portion only',
              'Chỉ tính phần vận động hợp lệ',
            ),
          ]) {
        for (final language in AppLanguage.values) {
          final result = resolveCaloriesMetric(
            caloriesKcal: 12,
            distanceKm: .05,
            coverage: coverageFor(sources),
            isMalformed: false,
            usesRecordedGps: false,
            lang: language,
          );
          expect(result.value, '~12');
          expect(result.subtitle, language == AppLanguage.en ? en : vi);
        }
      }
      expect(
        resolveCaloriesMetric(
          caloriesKcal: 0,
          distanceKm: null,
          coverage: null,
          isMalformed: false,
          usesRecordedGps: false,
          lang: AppLanguage.en,
        ).value,
        '—',
      );
    },
  );

  testWidgets('partial GPS calories retain scope and sub-kcal display', (
    tester,
  ) async {
    final coverage = MeasurementCoverage(
      elapsedActiveMs: 60000,
      manualPausedMs: 0,
      supportedMovingMs: 30000,
      confirmedStationaryMs: 0,
      unknownActiveMs: 30000,
      coverageCompleteness: CoverageCompleteness.partial,
      movingAvailability: MovingAvailability.partial,
      movingSupportSources: [MovingSupportSource.gpsAcceptedEdgeTicks],
      stationaryEvidenceBasis: StationaryEvidenceBasis.none,
      clockBasis: const CoverageClockBasis(
        captureClockMapping: CaptureClockMapping.compatibleUtcWall,
        wallClockReversalObserved: false,
      ),
      distanceTimeAlignment: DistanceTimeAlignment.unalignedPartialOrAggregate,
      metricAvailability: const CoverageMetricAvailability(
        distance: MetricAvailabilityStatus.available,
        avgSpeed: MetricAvailabilityStatus.available,
        avgPace: MetricAvailabilityStatus.available,
        movingSpeed: MetricAvailabilityStatus.unavailable,
        movingPace: MetricAvailabilityStatus.unavailable,
        cadence: MetricAvailabilityStatus.unavailable,
        calories: MetricAvailabilityStatus.partialEstimate,
        maxSpeed: MetricAvailabilityStatus.unavailable,
      ),
      weightKgUsed: 60,
      weightProvenance: WeightProvenance.userProfile,
      energyBasis: EnergyBasis.grossCompendium2024_1kcalPerKgH,
      metCodeUsed: '17190',
      metValueUsed: 3.5,
    );
    for (final (kcal, value) in [(0, '<1'), (12, '~12')]) {
      await tester.pumpWidget(
        buildTestable(
          KineticSummaryTelemetryGrid(
            activityType: 'walking',
            durationSeconds: 60,
            movingTimeSeconds: 30,
            avgSpeedKmh: 3,
            calories: kcal,
            steps: 20,
            coverage: coverage,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        ),
      );
      expect(find.text(value), findsOneWidget);
      expect(find.text('Supported GPS portion only'), findsOneWidget);
    }
    final workout = WorkoutSession(
      id: 'partial',
      userId: 'owner',
      activityType: 'walking',
      startedAt: DateTime(2026),
      endedAt: DateTime(2026).add(const Duration(minutes: 1)),
      durationSec: 60,
      movingTimeSec: 30,
      distanceKm: .05,
      steps: 20,
      avgSpeedKmh: 3,
      caloriesKcal: .2,
      mode: 'outdoor',
      createdAt: DateTime(2026),
      routeMatchMetricsJson: jsonEncode({'coverage': coverage.toJson()}),
    );
    final detail = WorkoutTelemetryResolver.fromSession(
      workout,
      useMetricUnits: true,
      currentLang: AppLanguage.en,
    );
    expect(detail.caloriesValue, '<1');
    expect(detail.caloriesSubtitle, 'Supported GPS portion only');
  });

  testWidgets(
    'observed sensor subtitle does not replace accepted steps or cadence',
    (tester) async {
      await tester.pumpWidget(
        buildTestable(
          const KineticSummaryTelemetryGrid(
            activityType: 'walking',
            durationSeconds: 60,
            movingTimeSeconds: 60,
            avgSpeedKmh: 3,
            calories: 3,
            steps: 10,
            sensorObservedSteps: 24,
            supportedCadenceSpm: 10,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        ),
      );
      expect(find.text('10'), findsOneWidget);
      expect(find.textContaining('Sensor steps: 24'), findsOneWidget);
      expect(find.textContaining('10 spm'), findsOneWidget);
    },
  );

  testWidgets('summary screen passes raw observations only in field mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workoutProvider('sensor-summary').overrideWith((_) async => null),
          currentUserIdProvider.overrideWithValue('owner'),
          appConnectionProvider.overrideWith((_) => Stream.value(false)),
          appLanguageProvider.overrideWith(
            (_) => _MockLanguageNotifier(AppLanguage.en),
          ),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
        ],
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const WorkoutSummaryScreen(
            expectedUserId: 'owner',
            sessionId: 'sensor-summary',
            activityType: 'walking',
            trackingMode: 'indoor',
            durationSeconds: 60,
            movingTimeSeconds: 60,
            distanceMeters: 50,
            avgSpeedKmh: 3,
            calories: 3,
            steps: 10,
            routeMatchMetricsJson:
                '{"motion_validation":{"accepted_steps":10,"rejected_steps":8,"uncertain_steps":6}}',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Sensor steps: 24'),
      kFieldBenchmarkMode ? findsOneWidget : findsNothing,
    );
    expect(find.text('10'), findsOneWidget);
  });
  testWidgets(
    'summary keeps distance and metrics in one card at every layout',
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
                    workoutProvider(
                      'unified-summary',
                    ).overrideWith((_) async => null),
                    currentUserIdProvider.overrideWithValue('owner'),
                    appConnectionProvider.overrideWith(
                      (_) => Stream.value(false),
                    ),
                    appLanguageProvider.overrideWith(
                      (_) => _MockLanguageNotifier(language),
                    ),
                    metricUnitsPreferenceProvider.overrideWith(
                      (_) async => true,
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
                    home: const WorkoutSummaryScreen(
                      expectedUserId: 'owner',
                      sessionId: 'unified-summary',
                      activityType: 'running',
                      trackingMode: 'outdoor',
                      durationSeconds: 3600,
                      movingTimeSeconds: 3400,
                      distanceMeters: 10500,
                      avgSpeedKmh: 10.5,
                      calories: 680,
                      steps: 8500,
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

  testWidgets('Summary hides hero quality for every validity and layout', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          workoutProvider('matrix').overrideWith((_) async => null),
          currentUserIdProvider.overrideWithValue('owner'),
          appConnectionProvider.overrideWith((_) => Stream.value(false)),
          metricUnitsPreferenceProvider.overrideWith((_) async => true),
        ],
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const WorkoutSummaryScreen(
            expectedUserId: 'owner',
            sessionId: 'matrix',
            activityType: 'walking',
            trackingMode: 'indoor',
            durationSeconds: 60,
            movingTimeSeconds: 60,
            distanceMeters: 100,
            avgSpeedKmh: 6,
            calories: 4,
            steps: 100,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final base = tester.widget<WorkoutSummaryBody>(
      find.byType(WorkoutSummaryBody),
    );
    final controller = ScrollController();
    addTearDown(controller.dispose);
    for (final split in [false, true]) {
      tester.view.physicalSize = split
          ? const Size(1024, 768)
          : const Size(390, 844);
      for (final lang in [AppLanguage.en, AppLanguage.vi]) {
        for (final validity in WorkoutValidityFlag.values) {
          await tester.pumpWidget(
            MaterialApp(
              theme: KineticTheme.darkTheme,
              home: Scaffold(
                body: WorkoutSummaryBody(
                  scrollController: controller,
                  onSecondaryScroll: (_) => false,
                  sessionId: base.sessionId,
                  activityType: base.activityType,
                  trackingMode: base.trackingMode,
                  durationSeconds: base.durationSeconds,
                  movingTimeSeconds: base.movingTimeSeconds,
                  distanceKm: base.distanceKm,
                  avgSpeedKmh: base.avgSpeedKmh,
                  calories: base.calories,
                  steps: base.steps,
                  validityFlag: validity,
                  routePoints: base.routePoints,
                  routeSegments: base.routeSegments,
                  lapSplits: base.lapSplits,
                  isSynced: base.isSynced,
                  measurement: base.measurement,
                  usesRecordedGps: base.usesRecordedGps,
                  telemetry: base.telemetry,
                  currentLang: lang,
                  useMetricUnits: true,
                  isSplit: split,
                  horizontalPadding: 16,
                  topInset: 0,
                  onBackToHome: () {},
                  onShare: () {},
                  onViewDetails: () {},
                  onOpenFullMap: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final hero = find.byType(KineticSummaryHeroDistance);
          expect(hero, findsOneWidget);
          expect(
            find.descendant(
              of: hero,
              matching: find.byKey(
                const ValueKey('summary-hero-validity-badge'),
              ),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: hero,
              matching: find.text(workoutValidityLabel(validity, lang)),
            ),
            findsNothing,
          );
          final explanation = workoutRouteQualityExplanation(validity, lang);
          if (explanation.isNotEmpty) {
            expect(
              find.descendant(of: hero, matching: find.text(explanation)),
              findsNothing,
            );
          }
          expect(
            tester.takeException(),
            isNull,
            reason: '$split $lang $validity',
          );
        }
      }
    }
  });

  group('KineticSummaryHeader Widget Tests', () {
    testWidgets(
      'renders running activity name and triggers back/share callbacks',
      (tester) async {
        bool backTapped = false;
        bool shareTapped = false;

        await tester.pumpWidget(
          buildTestable(
            KineticSummaryHeader(
              activityType: 'running',
              trackingMode: 'outdoor',
              currentLang: AppLanguage.vi,
              onBackToHome: () => backTapped = true,
              onShare: () => shareTapped = true,
            ),
          ),
        );

        // AETRON TELEMETRY is removed for cleaner title
        expect(find.text('AETRON TELEMETRY'), findsNothing);
        expect(find.text('Tóm tắt buổi tập'), findsOneWidget);
        expect(find.text('Chạy bộ'), findsOneWidget);
        // GPS Ngoài trời is now removed
        expect(find.text('GPS Ngoài trời'), findsNothing);

        await tester.tap(
          find.byIcon(BladeIcon.iconDataFor(BladeIconName.chevL)),
        );
        await tester.pump();
        expect(backTapped, isTrue);

        await tester.tap(
          find.byIcon(BladeIcon.iconDataFor(BladeIconName.share)),
        );
        await tester.pump();
        expect(shareTapped, isTrue);
      },
    );

    testWidgets('renders cycling and omits mode badge', (tester) async {
      await tester.pumpWidget(
        buildTestable(
          KineticSummaryHeader(
            activityType: 'cycling',
            trackingMode: 'indoor',
            currentLang: AppLanguage.en,
            onBackToHome: () {},
            onShare: () {},
          ),
        ),
      );

      expect(find.text('Cycling'), findsOneWidget);
      expect(find.text('Indoor Pedometer'), findsNothing);
      expect(find.byIcon(Icons.directions_bike_rounded), findsOneWidget);
    });

    testWidgets('omits share button when onShare is null', (tester) async {
      await tester.pumpWidget(
        buildTestable(
          KineticSummaryHeader(
            activityType: 'walking',
            currentLang: AppLanguage.vi,
            onBackToHome: () {},
          ),
        ),
      );

      expect(
        find.byIcon(BladeIcon.iconDataFor(BladeIconName.share)),
        findsNothing,
      );
    });
  });

  testWidgets(
    'embedded hero preserves unavailable reasons and accessible quality',
    (tester) async {
      final semantics = tester.ensureSemantics();
      for (final language in AppLanguage.values) {
        for (final validity in [
          WorkoutValidityFlag.partial,
          WorkoutValidityFlag.unverified,
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: KineticTheme.darkTheme,
              home: MediaQuery(
                data: const MediaQueryData(
                  highContrast: true,
                  textScaler: TextScaler.linear(2),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: KineticSummaryTelemetryGrid(
                      activityType: 'walking',
                      durationSeconds: 60,
                      movingTimeSeconds: 0,
                      avgSpeedKmh: 0,
                      calories: 0,
                      steps: 0,
                      useMetricUnits: true,
                      currentLang: language,
                      heroHeader: KineticSummaryHeroDistance(
                        distanceKm: 0,
                        useMetricUnits: true,
                        currentLang: language,
                        validityFlag: validity,
                        trackingMode: 'indoor',
                        distanceAvailability:
                            MetricAvailabilityStatus.unavailable,
                        embedded: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final hero = find.byType(KineticSummaryHeroDistance);
          expect(find.byType(KineticCard), findsOneWidget);
          expect(
            find.descendant(of: hero, matching: find.text('KM')),
            findsNothing,
          );
          expect(
            find.descendant(
              of: hero,
              matching: find.text(kMissingMetricSymbol),
            ),
            findsOneWidget,
          );
          expect(
            find.text(workoutRouteQualityExplanation(validity, language)),
            findsOneWidget,
          );
          expect(
            find.text(
              language == AppLanguage.vi
                  ? 'Buổi tập trong nhà không dùng GPS'
                  : 'Indoor session without GPS',
            ),
            findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(missingMetricSemanticsLabel(language)),
            findsWidgets,
          );
          expect(
            find.byKey(const ValueKey('summary-hero-validity-badge')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
      }
      semantics.dispose();
    },
  );

  group('KineticSummaryHeroDistance Widget Tests', () {
    testWidgets(
      'renders distance value and verified status without headlines',
      (tester) async {
        await tester.pumpWidget(
          buildTestable(
            const KineticSummaryHeroDistance(
              distanceKm: 12.45,
              activityType: 'running',
              useMetricUnits: true,
              validityFlag: WorkoutValidityFlag.verified,
              currentLang: AppLanguage.vi,
            ),
          ),
        );

        // Count-up animation runs 450ms — pump through it to the final value.
        await tester.pump(const Duration(milliseconds: 450));

        expect(find.byType(KineticCard), findsOneWidget);
        expect(find.text('12.45'), findsOneWidget);
        expect(find.text('KM'), findsOneWidget);
        expect(find.text('Hoàn thành xuất sắc'), findsOneWidget);
        expect(find.text('GPS đã xác minh'), findsNothing);
        expect(find.text('Cảm biến nội suy'), findsNothing);
        expect(find.text('Bước đi vững chãi và đều đặn!'), findsNothing);
      },
    );

    testWidgets('converts to miles when useMetricUnits is false', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestable(
          const KineticSummaryHeroDistance(
            distanceKm: 10.0,
            activityType: 'walking',
            useMetricUnits: false,
            validityFlag: WorkoutValidityFlag.unverified,
            currentLang: AppLanguage.en,
          ),
        ),
      );

      // Count-up animation runs 450ms — pump through it to the final value.
      await tester.pump(const Duration(milliseconds: 450));

      // 10 km * 0.621371 = 6.21 mi
      expect(find.text('6.21'), findsOneWidget);
      expect(find.text('MI'), findsOneWidget);
      expect(find.text('GPS calibrated'), findsNothing);
      expect(find.text('Sensor interpolated'), findsNothing);
      expect(find.text('Bước đi vững chãi và đều đặn!'), findsNothing);
    });
  });

  testWidgets(
    'shows a quality note only for incomplete or unverified measurements',
    (tester) async {
      const explanations = {
        WorkoutValidityFlag.partial: 'Some measurements are incomplete.',
        WorkoutValidityFlag.unverified: 'Measurements could not be confirmed.',
      };
      for (final entry in explanations.entries) {
        await tester.pumpWidget(
          buildTestable(
            KineticSummaryHeroDistance(
              distanceKm: 1,
              activityType: 'cycling',
              useMetricUnits: true,
              validityFlag: entry.key,
              currentLang: AppLanguage.en,
            ),
          ),
        );
        expect(find.text(entry.value), findsOneWidget);
      }
    },
  );

  testWidgets(
    'verified measurements show no quality disclaimer in either language',
    (tester) async {
      for (final language in AppLanguage.values) {
        expect(
          workoutRouteQualityExplanation(
            WorkoutValidityFlag.verified,
            language,
          ),
          isEmpty,
        );
        await tester.pumpWidget(
          buildTestable(
            KineticSummaryHeroDistance(
              distanceKm: 1,
              activityType: 'cycling',
              useMetricUnits: true,
              validityFlag: WorkoutValidityFlag.verified,
              currentLang: language,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1.00'), findsOneWidget);
        expect(find.text('KM'), findsOneWidget);
        expect(find.textContaining('unverified'), findsNothing);
        expect(find.textContaining('chưa xác thực'), findsNothing);
        expect(find.text(''), findsNothing);
      }
    },
  );

  testWidgets(
    'Vietnamese quality notes stay concise for partial and unverified measurements',
    (tester) async {
      for (final (flag, note) in [
        (WorkoutValidityFlag.partial, 'Một số chỉ số chưa đầy đủ.'),
        (WorkoutValidityFlag.unverified, 'Chưa thể xác nhận các chỉ số.'),
      ]) {
        await tester.pumpWidget(
          buildTestable(
            KineticSummaryHeroDistance(
              distanceKm: 1,
              activityType: 'walking',
              useMetricUnits: true,
              validityFlag: flag,
              currentLang: AppLanguage.vi,
            ),
          ),
        );
        expect(find.text(note), findsOneWidget);
      }
    },
  );

  testWidgets('Cycling summary splits show speed in the selected units', (
    tester,
  ) async {
    for (final (metric, label) in [(true, '30 km/h'), (false, '19 mph')]) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(metric),
          overrides: [
            workoutProvider(
              'cycling-split-test',
            ).overrideWith((_) async => null),
            currentUserIdProvider.overrideWithValue('owner'),
            appConnectionProvider.overrideWith((_) => Stream.value(false)),
            appLanguageProvider.overrideWith(
              (_) => _MockLanguageNotifier(AppLanguage.en),
            ),
            metricUnitsPreferenceProvider.overrideWith((_) async => metric),
          ],
          child: MaterialApp(
            theme: KineticTheme.lightTheme,
            home: const WorkoutSummaryScreen(
              expectedUserId: 'owner',
              sessionId: 'cycling-split-test',
              activityType: 'cycling',
              trackingMode: 'outdoor',
              durationSeconds: 60,
              movingTimeSeconds: 60,
              distanceMeters: 500,
              avgSpeedKmh: 30,
              calories: 0,
              lapSplits: [
                WorkoutLapSplit(
                  index: 1,
                  distanceKm: .5,
                  durationSeconds: 60,
                  paceMinPerKm: 2,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(KineticSummarySplitsCard));
      expect(find.text('1 split'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(KineticSummarySplitsCard),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(KineticSummarySplitsCard),
          matching: find.textContaining('/km'),
        ),
        findsNothing,
      );
    }
  });

  testWidgets('a cycling split with unavailable speed cannot show as fastest', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildTestable(
        const KineticSummarySplitsCard(
          lapSplits: [
            WorkoutLapSplit(
              index: 1,
              distanceKm: 1,
              durationSeconds: 120,
              paceMinPerKm: 2,
            ),
            WorkoutLapSplit(
              index: 2,
              distanceKm: 1,
              durationSeconds: 0,
              paceMinPerKm: 1,
            ),
          ],
          useMetricUnits: true,
          currentLang: AppLanguage.en,
          showSpeed: true,
        ),
      ),
    );
    final bars = tester.widgetList<FractionallySizedBox>(
      find.byType(FractionallySizedBox),
    );
    expect(bars.map((bar) => bar.widthFactor), [1.0, 0.2]);
    expect(find.text('Fastest'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('summary telemetry fits narrow large text', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 800),
            textScaler: TextScaler.linear(2),
          ),
          child: const Scaffold(
            body: SingleChildScrollView(
              child: KineticSummaryTelemetryGrid(
                activityType: 'running',
                durationSeconds: 3600,
                movingTimeSeconds: 3000,
                avgSpeedKmh: 10,
                distanceKm: 10,
                calories: 500,
                steps: 8000,
                useMetricUnits: true,
                currentLang: AppLanguage.vi,
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(KineticSummaryTelemetryGrid), findsOneWidget);
  });

  group('KineticSummaryTelemetryGrid Widget Tests', () {
    testWidgets(
      'renders moving time, pace, calories, and cadence for running',
      (tester) async {
        await tester.pumpWidget(
          buildTestable(
            const KineticSummaryTelemetryGrid(
              activityType: 'running',
              durationSeconds: 1800,
              movingTimeSeconds: 1750,
              avgSpeedKmh: 10.0,
              calories: 320,
              steps: 4200,
              useMetricUnits: true,
              currentLang: AppLanguage.vi,
            ),
          ),
        );

        expect(find.text('Thời gian di chuyển'), findsOneWidget);
        expect(find.text('Nhịp độ TB'), findsOneWidget);
        expect(find.text('Calo'), findsOneWidget);
        expect(find.text('320'), findsOneWidget);
        expect(find.text('Số bước'), findsOneWidget);
        expect(find.text('4,200'), findsOneWidget);
      },
    );

    testWidgets('shows max speed and hides steps for cycling', (tester) async {
      await tester.pumpWidget(
        buildTestable(
          const KineticSummaryTelemetryGrid(
            activityType: 'cycling',
            durationSeconds: 3600,
            movingTimeSeconds: 3600,
            avgSpeedKmh: 25.0,
            calories: 600,
            steps: 0,
            useMetricUnits: true,
            currentLang: AppLanguage.vi,
          ),
        ),
      );

      expect(find.text('Tốc độ TB'), findsOneWidget);
      expect(find.text('25.0'), findsOneWidget);
      expect(find.text('km/h'), findsWidgets);
      expect(find.text('Thời gian di chuyển'), findsOneWidget);
      expect(find.text('1h 0m'), findsOneWidget);
      expect(find.text('Vận tốc tối đa'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
      expect(find.text('Số bước'), findsNothing);

      await tester.pumpWidget(
        buildTestable(
          const KineticSummaryTelemetryGrid(
            activityType: 'cycling',
            durationSeconds: 3600,
            movingTimeSeconds: 3600,
            avgSpeedKmh: 25.0,
            maxSpeedKmh: 38.5,
            calories: 600,
            steps: 0,
            useMetricUnits: true,
            currentLang: AppLanguage.vi,
          ),
        ),
      );
      expect(find.text('Vận tốc tối đa'), findsOneWidget);
      expect(find.text('38.5'), findsOneWidget);
      expect(find.text('km/h'), findsNWidgets(2));
    });
  });

  group('KineticSummarySplitsCard Widget Tests', () {
    testWidgets('highlights the fastest split lap with badge', (tester) async {
      final splits = [
        const WorkoutLapSplit(
          index: 1,
          distanceKm: 1.0,
          durationSeconds: 340,
          paceMinPerKm: 5.67,
        ),
        const WorkoutLapSplit(
          index: 2,
          distanceKm: 1.0,
          durationSeconds: 300,
          paceMinPerKm: 5.0, // Fastest
        ),
        const WorkoutLapSplit(
          index: 3,
          distanceKm: 1.0,
          durationSeconds: 320,
          paceMinPerKm: 5.33,
        ),
      ];

      await tester.pumpWidget(
        buildTestable(
          KineticSummarySplitsCard(
            lapSplits: splits,
            useMetricUnits: true,
            currentLang: AppLanguage.vi,
          ),
        ),
      );

      expect(find.text('Phân tách cự ly'), findsOneWidget);
      expect(find.text('3 chặng'), findsOneWidget);
      expect(find.text('Km 1'), findsOneWidget);
      expect(find.text('Km 2'), findsOneWidget);
      expect(find.text('Km 3'), findsOneWidget);
      expect(find.text('Nhanh nhất'), findsOneWidget);
    });
  });

  group('KineticSummaryActionDock Widget Tests', () {
    testWidgets('fires action callbacks on press', (tester) async {
      bool sharePressed = false;
      bool donePressed = false;
      bool detailsPressed = false;

      await tester.pumpWidget(
        buildTestable(
          KineticSummaryActionDock(
            currentLang: AppLanguage.vi,
            onShare: () => sharePressed = true,
            onDone: () => donePressed = true,
            onViewDetails: () => detailsPressed = true,
          ),
        ),
      );

      await tester.tap(find.text('Chia sẻ buổi tập'));
      await tester.pump();
      expect(sharePressed, isTrue);

      await tester.tap(find.text('Hoàn thành'));
      await tester.pump();
      expect(donePressed, isTrue);

      await tester.tap(find.text('Xem chi tiết buổi tập'));
      await tester.pump();
      expect(detailsPressed, isTrue);
    });
  });

  group('Full WorkoutSummaryScreen Widget Test', () {
    test(
      'prefers the explicit measured singleton over the legacy flat route',
      () {
        const start = LatLng(10.7769, 106.7009);
        const middle = LatLng(10.7775, 106.7016);
        const finish = LatLng(10.7782, 106.7024);
        const completeRoute = [start, middle, finish];

        final preview = resolveWorkoutSummaryRoutePreview(
          routePoints: completeRoute,
          routeSegments: const [
            [start],
          ],
        );

        expect(preview.points, [start]);
        expect(preview.segments, [
          [start],
        ]);
      },
    );

    test('does not join distinct singleton segments in the summary', () {
      const first = LatLng(10.7769, 106.7009);
      const second = LatLng(10.7775, 106.7016);
      final preview = resolveWorkoutSummaryRoutePreview(
        routePoints: const [first, second],
        routeSegments: const [
          <LatLng>[first],
          <LatLng>[second],
        ],
      );
      expect(preview.segments, const [
        <LatLng>[first],
        <LatLng>[second],
      ]);
    });

    testWidgets('root summary returns to registered main route', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workoutProvider('root-summary').overrideWith((_) async => null),
            currentUserIdProvider.overrideWithValue('owner'),
            appConnectionProvider.overrideWith((_) => Stream.value(false)),
            appLanguageProvider.overrideWith(
              (ref) => _MockLanguageNotifier(AppLanguage.en),
            ),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            routes: {
              AppRouteNames.main: (_) =>
                  const Scaffold(body: Text('main route fixture')),
            },
            home: const WorkoutSummaryScreen(
              expectedUserId: 'owner',
              sessionId: 'root-summary',
              activityType: 'running',
              trackingMode: 'indoor',
              durationSeconds: 60,
              movingTimeSeconds: 60,
              distanceMeters: 100,
              avgSpeedKmh: 6,
              calories: 10,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        Navigator.of(
          tester.element(find.byType(WorkoutSummaryScreen)),
        ).canPop(),
        isFalse,
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('main route fixture'), findsOneWidget);
      expect(find.byType(WorkoutSummaryScreen), findsNothing);
    });

    testWidgets('renders all summary sections in dark mode', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workoutProvider('test-session-123').overrideWith((_) async => null),
            currentUserIdProvider.overrideWithValue('owner'),
            appConnectionProvider.overrideWith((_) => Stream.value(false)),
            appLanguageProvider.overrideWith(
              (ref) => _MockLanguageNotifier(AppLanguage.vi),
            ),
            metricUnitsPreferenceProvider.overrideWith((ref) async => true),
          ],
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const WorkoutSummaryScreen(
              expectedUserId: 'owner',
              sessionId: 'test-session-123',
              activityType: 'running',
              trackingMode: 'outdoor',
              durationSeconds: 1920,
              movingTimeSeconds: 1800,
              distanceMeters: 5200,
              gpsAnalysis: WorkoutGpsAnalysis(validDistanceKm: 4.9),
              avgSpeedKmh: 10.4,
              calories: 360,
              steps: 4320,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // AETRON TELEMETRY is removed
      expect(find.text('AETRON TELEMETRY'), findsNothing);
      expect(find.text('Tóm tắt buổi tập'), findsOneWidget);
      expect(
        find.text('Đang kiểm tra điều kiện tính mục tiêu.'),
        findsOneWidget,
      );
      expect(find.text('Đã ghi: 5,20 km · Được tính: 0,00 km'), findsNothing);
      expect(find.text('Chạy bộ'), findsOneWidget);
      // GPS Ngoài trời is removed
      expect(find.text('GPS Ngoài trời'), findsNothing);
      expect(find.text('5.20'), findsOneWidget);
      expect(find.text('KM'), findsOneWidget);
      // Subtitle headlines are removed
      expect(find.text('Bước đi vững chãi và đều đặn!'), findsNothing);
      expect(find.text('Thời gian di chuyển'), findsOneWidget);
      expect(find.text('360'), findsOneWidget);
      // Exactly 1 share button on the screen (the prominent action dock button)
      expect(find.text('Chia sẻ buổi tập'), findsOneWidget);
      expect(
        find.byIcon(BladeIcon.iconDataFor(BladeIconName.share)),
        findsOneWidget,
      );
      expect(find.text('Hoàn thành'), findsOneWidget);
      expect(find.text('Xem chi tiết buổi tập'), findsOneWidget);
    });
  });
}
