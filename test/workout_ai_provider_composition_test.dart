// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_ai_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'AI repository sends insights through the injected authenticated client',
    () async {
      final requests = <http.Request>[];
      final client = SupabaseClient(
        'https://insight-test.invalid',
        'synthetic-key',
        accessToken: () async => 'synthetic-owner-token',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({
              'workout_id': 'workout-a',
              'user_id': 'owner-a',
              'headline': 'Injected backend response',
              'used_signals': <String>[],
              'created_at': '2026-01-01T00:00:00Z',
            }),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final scope = ProviderContainer(
        overrides: [supabaseClientProvider.overrideWithValue(client)],
      );
      addTearDown(scope.dispose);
      final repository = scope.read(workoutAiRepositoryProvider);
      final at = DateTime.utc(2026);
      final result = await repository.getWorkoutInsight(
        workout: WorkoutSession(
          id: 'workout-a',
          userId: 'owner-a',
          activityType: 'running',
          startedAt: at,
          endedAt: at.add(const Duration(minutes: 10)),
          durationSec: 600,
          distanceKm: 1,
          steps: 1000,
          avgSpeedKmh: 6,
          caloriesKcal: 50,
          mode: 'outdoor',
          createdAt: at,
        ),
      );
      expect(result.headline, 'Injected backend response');
      expect(result.workoutId, 'workout-a');
      expect(requests, hasLength(1));
      expect(requests.single.url.host, 'insight-test.invalid');
      expect(
        requests.single.url.path,
        '/functions/v1/generate-workout-insight',
      );
      expect(
        requests.single.headers['Authorization'],
        'Bearer synthetic-owner-token',
      );
      expect(jsonDecode(requests.single.body)['workout_id'], 'workout-a');
    },
  );
}
