import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'welcome_four_page_flow_test.dart' as fixture;
import 'welcome_language_accessibility_test.dart' as semantic;

SemanticsData control(WidgetTester t, String label) {
  final nodes = semantic.nodesWithLabel(t, label);
  expect(nodes, hasLength(1), reason: 'one node for $label');
  return nodes.single.getSemanticsData();
}

void backState(
  WidgetTester t,
  String label,
  bool enabled, {
  bool checkFocus = true,
}) {
  final data = control(t, label);
  expect(data.flagsCollection.isButton, isTrue);
  if (checkFocus) expect(data.hasAction(SemanticsAction.focus), isTrue);
  expect(data.hasAction(SemanticsAction.tap), enabled);
  expect(
    data.flagsCollection.isEnabled.toBoolOrNull(),
    enabled,
    reason: 'explicit enabled state on Back',
  );
}

void main() {
  for (final lang in ['en', 'vi']) {
    for (var page = 2; page <= 4; page++) {
      testWidgets('Back normal $lang page $page', (t) async {
        final handle = t.ensureSemantics();
        try {
          await fixture.showWelcome(t, language: lang, reduceMotion: true);
          await semantic.goTo(t, page, lang);
          backState(t, lang == 'en' ? 'Back' : 'Quay lại', true);
        } finally {
          handle.dispose();
        }
      });
      testWidgets(
        'Back pending and failed completion recovery $lang page $page',
        (t) async {
          final handle = t.ensureSemantics();
          final gate = Completer<void>();
          var calls = 0;
          try {
            await fixture.showWelcome(
              t,
              language: lang,
              reduceMotion: true,
              complete: () {
                calls++;
                return gate.future;
              },
            );
            await semantic.goTo(t, page, lang);
            final skip = lang == 'en' ? 'Skip' : 'Bỏ qua';
            final cta = page == 4
                ? (lang == 'en' ? 'Get started' : 'Bắt đầu ngay')
                : (lang == 'en' ? 'Next' : 'Tiếp tục');
            await t.tap(find.text(skip));
            await t.pump();
            expect(calls, 1);
            final data = control(t, lang.toUpperCase());
            expect(data.flagsCollection.isButton, isTrue);
            expect(data.hasAction(SemanticsAction.focus), isTrue);
            expect(data.hasAction(SemanticsAction.tap), isTrue);
            for (final label in [skip, cta]) {
              final node = control(t, label);
              expect(node.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
              expect(node.hasAction(SemanticsAction.tap), isFalse);
            }
            backState(t, lang == 'en' ? 'Back' : 'Quay lại', false);
            await t.tap(
              find.byKey(const ValueKey('welcome-back-action')),
              warnIfMissed: false,
            );
            await t.tap(find.text(skip), warnIfMissed: false);
            await t.tap(find.text(cta), warnIfMissed: false);
            await t.pump();
            expect(calls, 1);
            expect(find.text('0$page / 04'), findsOneWidget);
            backState(
              t,
              lang == 'en' ? 'Back' : 'Quay lại',
              false,
              checkFocus: false,
            );
            await fixture.press(t, find.text(lang.toUpperCase()));
            final other = lang == 'en' ? 'vi' : 'en';
            expect(find.text('0$page / 04'), findsOneWidget);
            expect(calls, 1);
            backState(
              t,
              other == 'en' ? 'Back' : 'Quay lại',
              false,
              checkFocus: false,
            );
            gate.completeError(StateError('injected completion failure'));
            await t.pump();
            await t.pump();
            backState(t, other == 'en' ? 'Back' : 'Quay lại', true);
            await fixture.press(
              t,
              find.byKey(const ValueKey('welcome-back-action')),
            );
            expect(find.text('0${page - 1} / 04'), findsOneWidget);
            expect(calls, 1);
          } finally {
            if (!gate.isCompleted) {
              gate.complete();
              await t.pump();
            }
            handle.dispose();
          }
        },
      );
    }
  }
}
