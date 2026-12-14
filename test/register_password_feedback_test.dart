import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/register_form_card.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/password_security_meter.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/password_rule_pill.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final vi in [false, true]) {
    testWidgets('register feedback follows all current inputs vi=$vi', (
      tester,
    ) async {
      final username = TextEditingController(text: 'runner');
      final password = TextEditingController();
      final confirm = TextEditingController();
      final u = FocusNode(), p = FocusNode(), c = FocusNode();
      addTearDown(username.dispose);
      addTearDown(password.dispose);
      addTearDown(confirm.dispose);
      addTearDown(u.dispose);
      addTearDown(p.dispose);
      addTearDown(c.dispose);
      final form = RegisterFormCard(
        formKey: GlobalKey<FormState>(),
        usernameController: username,
        passwordController: password,
        confirmPasswordController: confirm,
        usernameFocus: u,
        passwordFocus: p,
        confirmFocus: c,
        meterListenable: Listenable.merge([username, password, confirm]),
        lang: vi ? AppLanguage.vi : AppLanguage.en,
        isLoading: false,
        acceptedTerms: false,
        termsError: false,
        obscurePassword: true,
        obscureConfirmPassword: true,
        errorMessage: null,
        onTogglePassword: () {},
        onToggleConfirmPassword: () {},
        onTermsChanged: (_) {},
        onOpenTerms: () {},
        onOpenPrivacy: () {},
        onSubmit: () {},
        onSignIn: () {},
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.darkTheme,
          home: Scaffold(body: SingleChildScrollView(child: form)),
        ),
      );
      await tester.pump();
      final match = vi ? 'Mật khẩu đã khớp' : 'Passwords match';
      final mismatch = vi ? 'Mật khẩu không khớp' : 'Passwords do not match';
      final invalid = vi
          ? 'Mật khẩu chưa đáp ứng yêu cầu'
          : 'Password requirements not met';
      final valid = vi
          ? 'Mật khẩu đáp ứng yêu cầu'
          : 'Password meets requirements';
      expect(find.text(match), findsNothing);
      expect(find.text(mismatch), findsNothing);
      password.text = 'Abcdefgh';
      confirm.text = 'Abcdefgh';
      await tester.pump();
      expect(find.text(invalid), findsOneWidget);
      final invalidSemantics = tester.ensureSemantics();
      try {
        final data = tester.getSemantics(find.text(invalid)).getSemanticsData();
        expect(data.label.contains(password.text), isFalse);
        expect(data.value.contains(password.text), isFalse);
      } finally {
        invalidSemantics.dispose();
      }
      expect(find.text(match), findsNothing);
      final missing = tester
          .widgetList<PasswordRulePill>(find.byType(PasswordRulePill))
          .toList();
      expect(missing.length, 2);
      expect(missing.every((x) => !x.isMet), isTrue);
      expect(
        missing.map((x) => x.label).toList(),
        vi
            ? ['Chữ số (0-9)', 'Ký tự đặc biệt (!@#%)']
            : ['Number (0-9)', 'Special (!@#%)'],
      );
      password.text = 'Sample!9';
      await tester.pump();
      expect(find.text(mismatch), findsOneWidget);
      expect(find.text(valid), findsOneWidget);
      expect(find.byType(PasswordRulePill), findsNothing);
      confirm.text = 'Sample!9';
      await tester.pump();
      expect(find.text(match), findsOneWidget);
      final handle = tester.ensureSemantics();
      try {
        final data = tester.getSemantics(find.text(match)).getSemanticsData();
        expect(data.label.contains(password.text), isFalse);
        expect(data.value.contains(password.text), isFalse);
      } finally {
        handle.dispose();
      }
      c.requestFocus();
      await tester.pump();
      expect(c.hasFocus, isTrue);
      final selection = confirm.selection;
      username.text = ' sam ';
      await tester.pump();
      expect(find.text(match), findsNothing);
      expect(find.text(invalid), findsOneWidget);
      expect(c.hasFocus, isTrue);
      expect(confirm.selection, selection);
      username.text = 'ru';
      await tester.pump();
      expect(find.text(match), findsOneWidget);
      confirm.text = 'Sample!9 ';
      await tester.pump();
      expect(find.text(mismatch), findsOneWidget);
      confirm.text = '   ';
      await tester.pump();
      expect(find.text(match), findsNothing);
      confirm.clear();
      await tester.pump();
      expect(find.text(match), findsNothing);
      expect(find.text(mismatch), findsNothing);
      expect(tester.takeException(), isNull);
    });
    testWidgets('compact meter announces rules with reduced motion vi=$vi', (
      tester,
    ) async {
      final password = ValueNotifier('Abcdefgh');
      addTearDown(password.dispose);
      final semantics = tester.ensureSemantics();
      try {
        final stillNeeded = vi ? 'Còn thiếu' : 'Still needed';
        final valid = vi
            ? 'Mật khẩu đáp ứng yêu cầu'
            : 'Password meets requirements';
        await tester.pumpWidget(
          MaterialApp(
            theme: KineticTheme.darkTheme,
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 320,
                    child: ValueListenableBuilder<String>(
                      valueListenable: password,
                      builder: (context, value, child) => PasswordSecurityMeter(
                        password: value,
                        lang: vi ? AppLanguage.vi : AppLanguage.en,
                        username: 'runner',
                        compact: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        void expectNoPassword(SemanticsNode node) {
          final data = node.getSemanticsData();
          expect(data.label, isNot(contains(password.value)));
          expect(data.value, isNot(contains(password.value)));
          node.visitChildren((child) {
            expectNoPassword(child);
            return true;
          });
        }

        for (final value in ['Abcdefgh', 'Sample!9', 'Sample!']) {
          password.value = value;
          await tester.pumpAndSettle();
          final isValid = value == 'Sample!9';
          final status = find.text(isValid ? valid : stillNeeded);
          expect(status, findsOneWidget);
          expect(find.text(isValid ? stillNeeded : valid), findsNothing);
          final node = tester.getSemantics(status);
          expect(node.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
          expectNoPassword(
            tester.getSemantics(find.byType(PasswordSecurityMeter)),
          );
          final rules = tester.widgetList<PasswordRulePill>(
            find.byType(PasswordRulePill),
          );
          expect(rules.length, isValid ? 0 : 2);
          expect(rules.every((rule) => !rule.isMet), isTrue);
          if (!isValid) {
            final region = tester.widget<Semantics>(
              find.ancestor(of: status, matching: find.byType(Semantics)).first,
            );
            expect(region.container, isTrue);
            expect(region.properties.liveRegion, isTrue);
          }
          expect(tester.takeException(), isNull);
        }
      } finally {
        semantics.dispose();
      }
    });
  }
  testWidgets('shared meter default retains met and unmet pills', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: const Scaffold(
          body: PasswordSecurityMeter(
            password: 'Abcdefgh',
            lang: AppLanguage.en,
            username: 'runner',
          ),
        ),
      ),
    );
    final rules = tester
        .widgetList<PasswordRulePill>(find.byType(PasswordRulePill))
        .toList();
    expect(rules.length, 6);
    expect(rules.any((x) => x.isMet), isTrue);
    expect(rules.any((x) => !x.isMet), isTrue);
  });
  testWidgets('replacement controllers stop observing old values', (
    tester,
  ) async {
    final oldUser = TextEditingController(text: 'runner');
    final oldPassword = TextEditingController(text: 'Sample!9');
    final oldConfirm = TextEditingController(text: 'Sample!9');
    final user = TextEditingController(text: 'runner');
    final password = TextEditingController(text: 'Sample!9');
    final confirm = TextEditingController(text: 'Other!123');
    final u = FocusNode(), p = FocusNode(), c = FocusNode();
    for (final item in [
      oldUser,
      oldPassword,
      oldConfirm,
      user,
      password,
      confirm,
    ]) {
      addTearDown(item.dispose);
    }
    for (final item in [u, p, c]) {
      addTearDown(item.dispose);
    }
    Widget build(
      TextEditingController name,
      TextEditingController main,
      TextEditingController again,
    ) => MaterialApp(
      theme: KineticTheme.darkTheme,
      home: Scaffold(
        body: SingleChildScrollView(
          child: RegisterFormCard(
            formKey: GlobalKey<FormState>(),
            usernameController: name,
            passwordController: main,
            confirmPasswordController: again,
            usernameFocus: u,
            passwordFocus: p,
            confirmFocus: c,
            meterListenable: Listenable.merge([name, main, again]),
            lang: AppLanguage.en,
            isLoading: false,
            acceptedTerms: false,
            termsError: false,
            obscurePassword: true,
            obscureConfirmPassword: true,
            errorMessage: null,
            onTogglePassword: () {},
            onToggleConfirmPassword: () {},
            onTermsChanged: (_) {},
            onOpenTerms: () {},
            onOpenPrivacy: () {},
            onSubmit: () {},
            onSignIn: () {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(build(oldUser, oldPassword, oldConfirm));
    await tester.pump();
    expect(find.text('Passwords match'), findsOneWidget);
    await tester.pumpWidget(build(user, password, confirm));
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);
    oldUser.text = 'sample';
    oldConfirm.clear();
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);
    confirm.text = 'Sample!9';
    await tester.pump();
    expect(find.text('Passwords match'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
