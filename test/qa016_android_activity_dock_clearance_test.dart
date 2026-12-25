import 'package:fitness_exercise_application/features/activity/presentation/screens/activity_screen.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Android nested Activity retains real dock clearance when inherited safe area is removed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    tester.view.viewPadding = const FakeViewPadding(bottom: 126);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.lightTheme.copyWith(platform: TargetPlatform.android),
          home: Scaffold(
            extendBody: true,
            body: Builder(
              builder: (context) => MediaQuery.removeViewPadding(
                context: context,
                removeBottom: true,
                child: const ActivityScreen(showMapTiles: false),
              ),
            ),
            bottomNavigationBar: AetronBottomBar(
              currentIndex: 1,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final button = find.ancestor(
      of: find.text('Start Running'),
      matching: find.byType(KineticButton),
    );
    final dock = find.byType(AetronBottomBar);
    expect(button, findsOneWidget);
    expect(dock, findsOneWidget);
    expect(
      tester.getRect(button).bottom,
      lessThan(tester.getRect(dock).top),
      reason: 'Action must remain wholly above the outer dock even after an inner Scaffold removes safe padding',
    );
  });
}
