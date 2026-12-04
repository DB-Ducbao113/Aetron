import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'modern_envelope.dart';
import 'observation_custody.dart';
import 'observation_custody_test.dart' show epoch, initializeHostIsar, open;

void main() {
  setUpAll(initializeHostIsar);
  final fixturePath = Platform.environment['AETRON_D1_CURRENT_ENVELOPE'];
  test(
    'modern builder requires coverage and uses sealed membership with one authority',
    () async {
      final fixture = jsonDecode(File(fixturePath!).readAsStringSync()) as Map;
      final frozen = fixture['modern'] as Map;
      final audit = {
        ...(frozen['audit'] as Map),
        'distance_selection_policy': 'recorded_gps_distance',
      };
      final session = WorkoutSession(
        id: 'synthetic-envelope',
        userId: 'synthetic-owner',
        activityType: 'Walking',
        startedAt: epoch,
        endedAt: epoch.add(const Duration(seconds: 6)),
        createdAt: epoch,
        durationSec: 6,
        movingTimeSec: 3,
        distanceKm: 0.006,
        avgSpeedKmh: 3.6,
        caloriesKcal: 0,
        steps: 4,
        mode: 'indoor',
        routeMatchMetricsJson: jsonEncode(audit),
      );
      final dir = await Directory.systemTemp.createTemp('p6_modern_builder_');
      final db = await open(dir.path);
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      var seals = 0;
      final custody = ReviewObservationCustody(db, (
        procedure,
        parameters,
      ) async {
        expect(procedure, 'p6_review_seal_observations');
        expect(parameters['expected_members'], isEmpty);
        seals++;
        return true;
      });
      final malformed = session.copyWith(
        routeMatchMetricsJson: jsonEncode({...audit}..remove('coverage')),
      );
      expect(
        await buildReviewedGpsEnvelope(custody: custody, session: malformed),
        isNull,
      );
      final steps = session.copyWith(
        routeMatchMetricsJson: jsonEncode({
          ...audit,
          'distance_selection_policy': 'live_step_distance_only',
        }),
      );
      expect(
        await buildReviewedGpsEnvelope(custody: custody, session: steps),
        isNull,
      );
      expect(seals, 0);
      final reviewed = await buildReviewedGpsEnvelope(
        custody: custody,
        session: session,
      );
      expect(seals, 1);
      expect(reviewed?['version'], 2);
      expect(reviewed?['coverage'], frozen['coverage']);
      expect((reviewed?['audit'] as Map).containsKey('coverage'), isFalse);
      expect(reviewed?['custody_members'], isEmpty);
    },
    skip: fixturePath == null
        ? 'Supply the frozen D1 Dart serializer fixture'
        : false,
  );
}
