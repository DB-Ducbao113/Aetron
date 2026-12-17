import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';

void main() {
  Map<String, Object?> creditContract({
    bool distance = true,
    bool duration = true,
    bool steps = true,
    bool calories = false,
    bool workout = true,
    bool records = true,
  }) => {
    'version': 1,
    'distance': distance,
    'duration': duration,
    'steps': steps,
    'calories': calories,
    'workout': workout,
    'personal_records': records,
    'distance_km': distance ? 14.389 : null,
    'duration_sec': duration ? 1919 : null,
    'steps_count': steps ? 2000 : null,
    'calories_kcal': calories ? 0 : null,
  };

  Map<String, Object?> verdict(
    String status, {
    Map<String, Object?>? contract,
    String authority = 'server',
  }) => {
    'version': 1,
    'authority': authority,
    'status': status,
    'evidence': {'credit_contract': contract},
  };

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
    steps: 2000,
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
      decision: verdict('valid', contract: creditContract()),
    );
    expect(WorkoutEligibility.countsTowardFitness(provisional), isFalse);
    expect(WorkoutEligibility.countsTowardFitness(verified), isTrue);
  });

  test('only explicit server legacy preserves grandfathered credit', () {
    expect(
      WorkoutEligibility.status(workout()),
      WorkoutEligibilityStatus.pending,
    );
    expect(WorkoutEligibility.countsTowardFitness(workout()), isFalse);
    final explicit = workout(decision: verdict('legacy'));
    expect(
      WorkoutEligibility.status(explicit),
      WorkoutEligibilityStatus.legacy,
    );
    for (final metric in FitnessCreditMetric.values) {
      expect(WorkoutEligibility.countsTowardMetric(explicit, metric), isTrue);
    }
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
      decision: verdict('valid', contract: creditContract()),
    );
    final invalid = workout(
      decision: {'version': 1, 'authority': 'server', 'status': 'invalid'},
    );
    expect(WorkoutEligibility.credited([valid, valid]), hasLength(1));
    expect(WorkoutEligibility.credited([valid, invalid]), isEmpty);
    expect(WorkoutEligibility.credited([invalid, valid]), isEmpty);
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
          'achievement_eligibility_evidence': {
            'credit_contract': creditContract(),
          },
        }),
      );

      final pending = serverVersion('pending');
      final verified = serverVersion('valid');
      final uncertain = serverVersion('unverified');
      final rejected = serverVersion('invalid');

      expect(WorkoutEligibility.credited([pending]), isEmpty);
      expect(WorkoutEligibility.credited([pending, verified]), isEmpty);
      expect(WorkoutEligibility.credited([verified, uncertain]), isEmpty);
      expect(WorkoutEligibility.credited([uncertain, verified]), isEmpty);
      expect(WorkoutEligibility.credited([verified, rejected]), isEmpty);
      expect(WorkoutEligibility.credited([rejected, verified]), isEmpty);
      expect(WorkoutEligibility.credited([verified]), hasLength(1));
      expect(verified.distanceKm, 14.389);
      expect(rejected.distanceKm, 14.389);
    },
  );

  test('valid without complete contract fails closed for every metric', () {
    for (final bad in [
      null,
      <String, Object?>{'version': 1, 'distance': true},
      {...creditContract(), 'version': 2},
      {...creditContract(), 'calories': 'true'},
    ]) {
      final session = workout(decision: verdict('valid', contract: bad));
      expect(
        WorkoutEligibility.status(session),
        WorkoutEligibilityStatus.unverified,
      );
      for (final metric in FitnessCreditMetric.values) {
        expect(WorkoutEligibility.countsTowardMetric(session, metric), isFalse);
      }
    }
  });

  test(
    'Valid requires the exact typed numeric bindings and null exclusions',
    () {
      final good = creditContract();
      final examples = <Map<String, Object?>>[
        {...good}..remove('distance_km'),
        {...good}..remove('duration_sec'),
        {...good}..remove('steps_count'),
        {...good}..remove('calories_kcal'),
        {...good, 'distance_km': null},
        {...good, 'duration_sec': null},
        {...good, 'steps_count': null},
        {...good, 'distance_km': '14.389'},
        {...good, 'duration_sec': '1919'},
        {...good, 'steps_count': 0.5},
        {...good, 'distance_km': -1},
        {...good, 'duration_sec': -1},
        {...good, 'distance_km': 0},
        {...good, 'duration_sec': 0},
        {...good, 'steps_count': 0},
        {...good, 'calories_kcal': 0},
        {...good, 'steps': false, 'steps_count': 0},
        {
          ...good,
          'duration': false,
          'duration_sec': 1919,
          'personal_records': false,
        },
        {...good, 'workout': false},
        {
          ...good,
          'distance': false,
          'distance_km': null,
          'steps': false,
          'steps_count': null,
        },
        {...good, 'duration': false, 'duration_sec': null},
        {...good, 'calories': true, 'calories_kcal': 0},
      ];
      for (final bad in examples) {
        final session = workout(decision: verdict('valid', contract: bad));
        expect(
          WorkoutEligibility.status(session),
          WorkoutEligibilityStatus.unverified,
          reason: 'Malformed or unsupported binding: $bad',
        );
        expect(WorkoutEligibility.credited([session]), isEmpty);
      }
    },
  );

  test(
    'numeric credit must bind the stored canonical metrics, not route data',
    () {
      final authorized = workout(
        decision: verdict('valid', contract: creditContract()),
      );
      expect(
        WorkoutEligibility.status(authorized),
        WorkoutEligibilityStatus.valid,
      );
      expect(WorkoutEligibility.credited([authorized]), [authorized]);

      for (final changed in [
        authorized.copyWith(distanceKm: 14.39),
        authorized.copyWith(durationSec: 1920),
        authorized.copyWith(steps: 1),
        authorized.copyWith(distanceKm: 0),
      ]) {
        expect(
          WorkoutEligibility.status(changed),
          WorkoutEligibilityStatus.unverified,
        );
        for (final metric in FitnessCreditMetric.values) {
          expect(
            WorkoutEligibility.countsTowardMetric(changed, metric),
            isFalse,
          );
        }
      }
      expect(authorized.distanceKm, 14.389);
      expect(authorized.durationSec, 1919);
      expect(authorized.steps, 2000);
      expect(authorized.caloriesKcal, 0);
    },
  );

  test(
    'server calories bind all supported activities and reject tampering',
    () {
      for (final activity in ['walking', 'running', 'cycling']) {
        for (final mode in ['indoor', 'outdoor']) {
          if (activity == 'cycling' && mode == 'indoor') continue;
          final bound = {
            ...creditContract(calories: true, steps: activity != 'cycling'),
            'calories_kcal': 12.0,
          };
          final verified = workout(
            decision: verdict('valid', contract: bound),
          ).copyWith(activityType: activity, mode: mode, caloriesKcal: 12);
          expect(
            WorkoutEligibility.countsTowardMetric(
              verified,
              FitnessCreditMetric.calories,
            ),
            isTrue,
          );
          expect(
            WorkoutEligibility.status(verified.copyWith(caloriesKcal: 12.01)),
            WorkoutEligibilityStatus.unverified,
          );
          final forged = verified.copyWith(
            routeMatchMetricsJson: jsonEncode({
              'achievement_eligibility': verdict(
                'valid',
                contract: bound,
                authority: 'client',
              ),
            }),
          );
          expect(WorkoutEligibility.countsTowardFitness(forged), isFalse);
          expect(
            WorkoutEligibility.countsTowardFitness(
              WorkoutEligibility.ensurePending(verified),
            ),
            isFalse,
          );
          for (final bad in [null, 0, -1, '12']) {
            final broken = verified.copyWith(
              routeMatchMetricsJson: jsonEncode({
                'achievement_eligibility': verdict(
                  'valid',
                  contract: {...bound, 'calories_kcal': bad},
                ),
              }),
            );
            expect(WorkoutEligibility.countsTowardFitness(broken), isFalse);
          }
        }
      }
    },
  );

  test(
    'uncredited energy estimates remain display-only; nonfinite bindings fail closed',
    () {
      final session = workout(
        decision: verdict('valid', contract: creditContract()),
      ).copyWith(caloriesKcal: 12);
      expect(WorkoutEligibility.countsTowardFitness(session), isTrue);
      expect(
        WorkoutEligibility.countsTowardMetric(
          session,
          FitnessCreditMetric.calories,
        ),
        isFalse,
      );
      for (final value in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          FitnessCreditContract.parse({
            ...creditContract(calories: true),
            'calories_kcal': value,
          }),
          isNull,
        );
      }
    },
  );

  test('indoor step credit does not require credited distance', () {
    final verified = workout(
      decision: verdict('valid', contract: creditContract(distance: false)),
    ).copyWith(activityType: 'walking', mode: 'indoor');
    expect(WorkoutEligibility.status(verified), WorkoutEligibilityStatus.valid);
    expect(
      WorkoutEligibility.countsTowardMetric(
        verified,
        FitnessCreditMetric.steps,
      ),
      isTrue,
    );
    expect(
      WorkoutEligibility.countsTowardMetric(
        verified,
        FitnessCreditMetric.distance,
      ),
      isFalse,
    );
  });

  test('float8 serialization rounding is tolerated but drift is rejected', () {
    final rounding = workout(
      decision: verdict(
        'valid',
        contract: {...creditContract(), 'distance_km': 14.389 + 1e-13},
      ),
    );
    expect(WorkoutEligibility.credited([rounding]), hasLength(1));
    final drift = workout(
      decision: verdict(
        'valid',
        contract: {...creditContract(), 'distance_km': 14.389 + 1e-9},
      ),
    );
    expect(WorkoutEligibility.credited([drift]), isEmpty);
    expect(
      WorkoutEligibility.status(drift),
      WorkoutEligibilityStatus.unverified,
    );
  });

  test('integral SQL numerics bind canonical duration and steps', () {
    final session = workout(
      decision: verdict(
        'valid',
        contract: {
          ...creditContract(),
          'duration_sec': 1919.0,
          'steps_count': 2000.0,
        },
      ),
    );
    expect(WorkoutEligibility.status(session), WorkoutEligibilityStatus.valid);
    expect(
      WorkoutEligibility.creditedForMetrics(
        [session],
        [FitnessCreditMetric.duration, FitnessCreditMetric.steps],
      ),
      [session],
    );
  });

  test('PR needs duration; other unavailable metrics require null binding', () {
    final distanceAndWorkout = workout(
      decision: verdict(
        'valid',
        contract: creditContract(duration: false, steps: false, records: false),
      ),
    );
    expect(WorkoutEligibility.credited([distanceAndWorkout]), hasLength(1));
    expect(
      WorkoutEligibility.credited([
        distanceAndWorkout,
      ], metric: FitnessCreditMetric.distance),
      hasLength(1),
    );
    expect(
      WorkoutEligibility.credited([
        distanceAndWorkout,
      ], metric: FitnessCreditMetric.steps),
      isEmpty,
    );
    expect(
      WorkoutEligibility.creditedForMetrics(
        [distanceAndWorkout],
        [FitnessCreditMetric.distance, FitnessCreditMetric.duration],
      ),
      isEmpty,
    );
  });

  test(
    'recorded display distance never bypasses missing credited distance',
    () {
      final session = workout(
        decision: verdict(
          'valid',
          contract: {...creditContract(), 'distance_km': 1.0},
        ),
      );
      // History and details retain the recorded measurement. Credit does not.
      expect(session.displayDistanceKm, 14.389);
      expect(
        WorkoutEligibility.credited([
          session,
        ], metric: FitnessCreditMetric.distance),
        isEmpty,
      );
    },
  );

  test('one authorized metric cannot credit another or a combined panel', () {
    final session = workout(
      decision: verdict(
        'valid',
        contract: creditContract(
          duration: false,
          steps: false,
          calories: false,
          records: false,
        ),
      ),
    );
    expect(
      WorkoutEligibility.countsTowardMetric(
        session,
        FitnessCreditMetric.distance,
      ),
      isTrue,
    );
    expect(
      WorkoutEligibility.countsTowardMetric(
        session,
        FitnessCreditMetric.duration,
      ),
      isFalse,
    );
    expect(WorkoutEligibility.credited([session]), hasLength(1));
    expect(
      WorkoutEligibility.credited([
        session,
      ], metric: FitnessCreditMetric.distance),
      hasLength(1),
    );
    expect(
      WorkoutEligibility.creditedForMetrics(
        [session],
        [FitnessCreditMetric.distance, FitnessCreditMetric.calories],
      ),
      isEmpty,
    );
    expect(
      WorkoutEligibility.credited([
        session,
      ], metric: FitnessCreditMetric.personalRecords),
      isEmpty,
    );
  });

  test('forged contract in client route cannot override server columns', () {
    final injected = ScientificResultMetadata.fromRemote({
      'route_match_metrics_json': {
        'achievement_eligibility': verdict('valid', contract: creditContract()),
      },
      'achievement_eligibility_status': 'unverified',
      'achievement_eligibility_version': 1,
      'achievement_eligibility_evidence': <String, Object?>{},
    });
    final session = workout().copyWith(routeMatchMetricsJson: injected);
    expect(WorkoutEligibility.countsTowardFitness(session), isFalse);
    expect(
      WorkoutEligibility.status(session),
      WorkoutEligibilityStatus.unverified,
    );
  });

  test('owner scope prevents credit borrowing and conflicting snapshots', () {
    final a = workout(decision: verdict('valid', contract: creditContract()));
    final b = a.copyWith(userId: 'u2', id: 'w1');
    final aDenied = a.copyWith(
      routeMatchMetricsJson: jsonEncode({
        'achievement_eligibility': verdict('unverified'),
      }),
    );
    expect(WorkoutEligibility.credited([a, b], ownerId: 'u1'), [a]);
    expect(WorkoutEligibility.credited([a, b], ownerId: 'u2'), [b]);
    expect(
      WorkoutEligibility.credited([a, b, aDenied], ownerId: 'u1'),
      isEmpty,
    );
    expect(WorkoutEligibility.credited([a, b, aDenied], ownerId: 'u2'), [b]);
  });

  test('a duplicate with a forged bound suppresses the whole session', () {
    final verified = workout(
      decision: verdict('valid', contract: creditContract()),
    );
    final forged = verified.copyWith(
      routeMatchMetricsJson: jsonEncode({
        'achievement_eligibility': verdict(
          'valid',
          contract: {...creditContract(), 'distance_km': 10},
        ),
      }),
    );
    expect(WorkoutEligibility.credited([verified, verified]), hasLength(1));
    expect(WorkoutEligibility.credited([verified, forged]), isEmpty);
    expect(WorkoutEligibility.credited([forged, verified]), isEmpty);
  });

  test('duplicate valid snapshots with different metric flags fail closed', () {
    final verified = workout(
      decision: verdict('valid', contract: creditContract()),
    );
    final older = workout(
      decision: verdict(
        'valid',
        contract: creditContract(steps: false, records: false),
      ),
    );
    expect(
      WorkoutEligibility.credited([
        verified,
        older,
      ], metric: FitnessCreditMetric.distance),
      isEmpty,
    );
    expect(
      WorkoutEligibility.credited([
        older,
        verified,
      ], metric: FitnessCreditMetric.distance),
      isEmpty,
    );
  });
}
