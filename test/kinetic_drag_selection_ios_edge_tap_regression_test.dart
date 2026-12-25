import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _openSelector(
  WidgetTester tester,
  List<String> commits, {
  required TextDirection direction,
  required double inset,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: TargetPlatform.iOS),
      builder: (context, child) => Directionality(
        textDirection: direction,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: direction == TextDirection.ltr
                ? EdgeInsets.only(left: inset)
                : EdgeInsets.only(right: inset),
          ),
          child: child!,
        ),
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Directionality(
                  textDirection: direction,
                  child: Scaffold(
                    body: Align(
                      alignment: direction == TextDirection.ltr
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: KineticDragSelection<String>(
                        snapshot: const SelectionSnapshot(
                          items: [
                            SelectionItem(id: 'a', label: 'Alpha'),
                            SelectionItem(id: 'b', label: 'Beta'),
                          ],
                          visualMatchIds: {'a'},
                          lensAnchorId: 'a',
                        ),
                        onCommit: commits.add,
                        feedback: () {},
                        notifySameValue: true,
                        itemBuilder: (_, view) => SizedBox(
                          key: view.layoutKey,
                          width: 80,
                          height: 60,
                          child: Center(child: Text(view.id)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  for (final direction in TextDirection.values) {
    for (final inset in [0.0, 44.0]) {
      testWidgets(
        '$direction inset=$inset edge and neighbor taps commit on release',
        (tester) async {
          final commits = <String>[];
          await _openSelector(
            tester,
            commits,
            direction: direction,
            inset: inset,
          );
          final width =
              tester.view.physicalSize.width / tester.view.devicePixelRatio;
          final y = tester.getCenter(find.text('a')).dy;
          for (final distance in [10.0, 30.0, if (inset > 0) 50.0]) {
            final x = direction == TextDirection.ltr
                ? distance
                : width - distance;
            final gesture = await tester.startGesture(Offset(x, y));
            await tester.pump();
            expect(commits, isEmpty, reason: 'must not commit before release');
            await gesture.up();
            await tester.pumpAndSettle();
            expect(commits, ['a'], reason: 'exactly one commit at $distance');
            commits.clear();
          }
        },
      );

      testWidgets('$direction inset=$inset back swipe pops without selection', (
        tester,
      ) async {
        final commits = <String>[];
        await _openSelector(
          tester,
          commits,
          direction: direction,
          inset: inset,
        );
        final width =
            tester.view.physicalSize.width / tester.view.devicePixelRatio;
        final y = tester.getCenter(find.text('a')).dy;
        final x = direction == TextDirection.ltr ? 10.0 : width - 10.0;
        final delta = direction == TextDirection.ltr ? width * .8 : -width * .8;
        final gesture = await tester.startGesture(Offset(x, y));
        await gesture.moveBy(
          Offset(direction == TextDirection.ltr ? 30 : -30, 0),
        );
        await tester.pump();
        await gesture.moveBy(Offset(delta, 0));
        await tester.pump();
        expect(commits, isEmpty);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.text('Open'), findsOneWidget);
        expect(find.text('a'), findsNothing);
        expect(commits, isEmpty);
      });
    }
  }
}
