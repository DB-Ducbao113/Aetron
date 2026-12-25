import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_time_input_sheet.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/settings_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'welcome_four_page_flow_test.dart' as welcome_harness;
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_sport_filter.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'kinetic_goal_screen_test.dart' as goal_harness;
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_share_card.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:fitness_exercise_application/features/activity/presentation/screens/activity_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_achievements_top_bar.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_overall_progress_card.dart';
import 'package:fitness_exercise_application/features/home/presentation/widgets/kinetic_recent_activity_card.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';

class _Language extends AppLanguageNotifier {
  _Language(AppLanguage language) {
    state = language;
  }
}

void main() {
  for (final size in [const Size(390, 844), const Size(440, 956)]) {
    for (final language in ['en', 'vi']) {
      testWidgets('welcome titles in initial viewport $size $language', (
        tester,
      ) async {
        await welcome_harness.showWelcome(
          tester,
          width: size.width,
          height: size.height,
          language: language,
          scale: 2,
          safePadding: const EdgeInsets.only(top: 59, bottom: 34),
        );
        final titles = language == 'en'
            ? [
                'Train smarter\nevery mile',
                'Track every route\nwith precision',
                'Clear insights\nfor progress',
                'Stay consistent\nbuild momentum',
              ]
            : [
                'Nâng tầm\nhiệu suất mỗi ngày',
                'Theo dõi lộ trình\nchính xác thời gian thực',
                'Biểu đồ\nchuyên sâu & rõ ràng',
                'Chinh phục mục tiêu\n& huy hiệu mỗi tuần',
              ];
        for (var i = 0; i < titles.length; i++) {
          final title = find.text(titles[i], findRichText: true);
          expect(title, findsOneWidget);
          final titleRect = tester.getRect(title);
          final viewport = tester.getRect(find.byType(PageView));
          expect(
            titleRect.top,
            greaterThanOrEqualTo(viewport.top),
            reason: titles[i],
          );
          expect(
            titleRect.bottom,
            lessThanOrEqualTo(viewport.bottom),
            reason: titles[i],
          );
          expect(
            tester.renderObject<RenderParagraph>(title).didExceedMaxLines,
            isFalse,
          );
          if (i < 3) {
            await welcome_harness.press(
              tester,
              find.text(language == 'en' ? 'Next' : 'Tiếp tục'),
            );
          }
        }
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets('time sheet actions have full labels $size', (tester) async {
      goal_harness.setLogicalViewport(tester, size);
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
            body: KineticTimeInputSheet(initialTime: '08:00', isVi: false),
          ),
        ),
      );
      await tester.pump();
      for (final label in ['Cancel', 'Confirm']) {
        final text = find.text(label);
        await tester.ensureVisible(text);
        await tester.pump();
        final rich = find
            .descendant(of: text, matching: find.byType(RichText))
            .first;
        expect(
          tester.renderObject<RenderParagraph>(rich).didExceedMaxLines,
          isFalse,
          reason: label,
        );
        final button = find
            .ancestor(of: text, matching: find.byType(InkWell))
            .first;
        expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
      }
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('compact welcome fourth page hero and pills fit', (tester) async {
    await welcome_harness.showWelcome(
      tester,
      safePadding: const EdgeInsets.only(top: 59, bottom: 34),
    );
    for (var i = 0; i < 3; i++) {
      await welcome_harness.press(tester, find.text('Next'));
    }
    final viewport = tester.getRect(find.byType(PageView));
    for (final label in ['Daily streaks', 'Milestone badges']) {
      expect(
        tester.getRect(find.text(label)).bottom,
        lessThanOrEqualTo(viewport.bottom),
      );
    }
    final hero = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_OnboardingHero',
    );
    expect(tester.getSize(hero).height, greaterThan(140));
    expect(tester.takeException(), isNull);
  });
  testWidgets('settings title survives large text at 390', (tester) async {
    goal_harness.setLogicalViewport(tester, const Size(390, 844));
    PackageInfo.setMockInitialValues(
      appName: 'Aetron',
      packageName: 'aetron',
      version: '1.0.1',
      buildNumber: '2',
      buildSignature: '',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLanguageProvider.overrideWith((_) => _Language(AppLanguage.en)),
        ],
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final text = find.text('Settings');
    expect(text, findsOneWidget);
    final rich = find
        .descendant(of: text, matching: find.byType(RichText))
        .first;
    expect(
      tester.renderObject<RenderParagraph>(rich).didExceedMaxLines,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });
  for (final size in [const Size(390, 844), const Size(440, 956)]) {
    for (final language in AppLanguage.values) {
      testWidgets('dock and sport labels are single-line $size $language', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({
          kAppLanguagePrefKey: language == AppLanguage.vi ? 'vi' : 'en',
        });
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appLanguageProvider.overrideWith((_) => _Language(language)),
            ],
            child: MaterialApp(
              theme: KineticTheme.darkTheme.copyWith(
                platform: TargetPlatform.iOS,
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topCenter,
                  child: KineticHistorySportFilter(
                    selected: 'all',
                    currentLang: language,
                    onSelected: (_) {},
                  ),
                ),
                bottomNavigationBar: AetronBottomBar(
                  currentIndex: 0,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final labels = language == AppLanguage.en
            ? [
                'All',
                'Running',
                'Cycling',
                'Walking',
                'Home',
                'History',
                'Analytics',
                'Profile',
              ]
            : [
                'Tất cả',
                'Chạy bộ',
                'Đạp xe',
                'Đi bộ',
                'Trang chủ',
                'Lịch sử',
                'Phân tích',
                'Hồ sơ',
              ];
        for (final label in labels) {
          final text = find.text(label);
          expect(text, findsOneWidget);
          final rich = find
              .descendant(of: text, matching: find.byType(RichText))
              .first;
          final paragraph = tester.renderObject<RenderParagraph>(rich);
          expect(
            paragraph
                .getBoxesForSelection(
                  TextSelection(baseOffset: 0, extentOffset: label.length),
                )
                .map((box) => box.top)
                .toSet()
                .length,
            1,
            reason: label,
          );
          expect(paragraph.didExceedMaxLines, isFalse, reason: label);
        }
        final sportLabels = labels.take(4).toList();
        for (var i = 0; i < sportLabels.length - 1; i++) {
          final left = find
              .descendant(
                of: find.text(sportLabels[i]),
                matching: find.byType(RichText),
              )
              .first;
          final right = find
              .descendant(
                of: find.text(sportLabels[i + 1]),
                matching: find.byType(RichText),
              )
              .first;
          expect(
            tester.getRect(right).left - tester.getRect(left).right,
            greaterThanOrEqualTo(8),
            reason: '${sportLabels[i]} / ${sportLabels[i + 1]}',
          );
        }
        for (final entry in [
          (find.byType(AetronBottomBar), 5),
          (find.byType(KineticHistorySportFilter), 4),
        ]) {
          final actions = find.descendant(
            of: entry.$1,
            matching: find.byType(FocusableActionDetector),
          );
          expect(actions, findsNWidgets(entry.$2));
          for (final element in actions.evaluate()) {
            final size = tester.getSize(
              find.byElementPredicate((candidate) => candidate == element),
            );
            expect(size.width, greaterThanOrEqualTo(44));
            expect(size.height, greaterThanOrEqualTo(44));
          }
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
  for (final size in [const Size(390, 844), const Size(440, 956)]) {
    testWidgets('goal labels and action are readable at $size', (tester) async {
      goal_harness.setLogicalViewport(tester, size);
      await tester.pumpWidget(
        goal_harness.createGoalScreenTestHarness(
          language: AppLanguage.en,
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      for (final label in [
        'Distance',
        'Sessions',
        'Calories',
        'Weekly',
        'Monthly',
        'Starter',
        'Pro',
        'Elite',
        'Beast',
        'Activate goal',
      ]) {
        final text = find.text(label);
        expect(text, findsOneWidget, reason: label);
        await tester.ensureVisible(text);
        await tester.pump();
        final rich = find
            .descendant(of: text, matching: find.byType(RichText))
            .first;
        final paragraph = tester.renderObject<RenderParagraph>(rich);
        final lineTops = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: label.length),
            )
            .map((box) => box.top)
            .toSet();
        expect(
          lineTops.length,
          label == 'Activate goal' ? lessThanOrEqualTo(2) : 1,
          reason: label,
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: label);
      }
      final action = find
          .ancestor(
            of: find.text('Activate goal'),
            matching: find.byType(FilledButton),
          )
          .first;
      expect(tester.getSize(action).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
      expect(action.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  for (final size in [const Size(390, 844), const Size(440, 956)]) {
    testWidgets(
      'share distance stays coherent and actions reachable at $size',
      (tester) async {
        goal_harness.setLogicalViewport(tester, size);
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
              body: WorkoutShareCardSheet(
                activityType: 'running',
                distanceKm: 1,
                durationSeconds: 600,
                avgSpeedKmh: 6,
                calories: 30,
                steps: 1000,
                useMetricUnits: true,
                currentLang: AppLanguage.en,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final title = find.text('Achievement Card');
        final titleRich = find
            .descendant(of: title, matching: find.byType(RichText))
            .first;
        expect(
          tester.renderObject<RenderParagraph>(titleRich).didExceedMaxLines,
          isFalse,
        );
        final more = find
            .descendant(
              of: find.text('More...'),
              matching: find.byType(RichText),
            )
            .first;
        final moreParagraph = tester.renderObject<RenderParagraph>(more);
        expect(moreParagraph.didExceedMaxLines, isFalse);
        expect(
          moreParagraph
              .getBoxesForSelection(
                const TextSelection(baseOffset: 0, extentOffset: 7),
              )
              .map((box) => box.top)
              .toSet()
              .length,
          1,
        );
        final distance = find.text('1.00 km');
        expect(distance, findsOneWidget);
        await tester.ensureVisible(distance);
        await tester.pumpAndSettle();
        final rich = find
            .descendant(of: distance, matching: find.byType(RichText))
            .first;
        final paragraph = tester.renderObject<RenderParagraph>(rich);
        expect(
          paragraph
              .getBoxesForSelection(
                const TextSelection(baseOffset: 0, extentOffset: 7),
              )
              .map((b) => b.top)
              .toSet()
              .length,
          1,
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        await tester.ensureVisible(find.text('More...'));
        await tester.pumpAndSettle();
        expect(find.text('More...').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final size in [const Size(390, 844), const Size(440, 956)]) {
    for (final language in [AppLanguage.en, AppLanguage.vi]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('share action targets at $size $language ${scale}x', (
          tester,
        ) async {
          goal_harness.setLogicalViewport(tester, size);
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
                body: WorkoutShareCardSheet(
                  activityType: 'running',
                  distanceKm: 1,
                  durationSeconds: 600,
                  avgSpeedKmh: 6,
                  calories: 30,
                  steps: 1000,
                  useMetricUnits: true,
                  currentLang: language,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final labels = language == AppLanguage.en
              ? ['Save Image', 'Copy Text', 'More...']
              : ['Lưu ảnh', 'Sao chép', 'Khác...'];
          for (final label in labels) {
            final text = find.text(label);
            expect(text, findsOneWidget);
            await tester.ensureVisible(text);
            await tester.pumpAndSettle();
            final target = find
                .ancestor(of: text, matching: find.byType(InkWell))
                .first;
            expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
            expect(tester.getSize(target).width, greaterThanOrEqualTo(44));
            expect(target.hitTestable(), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
  testWidgets('login heading, hints and Google action stay readable at 2x', (
    tester,
  ) async {
    goal_harness.setLogicalViewport(tester, const Size(390, 844));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLanguageProvider.overrideWith((_) => _Language(AppLanguage.en)),
        ],
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump();
    for (final label in [
      'Ready to continue?',
      'Enter your username',
      'Enter your password',
      'Continue with Google',
    ]) {
      final text = find.text(label);
      expect(text, findsOneWidget, reason: label);
      await tester.ensureVisible(text);
      await tester.pump();
      final rich = find
          .descendant(of: text, matching: find.byType(RichText))
          .first;
      final paragraph = tester.renderObject<RenderParagraph>(rich);
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
      if (label == 'Ready to continue?') {
        expect(
          paragraph
              .getBoxesForSelection(
                TextSelection(
                  baseOffset: label.length - 2,
                  extentOffset: label.length,
                ),
              )
              .map((b) => b.top)
              .toSet()
              .length,
          1,
          reason: label,
        );
      }
    }
    expect(tester.takeException(), isNull);
  });
  testWidgets('activity guided shortcut is not ellipsized at 2x', (
    tester,
  ) async {
    goal_harness.setLogicalViewport(tester, const Size(390, 844));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLanguageProvider.overrideWith((_) => _Language(AppLanguage.en)),
        ],
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const ActivityScreen(showMapTiles: false),
        ),
      ),
    );
    await tester.pump();
    final text = find.text('Guided training programs');
    expect(text, findsOneWidget);
    final rich = find
        .descendant(of: text, matching: find.byType(RichText))
        .first;
    expect(
      tester.renderObject<RenderParagraph>(rich).didExceedMaxLines,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'achievement and recent activity headings are not ellipsized at 2x',
    (tester) async {
      goal_harness.setLogicalViewport(tester, const Size(390, 844));
      final now = DateTime(2026, 12, 1);
      final workout = WorkoutSession(
        id: 'w5',
        userId: 'w5',
        activityType: 'running',
        startedAt: now,
        endedAt: now,
        durationSec: 600,
        distanceKm: 1,
        steps: 1000,
        avgSpeedKmh: 6,
        caloriesKcal: 30,
        mode: 'outdoor',
        createdAt: now,
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    const KineticAchievementsTopBar(
                      currentLang: AppLanguage.en,
                      unlockedCount: 1,
                      totalCount: 20,
                    ),
                    const KineticOverallProgressCard(
                      currentLang: AppLanguage.en,
                      unlockedCount: 1,
                      totalCount: 20,
                      overallProgress: .05,
                      totalWorkouts: 1,
                      longestStreak: 1,
                      totalDistanceKm: 1,
                    ),
                    KineticRecentActivityCard(
                      workouts: [workout],
                      useMetricUnits: true,
                      isVi: false,
                      onSeeAllTap: () {},
                      onWorkoutTap: (_) {},
                      onStartFirstWorkoutTap: () {},
                      showMapTiles: false,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      for (final label in [
        'Badge Vault',
        'Achievement progress',
        'Best Streak',
        'Recent activity',
        'Outdoor run',
      ]) {
        final text = find.text(label);
        expect(text, findsOneWidget, reason: label);
        await tester.ensureVisible(text);
        await tester.pump();
        final rich = find
            .descendant(of: text, matching: find.byType(RichText))
            .first;
        expect(
          tester.renderObject<RenderParagraph>(rich).didExceedMaxLines,
          isFalse,
          reason: label,
        );
      }
      expect(tester.takeException(), isNull);
    },
  );
  for (final size in [const Size(390, 844), const Size(440, 956)]) {
    testWidgets('Vietnamese goal labels and action are readable at $size', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'vi'});
      goal_harness.setLogicalViewport(tester, size);
      await tester.pumpWidget(
        goal_harness.createGoalScreenTestHarness(
          language: AppLanguage.vi,
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      for (final label in [
        'Cự ly',
        'Buổi tập',
        'Calo',
        'Tuần',
        'Tháng',
        'Khởi Đầu',
        'Tiến Bộ',
        'Bứt Phá',
        'Vô Cực',
        'Kích hoạt mục tiêu',
      ]) {
        final text = find.text(label);
        expect(text, findsOneWidget, reason: label);
        await tester.ensureVisible(text);
        await tester.pump();
        final rich = find
            .descendant(of: text, matching: find.byType(RichText))
            .first;
        final paragraph = tester.renderObject<RenderParagraph>(rich);
        expect(paragraph.didExceedMaxLines, isFalse, reason: label);
        if (label != 'Kích hoạt mục tiêu') {
          final lines = paragraph
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: label.length),
              )
              .map((box) => box.top)
              .toSet();
          expect(lines.length, 1, reason: label);
        }
      }
      final action = find
          .ancestor(
            of: find.text('Kích hoạt mục tiêu'),
            matching: find.byType(FilledButton),
          )
          .first;
      expect(tester.getSize(action).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
      expect(action.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
