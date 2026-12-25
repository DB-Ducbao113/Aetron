import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tap the interactive selection item that owns a passive visual descendant.
Future<void> tapSelectionItem(WidgetTester tester, Finder visual) async {
  final action = find
      .ancestor(of: visual, matching: find.byType(FocusableActionDetector))
      .first;
  await tester.ensureVisible(action);
  await tester.pump();
  final target = action.hitTestable();
  expect(target, findsOneWidget);
  await tester.tap(target);
}

/// Start a scroll gesture on the owning selection target.
Future<void> dragSelectionItem(
  WidgetTester tester,
  Finder visual,
  Offset offset,
) async {
  final action = find
      .ancestor(of: visual, matching: find.byType(FocusableActionDetector))
      .first
      .hitTestable();
  expect(action, findsOneWidget);
  await tester.drag(action, offset);
}

/// Verify item dimensions and reach this actual selector with keyboard Tab.
Future<void> checkSelectionTargetsAndFocus(
  WidgetTester tester,
  Finder group,
) async {
  await tester.ensureVisible(group);
  await tester.pump(const Duration(milliseconds: 350));
  final actions = find.descendant(
    of: group,
    matching: find.byType(FocusableActionDetector),
  );
  expect(actions, findsWidgets);
  for (final element in actions.evaluate()) {
    final size = tester.getSize(
      find.byElementPredicate((candidate) => identical(candidate, element)),
    );
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
  }
  final highlight = find.descendant(
    of: group,
    matching: find.byKey(const ValueKey('kinetic-selection-focus')),
  );
  for (var index = 0; index < 60 && highlight.evaluate().isEmpty; index++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
  expect(highlight, findsOneWidget);
}
