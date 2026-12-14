import 'dart:io';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/privacy_policy_screen.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/terms_of_service_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/settings_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('BeVietnamPro');
    for (final weight in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ]) {
      font.addFont(
        Future.value(
          ByteData.sublistView(
            await File('fonts/BeVietnamPro-$weight.ttf').readAsBytes(),
          ),
        ),
      );
    }
    await font.load();
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final vi in [false, true]) {
        for (final privacy in [false, true]) {
          testWidgets('legal metadata $width $scale vi=$vi privacy=$privacy', (
            tester,
          ) async {
            SharedPreferences.setMockInitialValues({
              kAppLanguagePrefKey: vi ? 'vi' : 'en',
            });
            tester.view.physicalSize = Size(width, 844);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.pumpWidget(
              ProviderScope(
                child: MaterialApp(
                  theme: KineticTheme.darkTheme,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: privacy
                      ? const PrivacyPolicyScreen()
                      : const TermsOfServiceScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final expectedTitle = AppTranslations.get(
              privacy ? 'privacy_policy' : 'terms_of_service',
              vi ? AppLanguage.vi : AppLanguage.en,
            );
            final heading = find.byKey(const ValueKey('legal-document-title'));
            expect(heading, findsOneWidget);
            expect(tester.widget<Text>(heading).data, expectedTitle);
            await tester.ensureVisible(heading);
            await tester.pump();
            final title = tester.renderObject<RenderParagraph>(
              find
                  .descendant(of: heading, matching: find.byType(RichText))
                  .first,
            );
            expect(title.didExceedMaxLines, isFalse);
            expect(
              title.size.height,
              greaterThanOrEqualTo(
                title.getMinIntrinsicHeight(title.size.width),
              ),
            );
            expect(
              title.size.width + 0.01,
              greaterThanOrEqualTo(
                title.getMinIntrinsicWidth(title.size.height),
              ),
            );
            final badge = find.text(
              vi
                  ? 'Cảnh báo Sức khỏe & Thể thao'
                  : 'Fitness & Health Disclaimer',
            );
            final date = find.text(vi ? 'Tháng 7, 2026' : 'July 2026');
            expect(
              find.text(vi ? 'Cập nhật lần cuối:' : 'Last updated:'),
              findsOneWidget,
            );
            for (final text in [badge, date]) {
              expect(text, findsOneWidget);
              await tester.ensureVisible(text);
              await tester.pump();
              final paragraph = tester.renderObject<RenderParagraph>(
                find
                    .descendant(of: text, matching: find.byType(RichText))
                    .first,
              );
              expect(paragraph.didExceedMaxLines, isFalse);
              expect(
                paragraph.size.height,
                greaterThanOrEqualTo(
                  paragraph.getMinIntrinsicHeight(paragraph.size.width),
                ),
              );
              final rect = tester.getRect(text);
              expect(rect.left, greaterThanOrEqualTo(0));
              expect(rect.right, lessThanOrEqualTo(width));
              expect(rect.top, greaterThanOrEqualTo(0));
              expect(rect.bottom, lessThanOrEqualTo(844));
            }
            final firstBody = find.byType(SelectableText).first;
            expect(firstBody, findsOneWidget);
            await tester.ensureVisible(firstBody);
            await tester.pump();
            expect(tester.widget<SelectableText>(firstBody).data, isNotEmpty);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }

  testWidgets('Settings legal routes open and return', (tester) async {
    SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KineticTheme.darkTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final route in [
      ('Privacy policy', PrivacyPolicyScreen),
      ('Terms of service', TermsOfServiceScreen),
    ]) {
      await tester.scrollUntilVisible(
        find.text(route.$1),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(route.$1));
      await tester.pumpAndSettle();
      expect(find.byType(route.$2), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
    }
  });
}
