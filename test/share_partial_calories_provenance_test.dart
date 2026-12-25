import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_caption_builder.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_metrics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_stats_grid.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_telemetry_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'f2_share_dates_notifications_fixes_test.dart' as fixture;

MeasurementCoverage _coverage(List<MovingSupportSource> sources) {
  final base = fixture.coverage(MetricAvailabilityStatus.partialEstimate);
  return MeasurementCoverage(
    elapsedActiveMs: base.elapsedActiveMs,
    manualPausedMs: base.manualPausedMs,
    supportedMovingMs: base.supportedMovingMs,
    confirmedStationaryMs: base.confirmedStationaryMs,
    unknownActiveMs: base.unknownActiveMs,
    coverageCompleteness: base.coverageCompleteness,
    movingAvailability: base.movingAvailability,
    movingSupportSources: sources,
    stationaryEvidenceBasis: base.stationaryEvidenceBasis,
    clockBasis: base.clockBasis,
    distanceTimeAlignment: base.distanceTimeAlignment,
    metricAvailability: base.metricAvailability,
    weightKgUsed: base.weightKgUsed,
    weightProvenance: base.weightProvenance,
    energyBasis: base.energyBasis,
    metCodeUsed: base.metCodeUsed,
    metValueUsed: base.metValueUsed,
  );
}

void main() {
  const gps = MovingSupportSource.gpsAcceptedEdgeTicks;
  const native = MovingSupportSource.nativePedometerGait;
  for (final lang in AppLanguage.values) {
    final isVi = lang == AppLanguage.vi;
    for (final (name, sources, subtitle) in [
      (
        'GPS',
        [gps],
        isVi ? 'Chỉ phần GPS đủ dữ liệu' : 'Supported GPS portion only',
      ),
      (
        'native',
        [native],
        isVi
            ? 'Chỉ tính phần có bước chân hợp lệ'
            : 'Supported step portion only',
      ),
      (
        'mixed',
        [gps, native],
        isVi
            ? 'Chỉ tính phần vận động hợp lệ'
            : 'Supported active portion only',
      ),
      (
        'Oak',
        [MovingSupportSource.oakEstimatedPositiveIntervals],
        isVi
            ? 'Chỉ tính phần có bước chân hợp lệ'
            : 'Supported step portion only',
      ),
      (
        'legacy',
        [MovingSupportSource.legacyStepTickerHeuristic],
        isVi
            ? 'Chỉ tính phần có bước chân hợp lệ'
            : 'Supported step portion only',
      ),
    ]) {
      testWidgets(
        '$name partial calories match Summary, caption and card ${lang.name}',
        (tester) async {
          final coverage = _coverage(sources);
          final metrics = ShareCardMetrics.resolve(
            activityType: 'walking',
            distanceKm: .05,
            durationSeconds: 60,
            avgSpeedKmh: 3,
            calories: 3,
            steps: 20,
            useMetricUnits: true,
            currentLang: lang,
            coverage: coverage,
          );
          final summary = resolveCaloriesMetric(
            caloriesKcal: 3,
            distanceKm: .05,
            coverage: coverage,
            isMalformed: false,
            usesRecordedGps: sources.contains(gps),
            lang: lang,
          );
          expect(summary.subtitle, subtitle);
          expect(metrics.partialCaloriesSubtitle, subtitle);
          expect(metrics.caloriesDisplay, '~3 kcal');
          final caption = formatShareCaptionFromMetrics(
            metrics,
            currentLang: lang,
          );
          expect(caption, contains('~3 kcal ($subtitle)'));
          expect(
            buildShareCaption(
              activityType: 'walking',
              distanceKm: .05,
              durationSeconds: 60,
              avgSpeedKmh: 3,
              calories: 3,
              coverage: coverage,
              useMetricUnits: true,
              currentLang: lang,
            ),
            caption,
          );
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 320,
                    child: ShareCardStatsGrid(
                      metrics: metrics,
                      palette: resolveShareCardPalette(
                        ShareCardTheme.aetronBlue,
                      ),
                      isVi: isVi,
                      compact: true,
                    ),
                  ),
                ),
              ),
            ),
          );
          expect(find.text(subtitle), findsOneWidget);
          expect(find.text('~3 kcal'), findsOneWidget);
          if (!sources.contains(gps)) {
            expect(caption, isNot(contains('GPS')));
            expect(find.textContaining('GPS'), findsNothing);
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
    for (final status in [
      MetricAvailabilityStatus.available,
      MetricAvailabilityStatus.unavailable,
    ]) {
      testWidgets(
        'non-partial $status has no partial disclosure ${lang.name}',
        (tester) async {
          final metrics = fixture.metrics(3, lang, status);
          expect(metrics.partialCaloriesSubtitle, isNull);
          final caption = formatShareCaptionFromMetrics(
            metrics,
            currentLang: lang,
          );
          expect(caption, isNot(contains('portion only')));
          expect(caption, isNot(contains('Chỉ ')));
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ShareCardStatsGrid(
                  metrics: metrics,
                  palette: resolveShareCardPalette(ShareCardTheme.aetronBlue),
                  isVi: isVi,
                  compact: false,
                ),
              ),
            ),
          );
          expect(find.textContaining('portion only'), findsNothing);
          expect(find.textContaining('Chỉ '), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
