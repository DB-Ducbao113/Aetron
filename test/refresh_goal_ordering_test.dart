// The existing Supabase transport dependency is used without network access.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/domain/repositories/user_profile_repository.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/goal_screen.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Session session(String owner) => Session(
  accessToken: 'synthetic',
  tokenType: 'bearer',
  user: User(
    id: owner,
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  ),
);

UserGoal goal(String owner, double target) => UserGoal(
  id: 'goal-$owner',
  userId: owner,
  goalType: GoalType.distance,
  targetValue: target,
  period: GoalPeriod.weekly,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

String row(String owner, double target) => jsonEncode({
  'id': 'goal-$owner',
  'user_id': owner,
  'goal_type': 'distance',
  'target_value': target,
  'period': 'weekly',
  'created_at': '2026-01-01T00:00:00Z',
  'updated_at': '2026-01-01T00:00:00Z',
});

class Auth extends Fake implements GoTrueClient {
  Session? value = session('a');
  User? overrideUser;
  final events = StreamController<AuthState>.broadcast(sync: true);
  @override
  Session? get currentSession => value;
  @override
  User? get currentUser => overrideUser ?? value?.user;
  @override
  Stream<AuthState> get onAuthStateChange => events.stream;
  void switchTo(String owner) {
    value = session(owner);
    events.add(AuthState(AuthChangeEvent.signedIn, value));
  }
}

class Pending {
  Pending(this.request);
  final http.Request request;
  final result = Completer<http.Response>();
  void respond(String body, [int code = 200]) => result.complete(
    http.Response(
      body,
      code,
      headers: {'content-type': 'application/json'},
      request: request,
    ),
  );
}

class Client extends SupabaseClient {
  Client(this.pending)
    : super(
        'https://example.invalid',
        'key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((req) {
          final item = Pending(req);
          pending.add(item);
          return item.result.future;
        }),
        accessToken: () async => null,
      );
  final List<Pending> pending;
  final fakeAuth = Auth();
  @override
  GoTrueClient get auth => fakeAuth;
}

class Profile extends Fake implements UserProfileRepository {
  @override
  Future<ProfileReadResult> refreshProfile(OperationStamp stamp) async =>
      const ProfileReadResult(
        profile: null,
        fetch: FetchOutcome.empty,
        persistence: PersistOutcome.notApplicable,
      );
}

class Harness {
  Harness() {
    client = Client(requests);
    container = ProviderContainer(
      overrides: [
        workoutRefreshHandlerProvider.overrideWithValue(null),
        supabaseClientProvider.overrideWithValue(client),
        userProfileRepositoryProvider.overrideWithValue(Profile()),
      ],
    );
  }
  final requests = <Pending>[];
  late final Client client;
  late final ProviderContainer container;
  UserGoalNotifier get notifier => container.read(userGoalProvider.notifier);
  UserGoal? get current => container.read(userGoalProvider).valueOrNull;
  Future<Pending> next(int i) async {
    for (var n = 0; n < 100 && requests.length <= i; n++) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    expect(requests.length, greaterThan(i));
    return requests[i];
  }

  Future<void> boot() async {
    notifier;
    (await next(0)).respond(row('a', 10));
    await Future<void>.delayed(Duration.zero);
    expect(current?.targetValue, 10);
  }

