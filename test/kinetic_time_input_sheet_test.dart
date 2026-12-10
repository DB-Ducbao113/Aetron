import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_time_input_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_text_field.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KineticTimeInputSheet Widget Tests', () {
    testWidgets('keyboard inset changes preserve the active time input client', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      String? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showKineticTimeInputSheet(
                    context,
                    initialTime: '08:00',
                    isVi: false,
                  );
                },
                child: const Text('Open picker'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open picker'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(KineticTextField).first);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.hasAnyClients, isTrue);

      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      // Use the existing IME client: tester.enterText would reopen a lost one.
      tester.testTextInput.enterText('09');
      await tester.pumpAndSettle();
      expect(find.text('09'), findsOneWidget);
      tester.testTextInput.enterText('30');
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(result, '09:30');
    });

    testWidgets(
      'renders initial time, preset chips, and confirm/cancel buttons',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: KineticTheme.darkTheme,
            home: const Scaffold(
              body: KineticTimeInputSheet(initialTime: '08:30', isVi: true),
            ),
          ),
        );

        // Verify Title and Subtitle
        expect(find.text('Cài đặt thời gian'), findsOneWidget);
        expect(find.text('Giờ'), findsOneWidget);
        expect(find.text('Phút'), findsOneWidget);

        // Verify Text fields
        expect(find.text('08'), findsOneWidget);
        expect(find.text('30'), findsOneWidget);

        // Verify Preset chips are visible
        expect(find.text('06:00'), findsOneWidget);
        expect(find.text('07:00'), findsOneWidget);
        expect(find.text('18:00'), findsOneWidget);
        expect(find.text('22:00'), findsOneWidget);

        // Verify Buttons
        expect(find.text('Xác nhận'), findsOneWidget);
        expect(find.text('Hủy'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping preset chip updates time and confirm returns updated time',
      (tester) async {
        String? result;

        await tester.pumpWidget(
          MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await showKineticTimeInputSheet(
                      context,
                      initialTime: '08:00',
                      isVi: true,
                    );
                  },
                  child: const Text('Open Picker'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Picker'));
        await tester.pumpAndSettle();

        // Tap preset chip 18:00
        await tester.ensureVisible(find.text('18:00'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('18:00'));
        await tester.pumpAndSettle();

        // Tap Confirm
        await tester.tap(find.text('Xác nhận'));
        await tester.pumpAndSettle();

        expect(result, '18:00');
      },
    );

    testWidgets('stepper arrows adjust hour and minute', (tester) async {
      String? result;

      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showKineticTimeInputSheet(
                    context,
                    initialTime: '08:00',
                    isVi: true,
                  );
                },
                child: const Text('Open Picker'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Picker'));
      await tester.pumpAndSettle();

      // Tap Up arrow on hour (first up arrow)
      await tester.tap(find.byKey(const ValueKey('time-hour-inc')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('time-minute-inc')));
      await tester.pumpAndSettle();

      // Tap Confirm
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();

      expect(result, '09:01');
    });

    testWidgets('cancelling returns null', (tester) async {
      String? result = 'initial';

      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await showKineticTimeInputSheet(
                    context,
                    initialTime: '08:00',
                    isVi: true,
                  );
                },
                child: const Text('Open Picker'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Picker'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();

      expect(result, isNull);
    });
  });
}
