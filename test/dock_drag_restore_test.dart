import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar_fallback.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_sliding_indicator.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final kind in ['dock', 'segmented', 'button']) {
    testWidgets('native $kind gesture routing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: NativeGlassControl(properties: {'kind': kind}, onTap: (_) {}),
        ),
      );
      final view = tester.widget<UiKitView>(find.byType(UiKitView));
      if (kind == 'button') {
        expect(view.gestureRecognizers ?? {}, isEmpty);
      } else {
        expect(
          view.gestureRecognizers!.any(
            (factory) => factory.type == EagerGestureRecognizer,
          ),
          isTrue,
        );
      }
    });
  }
  testWidgets('hold then drag fallback commits final tab once', (tester) async {
    final results = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 350,
              height: 64,
              child: AetronBottomBarFallback(
                currentIndex: 0,
                lang: AppLanguage.en,
                metrics: const KineticDockMetrics(
                  horizontalMargin: 0,
                  bottomMargin: 0,
                  height: 64,
                  maxWidth: 350,
                  centerOrbSize: 32,
                ),
                viewportWidth: 350,
                minimized: false,
                onChanged: results.add,
              ),
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(find.byType(AetronBottomBarFallback));
    final gesture = await tester.startGesture(
      Offset(rect.left + 35, rect.center.dy),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(Offset(rect.left + 175, rect.center.dy));
    await tester.pump();
    expect(
      tester
          .widget<DockSlidingIndicator>(find.byType(DockSlidingIndicator))
          .dragSlot,
      closeTo(2, 0.01),
    );
    expect(results, isEmpty);
    await gesture.moveTo(Offset(rect.left + 245, rect.center.dy));
    await tester.pump();
    await gesture.moveTo(Offset(rect.left + 105, rect.center.dy));
    await tester.pump();
    await gesture.moveTo(Offset(rect.left + 315, rect.center.dy));
    await tester.pump();
    expect(
      tester
          .widget<DockSlidingIndicator>(find.byType(DockSlidingIndicator))
          .dragSlot,
      closeTo(4, 0.01),
    );
    expect(results, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(results, [4]);
  });
}
