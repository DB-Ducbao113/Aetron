import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/workout_eligibility_notice.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String serverMetadata(String status, {String? reason}) => jsonEncode({
  'achievement_eligibility': {
    'version': 1,
    'authority': 'server',
    'status': status,
    'reasons': reason == null ? <String>[] : [reason],
    if (status == 'valid')
      'evidence': {
        'credit_contract': {
          'version': 1,
          'distance': true,
          'duration': true,
          'steps': false,
          'calories': false,
          'workout': true,
          'personal_records': true,
          'distance_km': 14.389,
          'duration_sec': 1919,
          'steps_count': null,
          'calories_kcal': null,
        },
      },
  },
});

void main() {
  Widget appFor(
    String metadata, {
    AppLanguage language = AppLanguage.en,
    double? distance = 14.389,
  }) => MaterialApp(
    theme: KineticTheme.darkTheme,
    home: Scaffold(
      body: WorkoutEligibilityNotice(
        metadata: metadata,
        recordedDistanceKm: distance,
        currentLang: language,
      ),
    ),
  );

  testWidgets('summary status is concise and preserves goal-credit meaning', (
    tester,
  ) async {
    for (final language in [AppLanguage.en, AppLanguage.vi]) {
      for (final status in ['pending', 'unverified', 'invalid', 'valid']) {
        await tester.pumpWidget(
          MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: WorkoutEligibilityNotice(
                metadata: serverMetadata(
                  status,
                  reason: status == 'unverified'
                      ? 'ADAPTIVE_CANONICAL_INVALID'
                      : null,
                ),
                recordedDistanceKm: 14.389,
                currentLang: language,
                conciseSummary: true,
              ),
            ),
          ),
        );
        expect(
          find.byKey(ValueKey('workout-eligibility-banner-$status')),
          findsOneWidget,
        );
        final expected = switch ((language, status)) {
          (AppLanguage.vi, 'pending') =>
            'Đang kiểm tra điều kiện tính mục tiêu.',
          (AppLanguage.vi, 'unverified') =>
            'Chưa được tính vào mục tiêu hoặc kỷ lục.',
          (AppLanguage.vi, 'invalid') => 'Không tính vào mục tiêu hoặc kỷ lục.',
          (AppLanguage.vi, _) => 'Chỉ số đủ điều kiện mới được tính.',
          (_, 'pending') => 'Checking goal eligibility.',
          (_, 'unverified') => 'Does not count toward goals or records yet.',
          (_, 'invalid') => 'Does not count toward goals or records.',
          (_, _) => 'Only eligible measurements count.',
        };
        expect(find.text(expected), findsOneWidget);
        expect(find.textContaining('Workout saved.'), findsNothing);
        expect(find.textContaining('Đã lưu buổi tập.'), findsNothing);
        expect(find.textContaining('Recorded:'), findsNothing);
        expect(find.textContaining('Đã ghi:'), findsNothing);
        if (status == 'valid') {
          expect(
            find.text(
              language == AppLanguage.vi
                  ? 'Tính một phần vào mục tiêu'
                  : 'Limited goal credit',
            ),
            findsOneWidget,
          );
        }
      }
    }
  });

  testWidgets(
    'known server reasons explain why credit is withheld in both languages',
    (tester) async {
      for (final language in AppLanguage.values) {
        await tester.pumpWidget(
          appFor(
            serverMetadata('unverified', reason: 'ADAPTIVE_CANONICAL_INVALID'),
            language: language,
          ),
        );
        expect(
          find.textContaining(
            language == AppLanguage.vi
                ? 'Số đo đã lưu chưa nhất quán.'
                : 'The saved measurements are inconsistent.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('ADAPTIVE_CANONICAL'), findsNothing);
        await tester.pumpWidget(
          appFor(
            serverMetadata(
              'unverified',
              reason: 'cycling_pedal_evidence_unavailable',
            ),
            language: language,
          ),
        );
        expect(
          find.textContaining(
            language == AppLanguage.vi ? 'cảm biến bàn đạp' : 'pedal sensor',
          ),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets('fully credited cycling omits partial notice despite steps N/A', (
    tester,
  ) async {
    final metadata = serverMetadata('valid')
        .replaceFirst('"calories":false', '"calories":true')
        .replaceFirst('"calories_kcal":null', '"calories_kcal":80');
    final workout = WorkoutSession(
      id: 'cycling',
      userId: 'owner',
      activityType: 'cycling',
      mode: 'outdoor',
      startedAt: DateTime.utc(2026),
      endedAt: DateTime.utc(2026, 1, 1, 0, 32),
      createdAt: DateTime.utc(2026),
      durationSec: 1919,
      distanceKm: 14.389,
      steps: 0,
      avgSpeedKmh: 27,
      caloriesKcal: 80,
      routeMatchMetricsJson: metadata,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: KineticTheme.darkTheme,
        home: Scaffold(
          body: WorkoutEligibilityNotice(metadata: metadata, workout: workout),
        ),
      ),
    );
    expect(find.text('Partially verified'), findsNothing);
    expect(
      find.byKey(const ValueKey('workout-eligibility-banner-valid')),
      findsNothing,
    );
  });

  testWidgets('terminal worker failure uses safe bilingual copy', (
    tester,
  ) async {
    for (final language in AppLanguage.values) {
      await tester.pumpWidget(
        appFor(
          serverMetadata(
            'unverified',
            reason:
                'ADAPTIVE_CANONICAL_INVALID processing_retry_exhausted 7c660d688b3d',
          ),
          language: language,
        ),
      );
      expect(
        find.text(
          language == AppLanguage.vi ? 'Chưa xác minh' : 'Not verified',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('ADAPTIVE'), findsNothing);
      expect(find.textContaining('processing_retry'), findsNothing);
      expect(find.textContaining('7c660d6'), findsNothing);
    }
  });

  testWidgets(
    'Pending keeps recorded measurements separate from credited zero',
    (tester) async {
      await tester.pumpWidget(appFor(serverMetadata('pending')));
      expect(find.textContaining('Checking whether it counts'), findsOneWidget);
      expect(
        find.text('Recorded: 14.39 km · Counted: 0.00 km'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Unverified cycling uses a brief status without accusation or sensor jargon',
    (tester) async {
      await tester.pumpWidget(
        appFor(
          serverMetadata(
            'unverified',
            reason: 'cycling_pedal_evidence_unavailable',
          ),
        ),
      );
      expect(find.textContaining('can’t count toward goals'), findsOneWidget);
      expect(find.textContaining('pedal-powered cycling'), findsNothing);
      expect(find.textContaining('cheating'), findsNothing);
      expect(find.textContaining('Counted: 0.00 km'), findsOneWidget);
    },
  );

  testWidgets(
    'Invalid preserves the workout and announces no achievement credit',
    (tester) async {
      await tester.pumpWidget(appFor(serverMetadata('invalid')));
      expect(
        find.textContaining('won’t count toward goals or records'),
        findsOneWidget,
      );
      expect(find.textContaining('Recorded: 14.39 km'), findsOneWidget);
      expect(find.textContaining('Counted: 0.00 km'), findsOneWidget);
    },
  );

  testWidgets('Valid with unsupported calories explains limited credit', (
    tester,
  ) async {
    await tester.pumpWidget(appFor(serverMetadata('valid')));
    expect(find.textContaining('Only confirmed measurements'), findsOneWidget);
    expect(find.textContaining('Counted: 14.39 km'), findsOneWidget);
  });

  testWidgets('notice does not credit a distance bound to another workout', (
    tester,
  ) async {
    final forged = serverMetadata('valid').replaceFirst('14.389', '20.0');
    await tester.pumpWidget(appFor(forged));
    expect(find.textContaining('Recorded: 14.39 km'), findsOneWidget);
    expect(find.textContaining('Counted: 0.00 km'), findsOneWidget);
  });

  for (final (status, title, message, expectedTitleColor) in [
    (
      'pending',
      'Đang xác minh',
      'Đã lưu buổi tập. Đang kiểm tra để tính thành tích.',
      KineticColors.dark.tertiaryText,
    ),
    (
      'unverified',
      'Chưa xác minh',
      'Đã lưu buổi tập. Chưa thể tính vào mục tiêu hoặc kỷ lục.',
      KineticColors.dark.dangerText,
    ),
    (
      'invalid',
      'Không tính thành tích',
      'Đã lưu buổi tập. Buổi này không tính vào mục tiêu hoặc kỷ lục.',
      KineticColors.dark.dangerText,
    ),
    (
      'valid',
      'Xác minh một phần',
      'Đã lưu buổi tập. Chỉ số đã xác nhận mới được tính thành tích.',
      KineticColors.dark.primary,
    ),
  ]) {
    testWidgets('$status notice uses compact Vietnamese copy and semantic tone', (
      tester,
    ) async {
      await tester.pumpWidget(
        appFor(serverMetadata(status), language: AppLanguage.vi),
      );
      expect(find.text(title), findsOneWidget);
      expect(find.text(message), findsOneWidget);
      expect(
        find.byKey(ValueKey('workout-eligibility-banner-$status')),
        findsOneWidget,
      );
      final titleWidget = tester.widget<Text>(find.text(title));
      expect(titleWidget.style?.color, expectedTitleColor);
      expect(
        find.text(
          'Đã ghi: 14,39 km · Được tính: ${status == 'valid' ? '14,39' : '0,00'} km',
        ),
        findsOneWidget,
      );
      final notice = find.byType(WorkoutEligibilityNotice);
      expect(
        find.descendant(of: notice, matching: find.byType(Text)),
        findsNWidgets(3),
      );
      expect(
        find.descendant(
          of: notice,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.liveRegion == true,
          ),
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('Vietnamese notice keeps mismatched distance uncredited', (
    tester,
  ) async {
    final forged = serverMetadata('valid').replaceFirst('14.389', '20.0');
    await tester.pumpWidget(appFor(forged, language: AppLanguage.vi));
    expect(find.text('Đã ghi: 14,39 km · Được tính: 0,00 km'), findsOneWidget);
  });

  testWidgets('notice without a recorded distance only shows status', (
    tester,
  ) async {
    await tester.pumpWidget(appFor(serverMetadata('pending'), distance: null));
    expect(find.textContaining('Workout saved.'), findsOneWidget);
    expect(find.textContaining('Recorded:'), findsNothing);
    expect(find.textContaining('Counted:'), findsNothing);
  });

  testWidgets('legacy notice remains hidden in both languages', (tester) async {
    for (final language in AppLanguage.values) {
      await tester.pumpWidget(
        appFor(serverMetadata('legacy'), language: language),
      );
      expect(
        find.descendant(
          of: find.byType(WorkoutEligibilityNotice),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
    }
  });
}
