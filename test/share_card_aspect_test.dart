import 'dart:ui' as ui;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_aspect_selector.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_canvas.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_exporter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_metrics.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final metrics = ShareCardMetrics.resolve(
    activityType: 'Running',
    distanceKm: 5.2,
    durationSeconds: 1800,
    avgSpeedKmh: 10.4,
    calories: 320,
    steps: 5400,
    useMetricUnits: true,
    currentLang: AppLanguage.en,
    startedAt: DateTime(2026, 12, 7),
  );
  for (final brightness in Brightness.values) {
    for (final aspect in ShareCardAspect.values) {
      testWidgets('PNG ${aspect.label} preserves size and colors $brightness', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(480, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        List<int>? normalPixels;

        for (final highContrast in [false, true]) {
          final captureKey = GlobalKey();
          final theme = highContrast
              ? (brightness == Brightness.light
                    ? KineticTheme.highContrastLightTheme
                    : KineticTheme.highContrastDarkTheme)
              : (brightness == Brightness.light
                    ? KineticTheme.lightTheme
                    : KineticTheme.darkTheme);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 360,
                    child: ShareCardCanvas(
                      captureKey: captureKey,
                      metrics: metrics,
                      theme: ShareCardTheme.aetronBlue,
                      aspect: aspect,
                      isVi: false,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final lockup = tester.widget<AetronBrandLockup>(
            find.byKey(const ValueKey('share-card-brand-lockup')),
          );
          expect(lockup.accentColor, const Color(0xFFFFFFFF));
          expect(lockup.wordmarkColor, const Color(0xFFFFFFFF));

          final frames = tester
              .widgetList<DecoratedBox>(
                find.ancestor(
                  of: find.byKey(captureKey),
                  matching: find.byType(DecoratedBox),
                ),
              )
              .map((box) => box.decoration)
              .whereType<BoxDecoration>();
          final border = frames.singleWhere((frame) => frame.border != null);
          expect(
            (border.border! as Border).top.width,
            highContrast ? 1.5 : 0.5,
          );
          expect(border.borderRadius, isNotNull);
          expect(
            frames.any((frame) => frame.boxShadow?.isNotEmpty ?? false),
            !highContrast,
          );

          final exported = await tester.runAsync(() async {
            final png = await captureShareCardPng(
              captureKey,
              isMounted: () => captureKey.currentContext?.mounted ?? false,
            );
            expect(png, isNotNull);
            final codec = await ui.instantiateImageCodec(png!);
            try {
              final frame = await codec.getNextFrame();
              try {
                final pixels = await frame.image.toByteData(
                  format: ui.ImageByteFormat.rawRgba,
                );
                return (
                  frame.image.width,
                  frame.image.height,
                  pixels!.buffer.asUint8List(
                    pixels.offsetInBytes,
                    pixels.lengthInBytes,
                  ),
                );
              } finally {
                frame.image.dispose();
              }
            } finally {
              codec.dispose();
            }
          });
          final (width, height, pixels) = exported!;
          final expectedHeight = switch (aspect) {
            ShareCardAspect.square => 1080,
            ShareCardAspect.portrait => 1350,
            ShareCardAspect.story => 1920,
          };
          expect(width, 1080, reason: 'highContrast=$highContrast');
          expect(height, expectedHeight, reason: 'highContrast=$highContrast');
          switch (aspect) {
            case ShareCardAspect.square:
              expect(width, height);
            case ShareCardAspect.portrait:
              expect(width * 5, height * 4);
            case ShareCardAspect.story:
              expect(width * 16, height * 9);
          }
          // Preview clipping and frame effects must stay outside the PNG.
          expect(pixels[3], 255);
          if (highContrast) {
            expect(pixels, orderedEquals(normalPixels!));
          } else {
            normalPixels = pixels;
          }
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