  Future<void> dispose() async {
    container.dispose();
    await client.fakeAuth.events.close();
    await client.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final error in [false, true]) {
    test(
      'superseded goal ${error ? 'error' : 'success'} cannot replace newer read',
      () async {
        final h = Harness();
        addTearDown(h.dispose);
        await h.boot();
        final old = h.notifier.refresh();
        final p1 = await h.next(1);
        final recent = h.notifier.refresh();
        final p2 = await h.next(2);
        p2.respond(row('a', 30));
        await recent;
        p1.respond(
          error ? '{"message":"offline"}' : row('a', 20),
          error ? 400 : 200,
        );
        await old;
        expect(h.current?.targetValue, 30);
      },
    );
    test(
      'A1 ${error ? 'error' : 'success'} cannot publish in B or A2',
      () async {
        final h = Harness();
        addTearDown(h.dispose);
        await h.boot();
        final old = h.notifier.refresh();
        final p1 = await h.next(1);
        h.client.fakeAuth.switchTo('b');
        final b = h.notifier.refresh();
        (await h.next(2)).respond(row('b', 40));
        await b;
        h.client.fakeAuth.switchTo('a');
        final a2 = h.notifier.refresh();
        (await h.next(3)).respond(row('a', 50));
        await a2;
        p1.respond(
          error ? '{"message":"offline"}' : row('a', 20),
          error ? 400 : 200,
        );
        await old;
        expect(h.current?.targetValue, 50);
      },
    );
  }
  for (final error in [false, true]) {
    test('A1 ${error ? 'error' : 'success'} cannot settle B', () async {
      final h = Harness();
      addTearDown(h.dispose);
      await h.boot();
      final old = h.notifier.refresh();
      final pending = await h.next(1);
      h.client.fakeAuth.switchTo('b');
      final next = h.notifier.refresh();
      (await h.next(2)).respond(row('b', 40));
      await next;
      pending.respond(
        error ? '{"message":"offline"}' : row('a', 20),
        error ? 400 : 200,
      );
      await old;
      expect(h.current?.userId, 'b');
      expect(h.current?.targetValue, 40);
    });
    test(
      'mutation defeats older goal ${error ? 'error' : 'success'}',
      () async {
        final h = Harness();
        addTearDown(h.dispose);
        await h.boot();
        final coordinator = h.container.read(appRefreshCoordinatorProvider);
        final cycle = coordinator.refresh('a');
        final pending = await h.next(1);
        final saving = h.notifier.saveGoal(goal('a', 75));
        (await h.next(2)).respond('');
        await saving;
        pending.respond(
          error ? '{"message":"offline"}' : row('a', 20),
          error ? 400 : 200,
        );
        await cycle;
        expect(h.current?.targetValue, 75);
        (await h.next(3)).respond(row('a', 75));
        await Future<void>.delayed(Duration.zero);
      },
    );
  }
  test('same-owner session renewal retains the last goal on failure', () async {
    final h = Harness();
    addTearDown(h.dispose);
    await h.boot();
    h.client.fakeAuth.switchTo('a');
    final pending = h.notifier.refresh();
    (await h.next(1)).respond('{"message":"offline"}', 400);
    await pending;
    expect(h.current?.targetValue, 10);
  });
  test(
    'disposed notifier allows an already-issued mutation to settle',
    () async {
      final h = Harness();
      addTearDown(() async {
        await h.client.fakeAuth.events.close();
        await h.client.dispose();
      });
      await h.boot();
      final pending = h.notifier.saveGoal(goal('a', 77));
      final request = await h.next(1);
      h.container.dispose();
      request.respond('');
      await expectLater(pending, completes);
    },
  );
  test('expired session during a read suppresses its completion', () async {
    final h = Harness();
    addTearDown(h.dispose);
    await h.boot();
    final pending = h.notifier.refresh();
    final request = await h.next(1);
    h.client.fakeAuth.value = null;
    request.respond(row('a', 80));
    await pending;
    await h.notifier.refresh();
    expect(h.current, isNull);
  });
  test(
    'foreign entity and same-owner network failure retain valid goal',
    () async {
      final h = Harness();
      addTearDown(h.dispose);
      await h.boot();
      var f = h.notifier.refresh();
      (await h.next(1)).respond(row('b', 99));
      await f;
      expect(h.current?.targetValue, 10);
      f = h.notifier.refresh();
      (await h.next(2)).respond('{"message":"offline"}', 400);
      await f;
      expect(h.current?.targetValue, 10);
    },
  );
  test('coordinator coalesces concurrent goal pulls', () async {
    final h = Harness();
    addTearDown(h.dispose);
    await h.boot();
    final c = h.container.read(appRefreshCoordinatorProvider);
    final a = c.refresh('a');
    final b = c.refresh('a');
    expect(identical(a, b), isTrue);
    (await h.next(1)).respond(row('a', 20));
    final result = await a;
    expect(result.domains[RefreshDomain.goal]?.fetch, FetchOutcome.success);
    expect(h.current?.targetValue, 20);
    expect(h.requests.length, 2);
  });
  for (final deletion in [false, true]) {
    test(
      '${deletion ? 'delete' : 'save'} supersedes cycle and schedules one follow-up',
      () async {
        final h = Harness();
        addTearDown(h.dispose);
        await h.boot();
        final c = h.container.read(appRefreshCoordinatorProvider);
        final cycle = c.refresh('a');
        final old = await h.next(1);
        final mutation = deletion
            ? h.notifier.deleteGoal()
            : h.notifier.saveGoal(goal('a', 70));
        final change = await h.next(2);
        expect(change.request.method, deletion ? 'DELETE' : 'POST');
        change.respond('');
        await mutation;
        expect(h.current?.targetValue, deletion ? null : 70);
        old.respond(row('a', 20));
        await cycle;
        final follow = await h.next(3);
        expect(follow.request.method, 'GET');
        follow.respond(deletion ? 'null' : row('a', 70));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(h.current?.targetValue, deletion ? null : 70);
        expect(h.requests.where((r) => r.request.method != 'GET').length, 1);
        expect(h.requests.length, 4);
      },
    );
  }
  test(
    'missing or mismatched live session never issues goal requests',
    () async {
      final h = Harness();
      addTearDown(h.dispose);
      await h.boot();
      h.client.fakeAuth.value = null;
      await h.notifier.refresh();
      await expectLater(h.notifier.saveGoal(goal('a', 50)), throwsStateError);
      await h.notifier.deleteGoal();
      expect(h.requests.length, 1);
      h.client.fakeAuth.value = session('b');
      h.client.fakeAuth.overrideUser = session('a').user;
      await h.notifier.refresh();
      await expectLater(h.notifier.saveGoal(goal('a', 60)), throwsStateError);
      expect(h.requests.length, 1);
    },
  );

