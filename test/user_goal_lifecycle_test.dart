// http is the existing Supabase transitive dependency; no real network is used.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Fake implements GoTrueClient {
  String? userId;
  Session? _session;
  @override
  Session? get currentSession {
    final user = currentUser;
    if (user == null) return _session = null;
    if (_session?.user.id != user.id) {
      _session = Session(
        accessToken: 'synthetic',
        tokenType: 'bearer',
        user: user,
      );
    }
    return _session;
  }

  @override
  User? get currentUser => userId == null
      ? null
      : User(
          id: userId!,
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: '2026-12-06T00:00:00Z',
        );
}

class _Client extends SupabaseClient {
  _Client(MockClient transport)
    : super(
        'https://example.invalid',
        'test-key',
        httpClient: transport,
        accessToken: () async => null,
      );
  final fakeAuth = _Auth();
  @override
  GoTrueClient get auth => fakeAuth;
}

void main() {
  for (final operation in ['refresh', 'save', 'delete']) {
    for (final fails in [false, true]) {
      test(
        'disposed goal $operation ignores late ${fails ? 'error' : 'success'} state writes',
        () async {
          final entered = Completer<void>();
          final response = Completer<http.Response>();
          late http.Request request;
          final client = _Client(
            MockClient((incoming) {
              request = incoming;
              entered.complete();
              return response.future;
            }),
          );
          final notifier = UserGoalNotifier(client);
          client.fakeAuth.userId = 'owner';
          final pending = switch (operation) {
            'save' => notifier.saveGoal(
              UserGoal(
                id: '',
                userId: 'owner',
                goalType: GoalType.distance,
                targetValue: 20,
                period: GoalPeriod.weekly,
                createdAt: DateTime.utc(2026),
                updatedAt: DateTime.utc(2026),
              ),
            ),
            'delete' => notifier.deleteGoal(),
            _ => notifier.refresh(),
          };
          await entered.future;
          notifier.dispose();
          final assertion = expectLater(
            pending,
            fails && operation != 'refresh'
                ? throwsA(isA<PostgrestException>())
                : completes,
          );
          response.complete(
            http.Response(
              fails
                  ? '{"message":"offline"}'
                  : operation == 'refresh'
                  ? 'null'
                  : '',
              fails ? 503 : 200,
              headers: {'content-type': 'application/json'},
              request: request,
            ),
          );
          await assertion;
        },
      );
    }
  }
}
