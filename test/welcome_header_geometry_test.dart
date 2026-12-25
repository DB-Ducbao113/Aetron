import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'welcome_four_page_flow_test.dart' as fixture;

void main() {
  for (final width in [320.0, 390.0, 440.0]) {
    for (final language in ['en', 'vi']) {
      for (final scale in [1.0, 2.0]) {
        for (final page in [1, 2, 3, 4]) {
          testWidgets(
            'header width=$width lang=$language scale=$scale page=$page',
            (tester) async {
              await fixture.showWelcome(
                tester,
                language: language,
                width: width,
                height: 844,
                scale: scale,
                safePadding: const EdgeInsets.only(top: 47, bottom: 34),
              );
              for (var i = 1; i < page; i++) {
                await tester.tap(
                  find.text(language == 'en' ? 'Next' : 'Tiếp tục'),
                );
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 500));
              }
              final skip = find.byType(TextButton);
              final languageLabel = find.text(language.toUpperCase());
              final lang = find
                  .ancestor(of: languageLabel, matching: find.byType(InkWell))
                  .first;
              final skipText = find.text(language == 'en' ? 'Skip' : 'Bỏ qua');
              final s = tester.getRect(skip);
              final l = tester.getRect(lang);
              final st = tester.getRect(skipText);
              final lt = tester.getRect(languageLabel);
              final skipParagraph = tester.renderObject<RenderParagraph>(
                skipText,
              );
              final langParagraph = tester.renderObject<RenderParagraph>(
                languageLabel,
              );
              bool fits(Finder label, Rect r) {
                final text = tester.widget<Text>(label);
                final context = tester.element(label);
                final style = DefaultTextStyle.of(
                  context,
                ).style.merge(text.style);
                final painter = TextPainter(
                  text: TextSpan(text: text.data, style: style),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                  maxLines: 1,
                )..layout();
                final ok = painter.width <= r.width + 0.5;
                painter.dispose();
                return ok;
              }

              final skipFits = fits(skipText, st);
              final langFits = fits(languageLabel, lt);
              final brand = tester.getRect(
                find.byKey(const ValueKey('welcome-brand-lockup')),
              );
              final backFinder = find.byKey(
                const ValueKey('welcome-back-action'),
              );
              expect(brand.width, greaterThan(0));
              expect(brand.height, greaterThan(0));
              expect(brand.left, greaterThanOrEqualTo(16));
              expect(brand.right, lessThanOrEqualTo(width - 16));
              expect(brand.overlaps(s), isFalse);
              expect(brand.overlaps(l), isFalse);
              if (page > 1) {
                final back = tester.getRect(backFinder);
                expect(back.width, greaterThanOrEqualTo(44));
                expect(back.height, greaterThanOrEqualTo(44));
                expect(back.overlaps(brand), isFalse);
                expect(back.overlaps(s), isFalse);
                expect(back.overlaps(l), isFalse);
              } else {
                expect(backFinder, findsNothing);
              }
              final exception = tester.takeException();
              expect(
                exception,
                isNull,
                reason: 'no RenderFlex overflow or framework errors',
              );
              expect(
                s.right,
                closeTo(width - 16, 1),
                reason: '16 pt trailing action inset',
              );
              expect(
                s.left - l.right,
                closeTo(8, 1),
                reason: 'language immediately precedes Skip',
              );
              expect(s.width, greaterThanOrEqualTo(44));
              expect(s.height, greaterThanOrEqualTo(44));
              expect(l.width, greaterThanOrEqualTo(44));
              expect(l.height, greaterThanOrEqualTo(44));
              expect(skipFits, isTrue, reason: 'Skip glyphs fit full text');
              expect(langFits, isTrue, reason: 'language glyphs fit full text');
              expect(skipParagraph.didExceedMaxLines, isFalse);
              expect(langParagraph.didExceedMaxLines, isFalse);
              expect(st.left, greaterThanOrEqualTo(s.left));
              expect(st.right, lessThanOrEqualTo(s.right));
              expect(lt.left, greaterThanOrEqualTo(l.left));
              expect(lt.right, lessThanOrEqualTo(l.right));
            },
          );
        }
      }
    }
  }
}
