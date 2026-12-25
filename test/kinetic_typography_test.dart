import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Kinetic typography', () {
    test(
      'uses BeVietnamPro for display/body and SpaceGrotesk tnum for metrics on Android',
      () {
        expect(KineticTypography.displayFontFamily, 'BeVietnamPro');
        expect(KineticTypography.metricFontFamily, 'SpaceGrotesk');
        expect(
          [
            KineticTypography.displayLarge,
            KineticTypography.headlineLarge,
            KineticTypography.pageTitle,
            KineticTypography.label,
          ].map((style) => style.fontFamily),
          everyElement(KineticTypography.displayFontFamily),
        );
        expect(
          [
            KineticTypography.metricHero,
            KineticTypography.metricMega,
            KineticTypography.metricMedium,
            KineticTypography.metricSmall,
            KineticTypography.metricCompact,
            KineticTypography.metricCard,
            KineticTypography.metricUnit,
          ].map((style) => style.fontFamily),
          everyElement(KineticTypography.metricFontFamily),
        );
        expect(
          KineticTypography.metricHero.fontFeatures,
          KineticTypography.tabularFigures,
        );
        expect(KineticTypography.metricHero.fontVariations, const [
          FontVariation('wght', 700),
        ]);
      },
    );

    test('uses BeVietnamPro for Vietnamese body copy', () {
      expect(KineticTypography.bodyFontFamily, 'BeVietnamPro');
      expect(
        [
          KineticTypography.bodyLarge,
          KineticTypography.bodyMedium,
          KineticTypography.bodySmall,
          KineticTypography.caption,
          KineticTypography.greeting,
        ].map((style) => style.fontFamily),
        everyElement(KineticTypography.bodyFontFamily),
      );
    });

    test(
      'clamps SpaceGrotesk metric weight to w700 on Android and keeps w800 on iOS',
      () {
        expect(KineticTypography.metricHero.fontWeight, FontWeight.w700);
        expect(KineticTypography.displayLarge.fontWeight, FontWeight.w700);
        expect(KineticTypography.pageTitle.fontWeight, FontWeight.w800);
        expect(
          KineticTypography.tabEyebrow.fontSize,
          greaterThanOrEqualTo(11.0),
        );
        expect(KineticTypography.sectionEyebrow, KineticTypography.unitLabel);

        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          expect(
            KineticTypography.bodyFontFamilyFor(TargetPlatform.iOS),
            isNull,
          );
          expect(
            KineticTypography.metricFontFamilyFor(TargetPlatform.iOS),
            isNull,
          );
          expect(KineticTypography.metricHero.fontFamily, isNull);
          expect(KineticTypography.metricHero.fontWeight, FontWeight.w800);
          expect(KineticTypography.metricHero.fontVariations, isNull);
          expect(
            KineticTypography.metricHero.fontFeatures,
            KineticTypography.tabularFigures,
          );
          final resolved = KineticTypography.tabular(
            const TextStyle(fontFamily: 'BeVietnamPro', fontSize: 20),
            platform: TargetPlatform.iOS,
          );
          expect(resolved.fontFamily, isNull);
          expect(resolved.fontFeatures, KineticTypography.tabularFigures);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    test(
      'defaults unstyled app text to BeVietnamPro on Android and system SF Pro on iOS',
      () {
        for (final brightness in Brightness.values) {
          final androidTheme = KineticTheme.buildTheme(brightness);
          expect(androidTheme.textTheme.bodyMedium?.fontFamily, 'BeVietnamPro');
          expect(
            androidTheme.primaryTextTheme.bodyMedium?.fontFamily,
            'BeVietnamPro',
          );

          final iosTheme = KineticTheme.buildTheme(
            brightness,
            platform: TargetPlatform.iOS,
          );
          expect(
            iosTheme.textTheme.bodyMedium?.fontFamily,
            'CupertinoSystemText',
          );
        }
      },
    );

    test(
      'provides Web-safe isFlutterTest, high-contrast themes, and dark onError contract',
      () {
        expect(isFlutterTest, isTrue);
        expect(
          KineticTheme.darkTheme.colorScheme.onError,
          const Color(0xFF1F0909),
        );
        expect(
          KineticTheme.highContrastLightTheme
              .extension<KineticColors>()
              ?.highContrast,
          isTrue,
        );
        expect(
          KineticTheme.highContrastDarkTheme
              .extension<KineticColors>()
              ?.highContrast,
          isTrue,
        );
        final iosIconMin = KineticTheme.buildTheme(
          Brightness.light,
          platform: TargetPlatform.iOS,
        ).iconButtonTheme.style?.minimumSize?.resolve(const <WidgetState>{});
        expect(iosIconMin, const Size(44, 44));
        expect(
          KineticTheme
              .darkTheme
              .cupertinoOverrideTheme
              ?.primaryContrastingColor,
          KineticColors.dark.onPrimary,
        );
        final unweightedMetric = KineticTypography.tabular(
          const TextStyle(fontSize: 20),
          platform: TargetPlatform.android,
        );
        expect(unweightedMetric.fontVariations, const [
          FontVariation('wght', 400),
        ]);
        final foregroundStyled = KineticTypography.resolveTextStyle(
          TextStyle(
            fontSize: 16,
            foreground: Paint()..color = Colors.red,
            fontFamilyFallback: const ['Roboto'],
            debugLabel: 'customLabel',
          ),
          TargetPlatform.android,
          color: Colors.blue,
        );
        expect(foregroundStyled.color, isNull);
        expect(foregroundStyled.foreground, isNotNull);
        expect(foregroundStyled.fontFamilyFallback, const ['Roboto']);
        expect(foregroundStyled.debugLabel, 'customLabel');
      },
    );

    testWidgets('KineticCountUp clamps fallback suffix fontSize to >= 11.0', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.lightTheme,
          home: const Scaffold(
            body: KineticCountUp(
              value: 12,
              suffix: 'km',
              style: TextStyle(fontSize: 14),
            ),
          ),
        ),
      );
      final suffixText = tester.widget<Text>(find.text('km'));
      expect(suffixText.style?.fontSize, greaterThanOrEqualTo(11.0));
    });
  });
}
