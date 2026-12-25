import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'welcome_four_page_flow_test.dart' as fixture;

List<SemanticsNode> nodesWithLabel(WidgetTester t, String label) {
  final result = <SemanticsNode>[];
  void walk(SemanticsNode node) {
    if (node.label == label) result.add(node);
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(t.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  return result;
}

Future<void> goTo(WidgetTester t, int page, String lang) async {
  for (var n = 1; n < page; n++) {
    await fixture.press(t, find.text(lang == 'en' ? 'Next' : 'Tiếp tục'));
  }
}

void main() {
  for (final lang in ['en', 'vi']) {
    for (var page = 1; page <= 4; page++) {
      testWidgets('language role $lang page $page', (t) async {
        final handle = t.ensureSemantics();
        try {
          await fixture.showWelcome(t, language: lang, reduceMotion: true);
          await goTo(t, page, lang);
          final label = lang.toUpperCase();
          final nodes = nodesWithLabel(t, label);
          expect(nodes, hasLength(1), reason: 'one actionable language label');
          final data = nodes.single.getSemanticsData();
          expect(data.hasAction(SemanticsAction.tap), isTrue);
          expect(data.hasAction(SemanticsAction.focus), isTrue);
          expect(
            data.flagsCollection.isButton,
            isTrue,
            reason: 'actionable language control should have a button role',
          );
        } finally {
          handle.dispose();
        }
      });
    }
  }
  for (final lang in ['en', 'vi']) {
    testWidgets('keyboard toggles language and preserves page $lang', (
      t,
    ) async {
      await fixture.showWelcome(t, language: lang, reduceMotion: true);
      await goTo(t, 2, lang);
      final text = find.text(lang.toUpperCase());
      bool focused() {
        final node = FocusManager.instance.primaryFocus;
        if (node is FocusScopeNode) return false;
        var result = false;
        t.element(text).visitAncestorElements((e) {
          if (e == node?.context) result = true;
          return !result;
        });
        return result;
      }

      for (var i = 0; i < 16 && !focused(); i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pump();
      }
      expect(focused(), isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text(lang == 'en' ? 'VI' : 'EN'), findsOneWidget);
      expect(find.text('02 / 04'), findsOneWidget);
    });
    testWidgets(
      'pending completion retains language action and rejects repeats $lang',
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
          await goTo(t, 2, lang);
          final skip = lang == 'en' ? 'Skip' : 'Bỏ qua';
          await t.tap(find.text(skip));
          await t.pump();
          expect(calls, 1);
          final language = nodesWithLabel(t, lang.toUpperCase());
          expect(language, hasLength(1));
          expect(
            language.single.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue,
          );
          final skipNodes = nodesWithLabel(t, skip);
          expect(skipNodes, hasLength(1));
          expect(
            skipNodes.single
                .getSemanticsData()
                .flagsCollection
                .isEnabled
                .toBoolOrNull(),
            isFalse,
          );
          expect(
            skipNodes.single.getSemanticsData().hasAction(SemanticsAction.tap),
            isFalse,
          );
          await t.tap(find.text(skip), warnIfMissed: false);
          await t.pump();
          expect(calls, 1);
          await fixture.press(t, find.text(lang.toUpperCase()));
          expect(find.text(lang == 'en' ? 'VI' : 'EN'), findsOneWidget);
          expect(find.text('02 / 04'), findsOneWidget);
          expect(calls, 1);
        } finally {
          gate.complete();
          await t.pump();
          handle.dispose();
        }
      },
    );
  }
}
