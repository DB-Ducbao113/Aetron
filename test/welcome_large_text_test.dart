import 'dart:io';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_hero_painter.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_page_data.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  });

  testWidgets('hero respects reduced motion and dynamic changes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'});
    Widget app(bool reduceMotion) => ProviderScope(
      child: MaterialApp(
        theme: KineticTheme.darkTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: WelcomeScreen(onNext: () async {}),
      ),
    );
    await tester.pumpWidget(app(true));
    await tester.pump(const Duration(milliseconds: 200));
    final hero = tester.widget<WelcomeHeroView>(
      find.byType(WelcomeHeroView).first,
    );
    final animation = hero.animation as AnimationController;
    final initial = animation.value;
    await tester.pump(const Duration(milliseconds: 300));
    expect(animation.value, initial);
    expect(animation.isAnimating, isFalse);
    await tester.pumpWidget(app(false));
    await tester.pump(const Duration(milliseconds: 300));
    // Flutter test mode deliberately keeps ambient motion disabled.
    expect(animation.isAnimating, isFalse);
    await tester.pumpWidget(app(true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(animation.isAnimating, isFalse);
    expect(animation.value, initial);
    await tester.pumpWidget(const SizedBox());
  });

  for (final width in [320.0, 390.0]) {
    for (final language in ['en', 'vi']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('Welcome $width $language at ${scale}x', (tester) async {
          SharedPreferences.setMockInitialValues({
            kAppLanguagePrefKey: language,
          });
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 844);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          var completed = false;
          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: KineticTheme.darkTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: WelcomeScreen(
                  onNext: () async {
                    completed = true;
                  },
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          final categories = language == 'en'
              ? ['Aetron', 'Route map', 'Analytics', 'Goals & streaks']
              : ['Aetron', 'Lộ trình', 'Phân tích', 'Mục tiêu'];
          for (var i = 0; i < 4; i++) {
            final skipLabel = language == 'vi' ? 'Bỏ qua' : 'Skip';
            final skip = find.descendant(
              of: find.byType(WelcomeSkipButton),
              matching: find.text(skipLabel),
            );
            expect(skip, findsOneWidget);
            final skipParagraph = tester.renderObject<RenderParagraph>(
              find.descendant(of: skip, matching: find.byType(RichText)).first,
            );
            expect(skipParagraph.didExceedMaxLines, isFalse, reason: skipLabel);
            expect(
              skipParagraph.size.width + 0.01,
              greaterThanOrEqualTo(
                skipParagraph.getMinIntrinsicWidth(skipParagraph.size.height),
              ),
              reason: 'whole Skip label on page ${i + 1}',
            );
            final category = find.text(categories[i]);
            final step = find.text('0${i + 1} / 04');
            expect(category, findsOneWidget);
            expect(step, findsOneWidget);
            await tester.ensureVisible(category);
            await tester.pump();
            for (final finder in [category, step]) {
              final paragraph = tester.renderObject<RenderParagraph>(
                find
                    .descendant(of: finder, matching: find.byType(RichText))
                    .first,
              );
              expect(paragraph.didExceedMaxLines, isFalse);
              final rect = tester.getRect(finder);
              expect(rect.left, greaterThanOrEqualTo(0));
              expect(rect.right, lessThanOrEqualTo(width));
              expect(rect.top, greaterThanOrEqualTo(0));
              expect(rect.bottom, lessThanOrEqualTo(844));
            }
            // The selected UI uses the eyebrow chip as its page pill.
            final chipParagraph = tester.renderObject<RenderParagraph>(
              find
                  .descendant(of: category, matching: find.byType(RichText))
                  .first,
            );
            expect(chipParagraph.didExceedMaxLines, isFalse);
            expect(
              chipParagraph.size.width + 0.01,
              greaterThanOrEqualTo(
                chipParagraph.getMinIntrinsicWidth(chipParagraph.size.height),
              ),
              reason: 'whole pill words: ${categories[i]}',
            );
            if (i == 3) {
              expect(find.text('GPS'), findsOneWidget);
              expect(
                find.text(language == 'en' ? 'Live pace' : 'Nhịp độ'),
                findsOneWidget,
              );
            }
            final titles = language == 'en'
                ? [
                    'Train smarter\nevery session',
                    'Live routes and\nsplit pacing',
                    'Clear insights\nfor progress',
                    'Build steady\nweekly momentum',
                  ]
                : [
                    'Nâng tầm\nhiệu suất mỗi ngày',
                    'Lộ trình trực tiếp\ntừng chặng',
                    'Tiến độ tuần, tháng\nrõ ràng',
                    'Giữ nhịp tập đều\nmỗi tuần',
                  ];
            final title = find.byWidgetPredicate(
              (widget) =>
                  widget is RichText && widget.text.toPlainText() == titles[i],
            );
            expect(title, findsOneWidget);
            await tester.ensureVisible(title);
            await tester.pump();
            final paragraph = tester.renderObject<RenderParagraph>(title);
            expect(paragraph.didExceedMaxLines, isFalse, reason: titles[i]);
            final titleRect = tester.getRect(title);
            expect(titleRect.left, greaterThanOrEqualTo(0), reason: titles[i]);
            expect(
              titleRect.right,
              lessThanOrEqualTo(width),
              reason: titles[i],
            );
            expect(titleRect.top, greaterThanOrEqualTo(0), reason: titles[i]);
            expect(titleRect.bottom, lessThanOrEqualTo(844), reason: titles[i]);
            expect(
              paragraph.size.width + 0.01,
              greaterThanOrEqualTo(
                paragraph.getMinIntrinsicWidth(paragraph.size.height),
              ),
              reason: 'whole title words: ${titles[i]}',
            );
            expect(
              paragraph.size.height + 0.01,
              greaterThanOrEqualTo(
                paragraph.getMinIntrinsicHeight(paragraph.size.width),
              ),
              reason: titles[i],
            );
            final description = find.text(
              welcomePagesFor(isVi: language == 'vi')[i].description,
            );
            expect(description, findsOneWidget);
            await tester.ensureVisible(description);
            await tester.pump();
            final body = tester.renderObject<RenderParagraph>(
              find
                  .descendant(of: description, matching: find.byType(RichText))
                  .first,
            );
            expect(body.didExceedMaxLines, isFalse);
            expect(
              body.size.width + 0.01,
              greaterThanOrEqualTo(body.getMinIntrinsicWidth(body.size.height)),
              reason: 'whole body words page ${i + 1}',
            );
            if (i == 3) {
              await tester.ensureVisible(
                find.text(language == 'vi' ? 'Nhịp độ' : 'Live pace'),
              );
              await tester.pump();
            }
            final label = i == 3
                ? (language == 'en' ? 'Get started' : 'Bắt đầu ngay')
                : (language == 'en' ? 'Next' : 'Tiếp tục');
            await tester.tap(find.text(label));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 450));
          }
          expect(completed, isTrue);
        });
      }
    }
  }
  for (final language in ['en', 'vi']) {
    for (var page = 0; page < 4; page++) {
      testWidgets('Skip page ${page + 1} $language at large text', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: language});
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var count = 0;
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: WelcomeScreen(
                onNext: () async {
                  count++;
                },
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        for (var i = 0; i < page; i++) {
          await tester.tap(find.text(language == 'vi' ? 'Tiếp tục' : 'Next'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 450));
        }
        expect(find.text('0${page + 1} / 04'), findsOneWidget);
        final skip = find.descendant(
          of: find.byType(WelcomeSkipButton),
          matching: find.text(language == 'vi' ? 'Bỏ qua' : 'Skip'),
        );
        await tester.tap(skip);
        await tester.pump();
        expect(count, 1);
      });
    }
  }
}
