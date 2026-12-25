import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_metrics_formatter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/running_programs_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/guided_program_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_integrated_pills.dart';
import 'package:flutter/material.dart';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_adaptive_layouts.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_layout_config.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_bottom_panel.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_control_orbs.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_tile_layers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_split_pane_layout.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_tabletop_layout.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
  tearDownAll(() => Supabase.instance.dispose());
  final program = RunningProgramsScreen.programs.first;
  final step = program.steps.first;
  RecordLayoutConfig makeConfig({bool large = false, VoidCallback? onSkip}) {
    void noop() {}
    return RecordLayoutConfig(
      activityType: 'running',
      currentLang: AppLanguage.vi,
      useMetricUnits: true,
      isPreparing: false,
      isLargeMetricsMode: large,
      isLocked: false,
      hasTileError: false,
      activeToastSplit: null,
      activeToastPrevSplit: null,
      guidedProgram: program,
      guidedStepIndex: 0,
      stepElapsedSeconds: 20,
      isGuidedProgramCompleted: false,
      workoutTarget: null,
      onToggleMetricsMode: noop,
      onExpandMetrics: noop,
      onCollapseMetrics: noop,
      onLocatePressed: noop,
      onTileErrorChanged: (_) {},
      onDismissToast: noop,
      onSkipStep: onSkip ?? noop,
      onPauseResume: (_) {},
      onStop: noop,
      onToggleLock: noop,
    );
  }

  for (final size in [
    const Size(375, 667),
    const Size(390, 844),
    const Size(430, 932),
  ]) {
    for (final scale in [1.35, 1.5]) {
      testWidgets('compact plan shows target at $size scale $scale', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: GuidedProgramHud(
                  program: program,
                  currentStepIndex: 0,
                  stepRemainingSeconds: 280,
                  stepElapsedSeconds: 20,
                  currentPaceMinSecKm: 660,
                  currentLang: AppLanguage.vi,
                  onSkipStep: () {},
                  compact: true,
                ),
              ),
            ),
          ),
        );
        expect(
          find.textContaining(formatStepPaceRange(step, useMetric: true)),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
  for (final metric in [true, false]) {
    for (final compact in [true, false]) {
      testWidgets('guided pace units metric $metric compact $compact', (
        tester,
      ) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              metricUnitsPreferenceProvider.overrideWith((_) async => metric),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: GuidedProgramHud(
                  program: program,
                  currentStepIndex: 0,
                  stepRemainingSeconds: 280,
                  stepElapsedSeconds: 20,
                  currentPaceMinSecKm: 660,
                  currentLang: AppLanguage.en,
                  onSkipStep: () {},
                  compact: compact,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          find.textContaining(formatStepPaceRange(step, useMetric: metric)),
          findsOneWidget,
        );
      });
    }
  }
  testWidgets('integrated plan displays imperial pace', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          metricUnitsPreferenceProvider.overrideWith((_) async => false),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: RecordIntegratedProgramPill(
              step: step,
              stepIndex: 0,
              totalSteps: program.steps.length,
              stepRemainingSeconds: 280,
              isVi: false,
              onSkipStep: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.textContaining(formatStepPaceRange(step, useMetric: false)),
      findsOneWidget,
    );
  });
  testWidgets('large metrics plan shows target pace', (tester) async {
    var skips = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecordIntegratedProgramPill(
            step: step,
            stepIndex: 0,
            totalSteps: program.steps.length,
            stepRemainingSeconds: 280,
            isVi: true,
            onSkipStep: () => skips++,
          ),
        ),
      ),
    );
    expect(
      find.textContaining(formatStepPaceRange(step, useMetric: true)),
      findsOneWidget,
    );
    expect(find.byType(KineticProgressTrack), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Bỏ qua hiệp hiện tại'));
    expect(skips, 1);
  });
  for (final size in [
    const Size(375, 667),
    const Size(390, 844),
    const Size(430, 932),
  ]) {
    for (final language in [AppLanguage.vi, AppLanguage.en]) {
      for (final scale in [1.0, 1.35, 1.5]) {
        for (final large in [false, true]) {
          testWidgets(
            'record geometry $size $language scale $scale large $large',
            (tester) async {
              SharedPreferences.setMockInitialValues({});
              tester.view.physicalSize = size;
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              void noop() {}
              final config = RecordLayoutConfig(
                activityType: 'running',
                currentLang: language,
                useMetricUnits: true,
                isPreparing: false,
                isLargeMetricsMode: large,
                isLocked: false,
                hasTileError: false,
                activeToastSplit: null,
                activeToastPrevSplit: null,
                guidedProgram: program,
                guidedStepIndex: 0,
                stepElapsedSeconds: 20,
                isGuidedProgramCompleted: false,
                workoutTarget: null,
                onToggleMetricsMode: noop,
                onExpandMetrics: noop,
                onCollapseMetrics: noop,
                onLocatePressed: noop,
                onTileErrorChanged: (_) {},
                onDismissToast: noop,
                onSkipStep: noop,
                onPauseResume: (_) {},
                onStop: noop,
                onToggleLock: noop,
              );
              final safe = size.width == 375
                  ? const EdgeInsets.only(top: 20)
                  : const EdgeInsets.only(top: 47, bottom: 34);
              await tester.pumpWidget(
                ProviderScope(
                  child: MaterialApp(
                    home: MediaQuery(
                      data: MediaQueryData(
                        size: size,
                        padding: safe,
                        viewPadding: safe,
                        textScaler: TextScaler.linear(scale),
                      ),
                      child: Scaffold(
                        body: RecordCompactLayout(config: config),
                      ),
                    ),
                  ),
                ),
              );
              final firstTop = tester.getRect(find.byType(RecordTopBarLayer));
              final firstBottom = tester.getRect(
                find.byType(RecordBottomPanel),
              );
              final firstPlan = tester.getRect(
                large
                    ? find.byType(RecordIntegratedProgramPill)
                    : find.byType(GuidedProgramHud),
              );
              await tester.pump();
              expect(
                tester.getRect(
                  large
                      ? find.byType(RecordIntegratedProgramPill)
                      : find.byType(GuidedProgramHud),
                ),
                firstPlan,
              );
              expect(tester.getRect(find.byType(RecordTopBarLayer)), firstTop);
              expect(
                tester.getRect(find.byType(RecordBottomPanel)),
                firstBottom,
              );
              if (!large && scale == 1.0) {
                final orbs = tester.getRect(find.byType(MapControlOrbs));
                final north = tester.getCenter(
                  find.byType(MapDirectionCompass),
                );
                final tilt = tester.getCenter(find.byType(Map3DPerspectiveOrb));
                final layers = tester.getCenter(find.byType(MapLayerPickerOrb));
                expect(north.dx, closeTo(tilt.dx, 0.1));
                expect(tilt.dx, closeTo(layers.dx, 0.1));
                expect(north.dy, lessThan(tilt.dy));
                expect(tilt.dy, lessThan(layers.dy));
                expect(
                  orbs.height,
                  greaterThan(orbs.width),
                  reason: 'map controls must be vertical',
                );
              }
              final areas = [
                find.byType(RecordTopBarLayer),
                if (large)
                  find.byType(RecordIntegratedProgramPill)
                else
                  find.byType(GuidedProgramHud),
                find.byType(MapControlOrbs),
                find.byType(MapAttributionBadge),
                if (kFieldBenchmarkMode) find.byType(RecordFieldTrialLayer),
                find.byType(RecordBottomPanel),
              ];
              final viewport = Offset.zero & size;
              for (var i = 0; i < areas.length; i++) {
                expect(areas[i], findsOneWidget);
                final rect = tester.getRect(areas[i]);
                expect(
                  viewport.contains(rect.topLeft) &&
                      rect.right <= viewport.right &&
                      rect.bottom <= viewport.bottom,
                  isTrue,
                  reason: '${areas[i]} outside viewport: $rect',
                );
                for (var j = 0; j < i; j++) {
                  expect(
                    rect.overlaps(tester.getRect(areas[j])),
                    isFalse,
                    reason:
                        '${areas[i]} overlaps ${areas[j]}: $rect vs ${tester.getRect(areas[j])}',
                  );
                }
              }
              if (large) {
                final pill = find.byType(RecordIntegratedProgramPill);
                expect(
                  find.descendant(
                    of: pill,
                    matching: find.textContaining(
                      formatStepPaceRange(step, useMetric: true),
                    ),
                  ),
                  findsOneWidget,
                );
                expect(
                  find.descendant(
                    of: pill,
                    matching: find.byType(KineticProgressTrack),
                  ),
                  findsOneWidget,
                );
                expect(
                  find.descendant(
                    of: pill,
                    matching: find.bySemanticsLabel(
                      language == AppLanguage.vi
                          ? 'Bỏ qua hiệp hiện tại'
                          : 'Skip current step',
                    ),
                  ),
                  findsOneWidget,
                );
              }
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  }
  testWidgets(
    'landscape split keeps plan, map controls and attribution separate',
    (tester) async {
      const size = Size(844, 390);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(1.5),
              ),
              child: Scaffold(
                body: RecordSplitPaneLayout(config: makeConfig()),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final areas = [
        find.byType(RecordTopBarLayer),
        find.byType(GuidedProgramHud),
        find.byType(MapControlOrbs),
        find.byType(MapAttributionBadge),
        find.byType(RecordControlDockLayer),
        find.byType(RecordLocateLayer),
      ];
      for (var i = 0; i < areas.length; i++) {
        expect(areas[i], findsOneWidget);
        final rect = tester.getRect(areas[i]);
        expect(
          rect.left >= 0 &&
              rect.top >= 0 &&
              rect.right <= size.width &&
              rect.bottom <= size.height,
          isTrue,
          reason: '${areas[i]} outside viewport: $rect',
        );
        for (var j = 0; j < i; j++) {
          expect(
            rect.overlaps(tester.getRect(areas[j])),
            isFalse,
            reason:
                '${areas[i]} overlaps ${areas[j]}: $rect vs ${tester.getRect(areas[j])}',
          );
        }
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('empty map overlay passes drag to map', (tester) async {
    const size = Size(430, 932);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: size,
              padding: EdgeInsets.only(top: 47, bottom: 34),
              viewPadding: EdgeInsets.only(top: 47, bottom: 34),
            ),
            child: Scaffold(body: RecordCompactLayout(config: makeConfig())),
          ),
        ),
      ),
    );
    await tester.pump();
    final controller = tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!;
    final before = controller.camera.center;
    final hud = tester.getRect(find.byType(GuidedProgramHud));
    final bottom = tester.getRect(find.byType(RecordBottomPanel));
    final at = Offset(60, (hud.bottom + bottom.top) / 2);
    await tester.dragFrom(at, const Offset(80, 0));
    await tester.pump();
    expect(controller.camera.center, isNot(before));
    final was3D = tester
        .widget<Map3DPerspectiveOrb>(find.byType(Map3DPerspectiveOrb))
        .is3D;
    await tester.tap(find.byKey(const Key('map-3d-toggle-btn')));
    await tester.pump();
    expect(
      tester.widget<Map3DPerspectiveOrb>(find.byType(Map3DPerspectiveOrb)).is3D,
      isNot(was3D),
    );
    await tester.tap(find.byKey(const Key('map-layer-picker-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map-style-option-satellite')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'tabletop keeps the map attribution, plan and controls separate',
    (tester) async {
      const size = Size(430, 932);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: const TextScaler.linear(1.35),
                displayFeatures: [
                  DisplayFeature(
                    bounds: const Rect.fromLTWH(0, 466, 430, 0),
                    type: DisplayFeatureType.fold,
                    state: DisplayFeatureState.postureHalfOpened,
                  ),
                ],
              ),
              child: Scaffold(body: RecordTabletopLayout(config: makeConfig())),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.ensureVisible(find.byType(RecordIntegratedProgramPill));
      await tester.pump();
      final areas = [
        find.byType(RecordTopBarLayer),
        find.byType(MapAttributionBadge),
        find.byType(RecordIntegratedProgramPill),
        find.byType(RecordControlDockLayer),
      ];
      for (var i = 0; i < areas.length; i++) {
        expect(areas[i], findsOneWidget);
        final rect = tester.getRect(areas[i]);
        expect(
          rect.left >= 0 &&
              rect.top >= 0 &&
              rect.right <= size.width &&
              rect.bottom <= size.height,
          isTrue,
        );
        for (var j = 0; j < i; j++) {
          expect(
            rect.overlaps(tester.getRect(areas[j])),
            isFalse,
            reason: '${areas[i]} overlaps ${areas[j]}',
          );
        }
      }
      expect(tester.takeException(), isNull);
    },
  );
}