  for (final deletion in [false, true]) {
    test(
      'held save then ${deletion ? 'delete' : 'save'} commits in intent order',
      () async {
        final h = Harness();
        addTearDown(h.dispose);
        await h.boot();
        double? stored = 10;
        void commit(Pending pending) {
          if (pending.request.method == 'DELETE') {
            stored = null;
          } else {
            final data =
                jsonDecode(pending.request.body) as Map<String, dynamic>;
            stored = (data['target_value'] as num).toDouble();
          }
          pending.respond('');
        }

        final first = h.notifier.saveGoal(goal('a', 70));
        final held = await h.next(1);
        final second = deletion
            ? h.notifier.deleteGoal()
            : h.notifier.saveGoal(goal('a', 80));
        await Future<void>.delayed(const Duration(milliseconds: 30));
        if (h.requests.length > 2) {
          // Reproduce the adverse completion order if the second write escaped.
          commit(h.requests[2]);
          await second;
          commit(held);
          await first;
        } else {
          commit(held);
          await first;
          commit(await h.next(2));
          await second;
        }
        expect(h.current?.targetValue, deletion ? null : 80);
        expect(stored, deletion ? null : 80);
        expect(h.requests.where((r) => r.request.method != 'GET').length, 2);
      },
    );
  }

  test('owner B writes while owner A write is held', () async {
    final h = Harness();
    addTearDown(h.dispose);
    await h.boot();
    final a = h.notifier.saveGoal(goal('a', 70));
    final held = await h.next(1);
    h.client.fakeAuth.switchTo('b');
    final b = h.notifier.saveGoal(goal('b', 90));
    final independent = await h.next(2);
    expect(independent.request.method, 'POST');
    expect(jsonDecode(independent.request.body)['user_id'], 'b');
    independent.respond('');
    await b;
    expect(h.current?.userId, 'b');
    expect(h.current?.targetValue, 90);
    held.respond('');
    await a;
    expect(h.current?.userId, 'b');
    expect(h.current?.targetValue, 90);
  });

  test('queued write is not sent after its view changes', () async {
    final h = Harness();
    addTearDown(h.dispose);
    await h.boot();
    final first = h.notifier.saveGoal(goal('a', 70));
    final held = await h.next(1);
    final queued = h.notifier.saveGoal(goal('a', 80));
    h.client.fakeAuth.switchTo('b');
    held.respond('');
    await first;
    await queued;
    expect(h.requests.where((r) => r.request.method != 'GET').length, 1);
  });

  test(
    'failed held write propagates and does not block the next write',
    () async {
      final h = Harness();
      addTearDown(h.dispose);
      await h.boot();
      final first = h.notifier.saveGoal(goal('a', 70));
      final failure = expectLater(first, throwsA(isA<PostgrestException>()));
      final held = await h.next(1);
      final second = h.notifier.saveGoal(goal('a', 80));
      held.respond('{"message":"failed"}', 400);
      await failure;
      (await h.next(2)).respond('');
      await second;
      expect(h.current?.targetValue, 80);
    },
  );

  testWidgets('GoalScreen save and delete commit in user intent order', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final requests = <Pending>[];
    final client = (await tester.runAsync(() async => Client(requests)))!;
    client.fakeAuth.value = session('guest-user');
    final container = ProviderContainer(
      overrides: [
        workoutRefreshHandlerProvider.overrideWithValue(null),
        supabaseClientProvider.overrideWithValue(client),
        userProfileRepositoryProvider.overrideWithValue(Profile()),
        appLanguageProvider.overrideWith(
          (ref) => AppLanguageNotifier()..state = AppLanguage.vi,
        ),
        metricUnitsPreferenceProvider.overrideWith((ref) => Future.value(true)),
      ],
    );
    container.read(userGoalProvider.notifier);
    await tester.pump();
    expect(requests.length, 1);
    requests[0].respond(row('guest-user', 10));
    await tester.pump();
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          theme: KineticTheme.darkTheme,
          home: const Scaffold(),
        ),
      ),
    );
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const GoalScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Lưu mục tiêu'));
    await tester.pump();
    expect(requests.length, 2);
    expect(requests[1].request.method, 'POST');
    await tester.tap(find.bySemanticsLabel('Xóa mục tiêu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Xóa mục tiêu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(requests.where((r) => r.request.method == 'DELETE'), isEmpty);
    double? stored = 10;
    void commit(Pending request) {
      if (request.request.method == 'DELETE') {
        stored = null;
      } else {
        stored = (jsonDecode(request.request.body)['target_value'] as num)
            .toDouble();
      }
      request.respond('');
    }

    commit(requests[1]);
    expect(stored, isNotNull);
    await tester.pump();
    await tester.pump();
    final deletes = requests
        .where((r) => r.request.method == 'DELETE')
        .toList();
    expect(deletes, hasLength(1));
    commit(deletes.single);
    await tester.pump();
    await tester.pump();
    expect(stored, isNull);
    expect(container.read(userGoalProvider).valueOrNull, isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      container.dispose();
      await client.fakeAuth.events.close();
      await client.dispose();
    });
  });
}
