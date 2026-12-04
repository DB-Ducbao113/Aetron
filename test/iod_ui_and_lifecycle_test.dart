import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/indoor_outdoor_state.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/workout_environment_badge.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod_ground_truth_sheet.dart';

void main() {
  group('IOD UI and Lifecycle Integration Tests', () {
    testWidgets('Workout environment badge displays each localized hint', (
      tester,
    ) async {
      for (final (hint, vietnamese, expected) in [
        ('indoor', true, 'Trong nhà'),
        ('outdoor', true, 'Ngoài trời'),
        ('detecting', true, 'Đang xác định'),
        ('indoor', false, 'Indoor'),
        ('outdoor', false, 'Outdoor'),
        ('detecting', false, 'Determining'),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 245,
                  child: WorkoutEnvironmentBadge(
                    environmentHint: hint,
                    isVi: vietnamese,
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.text(expected), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
      'Environment badge permits ground-truth labels only outside Release',
      (tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(
                body: Center(
                  child: WorkoutEnvironmentBadge(
                    environmentHint: 'detecting',
                    isVi: true,
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byType(WorkoutEnvironmentBadge));
        await tester.pumpAndSettle();

        if (kReleaseMode) {
          expect(find.byType(IodGroundTruthSheet), findsNothing);
          return;
        }
        expect(find.byType(IodGroundTruthSheet), findsOneWidget);
        expect(find.text('Đánh dấu Môi trường (Ground Truth)'), findsOneWidget);
        expect(find.text('Trong nhà'), findsOneWidget);
        expect(find.text('Ngoài trời'), findsOneWidget);
        expect(find.text('Điểm chuyển tiếp (Cửa/Lối vào)'), findsOneWidget);
        expect(find.text('Hẻm đô thị / Nhà cao tầng'), findsOneWidget);
        expect(find.text('Gần cửa sổ'), findsOneWidget);
      },
    );

    testWidgets('Tapping Ground Truth Chip updates activeGroundTruth', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: IodGroundTruthSheet(isVi: true)),
          ),
        ),
      );

      // Tap on 'Điểm chuyển tiếp (Cửa/Lối vào)' chip
      await tester.tap(find.text('Điểm chuyển tiếp (Cửa/Lối vào)'));
      await tester.pump();

      final state = container.read(iodControllerProvider);
      expect(
        state.activeGroundTruth,
        equals(GroundTruthEnvironment.transition),
      );
    });
  });
}
