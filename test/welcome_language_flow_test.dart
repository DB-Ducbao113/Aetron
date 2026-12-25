import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'welcome_four_page_flow_test.dart' as fixture;

void main() {
  for (var target = 1; target <= 4; target++) {
    testWidgets('language page $target EN VI EN with state and dots', (
      t,
    ) async {
      await fixture.showWelcome(t, reduceMotion: true);
      for (var i = 1; i < target; i++) {
        await fixture.press(t, find.text('Next'));
      }
      final en = [
        'Aetron Fitness',
        'GPS Route Mapping',
        'Weekly Analytics',
        'Goals & Streaks',
      ];
      final vi = [
        'Aetron Fitness',
        'Bản đồ & GPS',
        'Phân tích tiến độ',
        'Mục tiêu & chuỗi ngày',
      ];
      final enBody = [
        'Live tracking',
        'Live route trace',
        'Weekly trends',
        'Daily streaks',
      ];
      final viBody = [
        'GPS trực tiếp',
        'Lộ trình trực tiếp',
        'Xu hướng tuần',
        'Chuỗi tập luyện',
      ];
      void check(bool vietnamese) {
        expect(
          find.text('${target.toString().padLeft(2, '0')} / 04'),
          findsOneWidget,
        );
        expect(find.text((vietnamese ? vi : en)[target - 1]), findsOneWidget);
        expect(
          find.text((vietnamese ? viBody : enBody)[target - 1]),
          findsOneWidget,
        );
        expect(find.text(vietnamese ? 'Bỏ qua' : 'Skip'), findsOneWidget);
        expect(
          find.text(
            target == 4
                ? (vietnamese ? 'Bắt đầu ngay' : 'Get started')
                : (vietnamese ? 'Tiếp tục' : 'Next'),
          ),
          findsOneWidget,
        );
        final ctx = t.element(find.byType(PageView));
        expect(
          ProviderScope.containerOf(ctx).read(appLanguageProvider),
          vietnamese ? AppLanguage.vi : AppLanguage.en,
        );
        final dots = find.descendant(
          of: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_PageDots',
          ),
          matching: find.byType(AnimatedContainer),
        );
        expect(dots, findsNWidgets(4));
        for (var i = 0; i < 4; i++) {
          expect(t.getSize(dots.at(i)).width, i == target - 1 ? 40 : 16);
        }
      }

      check(false);
      await fixture.press(t, find.text('EN'));
      check(true);
      await fixture.press(t, find.text('VI'));
      check(false);
    });
  }
  for (final lang in ['en', 'vi']) {
    for (var page = 1; page <= 4; page++) {
      testWidgets('semantics $lang page $page', (t) async {
        final handle = t.ensureSemantics();
        try {
          await fixture.showWelcome(t, language: lang, reduceMotion: true);
          for (var i = 1; i < page; i++) {
            await fixture.press(
              t,
              find.text(lang == 'en' ? 'Next' : 'Tiếp tục'),
            );
          }
          final action = page == 4
              ? (lang == 'en' ? 'Get started' : 'Bắt đầu ngay')
              : (lang == 'en' ? 'Next' : 'Tiếp tục');
          final skip = lang == 'en' ? 'Skip' : 'Bỏ qua';
          for (final text in [
            lang.toUpperCase(),
            skip,
            action,
            if (page > 1) (lang == 'en' ? 'Back' : 'Quay lại'),
          ]) {
            final nodes = <SemanticsNode>[];
            void walk(SemanticsNode n) {
              if (n.label == text) nodes.add(n);
              n.visitChildren((child) {
                walk(child);
                return true;
              });
            }

            walk(
              t
                  .binding
                  .renderViews
                  .first
                  .owner!
                  .semanticsOwner!
                  .rootSemanticsNode!,
            );
            expect(nodes, isNotEmpty, reason: 'label exists $text');
            expect(
              nodes.any(
                (n) => n.getSemanticsData().hasAction(SemanticsAction.tap),
              ),
              isTrue,
              reason: 'tap action $text',
            );
          }
        } finally {
          handle.dispose();
        }
      });
    }
  }
}
