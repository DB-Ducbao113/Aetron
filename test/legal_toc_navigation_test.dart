import 'dart:io';
import 'package:fitness_exercise_application/core/legal/legal_documents.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/privacy_policy_screen.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/terms_of_service_screen.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_adaptive_views.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_document_body.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_section_list.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_table_of_contents.dart';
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
    final numbers = FontLoader('SpaceGrotesk');
    numbers.addFont(rootBundle.load('fonts/SpaceGrotesk-Variable.ttf'));
    await numbers.load();
  });
  for (final vi in [false, true]) {
    for (final privacy in [false, true]) {
      for (final config in [
        (320.0, 1.0, 0.0, false),
        (320.0, 2.0, 24.0, false),
        (390.0, 1.0, 0.0, false),
        (390.0, 2.0, 24.0, false),
        (1200.0, 1.0, 0.0, true),
        (1200.0, 2.0, 24.0, true),
      ]) {
        testWidgets(
          'TOC reveals full heading vi=$vi privacy=$privacy config=$config',
          (tester) async {
            final lang = vi ? AppLanguage.vi : AppLanguage.en;
            SharedPreferences.setMockInitialValues({
              kAppLanguagePrefKey: vi ? 'vi' : 'en',
            });
            tester.view.physicalSize = Size(config.$1, 844);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final nav = GlobalKey<NavigatorState>();
            await tester.pumpWidget(
              ProviderScope(
                child: MaterialApp(
                  navigatorKey: nav,
                  theme: KineticTheme.darkTheme,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(config.$2),
                      padding: EdgeInsets.only(top: config.$3),
                      viewPadding: EdgeInsets.only(top: config.$3),
                    ),
                    child: child!,
                  ),
                  home: const Scaffold(body: Text('Legal previous route')),
                ),
              ),
            );
            await tester.pumpAndSettle();
            nav.currentState!.push(
              MaterialPageRoute<void>(
                builder: (_) => privacy
                    ? const PrivacyPolicyScreen()
                    : const TermsOfServiceScreen(),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              find.byType(LegalSplitView),
              config.$4 ? findsOneWidget : findsNothing,
            );
            final sections = privacy
                ? LegalDocuments.getPrivacyPolicy(lang)
                : LegalDocuments.getTermsOfService(lang);
            for (final index in [0, 1, sections.length - 1]) {
              final label = splitLegalSectionHeading(
                sections[index].title,
                index,
              ).heading;
              final toc = find.descendant(
                of: find.byType(LegalTableOfContents),
                matching: find.text(label),
              );
              await Scrollable.ensureVisible(
                tester.element(toc),
                alignment: 0.5,
              );
              await tester.pumpAndSettle();
              await tester.tap(toc);
              await tester.pumpAndSettle();
              final target = find.descendant(
                of: find.byType(LegalSectionList),
                matching: find.text(label),
              );
              expect(target, findsOneWidget);
              final heading = find
                  .ancestor(of: target, matching: find.byType(Row))
                  .first;
              final viewport = find
                  .ancestor(
                    of: find.byType(LegalSectionList),
                    matching: find.byType(SingleChildScrollView),
                  )
                  .first;
              final hr = tester.getRect(heading);
              final vr = tester.getRect(viewport);
              var top = vr.top;
              if (!config.$4) {
                final header = tester.getRect(
                  find.byType(KineticScrollEdgeHeader),
                );
                if (header.bottom > top) top = header.bottom;
              }
              expect(
                hr.top,
                greaterThanOrEqualTo(top - 0.1),
                reason: 'section $index top $hr viewport $vr',
              );
              expect(
                hr.bottom,
                lessThanOrEqualTo(vr.bottom + 0.1),
                reason: 'section $index bottom $hr viewport $vr',
              );
              final para = tester.renderObject<RenderParagraph>(
                find
                    .descendant(of: target, matching: find.byType(RichText))
                    .first,
              );
              expect(para.didExceedMaxLines, isFalse);
              for (final word in RegExp(r'\S+').allMatches(label)) {
                final boxes = para.getBoxesForSelection(
                  TextSelection(baseOffset: word.start, extentOffset: word.end),
                );
                expect(boxes, isNotEmpty);
                for (final box in boxes) {
                  expect(
                    (box.top - boxes.first.top).abs(),
                    lessThan(0.5),
                    reason: 'fragmented ${word.group(0)}',
                  );
                }
              }
              expect(
                find.widgetWithText(SelectableText, sections[index].content),
                findsOneWidget,
              );
              if (config.$4) {
                expect(
                  tester
                      .widget<LegalTableOfContents>(
                        find.byType(LegalTableOfContents),
                      )
                      .activeIndex,
                  index,
                );
              }
            }
            await tester.tap(find.bySemanticsLabel(vi ? 'Quay lại' : 'Back'));
            await tester.pumpAndSettle();
            expect(find.text('Legal previous route'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
  testWidgets(
    'locale and viewport changes preserve real TOC navigation with reduced motion',
    (tester) async {
      SharedPreferences.setMockInitialValues({kAppLanguagePrefKey: 'en'});
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: true,
                textScaler: const TextScaler.linear(2),
              ),
              child: child!,
            ),
            home: const PrivacyPolicyScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(isLegalTargetRenderReady(null), isFalse);
      final callback = tester
          .widget<LegalTableOfContents>(find.byType(LegalTableOfContents))
          .onSelectSection;
      callback(-1);
      callback(9999);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('VI'));
      await tester.pumpAndSettle();
      expect(find.text('Chính sách bảo mật'), findsWidgets);
      tester.view.physicalSize = const Size(1200, 844);
      await tester.pumpAndSettle();
      expect(find.byType(LegalSplitView), findsOneWidget);
      final sections = LegalDocuments.getPrivacyPolicy(AppLanguage.vi);
      final label = splitLegalSectionHeading(sections[1].title, 1).heading;
      final toc = find.descendant(
        of: find.byType(LegalTableOfContents),
        matching: find.text(label),
      );
      await Scrollable.ensureVisible(tester.element(toc), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(toc);
      await tester.pumpAndSettle();
      final target = find.descendant(
        of: find.byType(LegalSectionList),
        matching: find.text(label),
      );
      final row = find.ancestor(of: target, matching: find.byType(Row)).first;
      final viewport = find
          .ancestor(
            of: find.byType(LegalSectionList),
            matching: find.byType(SingleChildScrollView),
          )
          .first;
      final rect = tester.getRect(row);
      final visible = tester.getRect(viewport);
      expect(rect.top, greaterThanOrEqualTo(visible.top - 0.1));
      expect(rect.bottom, lessThanOrEqualTo(visible.bottom + 0.1));
      expect(
        tester
            .widget<LegalTableOfContents>(find.byType(LegalTableOfContents))
            .activeIndex,
        1,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
