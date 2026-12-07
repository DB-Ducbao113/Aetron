import 'dart:convert';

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
  Widget appFor(String metadata) => MaterialApp(
    theme: KineticTheme.darkTheme,
    home: Scaffold(
      body: WorkoutEligibilityNotice(
        metadata: metadata,
        recordedDistanceKm: 14.389,
      ),
    ),
  );

  testWidgets(
    'Pending keeps recorded measurements separate from credited zero',
    (tester) async {
      await tester.pumpWidget(appFor(serverMetadata('pending')));
      expect(find.textContaining('verification is pending'), findsOneWidget);
      expect(find.text('Recorded distance: 14.39 km'), findsOneWidget);
      expect(find.text('Credited distance: 0.00 km'), findsOneWidget);
    },
  );

  testWidgets(
    'Unverified cycling explains sensor limitation without accusation',
    (tester) async {
      await tester.pumpWidget(
        appFor(
          serverMetadata(
            'unverified',
            reason: 'cycling_pedal_evidence_unavailable',
          ),
        ),
      );
      expect(find.textContaining('couldn\'t verify'), findsOneWidget);
      expect(find.textContaining('pedal-powered cycling'), findsOneWidget);
      expect(find.textContaining('cheating'), findsNothing);
      expect(find.text('Credited distance: 0.00 km'), findsOneWidget);
    },
  );

  testWidgets(
    'Invalid preserves the workout and announces no achievement credit',
    (tester) async {
      await tester.pumpWidget(appFor(serverMetadata('invalid')));
      expect(
        find.textContaining('does not meet the requirements'),
        findsOneWidget,
      );
      expect(find.text('Recorded distance: 14.39 km'), findsOneWidget);
      expect(find.text('Credited distance: 0.00 km'), findsOneWidget);
    },
  );

  testWidgets('Valid with unsupported calories explains limited credit', (
    tester,
  ) async {
    await tester.pumpWidget(appFor(serverMetadata('valid')));
    expect(find.textContaining('limited verified credit'), findsOneWidget);
    expect(find.text('Credited distance: 14.39 km'), findsOneWidget);
  });

  testWidgets('notice does not credit a distance bound to another workout', (
    tester,
  ) async {
    final forged = serverMetadata('valid').replaceFirst('14.389', '20.0');
    await tester.pumpWidget(appFor(forged));
    expect(find.text('Recorded distance: 14.39 km'), findsOneWidget);
    expect(find.text('Credited distance: 0.00 km'), findsOneWidget);
  });
}
