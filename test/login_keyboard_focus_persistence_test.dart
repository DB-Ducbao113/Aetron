import 'package:fitness_exercise_application/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/register_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget buildApp(Widget home) => ProviderScope(
    child: MaterialApp(theme: KineticTheme.lightTheme, home: home),
  );

  void configurePhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewInsets = FakeViewPadding.zero;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });
  }

  testWidgets(
    'LoginScreen on iOS preserves AutofillGroup and EditableText across keyboard open/close without finishAutofillContext',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
      configurePhoneViewport(tester);
      await tester.pumpWidget(buildApp(const LoginScreen()));
      await tester.pumpAndSettle();

      final usernameFieldFinder = find.byType(AuthTextField).first;
      final beforeState = tester.state<EditableTextState>(
        find.byType(EditableText).first,
      );
      final beforeAutofill = tester.state<AutofillGroupState>(
        find.byType(AutofillGroup),
      );

      tester.testTextInput.log.clear();

      await tester.tap(usernameFieldFinder);
      await tester.pump();
      expect(beforeState.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      for (final inset in <double>[120, 336, 0, 336]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
      }

      final methods = tester.testTextInput.log.map((c) => c.method).toList();
      final afterState = tester.state<EditableTextState>(
        find.byType(EditableText).first,
      );
      final afterAutofill = tester.state<AutofillGroupState>(
        find.byType(AutofillGroup),
      );

      expect(
        methods,
        isNot(contains('TextInput.finishAutofillContext')),
        reason:
            'Opening keyboard must never dispose AutofillGroup / finishAutofillContext: $methods',
      );
      expect(
        methods,
        isNot(contains('TextInput.hide')),
        reason: 'Opening keyboard must never trigger TextInput.hide: $methods',
      );
      expect(
        methods,
        isNot(contains('TextInput.clearClient')),
        reason:
            'Opening keyboard must never tear down TextInput client: $methods',
      );
      expect(identical(beforeAutofill, afterAutofill), isTrue);
      expect(identical(beforeState, afterState), isTrue);
      expect(afterState.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    },
  );

  testWidgets(
    'LoginScreen on iOS opens keyboard when tapping left, center, or right of empty AuthTextField and wraps surface in TextFieldTapRegion',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
      configurePhoneViewport(tester);
      await tester.pumpWidget(buildApp(const LoginScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(TextFieldTapRegion), findsWidgets);

      final usernameField = find.byType(AuthTextField).first;
      final passwordField = find.byType(AuthTextField).at(1);
      final usernameEditable = tester.state<EditableTextState>(
        find.byType(EditableText).first,
      );
      final passwordEditable = tester.state<EditableTextState>(
        find.byType(EditableText).at(1),
      );

      final userRect = tester.getRect(usernameField);
      await tester.tapAt(Offset(userRect.right - 24, userRect.center.dy));
      await tester.pump();
      expect(usernameEditable.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      final passRect = tester.getRect(passwordField);
      await tester.tapAt(Offset(passRect.left + 20, passRect.center.dy));
      await tester.pump();
      expect(passwordEditable.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    },
  );

  for (final entry in <(String, Widget Function())>[
    ('RegisterScreen', () => const RegisterScreen()),
    ('ForgotPasswordScreen', () => const ForgotPasswordScreen()),
  ]) {
    testWidgets(
      '${entry.$1} on iOS preserves AutofillGroup and keyboard focus when keyboard opens',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(buildApp(entry.$2()));
        await tester.pumpAndSettle();

        final beforeAutofill = tester.state<AutofillGroupState>(
          find.byType(AutofillGroup),
        );
        final beforeEditable = tester.state<EditableTextState>(
          find.byType(EditableText).first,
        );

        tester.testTextInput.log.clear();
        await tester.tap(find.byType(AuthTextField).first);
        await tester.pump();

        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 160));

        final methods = tester.testTextInput.log.map((c) => c.method).toList();
        expect(methods, isNot(contains('TextInput.finishAutofillContext')));
        expect(methods, isNot(contains('TextInput.hide')));
        expect(
          identical(
            beforeAutofill,
            tester.state<AutofillGroupState>(find.byType(AutofillGroup)),
          ),
          isTrue,
        );
        expect(
          identical(
            beforeEditable,
            tester.state<EditableTextState>(find.byType(EditableText).first),
          ),
          isTrue,
        );
        expect(beforeEditable.widget.focusNode.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
      },
    );
  }
}
