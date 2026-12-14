import 'dart:io';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_target.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/workout_target_progress_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/live_unified_status_pill.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_live_dock_buttons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_control_dock.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/kinetic_live_metrics_hud.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/workout_3d_countdown_overlay.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void expectWholeWords(RenderParagraph paragraph) {
  final text = paragraph.text.toPlainText();
  for (final word in RegExp(r'\S+').allMatches(text)) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: word.start, extentOffset: word.end),
    );
    if (boxes.isNotEmpty) {
      for (final box in boxes) {
        expect(
          (box.top - boxes.first.top).abs(),
          lessThan(0.5),
          reason: word.group(0),
        );
      }
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('BeVietnamPro');
    for (final weight in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ]) {
      font.addFont(
        Future.value(
          ByteData.sublistView(
            await File('fonts/BeVietnamPro-$weight.ttf').readAsBytes(),
          ),
        ),
      );
    }
    await font.load();
    final metricFont = FontLoader('SpaceGrotesk');
    metricFont.addFont(rootBundle.load('fonts/SpaceGrotesk-Variable.ttf'));
    await metricFont.load();
  });
  testWidgets('target HUD fits narrow large text', (tester) async {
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
          child: Scaffold(
            body: WorkoutTargetProgressHud(
              target: const WorkoutTarget(
                type: WorkoutTargetType.distance,
                value: 10,
              ),
              distanceMeters: 1500,
              durationSeconds: 600,
              calories: 100,
              currentLang: AppLanguage.vi,
              accentColor: Colors.blue,
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(WorkoutTargetProgressHud), findsOneWidget);
  });

  testWidgets('decorative pulse respects reduced motion', (tester) async {
    Widget view(bool reduced, bool paused) => MaterialApp(
      theme: KineticTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Scaffold(
          body: KineticLiveTopBar(
            activityType: 'Walking',
            isOutdoor: true,
            isGpsWeak: false,
            isAutoPaused: false,
            isPaused: paused,
            isLargeMetricsMode: false,
            isVi: false,
            onToggleMetricsMode: () {},
            animateInTests: true,
          ),
        ),
      ),
    );
    double opacity() => tester
        .widget<FadeTransition>(
          find
              .descendant(
                of: find.byType(LiveUnifiedStatusPill),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is FadeTransition && widget.child is DecoratedBox,
                ),
              )
              .first,
        )
        .opacity
        .value;
    await tester.pumpWidget(view(true, false));
    final before = opacity();
    await tester.pump(const Duration(milliseconds: 450));
    expect(opacity(), before);
    await tester.pumpWidget(view(false, false));
    await tester.pump(const Duration(milliseconds: 100));
    final animated = opacity();
    await tester.pump(const Duration(milliseconds: 300));
    expect(opacity(), isNot(animated));
    await tester.pumpWidget(view(true, false));
    final stopped = opacity();
    await tester.pump(const Duration(milliseconds: 300));
    expect(opacity(), stopped);
    await tester.pumpWidget(view(false, true));
    final paused = opacity();
    await tester.pump(const Duration(milliseconds: 300));
    expect(opacity(), paused);
    await tester.pumpWidget(view(false, false));
    await tester.pump(const Duration(milliseconds: 100));
    final resumed = opacity();
    await tester.pump(const Duration(milliseconds: 300));
    expect(opacity(), isNot(resumed));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
  testWidgets('top bar exposes the current GPS source', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: KineticLiveTopBar(
            activityType: 'Walking',
            isOutdoor: true,
            isGpsWeak: false,
            isAutoPaused: false,
            isPaused: false,
            isLargeMetricsMode: false,
            isVi: false,
            onToggleMetricsMode: () {},
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('GPS Good'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('dock guards callbacks and preserves haptic semantics', (
    tester,
  ) async {
    final methods = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          methods.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final semantics = tester.ensureSemantics();
    var toggle = 0;
    var stop = 0;
    var lock = 0;
    Widget dock({
      required bool saving,
      required bool enabled,
      bool paused = true,
    }) => MaterialApp(
      theme: KineticTheme.darkTheme,
      home: Scaffold(
        body: KineticLiveControlDock(
          isPaused: paused,
          isLocked: false,
          isSaving: saving,
          canToggle: enabled,
          isVi: false,
          onPauseResume: () => toggle++,
          onStop: () => stop++,
          onToggleLock: () => lock++,
        ),
      ),
    );
    await tester.pumpWidget(dock(saving: false, enabled: false));
    expect(find.bySemanticsLabel('Resume workout'), findsOneWidget);
    expect(
      tester
          .widget<RecordDockCapsuleButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is RecordDockCapsuleButton &&
                  widget.semanticLabel == 'Resume workout',
            ),
          )
          .onTap,
      isNull,
    );
    await tester.tap(find.text('Finish'));
    await tester.tap(find.bySemanticsLabel('Lock screen'));
    expect(stop, 1);
    expect(lock, 1);
    expect(toggle, 0);
    expect(
      methods
          .where(
            (call) =>
                call.method == 'HapticFeedback.vibrate' &&
                call.arguments == 'HapticFeedbackType.heavyImpact',
          )
          .length,
      2,
    );
    await tester.pumpWidget(dock(saving: false, enabled: true));
    await tester.tap(find.text('Resume'));
    await tester.pumpWidget(dock(saving: false, enabled: true, paused: false));
    await tester.tap(find.text('Pause'));
    expect(toggle, 2);
    expect(
      methods
          .where(
            (call) =>
                call.method == 'HapticFeedback.vibrate' &&
                call.arguments == 'HapticFeedbackType.mediumImpact',
          )
          .length,
      2,
    );
    await tester.pumpWidget(dock(saving: true, enabled: false));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Saving'), findsOneWidget);
    await tester.tap(find.text('Saving'));
    expect(stop, 1);
    semantics.dispose();
  });
  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final isVi in [false, true]) {
        testWidgets(
          'saving label fits and prevents stop at $width $scale vi=$isVi',
          (tester) async {
            tester.view.physicalSize = Size(width, 844);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            var stops = 0;
            await tester.pumpWidget(
              MaterialApp(
                theme: KineticTheme.darkTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: Scaffold(
                  body: Align(
                    alignment: Alignment.bottomCenter,
                    child: KineticLiveControlDock(
                      isPaused: false,
                      isLocked: false,
                      isSaving: true,
                      canToggle: false,
                      isVi: isVi,
                      onPauseResume: () {},
                      onStop: () => stops++,
                      onToggleLock: () {},
                    ),
                  ),
                ),
              ),
            );
            final text = find.text(isVi ? 'Đang lưu' : 'Saving');
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(of: text, matching: find.byType(RichText)).first,
            );
            expect(paragraph.didExceedMaxLines, isFalse);
            expect(
              paragraph.size.height,
              greaterThanOrEqualTo(
                paragraph.getMinIntrinsicHeight(paragraph.size.width),
              ),
            );
            await tester.tap(text);
            expect(stops, 0);
          },
        );
        for (final paused in [false, true]) {
          testWidgets('action fits at $width $scale vi=$isVi paused=$paused', (
            tester,
          ) async {
            tester.view.physicalSize = Size(width, 844);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            var toggles = 0;
            await tester.pumpWidget(
              MaterialApp(
                theme: KineticTheme.darkTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: Scaffold(
                  body: Align(
                    alignment: Alignment.bottomCenter,
                    child: KineticLiveControlDock(
                      isPaused: paused,
                      isLocked: false,
                      isSaving: false,
                      canToggle: true,
                      isVi: isVi,
                      onPauseResume: () => toggles++,
                      onStop: () {},
                      onToggleLock: () {},
                    ),
                  ),
                ),
              ),
            );
            final label = paused
                ? (isVi ? 'Tiếp tục' : 'Resume')
                : (isVi ? 'Tạm dừng' : 'Pause');
            final paragraph = tester.renderObject<RenderParagraph>(
              find
                  .descendant(
                    of: find.text(label),
                    matching: find.byType(RichText),
                  )
                  .first,
            );
            expect(
              paragraph.size.height,
              greaterThanOrEqualTo(
                paragraph.getMinIntrinsicHeight(paragraph.size.width),
              ),
            );
            expect(paragraph.didExceedMaxLines, isFalse);
            expect(
              paragraph.size.width,
              greaterThanOrEqualTo(
                paragraph.getMinIntrinsicWidth(paragraph.size.height),
              ),
            );
            await tester.tap(find.text(label));
            expect(toggles, 1);
          });
        }
      }
    }
  }
  testWidgets('elapsed value is not elided at 390 and 200 percent', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const Scaffold(
          body: KineticMiniMetricsCard(
            distanceMeters: 8,
            durationSeconds: 4,
            speedKmh: 0,
            avgSpeedKmh: 0,
            calories: 0,
            activityType: 'Walking',
            useMetricUnits: true,
            isVi: false,
            statusText: 'Walking',
            gpsLabel: 'GPS',
            gpsColor: Colors.green,
          ),
        ),
      ),
    );
    final paragraph = tester.renderObject<RenderParagraph>(
      find
          .descendant(of: find.text('00:04'), matching: find.byType(RichText))
          .first,
    );
    expect(paragraph.didExceedMaxLines, isFalse);
  });
  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final isVi in [false, true]) {
        for (final large in [false, true]) {
          testWidgets(
            'metrics retain elapsed at $width $scale vi=$isVi large=$large',
            (tester) async {
              tester.view.physicalSize = Size(width, 844);
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              final Widget metrics = large
                  ? KineticLiveMetricsHud(
                      distanceMeters: 8,
                      durationSeconds: 4,
                      movingTimeSeconds: 4,
                      speedKmh: 0,
                      avgSpeedKmh: 0,
                      calories: 0,
                      stepCount: 10,
                      activityType: 'Walking',
                      useMetricUnits: true,
                      isVi: isVi,
                      isLargeMetricsMode: true,
                    )
                  : KineticMiniMetricsCard(
                      distanceMeters: 8,
                      durationSeconds: 4,
                      speedKmh: 0,
                      avgSpeedKmh: 0,
                      calories: 0,
                      activityType: 'Walking',
                      useMetricUnits: true,
                      isVi: isVi,
                      statusText: 'Walking',
                      gpsLabel: 'GPS',
                      gpsColor: Colors.green,
                    );
              await tester.pumpWidget(
                MaterialApp(
                  theme: KineticTheme.darkTheme,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: Scaffold(body: SingleChildScrollView(child: metrics)),
                ),
              );
              if (!large) {
                final card = find.byType(KineticMiniMetricsCard);
                for (final text in [
                  'Walking',
                  '00:04',
                  '0.01',
                  '--',
                  '0',
                  'kcal',
                  isVi ? 'Nhịp độ' : 'Pace',
                  width < 360 ? 'Cal' : (isVi ? 'Calo' : 'Calories'),
                ]) {
                  expect(
                    find.descendant(of: card, matching: find.text(text)),
                    findsOneWidget,
                    reason: '$text appears exactly once',
                  );
                }
                final paragraphs = find.descendant(
                  of: card,
                  matching: find.byType(RichText),
                );
                for (final element in paragraphs.evaluate()) {
                  final paragraph = element.renderObject as RenderParagraph;
                  expect(
                    paragraph.didExceedMaxLines,
                    isFalse,
                    reason: 'all card text stays readable',
                  );
                  expectWholeWords(paragraph);
                  expect(
                    paragraph.size.height,
                    greaterThanOrEqualTo(
                      paragraph.getMinIntrinsicHeight(paragraph.size.width),
                    ),
                  );
                }
              }
              if (large) {
                final hud = find.byType(KineticLiveMetricsHud);
                expect(find.text(isVi ? 'Bước chân' : 'Steps'), findsOneWidget);
                expect(
                  find.textContaining(
                    isVi ? 'Di chuyển: 00:04' : 'Moving: 00:04',
                  ),
                  findsOneWidget,
                );
                for (final element
                    in find
                        .descendant(of: hud, matching: find.byType(RichText))
                        .evaluate()) {
                  final paragraph = element.renderObject as RenderParagraph;
                  expect(
                    paragraph.didExceedMaxLines,
                    isFalse,
                    reason: paragraph.text.toPlainText(),
                  );
                  expectWholeWords(paragraph);
                  expect(
                    paragraph.size.height,
                    greaterThanOrEqualTo(
                      paragraph.getMinIntrinsicHeight(paragraph.size.width),
                    ),
                    reason: paragraph.text.toPlainText(),
                  );
                }
                for (final text in ['00:04', '0.01', '--', '0', '10']) {
                  final value = find.descendant(
                    of: hud,
                    matching: find.text(text),
                  );
                  expect(value, findsOneWidget);
                  final paragraph = tester.renderObject<RenderParagraph>(
                    find
                        .descendant(of: value, matching: find.byType(RichText))
                        .first,
                  );
                  expect(paragraph.didExceedMaxLines, isFalse);
                  expect(
                    paragraph.size.height,
                    greaterThanOrEqualTo(
                      paragraph.getMinIntrinsicHeight(paragraph.size.width),
                    ),
                  );
                }
              }
              final elapsed = find.text('00:04').first;
              expect(elapsed, findsOneWidget);
              final paragraph = tester.renderObject<RenderParagraph>(
                find
                    .descendant(of: elapsed, matching: find.byType(RichText))
                    .first,
              );
              expect(paragraph.didExceedMaxLines, isFalse);
              expect(
                paragraph.size.height,
                greaterThanOrEqualTo(
                  paragraph.getMinIntrinsicHeight(paragraph.size.width),
                ),
              );
            },
          );
        }
      }
    }
  }
  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final lang in [AppLanguage.en, AppLanguage.vi]) {
        testWidgets('countdown label fits and skips at $width $scale $lang', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          var skips = 0;
          await tester.pumpWidget(
            MaterialApp(
              theme: KineticTheme.darkTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Workout3DCountdownOverlay(
                countdown: 3,
                isLockingGps: false,
                activityType: 'Walking',
                currentLang: lang,
                onSkip: () => skips++,
              ),
            ),
          );
          final text = find.text(lang == AppLanguage.vi ? 'Bỏ qua' : 'Skip');
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: text, matching: find.byType(RichText)).first,
          );
          expect(paragraph.didExceedMaxLines, isFalse);
          expect(
            paragraph.size.height,
            greaterThanOrEqualTo(
              paragraph.getMinIntrinsicHeight(paragraph.size.width),
            ),
          );
          await tester.tap(text);
          expect(skips, 1);
        });
      }
    }
  }
}
