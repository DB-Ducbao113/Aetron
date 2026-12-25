import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> setup(WidgetTester tester, List<String> commits, List<String> ticks,
      {required bool notifySame}) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
      child: KineticDragSelection<String>(
        snapshot: const SelectionSnapshot(items: [
          SelectionItem(id: 'a', label: 'A'),
          SelectionItem(id: 'b', label: 'B'),
        ], visualMatchIds: {'a'}, lensAnchorId: 'a'),
        notifySameValue: notifySame,
        isSameValue: (id) => id == 'a',
        commitFeedback: true,
        onCommit: commits.add,
        feedback: () => ticks.add('tick'),
        itemBuilder: (_, state) => SizedBox(
          key: state.layoutKey, width: 100, height: 60,
          child: Center(child: Text(state.id)),
        ),
      ),
    ))));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String id) async {
    final gesture = await tester.startGesture(tester.getCenter(find.text(id)));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('changed-only tap on selected has no feedback or callback', (tester) async {
    final commits = <String>[], ticks = <String>[];
    await setup(tester, commits, ticks, notifySame: false);
    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump();
    expect(ticks, isEmpty);
    expect(commits, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    debugPrint('SAME_CHANGED_ONLY commits=$commits feedback=${ticks.length}');
    expect(commits, isEmpty);
    expect(ticks.length, 0, reason: 'existing Shell and Activity are silent for same item');
  });

  testWidgets('changed-only new item has one feedback and callback', (tester) async {
    final commits = <String>[], ticks = <String>[];
    await setup(tester, commits, ticks, notifySame: false);
    await tap(tester, 'b');
    debugPrint('CHANGED commits=$commits feedback=${ticks.length}');
    expect(commits, ['b']);
    expect(ticks.length, 1);
  });

  testWidgets('same-item callback policy preserves feedback and callback', (tester) async {
    final commits = <String>[], ticks = <String>[];
    await setup(tester, commits, ticks, notifySame: true);
    await tap(tester, 'a');
    debugPrint('SAME_NOTIFY commits=$commits feedback=${ticks.length}');
    expect(commits, ['a']);
    expect(ticks.length, 1);
  });

  testWidgets('changed-only reversal retains preview ticks without final duplicate', (tester) async {
    final commits = <String>[], ticks = <String>[];
    await setup(tester, commits, ticks, notifySame: false);
    final a = tester.getCenter(find.text('a'));
    final b = tester.getCenter(find.text('b'));
    final gesture = await tester.startGesture(a);
    await gesture.moveTo(b);
    await tester.pump();
    await gesture.moveTo(a);
    await tester.pump();
    expect(commits, isEmpty);
    expect(ticks.length, 2);
    await gesture.up();
    await tester.pumpAndSettle();
    debugPrint('REVERSE_SAME commits=$commits feedback=${ticks.length}');
    expect(commits, isEmpty);
    expect(ticks.length, 2);
  });

  testWidgets('cancel retains preview feedback without a commit', (tester) async {
    final commits = <String>[], ticks = <String>[];
    await setup(tester, commits, ticks, notifySame: false);
    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump();
    expect(commits, isEmpty);
    expect(ticks, isEmpty);
    await gesture.moveTo(tester.getCenter(find.text('b')));
    await tester.pump();
    expect(commits, isEmpty);
    expect(ticks.length, 1);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(commits, isEmpty);
    expect(ticks.length, 1);
  });
}
