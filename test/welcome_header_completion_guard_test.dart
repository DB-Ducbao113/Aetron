import 'dart:async';

import 'package:fitness_exercise_application/shared/kinetic/kinetic_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'welcome_four_page_flow_test.dart' as fixture;

void main() {
  for (final page in [1, 2, 3, 4]) {
    testWidgets('Skip on page $page completes once while pending', (
      tester,
    ) async {
      final done = Completer<void>();
      var calls = 0;
      await fixture.showWelcome(
        tester,
        complete: () {
          calls++;
          return done.future;
        },
      );
      for (var i = 1; i < page; i++) {
        await fixture.press(tester, find.text('Next'));
      }
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(calls, 1);
      expect(
        tester.widget<TextButton>(find.byType(TextButton)).onPressed,
        isNull,
      );
      expect(
        tester.widget<KineticButton>(find.byType(KineticButton)).onPressed,
        isNull,
      );
      if (page > 1) {
        await tester.tap(find.byKey(const ValueKey('welcome-back-action')));
        await tester.pump();
        expect(find.text('0$page / 04'), findsOneWidget);
      }
      await tester.tap(find.text('Skip'), warnIfMissed: false);
      await tester.pump();
      expect(calls, 1);
      done.complete();
      await tester.pump();
    });
  }

  testWidgets('final action completes once while pending', (tester) async {
    final done = Completer<void>();
    var calls = 0;
    await fixture.showWelcome(
      tester,
      complete: () {
        calls++;
        return done.future;
      },
    );
    for (var i = 0; i < 3; i++) {
      await fixture.press(tester, find.text('Next'));
    }
    await tester.tap(find.text('Get started'));
    await tester.pump();
    expect(calls, 1);
    expect(
      tester.widget<TextButton>(find.byType(TextButton)).onPressed,
      isNull,
    );
    expect(
      tester.widget<KineticButton>(find.byType(KineticButton)).onPressed,
      isNull,
    );
    await tester.tap(find.text('Skip'), warnIfMissed: false);
    await tester.pump();
    expect(calls, 1);
    done.complete();
    await tester.pump();
  });
}
