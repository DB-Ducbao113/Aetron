import 'dart:io';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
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
    final animations = find
        .byType(AnimatedBuilder)
        .evaluate()
        .map((e) => (e.widget as AnimatedBuilder).animation)
        .whereType<AnimationController>()
        .where((c) => c.duration == const Duration(seconds: 4))
        .toSet();
    expect(animations, hasLength(1));
    final hero = animations.single;
    final initial = hero.value;
    await tester.pump(const Duration(milliseconds: 300));
    expect(hero.value, initial);
    expect(hero.isAnimating, isFalse);
    await tester.pumpWidget(app(false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(hero.isAnimating, isTrue);
    expect(hero.value, isNot(initial));
    await tester.pumpWidget(app(true));
    final stopped = hero.value;
    await tester.pump(const Duration(milliseconds: 300));
    expect(hero.isAnimating, isFalse);
    expect(hero.value, stopped);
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
              ? [
                  'Aetron Fitness',
                  'GPS Route Mapping',
                  'Weekly Analytics',
                  'Goals & Streaks',
                ]
              : [
                  'Aetron Fitness',
                  'Bản đồ & GPS',
                  'Phân tích tiến độ',
                  'Mục tiêu & chuỗi ngày',
                ];
          for (var i = 0; i < 4; i++) {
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
            final pills = language == 'en'
                ? [
                    ['Live tracking', 'Ready to move'],
                    ['Live route trace', 'Accurate GPS'],
                    ['Weekly trends', 'Personal bests'],
                    ['Daily streaks', 'Milestone badges'],
                  ]
                : [
                    ['GPS trực tiếp', 'Sẵn sàng'],
                    ['Lộ trình trực tiếp', 'GPS chính xác'],
                    ['Xu hướng tuần', 'Kỷ lục cá nhân'],
                    ['Chuỗi tập luyện', 'Thành tích cá nhân'],
                  ];
            for (final label in pills[i]) {
              final text = find.text(label);
              expect(text, findsOneWidget);
              await tester.ensureVisible(text);
              await tester.pump();
              final paragraph = tester.renderObject<RenderParagraph>(
                find
                    .descendant(of: text, matching: find.byType(RichText))
                    .first,
              );
              expect(paragraph.didExceedMaxLines, isFalse, reason: label);
              expect(
                paragraph.size.width + 0.01,
                greaterThanOrEqualTo(
                  paragraph.getMinIntrinsicWidth(paragraph.size.height),
                ),
                reason: 'whole words: $label',
              );
              expect(
                paragraph.size.height,
                greaterThanOrEqualTo(
                  paragraph.getMinIntrinsicHeight(paragraph.size.width),
                ),
                reason: label,
              );
            }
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
}
