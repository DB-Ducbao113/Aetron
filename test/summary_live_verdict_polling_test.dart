// fake_async is supplied by flutter_test.
// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/summary/workout_summary_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_summary_body.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _owner = 'summary-test-owner';
final _sessions = StateProvider<List<WorkoutSession>>((_) => []);

String _metadata(String status) => jsonEncode({
  'achievement_eligibility': {
    'version': 1,
    'authority': status == 'pending' ? 'client' : 'server',
    'status': status,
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
          'distance_km': 1.0,
          'duration_sec': 600,
          'steps_count': null,
          'calories_kcal': null,
        },
      },
  },
});

WorkoutSession _session(String status, {String id = 'summary-live'}) =>
    WorkoutSession(
      id: id,
      userId: _owner,
      activityType: 'walking',
      mode: 'indoor',
      startedAt: DateTime.utc(2026, 12, 14),
      endedAt: DateTime.utc(2026, 12, 14, 0, 10),
      createdAt: DateTime.utc(2026, 12, 14),
      durationSec: 600,
      movingTimeSec: 600,
      distanceKm: 1,
      avgSpeedKmh: 6,
      steps: 1000,
      caloriesKcal: 40,
      routeMatchMetricsJson: _metadata(status),
    );

class _Repository extends Fake implements WorkoutRepository {
  _Repository({this.detail});

  final WorkoutSession? detail;
  int fetches = 0;

  @override
  Future<List<WorkoutSession>> getSessionsLocal(String userId) async => [];

  @override
  Future<WorkoutSession?> getSessionById(String id) async => detail;

  @override
  Future<void> syncPendingData() async {}

  @override
  Future<List<WorkoutSession>> fetchSessionsRemote(String userId) async {
    fetches++;
    return [_session('pending')];
  }

  @override
  Future<void> replaceLocalCache(
    String userId,
    List<WorkoutSession> sessions,
  ) async {}
}

class _LiveList extends WorkoutList {
  int refreshes = 0;

  @override
  Future<List<WorkoutSession>> build() async => ref.watch(_sessions);

  @override
  Future<void> refresh() async => refreshes++;
}

class _Language extends AppLanguageNotifier {
  _Language() {
    state = AppLanguage.en;
  }
}

