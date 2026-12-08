import 'package:fitness_exercise_application/features/workout/domain/entities/workout_ai_insight.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final key in ['used_signals', 'usedSignals']) {
    test('AI insight accepts decoded JSON $key as typed string signals', () {
      final insight = WorkoutAiInsight.fromJson({
        key: <dynamic>['distance', 'pace'],
        'created_at': '2026-01-01T00:00:00Z',
      });
      expect(insight.usedSignals, <String>['distance', 'pace']);
    });
  }
  test('missing signal list remains empty', () {
    expect(
      WorkoutAiInsight.fromJson({
        'created_at': '2026-01-01T00:00:00Z',
      }).usedSignals,
      isEmpty,
    );
  });
}
