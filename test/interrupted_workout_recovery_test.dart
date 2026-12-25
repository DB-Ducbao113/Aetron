import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/home/presentation/screens/home_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _List extends WorkoutList {
  @override
  Future<List<WorkoutSession>> build() async => [];
}

class _English extends AppLanguageNotifier {
  _English() {
    state = AppLanguage.en;
  }
}

class _Repository extends Fake implements WorkoutRepository {
  _Repository({this.failSave = false});
  final bool failSave;
  WorkoutSession? saved;
  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    if (failSave) throw StateError('simulated storage failure');
    // The field archive requires a serializable client result before its Isar
    // transaction commits. A recovered partial is a terminal user decision.
    if (WorkoutRemoteDataSource.buildResearchResult(session) == null) {
      throw StateError('Missing original v1 field client result.');
    }
    saved = session;
  }
}

void main() {
  for (final failSave in [false, true]) {
    testWidgets(
      'explicit recovery ${failSave ? 'retains failed checkpoint' : 'exports terminal client result without changing metrics'}',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(480, 1000);
        tester.view.devicePixelRatio = 1;
        final repo = _Repository(failSave: failSave);
        final checkpoint = WorkoutSession(
          id: '11111111-1111-4111-8111-111111111111',
          userId: 'owner',
          activityType: 'walking',
          startedAt: DateTime.utc(2026, 12, 6),
          endedAt: DateTime.utc(2026, 12, 6, 0, 1),
          durationSec: 60,
          movingTimeSec: 20,
          distanceKm: .0123,
          steps: 14,
          avgSpeedKmh: .738,
          caloriesKcal: 0,
          mode: 'outdoor',
          createdAt: DateTime.utc(2026, 12, 6),
          routeMatchMetricsJson: jsonEncode({
            'recording_checkpoint': true,
            'source_revision': 'original-pin',
            'coverage': {'unknown_active_ms': 40000},
          }),
        );
        try {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                currentUserIdProvider.overrideWithValue('owner'),
                appLanguageProvider.overrideWith((_) => _English()),
                appConnectionProvider.overrideWith((_) => Stream.value(true)),
                metricUnitsPreferenceProvider.overrideWith((_) async => true),
                currentAvatarDisplayProvider.overrideWithValue(
                  const AvatarDisplayState(),
                ),
                userGoalProvider.overrideWith((_) => UserGoalNotifier(null)),
                workoutListProvider.overrideWith(_List.new),
                workoutRepositoryProvider.overrideWithValue(repo),
                recoverableInterruptedSessionProvider.overrideWith(
                  (_) async => checkpoint,
                ),
              ],
              child: MaterialApp(
                theme: KineticTheme.darkTheme,
                home: const HomeScreen(showMapTiles: false),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Recover & Save'));
          await tester.pumpAndSettle();
          if (failSave) {
            expect(
              find.text(
                'Workout could not be saved. Recovery data is retained.',
              ),
              findsOneWidget,
            );
            expect(find.text('Recover & Save'), findsOneWidget);
            expect(repo.saved, isNull);
          } else {
            expect(find.text('Workout recovered and saved!'), findsOneWidget);
            expect(find.text('Recover & Save'), findsNothing);
            expect(repo.saved?.id, checkpoint.id);
            expect(repo.saved?.distanceKm, checkpoint.distanceKm);
            expect(repo.saved?.steps, checkpoint.steps);
            expect(repo.saved?.durationSec, checkpoint.durationSec);
            expect(
              repo.saved,
              checkpoint.copyWith(
                routeMatchMetricsJson: repo.saved!.routeMatchMetricsJson,
              ),
            );
            final audit = jsonDecode(repo.saved!.routeMatchMetricsJson) as Map;
            expect(audit['recording_checkpoint'], isNull);
            expect(audit['recording_recovered'], isTrue);
            expect(audit['source_revision'], 'original-pin');
            final expectedAudit =
                jsonDecode(checkpoint.routeMatchMetricsJson)
                    as Map<String, dynamic>;
            expectedAudit.remove('recording_checkpoint');
            expectedAudit.addAll({
              'recording_recovered': true,
              'raw_evidence_cutoff': checkpoint.endedAt
                  .toUtc()
                  .toIso8601String(),
              'scientific_result_version': 1,
            });
            expect(audit, expectedAudit);
            expect(
              audit['coverage'],
              jsonDecode(checkpoint.routeMatchMetricsJson)['coverage'],
            );
            expect(
              WorkoutRemoteDataSource.buildResearchResult(
                repo.saved!,
              )?['distance_km'],
              checkpoint.distanceKm,
            );
          }
        } finally {
          await tester.pumpWidget(const SizedBox());
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );
  }
}