Future<ProviderContainer> _openSummary(
  WidgetTester tester, {
  List<WorkoutSession> sessions = const [],
  bool online = true,
  String status = 'pending',
  WorkoutSession? detail,
}) async {
  final container = ProviderContainer(
    overrides: [
      currentUserIdProvider.overrideWithValue(_owner),
      workoutRepositoryProvider.overrideWithValue(_Repository(detail: detail)),
      workoutListProvider.overrideWith(_LiveList.new),
      appConnectionProvider.overrideWith((_) => Stream.value(online)),
      appLanguageProvider.overrideWith((_) => _Language()),
      metricUnitsPreferenceProvider.overrideWith((_) async => true),
    ],
  );
  addTearDown(container.dispose);
  container.read(_sessions.notifier).state = sessions;
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: KineticTheme.darkTheme,
        home: WorkoutSummaryScreen(
          expectedUserId: _owner,
          sessionId: 'summary-live',
          activityType: 'walking',
          trackingMode: 'indoor',
          durationSeconds: 600,
          movingTimeSeconds: 600,
          distanceMeters: 1000,
          avgSpeedKmh: 6,
          calories: 40,
          steps: 1000,
          routeMatchMetricsJson: _metadata(status),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (_) async =>
        throw MissingPluginException('No storage in polling unit test'),
  );
  test('terminal finalize failure migration closes lifecycle behind both fences', () {
    final sql = File(
      'backend/supabase/migrations/202612140003_close_terminal_finalize_failure_lifecycle.sql',
    ).readAsStringSync().toLowerCase().replaceAll(RegExp(r'--[^\n]*'), '');
    expect(
      sql,
      contains(
        'create or replace function public.finish_workout_eligibility_processing(',
      ),
    );
    expect(sql, contains("set search_path = ''"));
    expect(sql, contains('security definer'));
    expect(sql, contains("v_status is distinct from 'running'"));
    expect(sql, contains('v_claim_nonce is distinct from p_claim_nonce'));
    expect(
      sql,
      contains('v_raw_revision is distinct from p_expected_raw_revision'),
    );
    final failure = sql.substring(
      sql.indexOf('if p_exhausted then'),
      sql.indexOf("return 'failed'"),
    );
    expect(failure, contains("processing_status = 'processing_failed'"));
    expect(
      failure,
      contains("when w.route_match_status = 'pending' then 'not_requested'"),
    );
    expect(
      failure,
      isNot(
        matches(
          RegExp(
            r'\b(distance_km|steps|calories_kcal|client_research_result_json|filtered_route_json|matched_route_json)\s*=',
          ),
        ),
      ),
    );
    expect(
      sql.indexOf('v_raw_revision is distinct from p_expected_raw_revision'),
      lessThan(sql.indexOf('if p_exhausted then')),
    );
    expect(sql, contains('from public, anon, authenticated'));
    expect(sql, contains('to service_role'));
  });

  test('immediate dispatch migration isolates failures and retains cron', () {
    final sql = File(
      'backend/supabase/migrations/202612140002_immediate_workout_job_dispatch_trigger.sql',
    ).readAsStringSync().toLowerCase().replaceAll(RegExp(r'--[^\n]*'), '');
    expect(sql, contains('security definer'));
    expect(sql, contains("set search_path = ''"));
    expect(sql, contains("new.status = 'queued'"));
    expect(sql, contains('new.dispatch_after <= now()'));
    expect(sql, contains('perform public.dispatch_workout_processing_jobs(5)'));
    expect(sql, matches(RegExp(r'exception\s+when others then\s+null;')));
    expect(sql, contains('revoke execute'));
    expect(sql, contains('from public, anon'));
    expect(sql, contains('function public.guard_workout_dispatch_fields()'));
    expect(sql, contains("current_user in ('authenticated', 'anon')"));
    expect(sql, isNot(contains('auth.role()')));
    expect(sql, contains('after insert on public.workout_processing_jobs'));
    expect(sql, isNot(contains('cron.unschedule')));
  });

  test('verdict polls every 1.5s ten times, then 5s, capped at 60', () {
    fakeAsync((clock) {
      final repository = _Repository();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWithValue(_owner),
          workoutRepositoryProvider.overrideWithValue(repository),
          appConnectionProvider.overrideWith((_) => Stream.value(true)),
        ],
      );
      final keep = container.listen(workoutListProvider, (_, _) {});
      clock.flushMicrotasks();
      expect(repository.fetches, 1);
      for (var attempt = 0; attempt < 60; attempt++) {
        final intervalMs = attempt < 10 ? 1500 : 5000;
        final delay = clock.pendingTimers
            .where(
              (timer) => timer.duration > const Duration(milliseconds: 100),
            )
            .single
            .duration;
        // Scheduling subtracts the small wall-clock time spent resolving the
        // deadline. Advance the exact recorded delay to avoid cumulative drift.
        expect(
          delay.inMilliseconds,
          inInclusiveRange(intervalMs - 100, intervalMs),
        );
        clock.elapse(delay - const Duration(milliseconds: 100));
        expect(repository.fetches, attempt + 1);
        clock.elapse(const Duration(milliseconds: 100));
        expect(repository.fetches, attempt + 2);
      }
      clock.elapse(const Duration(minutes: 10));
      expect(repository.fetches, 61);
      keep.close();
      container.dispose();
    });
  });

  for (final cancellation in ['offline', 'logout', 'dispose']) {
    test('scheduled fast verdict poll is cancelled on $cancellation', () {
      fakeAsync((clock) {
        final repository = _Repository();
        final owner = StateProvider<String?>((_) => _owner);
        final online = StateProvider<bool>((_) => true);
        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => ref.watch(owner)),
            workoutRepositoryProvider.overrideWithValue(repository),
            appConnectionProvider.overrideWith(
              (ref) => Stream.value(ref.watch(online)),
            ),
          ],
        );
        final keep = container.listen(workoutListProvider, (_, _) {});
        clock.flushMicrotasks();
        expect(repository.fetches, 1);
        clock.elapse(const Duration(seconds: 1));
        switch (cancellation) {
          case 'offline':
            container.read(online.notifier).state = false;
          case 'logout':
            container.read(owner.notifier).state = null;
          case 'dispose':
            keep.close();
            container.dispose();
        }
        clock.flushMicrotasks();
        clock.elapse(const Duration(seconds: 10));
        expect(repository.fetches, 1);
        if (cancellation != 'dispose') {
          keep.close();
          container.dispose();
        }
      });
    });
  }

  for (final status in ['valid', 'unverified', 'invalid']) {
    testWidgets('open Summary converges to $status without navigation', (
      tester,
    ) async {
      final container = await _openSummary(
        tester,
        sessions: [_session('pending')],
      );
      final screen = tester.state(find.byType(WorkoutSummaryScreen));
      expect(find.text('Verifying'), findsOneWidget);
      container.read(_sessions.notifier).state = [_session(status)];
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(WorkoutSummaryScreen)), same(screen));
      expect(find.text('Verifying'), findsNothing);
      expect(
        find.byKey(ValueKey('workout-eligibility-banner-$status')),
        findsOneWidget,
      );
      final body = tester.widget<WorkoutSummaryBody>(
        find.byType(WorkoutSummaryBody),
      );
      expect(body.routeMatchMetricsJson, _metadata(status));
      expect(body.isSynced, isTrue);
      expect(body.distanceKm, 1);
      expect(body.steps, 1000);
    });
  }

  testWidgets(
    'missing session retains constructor until matching row arrives',
    (tester) async {
      final container = await _openSummary(
        tester,
        sessions: [_session('invalid', id: 'another-workout')],
      );
      expect(find.text('Verifying'), findsOneWidget);
      expect(
        tester
            .widget<WorkoutSummaryBody>(find.byType(WorkoutSummaryBody))
            .isSynced,
        isFalse,
      );
      container.read(_sessions.notifier).state = [_session('unverified')];
      await tester.pumpAndSettle();
      expect(find.text('Not verified'), findsOneWidget);
    },
  );

  testWidgets('opening pending Summary requests one foreground refresh', (
    tester,
  ) async {
    final container = await _openSummary(
      tester,
      sessions: [_session('pending')],
    );
    expect(
      (container.read(workoutListProvider.notifier) as _LiveList).refreshes,
      1,
    );
    await tester.pumpAndSettle();
    expect(
      (container.read(workoutListProvider.notifier) as _LiveList).refreshes,
      1,
    );
  });

  testWidgets('Summary observes detail lookup when list has no matching row', (
    tester,
  ) async {
    await _openSummary(tester, detail: _session('unverified'));
    expect(find.text('Not verified'), findsOneWidget);
    expect(
      tester
          .widget<WorkoutSummaryBody>(find.byType(WorkoutSummaryBody))
          .isSynced,
      isTrue,
    );
  });

  for (final (status, online) in [('pending', false), ('invalid', true)]) {
    testWidgets('opening $status Summary online=$online does not refresh', (
      tester,
    ) async {
      final container = await _openSummary(
        tester,
        sessions: [_session(status)],
        status: status,
        online: online,
      );
      expect(
        (container.read(workoutListProvider.notifier) as _LiveList).refreshes,
        0,
      );
    });
  }
}
