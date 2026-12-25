import 'package:fitness_exercise_application/features/shell/presentation/widgets/shell_minimize_dock_host.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar_fallback.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_nav_tab_item.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pull_to_refresh.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('minimized fallback centers on scroll in $direction', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            builder: (context, child) =>
                Directionality(textDirection: direction, child: child!),
            home: ShellMinimizeDockHost(
              backgroundColor: Colors.black,
              useSidebar: false,
              currentIndex: 0,
              onChanged: (_) {},
              onNativeChanged: (_) {},
              body: ListView.builder(
                itemCount: 100,
                itemBuilder: (_, i) =>
                    SizedBox(height: 80, child: Text('item $i')),
              ),
            ),
          ),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -100));
      await tester.pumpAndSettle();
      final host = find.byType(AetronBottomBarFallback);
      expect(tester.widget<AetronBottomBarFallback>(host).minimized, isTrue);
      final pill = find.descendant(
        of: host,
        matching: find.byType(AnimatedContainer),
      );
      expect(pill, findsOneWidget);
      expect(
        tester.getCenter(pill).dx,
        closeTo(tester.getCenter(host).dx, 1.0),
      );
    });
  }
  testWidgets('fallback dock minimizes on downward scrolling and expands', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: ShellMinimizeDockHost(
            backgroundColor: Colors.black,
            useSidebar: false,
            currentIndex: 0,
            onChanged: (_) {},
            onNativeChanged: (_) {},
            body: ListView.builder(
              itemCount: 100,
              itemBuilder: (_, i) =>
                  SizedBox(height: 80, child: Text('item $i')),
            ),
          ),
        ),
      ),
    );
    expect(
      tester
          .widget<AetronBottomBarFallback>(find.byType(AetronBottomBarFallback))
          .minimized,
      false,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AetronBottomBarFallback>(find.byType(AetronBottomBarFallback))
          .minimized,
      true,
    );
    await tester.drag(find.byType(ListView), const Offset(0, 50));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AetronBottomBarFallback>(find.byType(AetronBottomBarFallback))
          .minimized,
      false,
    );
  });
  for (final reduced in [false, true]) {
    for (final index in [0, 2, 3, 4]) {
      testWidgets(
        'fallback tab $index reduceMotion=$reduced expands on tap and tab switch',
        (tester) async {
          Widget app(int current) => ProviderScope(
            child: MaterialApp(
              theme: KineticTheme.darkTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: reduced),
                child: child!,
              ),
              home: ShellMinimizeDockHost(
                backgroundColor: Colors.black,
                useSidebar: false,
                currentIndex: current,
                onChanged: (_) {},
                onNativeChanged: (_) {},
                body: ListView.builder(
                  itemCount: 100,
                  itemBuilder: (_, i) =>
                      SizedBox(height: 80, child: Text('item $i')),
                ),
              ),
            ),
          );
          bool minimized() => tester
              .widget<AetronBottomBarFallback>(
                find.byType(AetronBottomBarFallback),
              )
              .minimized;
          await tester.pumpWidget(app(index));
          await tester.drag(find.byType(ListView), const Offset(0, -100));
          await tester.pumpAndSettle();
          expect(minimized(), isTrue);
          expect(find.byType(DockNavTabItem), findsOneWidget);
          await tester.tap(find.byType(DockNavTabItem));
          await tester.pumpAndSettle();
          expect(minimized(), isFalse);
          await tester.drag(find.byType(ListView), const Offset(0, -100));
          await tester.pumpAndSettle();
          expect(minimized(), isTrue);
          await tester.pumpWidget(app(index == 0 ? 2 : 0));
          await tester.pumpAndSettle();
          expect(minimized(), isFalse);
        },
      );
    }
  }
  testWidgets('exact collapse, expansion and top boundaries', (tester) async {
    final source = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: ShellMinimizeDockHost(
            backgroundColor: Colors.black,
            useSidebar: false,
            currentIndex: 0,
            onChanged: (_) {},
            onNativeChanged: (_) {},
            body: SizedBox(key: source),
          ),
        ),
      ),
    );
    bool minimized() => tester
        .widget<AetronBottomBarFallback>(find.byType(AetronBottomBarFallback))
        .minimized;
    Future<void> update(double pixels, double delta) async {
      ScrollUpdateNotification(
        metrics: FixedScrollMetrics(
          minScrollExtent: 0,
          maxScrollExtent: 1000,
          pixels: pixels,
          viewportDimension: 400,
          axisDirection: AxisDirection.down,
          devicePixelRatio: 1,
        ),
        context: source.currentContext!,
        scrollDelta: delta,
      ).dispatch(source.currentContext);
      await tester.pump();
    }

    await update(100, 25);
    expect(minimized(), isFalse);
    await update(101, 1);
    expect(minimized(), isTrue);
    await update(88, -13);
    expect(minimized(), isTrue);
    await update(87, -1);
    expect(minimized(), isFalse);
    await update(100, 26);
    expect(minimized(), isTrue);
    await update(12, -1);
    expect(minimized(), isFalse);
  });
  for (final index in [0, 2, 3, 4]) {
    testWidgets('tab $index scroll hierarchy propagates through refresh', (
      tester,
    ) async {
      final Widget scroll = index == 0 || index == 2
          ? CustomScrollView(
              slivers: [
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => SizedBox(height: 80, child: Text('row $i')),
                    childCount: 100,
                  ),
                ),
              ],
            )
          : ListView.builder(
              itemCount: 100,
              itemBuilder: (_, i) =>
                  SizedBox(height: 80, child: Text('row $i')),
            );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: ShellMinimizeDockHost(
              backgroundColor: Colors.black,
              useSidebar: false,
              currentIndex: index,
              onChanged: (_) {},
              onNativeChanged: (_) {},
              body: NotificationListener<ScrollNotification>(
                onNotification: (_) => false,
                child: KineticPullToRefresh(
                  onRefresh: () async {},
                  child: scroll,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AetronBottomBarFallback>(
              find.byType(AetronBottomBarFallback),
            )
            .minimized,
        isTrue,
      );
    });
  }
  testWidgets('native dock receives minimized state and expands on -1', (
    tester,
  ) async {
    const channel = MethodChannel('aetron/liquid_glass');
    final messenger = tester.binding.defaultBinaryMessenger;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    messenger.setMockMethodCallHandler(channel, (_) async => true);
    await NativeLiquidGlass.initialize();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme.copyWith(platform: TargetPlatform.iOS),
          home: ShellMinimizeDockHost(
            backgroundColor: Colors.black,
            useSidebar: false,
            currentIndex: 0,
            onChanged: (_) {},
            onNativeChanged: (_) {},
            body: ListView.builder(
              itemCount: 100,
              itemBuilder: (_, i) =>
                  SizedBox(height: 80, child: Text('row $i')),
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<NativeGlassControl>(find.byType(NativeGlassControl))
          .properties['minimized'],
      isTrue,
    );
    tester
        .widget<NativeGlassControl>(find.byType(NativeGlassControl))
        .onTap(-1);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<NativeGlassControl>(find.byType(NativeGlassControl))
          .properties['minimized'],
      isFalse,
    );
    await tester.pumpWidget(const SizedBox());
    messenger.setMockMethodCallHandler(channel, (_) async => false);
    await NativeLiquidGlass.initialize();
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });
  testWidgets('activity never minimizes', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: ShellMinimizeDockHost(
            backgroundColor: Colors.black,
            useSidebar: false,
            currentIndex: 1,
            onChanged: (_) {},
            onNativeChanged: (_) {},
            body: ListView.builder(
              itemCount: 100,
              itemBuilder: (_, i) =>
                  SizedBox(height: 80, child: Text('item $i')),
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AetronBottomBarFallback>(find.byType(AetronBottomBarFallback))
          .minimized,
      isFalse,
    );
  });
}
