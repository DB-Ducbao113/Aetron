import 'dart:ui' show Tristate;
import 'package:fitness_exercise_application/shared/kinetic/kinetic_drag_selection.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'focus tracks measured transformed item and remains pointer transparent',
    (tester) async {
      final previous = FocusManager.instance.highlightStrategy;
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() => FocusManager.instance.highlightStrategy = previous);
      final calls = <String>[];
      late GlobalKey measured;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: KineticDragSelection<String>(
                snapshot: const SelectionSnapshot(
                  items: [SelectionItem(id: 'a', label: 'Alpha')],
                  visualMatchIds: {'a'},
                  lensAnchorId: 'a',
                ),
                onCommit: calls.add,
                feedback: () {},
                notifySameValue: true,
                itemBuilder: (context, view) {
                  measured = view.layoutKey;
                  return SizedBox(
                    width: 100,
                    height: 60,
                    child: Align(
                      alignment: Alignment.center,
                      child: Transform.translate(
                        offset: const Offset(7, 0),
                        child: SizedBox(
                          key: view.layoutKey,
                          width: 70,
                          height: 44,
                          child: const Text('A'),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final focus = find.byKey(const ValueKey('kinetic-selection-focus'));
      expect(tester.getRect(focus), tester.getRect(find.byKey(measured)));
      await tester.tapAt(tester.getCenter(focus));
      await tester.pumpAndSettle();
      expect(calls, ['a']);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(focus, findsNothing);
    },
  );
  for (final brightness in Brightness.values) {
    for (final reducedMotion in [false, true]) {
      testWidgets('focus paint $brightness reducedMotion=$reducedMotion', (
        tester,
      ) async {
        final previous = FocusManager.instance.highlightStrategy;
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        addTearDown(() => FocusManager.instance.highlightStrategy = previous);
        final theme = KineticTheme.buildTheme(brightness);
        final primary = theme.colorScheme.primary;
        final surface = theme.colorScheme.surface;
        final ratio =
            (primary.computeLuminance() + .05) /
            (surface.computeLuminance() + .05);
        expect(ratio > 1 ? ratio : 1 / ratio, greaterThanOrEqualTo(3));
        final commits = <String>[];
        var disabled = false;
        var removed = false;
        late StateSetter update;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reducedMotion),
              child: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) {
                    update = setState;
                    return Center(
                      child: KineticDragSelection<String>(
                        snapshot: SelectionSnapshot(
                          items: [
                            if (!removed)
                              SelectionItem(
                                id: 'a',
                                label: 'Alpha',
                                enabled: !disabled,
                              ),
                            const SelectionItem(id: 'b', label: 'Beta'),
                          ],
                          visualMatchIds: const {'b'},
                          lensAnchorId: 'b',
                        ),
                        onCommit: commits.add,
                        feedback: () {},
                        notifySameValue: true,
                        itemBuilder: (context, view) => SizedBox(
                          key: view.layoutKey,
                          width: 80,
                          height: 50,
                          child: Center(child: Text(view.id)),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final focus = find.byKey(const ValueKey('kinetic-selection-focus'));
        expect(focus, findsOneWidget);
        expect(tester.getSize(focus), const Size(80, 50));
        expect(
          tester.getRect(focus).contains(tester.getCenter(find.text('a'))),
          isTrue,
        );
        final decoration =
            tester.widget<DecoratedBox>(focus).decoration as BoxDecoration;
        expect((decoration.border! as Border).top.color, primary);
        expect(commits, isEmpty);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(commits, ['a']);
        update(() => disabled = true);
        await tester.pumpAndSettle();
        expect(focus, findsNothing);
        update(() {
          disabled = false;
          removed = true;
        });
        await tester.pumpAndSettle();
        expect(focus, findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(focus, findsOneWidget);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pump();
        expect(focus, findsNothing);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      });
    }
  }
  testWidgets(
    'drag previews without committing, crosses and reverses, then commits once',
    (tester) async {
      final commits = <String>[];
      var ticks = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: KineticDragSelection<String>(
                snapshot: SelectionSnapshot(
                  items: const [
                    SelectionItem(id: 'a', label: 'A'),
                    SelectionItem(id: 'b', label: 'B'),
                    SelectionItem(id: 'c', label: 'C'),
                  ],
                  visualMatchIds: const {'a'},
                  lensAnchorId: 'a',
                ),
                onCommit: commits.add,
                feedback: () {
                  ticks++;
                },
                notifySameValue: true,
                itemBuilder: (context, state) => SizedBox(
                  key: state.layoutKey,
                  width: state.id == 'b' ? 100 : 70,
                  height: 50,
                  child: Center(child: Text(state.id)),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final a = tester.getCenter(find.text('a'));
      final b = tester.getCenter(find.text('b'));
      final c = tester.getCenter(find.text('c'));
      final gesture = await tester.startGesture(a);
      await gesture.moveTo(c);
      await tester.pump();
      expect(commits, isEmpty);
      expect(ticks, 2);
      await gesture.moveTo(b);
      await tester.pump();
      expect(ticks, 3);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(commits, ['b']);
      expect(ticks, 3);
    },
  );
  testWidgets(
    'tap and semantics use the same commit path with enabled items only',
    (tester) async {
      final commits = <String>[];
      var ticks = 0;
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: KineticDragSelection<String>(
                snapshot: const SelectionSnapshot(
                  items: [
                    SelectionItem(id: 'a', label: 'Alpha'),
                    SelectionItem(id: 'b', label: 'Beta', enabled: false),
                    SelectionItem(id: 'c', label: 'Gamma'),
                  ],
                  visualMatchIds: {'a'},
                  lensAnchorId: 'a',
                ),
                onCommit: commits.add,
                feedback: () {
                  ticks++;
                },
                notifySameValue: true,
                itemBuilder: (context, state) => SizedBox(
                  key: state.layoutKey,
                  width: 80,
                  height: 48,
                  child: Center(child: Text(state.id)),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Alpha'), findsOneWidget);
      expect(find.bySemanticsLabel('Beta'), findsOneWidget);
      await tester.tapAt(tester.getCenter(find.text('b')));
      await tester.pump();
      expect(commits, isEmpty);
      await tester.tapAt(tester.getCenter(find.text('c')));
      await tester.pump();
      expect(commits, ['c']);
      expect(ticks, 0);
      handle.dispose();
    },
  );
  testWidgets(
    'invalid transformed geometry hides and later restores the authoritative lens',
    (tester) async {
      final scale = ValueNotifier<double>(1);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: KineticDragSelection<String>(
                snapshot: const SelectionSnapshot(
                  items: [
                    SelectionItem(id: 'a', label: 'Alpha'),
                    SelectionItem(id: 'b', label: 'Beta'),
                  ],
                  visualMatchIds: {'a'},
                  lensAnchorId: 'a',
                ),
                onCommit: (_) {},
                feedback: () {},
                notifySameValue: true,
                itemBuilder: (context, state) => ValueListenableBuilder<double>(
                  valueListenable: scale,
                  builder: (context, value, child) => Transform.scale(
                    scale: state.id == 'a' ? value : 1,
                    child: child,
                  ),
                  child: SizedBox(
                    key: state.layoutKey,
                    width: state.id == 'a' ? 60 : 100,
                    height: 48,
                    child: Text(state.id),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final lens = find.byKey(const ValueKey('kinetic-selection-lens'));
      expect(lens, findsOneWidget);
      final original = tester.getRect(lens);
      scale.value = 0;
      await tester.pumpAndSettle();
      expect(lens, findsNothing);
      scale.value = 1;
      await tester.pumpAndSettle();
      expect(lens, findsOneWidget);
      expect(tester.getRect(lens), original);
      scale.dispose();
    },
  );
  testWidgets(
    'lens follows the pointer during capture and settles only on release',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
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
                itemBuilder: (context, state) => SizedBox(
                  key: state.layoutKey,
                  width: 100,
                  height: 48,
                  child: Text(state.id),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final lens = find.byKey(const ValueKey('kinetic-selection-lens'));
      final a = tester.getCenter(find.text('a'));
      final target = a + const Offset(40, 0);
      final drag = await tester.startGesture(a);
      await drag.moveTo(target);
      await tester.pump();
      expect(tester.getCenter(lens).dx, closeTo(target.dx, 1));
      expect(commits, isEmpty);
      await drag.up();
      await tester.pumpAndSettle();
      expect(commits, ['a']);
    },
  );
  testWidgets('invalid duplicate IDs never commit or crash', (tester) async {
    final commits = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KineticDragSelection<String>(
            snapshot: const SelectionSnapshot(
              items: [
                SelectionItem(id: 'a', label: 'Alpha'),
                SelectionItem(id: 'a', label: 'Again'),
              ],
              visualMatchIds: {'a'},
              lensAnchorId: 'a',
            ),
            onCommit: commits.add,
            feedback: () {},
            notifySameValue: true,
            itemBuilder: (context, view) => SizedBox(
              key: view.layoutKey,
              width: 60,
              height: 48,
              child: Text(view.id),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    expect(commits, isEmpty);
  });
  testWidgets(
    'external selection change cancels active capture with no callback',
    (tester) async {
      final selected = ValueNotifier<String>('a');
      final commits = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ValueListenableBuilder<String>(
                valueListenable: selected,
                builder: (context, current, _) => KineticDragSelection<String>(
                  snapshot: SelectionSnapshot(
                    items: const [
                      SelectionItem(id: 'a', label: 'Alpha'),
                      SelectionItem(id: 'b', label: 'Beta'),
                    ],
                    visualMatchIds: {current},
                    lensAnchorId: current,
                  ),
                  onCommit: commits.add,
                  feedback: () {},
                  notifySameValue: true,
                  itemBuilder: (context, view) => SizedBox(
                    key: view.layoutKey,
                    width: 100,
                    height: 48,
                    child: Text(view.id),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final a = tester.getCenter(find.text('a'));
      final b = tester.getCenter(find.text('b'));
      final drag = await tester.startGesture(a);
      await drag.moveTo(b);
      await tester.pump();
      selected.value = 'b';
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(commits, isEmpty);
      selected.dispose();
    },
  );
  testWidgets('vertical measured selection follows captured drag', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: KineticDragSelection<String>(
              axis: Axis.vertical,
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
              itemBuilder: (context, view) => SizedBox(
                key: view.layoutKey,
                width: 100,
                height: 60,
                child: Center(child: Text(view.id)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final a = tester.getCenter(find.text('a'));
    final b = tester.getCenter(find.text('b'));
    expect(b.dy, greaterThan(a.dy));
    final drag = await tester.startGesture(a);
    await drag.moveTo(b);
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(commits, ['b']);
  });
  testWidgets('Reduce Motion changes while held and suppresses pickup scale', (
    tester,
  ) async {
    final reduced = ValueNotifier<bool>(false);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ValueListenableBuilder<bool>(
              valueListenable: reduced,
              builder: (context, value, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: value),
                child: child!,
              ),
              child: KineticDragSelection<String>(
                snapshot: const SelectionSnapshot(
                  items: [
                    SelectionItem(id: 'a', label: 'Alpha'),
                    SelectionItem(id: 'b', label: 'Beta'),
                  ],
                  visualMatchIds: {'a'},
                  lensAnchorId: 'a',
                ),
                onCommit: (_) {},
                feedback: () {},
                notifySameValue: true,
                itemBuilder: (context, view) => SizedBox(
                  key: view.layoutKey,
                  width: 100,
                  height: 60,
                  child: Center(child: Text(view.id)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final lens = find.byKey(const ValueKey('kinetic-selection-lens'));
    final originalWidth = tester.getRect(lens).width;
    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getRect(lens).width, greaterThan(originalWidth));
    final scaleFinder = find.byKey(const ValueKey('kinetic-selection-scale'));
    expect(tester.widget<AnimatedScale>(scaleFinder).scale, 1.05);
    reduced.value = true;
    await tester.pump();
    expect(tester.widget<AnimatedScale>(scaleFinder).scale, 1);
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getRect(lens).width, closeTo(originalWidth, .01));
    await gesture.cancel();
    await tester.pumpAndSettle();
    reduced.dispose();
  });
  testWidgets('Reduce Motion stops an active spring at its measured target', (
    tester,
  ) async {
    final selected = ValueNotifier('a');
    final reduced = ValueNotifier(false);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ValueListenableBuilder<bool>(
              valueListenable: reduced,
              builder: (context, value, _) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: value),
                child: ValueListenableBuilder<String>(
                  valueListenable: selected,
                  builder: (context, current, _) =>
                      KineticDragSelection<String>(
                        snapshot: SelectionSnapshot(
                          items: const [
                            SelectionItem(id: 'a', label: 'Alpha'),
                            SelectionItem(id: 'b', label: 'Beta'),
                          ],
                          visualMatchIds: {current},
                          lensAnchorId: current,
                        ),
                        onCommit: (id) => selected.value = id,
                        feedback: () {},
                        notifySameValue: true,
                        itemBuilder: (context, view) => SizedBox(
                          key: view.layoutKey,
                          width: 100,
                          height: 48,
                          child: Center(child: Text(view.id)),
                        ),
                      ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final a = tester.getCenter(find.text('a'));
    final b = tester.getCenter(find.text('b'));
    final drag = await tester.startGesture(a);
    await drag.moveTo(a + const Offset(65, 0));
    await tester.pump();
    await drag.up();
    await tester.pump(const Duration(milliseconds: 16));
    final lens = find.byKey(const ValueKey('kinetic-selection-lens'));
    expect(lens, findsOneWidget);
    expect(tester.getCenter(lens).dx, lessThan(b.dx - 1));
    reduced.value = true;
    await tester.pump();
    expect(tester.getCenter(lens).dx, closeTo(b.dx, 1));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getCenter(lens).dx, closeTo(b.dx, 1));
    selected.dispose();
    reduced.dispose();
  });
  testWidgets(
    'scrollable strip preserves ordinary scrolling from unselected items',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 160,
                height: 60,
                child: KineticDragSelection<String>(
                  scrollable: true,
                  snapshot: const SelectionSnapshot(
                    items: [
                      SelectionItem(id: 'a', label: 'Alpha'),
                      SelectionItem(id: 'b', label: 'Beta'),
                      SelectionItem(id: 'c', label: 'Gamma'),
                    ],
                    visualMatchIds: {'a'},
                    lensAnchorId: 'a',
                  ),
                  onCommit: commits.add,
                  feedback: () {},
                  notifySameValue: true,
                  itemBuilder: (context, view) => SizedBox(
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
      );
      await tester.pumpAndSettle();
      final before = tester.getCenter(find.text('c')).dx;
      await tester.dragFrom(
        tester.getCenter(find.text('b')),
        const Offset(-70, 0),
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('c')).dx, lessThan(before - 20));
      expect(commits, isEmpty);
    },
  );
  testWidgets('scrollable selected lens captures a drag before scrolling', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 160,
              height: 60,
              child: KineticDragSelection<String>(
                scrollable: true,
                snapshot: const SelectionSnapshot(
                  items: [
                    SelectionItem(id: 'a', label: 'Alpha'),
                    SelectionItem(id: 'b', label: 'Beta'),
                    SelectionItem(id: 'c', label: 'Gamma'),
                  ],
                  visualMatchIds: {'a'},
                  lensAnchorId: 'a',
                ),
                onCommit: commits.add,
                feedback: () {},
                notifySameValue: true,
                itemBuilder: (context, view) => SizedBox(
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
    );
    await tester.pumpAndSettle();
    final a = tester.getCenter(find.text('a'));
    final b = tester.getCenter(find.text('b'));
    final drag = await tester.startGesture(a);
    await drag.moveTo(b);
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(commits, ['b']);
  });
  testWidgets(
    'hold unselected item captures and reaches newly visible item by edge scrolling',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 160,
                height: 60,
                child: KineticDragSelection<String>(
                  scrollable: true,
                  snapshot: const SelectionSnapshot(
                    items: [
                      SelectionItem(id: 'a', label: 'Alpha'),
                      SelectionItem(id: 'b', label: 'Beta'),
                      SelectionItem(id: 'c', label: 'Gamma'),
                      SelectionItem(id: 'd', label: 'Delta'),
                    ],
                    visualMatchIds: {},
                    lensAnchorId: null,
                  ),
                  onCommit: commits.add,
                  feedback: () {},
                  notifySameValue: true,
                  itemBuilder: (context, view) => SizedBox(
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
      );
      await tester.pumpAndSettle();
      final start = tester.getCenter(find.text('b'));
      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveTo(start + const Offset(35, 0));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 90));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(commits, ['c']);
    },
  );
  testWidgets(
    'crossing feedback suppresses duplicate release feedback and tap gets one',
    (tester) async {
      var ticks = 0;
      final commits = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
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
                feedback: () => ticks++,
                commitFeedback: true,
                notifySameValue: true,
                itemBuilder: (context, view) => SizedBox(
                  key: view.layoutKey,
                  width: 80,
                  height: 50,
                  child: Center(child: Text(view.id)),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final a = tester.getCenter(find.text('a'));
      final b = tester.getCenter(find.text('b'));
      await tester.tapAt(b);
      await tester.pumpAndSettle();
      expect(ticks, 1);
      final drag = await tester.startGesture(a);
      await drag.moveTo(b);
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(ticks, 2);
      expect(commits, ['b', 'b']);
    },
  );

  testWidgets('second pointer cancels capture and cannot take over', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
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
              itemBuilder: (context, view) => SizedBox(
                key: view.layoutKey,
                width: 80,
                height: 50,
                child: Center(child: Text(view.id)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final a = tester.getCenter(find.text('a'));
    final b = tester.getCenter(find.text('b'));
    final first = await tester.startGesture(a, pointer: 1);
    await first.moveTo(b);
    await tester.pump();
    final second = await tester.startGesture(b, pointer: 2);
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(commits, isEmpty);
  });
  testWidgets('pointer cancellation restores anchor without committing', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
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
              itemBuilder: (context, view) => SizedBox(
                key: view.layoutKey,
                width: 80,
                height: 50,
                child: Center(child: Text(view.id)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final lens = find.byKey(const ValueKey('kinetic-selection-lens'));
    final original = tester.getRect(lens);
    final drag = await tester.startGesture(tester.getCenter(find.text('a')));
    await drag.moveTo(tester.getCenter(find.text('b')));
    await tester.pump();
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(commits, isEmpty);
    expect(tester.getRect(lens), original);
  });
  testWidgets(
    'iOS leading edge is not captured by selection on a pushed route',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: Align(
                        alignment: Alignment.centerLeft,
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
                          itemBuilder: (context, view) => SizedBox(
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
                child: const Text('push'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle();
      final y = tester.getCenter(find.text('a')).dy;
      final drag = await tester.startGesture(Offset(10, y));
      await drag.moveBy(const Offset(30, 0));
      await tester.pump();
      await drag.moveBy(const Offset(500, 0));
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(commits, isEmpty);
      expect(find.text('push'), findsOneWidget);
    },
  );
  testWidgets(
    'invalid target geometry interrupts an active spring and restores anchor later',
    (tester) async {
      final scale = ValueNotifier<double>(1);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: KineticDragSelection<String>(
                snapshot: const SelectionSnapshot(
                  items: [
                    SelectionItem(id: 'a', label: 'Alpha'),
                    SelectionItem(id: 'b', label: 'Beta'),
                  ],
                  visualMatchIds: {'a'},
                  lensAnchorId: 'a',
                ),
                onCommit: (_) {},
                feedback: () {},
                notifySameValue: true,
                itemBuilder: (context, view) => ValueListenableBuilder<double>(
                  valueListenable: scale,
                  builder: (context, value, child) => Transform.scale(
                    scale: view.id == 'b' ? value : 1,
                    child: child,
                  ),
                  child: SizedBox(
                    key: view.layoutKey,
                    width: 100,
                    height: 50,
                    child: Center(child: Text(view.id)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final lens = find.byKey(const ValueKey('kinetic-selection-lens'));
      final anchor = tester.getRect(lens);
      final a = tester.getCenter(find.text('a'));
      final drag = await tester.startGesture(a);
      await drag.moveTo(a + const Offset(65, 0));
      await tester.pump();
      await drag.up();
      await tester.pump(const Duration(milliseconds: 16));
      scale.value = 0;
      await tester.pump();
      await tester.pump();
      expect(tester.getRect(lens), anchor);
      scale.value = 1;
      await tester.pumpAndSettle();
      expect(tester.getRect(lens), anchor);
      scale.dispose();
    },
  );
  testWidgets('RTL edge scrolling reaches later logical items', (tester) async {
    final commits = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: SizedBox(
                width: 160,
                height: 60,
                child: KineticDragSelection<String>(
                  scrollable: true,
                  snapshot: const SelectionSnapshot(
                    items: [
                      SelectionItem(id: 'a', label: 'Alpha'),
                      SelectionItem(id: 'b', label: 'Beta'),
                      SelectionItem(id: 'c', label: 'Gamma'),
                    ],
                    visualMatchIds: {},
                    lensAnchorId: null,
                  ),
                  onCommit: commits.add,
                  feedback: () {},
                  notifySameValue: true,
                  itemBuilder: (context, view) => SizedBox(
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
    );
    await tester.pumpAndSettle();
    final b = tester.getCenter(find.text('b'));
    final gesture = await tester.startGesture(b);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(b - const Offset(35, 0));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(commits, ['c']);
  });
  testWidgets(
    'all visual matches remain selected and caller decides same-value suppression',
    (tester) async {
      final handle = tester.ensureSemantics();
      final commits = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: KineticDragSelection<String>(
                snapshot: const SelectionSnapshot(
                  items: [
                    SelectionItem(id: 'a', label: 'Alpha'),
                    SelectionItem(id: 'b', label: 'Beta'),
                    SelectionItem(id: 'c', label: 'Gamma'),
                  ],
                  visualMatchIds: {'a', 'b'},
                  lensAnchorId: 'a',
                ),
                onCommit: commits.add,
                feedback: () {},
                notifySameValue: false,
                isSameValue: (id) => id == 'a',
                itemBuilder: (context, view) => SizedBox(
                  key: view.layoutKey,
                  width: 80,
                  height: 50,
                  child: Center(child: Text(view.id)),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Alpha'))
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Beta'))
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Gamma'))
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isFalse,
      );
      await tester.tapAt(tester.getCenter(find.text('a')));
      await tester.pumpAndSettle();
      expect(commits, isEmpty);
      await tester.tapAt(tester.getCenter(find.text('b')));
      await tester.pumpAndSettle();
      expect(commits, ['b']);
      handle.dispose();
    },
  );
  testWidgets(
    'vertical scrolling yields to an unselected row and captures the selected row',
    (tester) async {
      final commits = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 160,
                height: 120,
                child: KineticDragSelection<String>(
                  axis: Axis.vertical,
                  scrollable: true,
                  snapshot: const SelectionSnapshot(
                    items: [
                      SelectionItem(id: 'a', label: 'Alpha'),
                      SelectionItem(id: 'b', label: 'Beta'),
                      SelectionItem(id: 'c', label: 'Gamma'),
                    ],
                    visualMatchIds: {'a'},
                    lensAnchorId: 'a',
                  ),
                  onCommit: commits.add,
                  feedback: () {},
                  notifySameValue: true,
                  itemBuilder: (context, view) => SizedBox(
                    key: view.layoutKey,
                    width: 160,
                    height: 60,
                    child: Center(child: Text(view.id)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final a = tester.getCenter(find.text('a'));
      final b = tester.getCenter(find.text('b'));
      final drag = await tester.startGesture(a);
      await drag.moveTo(b);
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(commits, ['b']);
      final cBefore = tester.getCenter(find.text('c')).dy;
      await tester.dragFrom(
        tester.getCenter(find.text('b')),
        const Offset(0, -40),
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('c')).dy, lessThan(cBefore));
      expect(commits, ['b']);
    },
  );
  testWidgets('coincident centers have no extra zero-width feedback region', (
    tester,
  ) async {
    var ticks = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: KineticDragSelection<String>(
              snapshot: const SelectionSnapshot(
                items: [
                  SelectionItem(id: 'a', label: 'Alpha'),
                  SelectionItem(id: 'b', label: 'Beta'),
                  SelectionItem(id: 'c', label: 'Gamma'),
                ],
                visualMatchIds: {'a'},
                lensAnchorId: 'a',
              ),
              onCommit: (_) {},
              feedback: () => ticks++,
              notifySameValue: true,
              itemBuilder: (context, view) => Transform.translate(
                offset: view.id == 'b' ? const Offset(-80, 0) : Offset.zero,
                child: SizedBox(
                  key: view.layoutKey,
                  width: 80,
                  height: 50,
                  child: Center(child: Text(view.id)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final start = tester.getCenter(find.text('a'));
    final end = tester.getCenter(find.text('c'));
    final drag = await tester.startGesture(start);
    await drag.moveTo(end);
    await tester.pump();
    expect(ticks, 1);
    await drag.cancel();
    await tester.pumpAndSettle();
  });
  testWidgets('keyboard activation uses the same committed callback', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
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
              itemBuilder: (context, view) => SizedBox(
                key: view.layoutKey,
                width: 80,
                height: 50,
                child: Center(child: Text(view.id)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(commits, ['a']);
  });

  testWidgets('app inactivity cancels capture and permits a fresh gesture', (
    tester,
  ) async {
    final commits = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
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
              itemBuilder: (context, view) => SizedBox(
                key: view.layoutKey,
                width: 80,
                height: 50,
                child: Center(child: Text(view.id)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final a = tester.getCenter(find.text('a'));
    final b = tester.getCenter(find.text('b'));
    final drag = await tester.startGesture(a);
    await drag.moveTo(b);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await drag.up();
    await tester.pumpAndSettle();
    expect(commits, isEmpty);
    await tester.tapAt(b);
    await tester.pumpAndSettle();
    expect(commits, ['b']);
  });
}
