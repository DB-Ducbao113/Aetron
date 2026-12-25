import 'package:fitness_exercise_application/features/analytics/presentation/widgets/kinetic_analytics_header.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_top_bar.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:fitness_exercise_application/core/providers/connectivity_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/features/home/presentation/screens/home_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/screens/calendar_screen.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_screen.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:async';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pull_to_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _testRefreshStateProvider = StateProvider<RefreshResult?>((ref) => null);

class _Workouts extends WorkoutList {
  void fail() {
    state = AsyncValue<List<WorkoutSession>>.error(
      StateError('offline'),
      StackTrace.current,
    ).copyWithPrevious(state);
  }

  static int refreshCalls = 0;
  @override
  Future<void> refresh() async {
    refreshCalls++;
  }

  @override
  Future<List<WorkoutSession>> build() async => [];
}

class _Coordinator implements AppRefreshCoordinator {
  final pending = Completer<RefreshResult>();
  var calls = 0;
  String? lastOwner;

  @override
  Future<RefreshResult> refresh(String featureOwner) {
    lastOwner = featureOwner;
    calls++;
    return pending.future;
  }

  @override
  RefreshResult get state =>
      const RefreshResult(null, null, CycleOutcome.pending, {});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session implements Session {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sampler implements DataViewSampler {
  final view = DataView('owner', _Session(), 1, 1);
  bool valid = true;
  @override
  DataView? sample(String featureOwner) =>
      valid && featureOwner == view.ownerId ? view : null;
  @override
  bool accepts(DataView view, String featureOwner, {String? entityOwner}) =>
      valid && view.ownerId == featureOwner;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('history filter survives a coordinated refresh', (tester) async {
    final coordinator = _Coordinator();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => 'owner'),
        workoutListProvider.overrideWith(() => _Workouts()),
        appConnectionProvider.overrideWith((ref) => Stream.value(true)),
        appRefreshCoordinatorProvider.overrideWithValue(coordinator),
      ],
    );
    addTearDown(container.dispose);
    container.read(historyActivityFilterProvider.notifier).state = 'running';
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CalendarScreen()),
      ),
    );
    await tester.pump();
    tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(coordinator.calls, 1);
    expect(container.read(historyActivityFilterProvider), 'running');
    coordinator.pending.complete(
      const RefreshResult(null, null, CycleOutcome.complete, {}),
    );
    await tester.pump();
  });

  testWidgets('tab switches do not start duplicate work during a cycle', (
    tester,
  ) async {
    final sampler = _Sampler();
    final pending = Completer<DomainResult>();
    var launches = 0;
    late final ProviderContainer container;
    final coordinator = CoordinatedAppRefresh(
      sampler,
      SharedOwnerDomainLane(sampler),
      {
        RefreshDomain.workouts: (stamp) {
          launches++;
          return pending.future;
        },
      },
      onState: (state) =>
          container.read(_testRefreshStateProvider.notifier).state = state,
    );
    _Workouts.refreshCalls = 0;
    container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => 'owner'),
        workoutListProvider.overrideWith(() => _Workouts()),
        appConnectionProvider.overrideWith((ref) => Stream.value(true)),
        currentUserProfileProvider.overrideWith(
          (ref) => const AsyncValue.data(null),
        ),
        appRefreshCoordinatorProvider.overrideWithValue(coordinator),
        refreshDataViewSamplerProvider.overrideWithValue(sampler),
        appRefreshStateProvider.overrideWith(
          (ref) => ref.watch(_testRefreshStateProvider),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pump();
    final refresh = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byType(RefreshIndicator),
    );
    tester.state<RefreshIndicatorState>(refresh).show();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(launches, 1);
    for (final tab in [2, 3, 4, 0]) {
      container.read(mainTabControllerProvider.notifier).state = tab;
      await tester.pump();
    }
    expect(launches, 1);
    expect(_Workouts.refreshCalls, 0);
    pending.complete(
      const DomainResult(
        fetch: FetchOutcome.success,
        publication: PublishOutcome.remote,
        persistence: PersistOutcome.notApplicable,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('overlapping screen refreshes share one real cycle', (
    tester,
  ) async {
    final sampler = _Sampler();
    final lane = SharedOwnerDomainLane(sampler);
    final pending = Completer<DomainResult>();
    var launches = 0;
    final coordinator = CoordinatedAppRefresh(sampler, lane, {
      RefreshDomain.workouts: (stamp) {
        launches++;
        return pending.future;
      },
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'owner'),
          appRefreshCoordinatorProvider.overrideWithValue(coordinator),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                for (var i = 0; i < 2; i++)
                  Expanded(
                    child: KineticPullToRefresh(
                      hasData: true,
                      hasError: false,
                      isSkeleton: false,
                      child: ListView(children: [Text('page $i')]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final indicators = find.byType(RefreshIndicator);
    expect(indicators, findsNWidgets(2));
    tester.state<RefreshIndicatorState>(indicators.at(0)).show();
    tester.state<RefreshIndicatorState>(indicators.at(1)).show();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(launches, 1);
    pending.complete(
      const DomainResult(
        fetch: FetchOutcome.success,
        publication: PublishOutcome.remote,
        persistence: PersistOutcome.notApplicable,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'test',
    );
  });
  for (final entry in <String, Widget>{
    'Home': const HomeScreen(showMapTiles: false),
    'History': const CalendarScreen(),
    'Analytics': const StatsScreen(),
    'Profile': const ProfileScreen(),
  }.entries) {
    testWidgets('${entry.key} pull reaches the shared coordinator', (
      tester,
    ) async {
      final coordinator = _Coordinator();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => 'owner'),
            appConnectionProvider.overrideWith((ref) => Stream.value(true)),
            currentUserProfileProvider.overrideWith(
              (ref) => const AsyncValue.data(null),
            ),
            workoutListProvider.overrideWith(() => _Workouts()),
            appRefreshCoordinatorProvider.overrideWithValue(coordinator),
          ],
          child: MaterialApp(home: entry.value),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final pull = find.byType(KineticPullToRefresh);
      expect(pull, findsOneWidget);
      final refresh = find.descendant(
        of: pull,
        matching: find.byType(RefreshIndicator),
      );
      expect(refresh, findsOneWidget);
      tester.state<RefreshIndicatorState>(refresh).show();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(coordinator.calls, 1);
      expect(coordinator.lastOwner, 'owner');
      coordinator.pending.complete(
        const RefreshResult(null, null, CycleOutcome.complete, {}),
      );
      await tester.pump();
    });
  }

  testWidgets('partial refresh retains data and offers retry', (tester) async {
    final coordinator = _Coordinator();
    final view = DataView('owner', _Session(), 1, 1);
    final sampler = _Sampler();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => 'owner'),
        workoutListProvider.overrideWith(() => _Workouts()),
        appRefreshCoordinatorProvider.overrideWithValue(coordinator),
        refreshDataViewSamplerProvider.overrideWithValue(sampler),
        appRefreshStateProvider.overrideWith(
          (ref) => ref.watch(_testRefreshStateProvider),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(_testRefreshStateProvider.notifier).state = RefreshResult(
      CycleKey('owner', 1, 1),
      view,
      CycleOutcome.partial,
      const {},
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: KineticPullToRefresh(
              hasData: true,
              hasError: false,
              isSkeleton: false,
              child: ListView(children: const [Text('saved data')]),
            ),
          ),
        ),
      ),
    );
    expect(find.text('saved data'), findsOneWidget);
    expect(find.byType(TextButton), findsOneWidget);
    sampler.valid = false;
    container.read(_testRefreshStateProvider.notifier).state = RefreshResult(
      CycleKey('owner', 1, 2),
      view,
      CycleOutcome.partial,
      const {},
    );
    await tester.pump();
    expect(find.byType(TextButton), findsNothing);
  });

  testWidgets('pull joins the app coordinator without a circular indicator', (
    tester,
  ) async {
    final coordinator = _Coordinator();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'owner'),
          appRefreshCoordinatorProvider.overrideWithValue(coordinator),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: KineticPullToRefresh(
              hasData: true,
              hasError: false,
              isSkeleton: false,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [Text('saved')],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(coordinator.calls, 1);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('saved'), findsOneWidget);
    coordinator.pending.complete(
      const RefreshResult(null, null, CycleOutcome.complete, {}),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('cold error offers an accessible retry instead of page data', (
    tester,
  ) async {
    final coordinator = _Coordinator();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'owner'),
          appRefreshCoordinatorProvider.overrideWithValue(coordinator),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: KineticPullToRefresh(
              hasData: false,
              hasError: true,
              isSkeleton: false,
              child: Text('0 km'),
            ),
          ),
        ),
      ),
    );
    expect(find.text('0 km'), findsNothing);
    final retry = find.byType(TextButton);
    expect(retry, findsOneWidget);
    expect(tester.getSize(retry).height, greaterThanOrEqualTo(44));
    await tester.tap(retry);
    await tester.pump();
    expect(coordinator.calls, 1);
    coordinator.pending.complete(
      const RefreshResult(null, null, CycleOutcome.complete, {}),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion masks the skeleton from semantics and input', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [currentUserIdProvider.overrideWith((ref) => null)],
        child: MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: KineticPullToRefresh(
                hasData: false,
                hasError: false,
                isSkeleton: true,
                child: ListView(children: [Text('placeholder')]),
              ),
            ),
          ),
        ),
      ),
    );
    final target = find.text('placeholder');
    expect(
      find.ancestor(of: target, matching: find.byType(IgnorePointer)),
      findsWidgets,
    );
    expect(
      find.ancestor(of: target, matching: find.byType(ExcludeSemantics)),
      findsWidgets,
    );
    expect(TickerMode.valuesOf(tester.element(target)).enabled, isFalse);
  });
  for (final entry in <String, Widget>{
    'Analytics': const StatsScreen(),
    'History': const CalendarScreen(),
  }.entries) {
    testWidgets('${entry.key} retains cached data on partial error', (
      tester,
    ) async {
      final sampler = _Sampler();
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'owner'),
          workoutListProvider.overrideWith(() => _Workouts()),
          appConnectionProvider.overrideWith((ref) => Stream.value(true)),
          refreshDataViewSamplerProvider.overrideWithValue(sampler),
          appRefreshStateProvider.overrideWith(
            (ref) => ref.watch(_testRefreshStateProvider),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: entry.value),
        ),
      );
      await tester.pump();
      final header = entry.key == 'Analytics'
          ? find.byType(KineticAnalyticsHeader)
          : find.byType(KineticHistoryTopBar);
      expect(header, findsOneWidget);
      container.read(_testRefreshStateProvider.notifier).state = RefreshResult(
        CycleKey('owner', 1, 1),
        sampler.view,
        CycleOutcome.partial,
        const {},
      );
      (container.read(workoutListProvider.notifier) as _Workouts).fail();
      await tester.pump();
      expect(header, findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  }

  testWidgets(
    'old owner pending cannot suppress first or retained tab refresh',
    (tester) async {
      _Workouts.refreshCalls = 0;
      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => 'new-owner'),
          workoutListProvider.overrideWith(() => _Workouts()),
          appConnectionProvider.overrideWith((ref) => Stream.value(true)),
          currentUserProfileProvider.overrideWith(
            (ref) => const AsyncValue.data(null),
          ),
          appRefreshStateProvider.overrideWith(
            (ref) => ref.watch(_testRefreshStateProvider),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(_testRefreshStateProvider.notifier).state = RefreshResult(
        CycleKey('old-owner', 1, 1),
        DataView('old-owner', _Session(), 1, 1),
        CycleOutcome.pending,
        const {},
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: MainShell()),
        ),
      );
      await tester.pump();
      for (final tab in [2, 3, 2, 3]) {
        container.read(mainTabControllerProvider.notifier).state = tab;
        await tester.pump();
      }
      expect(_Workouts.refreshCalls, 4);
    },
  );

  testWidgets(
    'Home pull reloads interrupted recovery once alongside one cycle',
    (tester) async {
      final coordinator = _Coordinator();
      var recoveryReads = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWith((ref) => 'owner'),
            workoutListProvider.overrideWith(() => _Workouts()),
            appConnectionProvider.overrideWith((ref) => Stream.value(true)),
            currentUserProfileProvider.overrideWith(
              (ref) => const AsyncValue.data(null),
            ),
            recoverableInterruptedSessionProvider.overrideWith((ref) async {
              recoveryReads++;
              return null;
            }),
            appRefreshCoordinatorProvider.overrideWithValue(coordinator),
          ],
          child: const MaterialApp(home: HomeScreen(showMapTiles: false)),
        ),
      );
      await tester.pump();
      final before = recoveryReads;
      expect(before, 1);
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(recoveryReads, before + 1);
      expect(coordinator.calls, 1);
      coordinator.pending.complete(
        const RefreshResult(null, null, CycleOutcome.complete, {}),
      );
      await tester.pump();
    },
  );
}
