import 'dart:ui' as ui;
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_tab_spec.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/sidebar_nav_item.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar_fallback.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    final f = FontLoader('packages/flutter_lucide/lucide');
    f.addFont(rootBundle.load('packages/flutter_lucide/lib/fonts/lucide.ttf'));
    await f.load();
  });
  for (final vi in [false, true]) {
    for (final selected in [false, true]) {
      testWidgets(
        'Analytics sidebar draws four distinct columns and taps vi=$vi selected=$selected',
        (tester) async {
          var tapped = 0;
          final key = GlobalKey();
          final spec = kDockTabSpecs.singleWhere((s) => s.tabIndex == 3);
          await tester.pumpWidget(
            MaterialApp(
              theme: KineticTheme.darkTheme,
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: RepaintBoundary(
                    key: key,
                    child: SizedBox(
                      width: 64,
                      height: 44,
                      child: SidebarNavItem(
                        spec: spec,
                        lang: vi ? AppLanguage.vi : AppLanguage.en,
                        selected: selected,
                        expandFactor: 0,
                        opaque: true,
                        useGlass: false,
                        innerRadius: 12,
                        onTap: () => tapped++,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.bySemanticsLabel(vi ? 'Phân tích' : 'Analytics'),
            findsOneWidget,
          );
          await tester.tap(find.byType(SidebarNavItem));
          await tester.pumpAndSettle();
          expect(tapped, 1);
          final box =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final result = await tester.runAsync(() async {
            final image = await box.toImage(pixelRatio: 3);
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            final y = (28 * 3).round();
            final hits = <bool>[];
            for (var x = 12 * 3; x < 40 * 3; x++) {
              final i = (y * image.width + x) * 4;
              hits.add(
                selected
                    ? (bytes[i + 2] > 210 &&
                          bytes[i] < 160 &&
                          bytes[i + 1] > 110)
                    : bytes[i + 3] > 80,
              );
            }
            var groups = 0;
            var previous = false;
            for (final hit in hits) {
              if (hit && !previous) groups++;
              previous = hit;
            }
            return groups;
          });
          expect(
            result,
            4,
            reason:
                'four separated foreground strokes at their common lower edge',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets(
    'real fallback dock selects Analytics and minimized item expands',
    (tester) async {
      var selected = -1;
      var expanded = 0;
      const metrics = KineticDockMetrics(
        horizontalMargin: 12,
        bottomMargin: 12,
        height: 72,
        maxWidth: 390,
        centerOrbSize: 48,
      );
      Widget dock({required int index, required bool minimized}) => MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: Center(
            child: AetronBottomBarFallback(
              currentIndex: index,
              lang: AppLanguage.en,
              metrics: metrics,
              viewportWidth: 390,
              minimized: minimized,
              onChanged: (value) => selected = value,
              onExpand: () => expanded++,
            ),
          ),
        ),
      );
      await tester.pumpWidget(dock(index: 0, minimized: false));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Analytics'));
      await tester.pumpAndSettle();
      expect(selected, 3);
      await tester.pumpWidget(dock(index: 3, minimized: true));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Analytics'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Analytics'));
      await tester.pumpAndSettle();
      expect(expanded, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
