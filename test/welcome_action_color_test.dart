import 'dart:async';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Language extends AppLanguageNotifier {
  Language(AppLanguage value) {
    state = value;
  }
}

double ratio(Color a, Color b) {
  final l1 = a.computeLuminance(), l2 = b.computeLuminance();
  return ((l1 > l2 ? l1 : l2) + .05) / ((l1 < l2 ? l1 : l2) + .05);
}

void main() {
  for (final dark in [false, true]) {
    for (final vi in [false, true]) {
      testWidgets(
        'large CTA contrast, four labels and pending: dark=$dark vi=$vi',
        (tester) async {
          SharedPreferences.setMockInitialValues({
            kAppLanguagePrefKey: vi ? 'vi' : 'en',
          });
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final pending = Completer<void>();
          var calls = 0;
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appLanguageProvider.overrideWith(
                  (_) => Language(vi ? AppLanguage.vi : AppLanguage.en),
                ),
              ],
              child: MaterialApp(
                theme: dark ? KineticTheme.darkTheme : KineticTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!,
                ),
                home: WelcomeScreen(
                  onNext: () {
                    calls++;
                    return pending.future;
                  },
                ),
              ),
            ),
          );
          await tester.pump(const Duration(seconds: 1));
          for (var page = 1; page <= 4; page++) {
            expect(find.text('0$page / 04'), findsOneWidget);
            final label = page == 4
                ? (vi ? 'Bắt đầu ngay' : 'Get started')
                : (vi ? 'Tiếp tục' : 'Next');
            final button = tester.widget<FilledButton>(
              find.byKey(const ValueKey('welcome-large-action')),
            );
            final fg = button.style!.foregroundColor!.resolve({})!;
            final bg = button.style!.backgroundColor!.resolve({})!;
            expect(
              ratio(fg, bg),
              greaterThanOrEqualTo(4.5),
              reason:
                  'enabled large CTA must meet normal-text contrast; foreground=$fg background=$bg',
            );
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('welcome-large-action')),
                matching: find.text(label),
              ),
              findsOneWidget,
            );
            final paragraph = tester.renderObject<RenderParagraph>(
              find.text(label),
            );
            expect(
              paragraph.didExceedMaxLines,
              isFalse,
              reason: 'full action label must fit',
            );
            await tester.ensureVisible(find.text(label));
            await tester.tap(find.text(label));
            await tester.pump();
            await tester.pump(const Duration(seconds: 1));
          }
          expect(calls, 1);
          final processing = tester.widget<FilledButton>(
            find.byKey(const ValueKey('welcome-large-action')),
          );
          expect(processing.onPressed, isNull);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('welcome-large-action')),
              matching: find.byType(CircularProgressIndicator),
            ),
            findsOneWidget,
          );
          pending.complete();
          await tester.pump();
        },
      );
    }
  }
  for (final dark in [false, true]) {
    for (final vi in [false, true]) {
      testWidgets('normal CTA labels, navigation and pending: dark=$dark vi=$vi', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({
          kAppLanguagePrefKey: vi ? 'vi' : 'en',
        });
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final pending = Completer<void>();
        var calls = 0;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appLanguageProvider.overrideWith(
                (_) => Language(vi ? AppLanguage.vi : AppLanguage.en),
              ),
            ],
            child: MaterialApp(
              theme: (dark ? KineticTheme.darkTheme : KineticTheme.lightTheme)
                  .copyWith(platform: TargetPlatform.iOS),
              home: WelcomeScreen(
                onNext: () {
                  calls++;
                  return pending.future;
                },
              ),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        for (var page = 1; page <= 4; page++) {
          expect(find.text('0$page / 04'), findsOneWidget);
          final label = page == 4
              ? (vi ? 'Bắt đầu ngay' : 'Get started')
              : (vi ? 'Tiếp tục' : 'Next');
          final text = find.descendant(
            of: find.byType(KineticButton),
            matching: find.text(label),
          );
          expect(text, findsOneWidget);
          final foreground = tester.widget<Text>(text).style!.color!;
          final decoration = tester
              .widgetList<Container>(
                find.descendant(
                  of: find.byType(KineticButton),
                  matching: find.byType(Container),
                ),
              )
              .map((container) => container.decoration)
              .whereType<BoxDecoration>()
              .firstWhere((box) => box.gradient != null || box.color != null);
          if (dark) {
            expect(foreground, const Color(0xFFF9FCFF));
            expect(
              decoration.gradient,
              isNotNull,
              reason:
                  'the dark uninitialized native fallback retains its gradient',
            );
          } else {
            expect(decoration.gradient, isNull);
            expect(decoration.color, isNotNull);
            expect(
              ratio(foreground, decoration.color!),
              greaterThanOrEqualTo(4.5),
              reason:
                  'the light fallback foreground and fill must remain readable',
            );
          }
          expect(
            tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
            isFalse,
          );
          await tester.ensureVisible(text);
          await tester.tap(text);
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
        }
        expect(calls, 1);
        expect(
          tester.widget<KineticButton>(find.byType(KineticButton)).onPressed,
          isNull,
        );
        expect(
          find.descendant(
            of: find.byType(KineticButton),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );
        pending.complete();
        await tester.pump();
      });
    }
  }
}
