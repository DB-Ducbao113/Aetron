import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';

void main() {
  WorkoutSession workout({Map<String, Object?>? decision}) => WorkoutSession(
    id: 'w1',
    userId: 'u1',
    activityType: 'cycling',
    startedAt: DateTime.utc(2026, 12, 7),
    endedAt: DateTime.utc(2026, 12, 7, 0, 32),
    createdAt: DateTime.utc(2026, 12, 7),
    durationSec: 1919,
    movingTimeSec: 1205,
    distanceKm: 14.389,
    steps: 0,
    avgSpeedKmh: 26.985,
    caloriesKcal: 0,
    mode: 'outdoor',
    routeMatchMetricsJson: decision == null
        ? '{}'
        : jsonEncode({'achievement_eligibility': decision}),
  );

  test('new pending, unverified, and invalid workouts never earn credit', () {
    for (final status in ['pending', 'unverified', 'invalid']) {
      final session = workout(
        decision: {'version': 1, 'authority': 'server', 'status': status},
      );
      expect(WorkoutEligibility.countsTowardFitness(session), isFalse);
      expect(session.distanceKm, 14.389);
    }
  });

  test('only authoritative valid verdict grants new credit', () {
    final provisional = workout(
      decision: {'version': 1, 'authority': 'client', 'status': 'valid'},
    );
    final verified = workout(
      decision: {'version': 1, 'authority': 'server', 'status': 'valid'},
    );
    expect(WorkoutEligibility.countsTowardFitness(provisional), isFalse);
    expect(WorkoutEligibility.countsTowardFitness(verified), isTrue);
  });

  test('legacy sessions keep historical credit until migration', () {
    expect(
      WorkoutEligibility.status(workout()),
      WorkoutEligibilityStatus.legacy,
    );
    expect(WorkoutEligibility.countsTowardFitness(workout()), isTrue);
  });

  test('quick-added workouts become pending before persistence', () {
    final quickAdded = WorkoutEligibility.ensurePending(workout());
    expect(
      WorkoutEligibility.status(quickAdded),
      WorkoutEligibilityStatus.pending,
    );
    expect(WorkoutEligibility.countsTowardFitness(quickAdded), isFalse);
    expect(WorkoutEligibility.ensurePending(quickAdded), quickAdded);
    expect(quickAdded.distanceKm, 14.389);
  });

  test('new save cannot retain an embedded authoritative valid verdict', () {
    final forged = workout(
      decision: {'version': 1, 'authority': 'server', 'status': 'valid'},
    );
    final saved = WorkoutEligibility.ensurePending(forged);
    expect(WorkoutEligibility.status(saved), WorkoutEligibilityStatus.pending);
    expect(saved.distanceKm, forged.distanceKm);
    expect(saved.steps, forged.steps);
    expect(WorkoutEligibility.countsTowardFitness(saved), isFalse);
  });

  test('invalid or malformed versioned decisions fail closed', () {
    expect(
      WorkoutEligibility.statusFromMetadata(
        '{"achievement_eligibility":{"version":999,"authority":"server","status":"valid"}}',
      ),
      WorkoutEligibilityStatus.pending,
    );
    expect(
      WorkoutEligibility.statusFromMetadata('{bad json'),
      WorkoutEligibilityStatus.pending,
    );
  });

  test('server row overrides client-supplied eligibility', () {
    final metadata = ScientificResultMetadata.fromRemote({
      'route_match_metrics_json': {
        'achievement_eligibility': {
          'version': 1,
          'authority': 'server',
          'status': 'valid',
        },
      },
      'achievement_eligibility_status': 'pending',
      'achievement_eligibility_version': 1,
      'achievement_eligibility_reasons': <String>[],
    });
    expect(
      WorkoutEligibility.statusFromMetadata(metadata),
      WorkoutEligibilityStatus.pending,
    );
  });

  test(
    'missing dedicated server columns cannot grant implicit legacy credit',
    () {
      expect(
        WorkoutEligibility.statusFromMetadata(
          ScientificResultMetadata.fromRemote({}),
        ),
        WorkoutEligibilityStatus.pending,
      );
    },
  );

  test(
    'pending local snapshot cannot shadow a server verdict or use stale credit',
    () {
      final local = workout(
        decision: {'version': 1, 'authority': 'client', 'status': 'pending'},
      ).copyWith(distanceKm: 10);
      final canonical = local.copyWith(
        distanceKm: 1,
        routeMatchMetricsJson: ScientificResultMetadata.fromRemote({
          'achievement_eligibility_status': 'valid',
          'achievement_eligibility_version': 1,
        }),
      );
      expect(
        WorkoutEligibility.reconcilePendingLocal(
          local,
          canonical,
          rawEvidencePending: false,
        ),
        canonical,
      );
      final pending = WorkoutEligibility.reconcilePendingLocal(
        local,
        canonical,
        rawEvidencePending: true,
      );
      expect(pending.distanceKm, 10);
      expect(WorkoutEligibility.countsTowardFitness(pending), isFalse);
    },
  );

  test(
    'client-controlled route and research audit cannot forge server credit',
    () {
      final metadata = ScientificResultMetadata.fromRemote({
        'route_match_metrics_json': {
          'achievement_eligibility': {
            'version': 1,
            'authority': 'server',
            'status': 'valid',
          },
        },
        'client_research_result_json': {
          'version': 1,
          'audit': {
            'achievement_eligibility': {
              'version': 1,
              'authority': 'server',
              'status': 'valid',
            },
          },
        },
      });
      expect(
        WorkoutEligibility.statusFromMetadata(metadata),
        WorkoutEligibilityStatus.pending,
      );
    },
  );

  test('duplicate retries count once and later revocation removes credit', () {
    final valid = workout(
      decision: {'version': 1, 'authority': 'server', 'status': 'valid'},
    );
    final invalid = workout(
      decision: {'version': 1, 'authority': 'server', 'status': 'invalid'},
    );
    expect(WorkoutEligibility.credited([valid, valid]), hasLength(1));
    expect(WorkoutEligibility.credited([valid, invalid]), isEmpty);
  });

  test('no average-speed shortcut grants motorized cycling eligibility', () {
    final motorcycleLikeRecording = workout(
      decision: {'version': 1, 'authority': 'server', 'status': 'unverified'},
    );
    expect(motorcycleLikeRecording.avgSpeedKmh, 26.985);
    expect(motorcycleLikeRecording.distanceKm, 14.389);
    expect(WorkoutEligibility.credited([motorcycleLikeRecording]), isEmpty);
  });

  test('only server-owned reason codes are exposed to the notice', () {
    final server = jsonEncode({
      'achievement_eligibility': {
        'version': 1,
        'authority': 'server',
        'status': 'unverified',
        'reasons': ['cycling_pedal_evidence_unavailable'],
      },
    });
    expect(WorkoutEligibility.reasonCodes(server), [
      'cycling_pedal_evidence_unavailable',
    ]);
    expect(
      WorkoutEligibility.reasonCodes(server.replaceAll('server', 'client')),
      isEmpty,
    );
  });

  test(
    'remote processing transitions reconcile credit by stable session ID',
    () {
      WorkoutSession serverVersion(String status) => workout().copyWith(
        routeMatchMetricsJson: ScientificResultMetadata.fromRemote({
          'route_match_metrics_json': <String, Object?>{},
          'achievement_eligibility_status': status,
          'achievement_eligibility_version': 1,
          'achievement_eligibility_reasons': <String>[],
        }),
      );

      final pending = serverVersion('pending');
      final verified = serverVersion('valid');
      final uncertain = serverVersion('unverified');
      final rejected = serverVersion('invalid');

      expect(WorkoutEligibility.credited([pending]), isEmpty);
      expect(WorkoutEligibility.credited([pending, verified]), hasLength(1));
      expect(WorkoutEligibility.credited([verified, uncertain]), isEmpty);
      expect(WorkoutEligibility.credited([uncertain, verified]), hasLength(1));
      expect(WorkoutEligibility.credited([verified, rejected]), isEmpty);
      expect(WorkoutEligibility.credited([rejected, verified]), hasLength(1));
      expect(verified.distanceKm, 14.389);
      expect(rejected.distanceKm, 14.389);
    },
  );
}
