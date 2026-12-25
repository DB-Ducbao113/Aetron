import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_header.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'dart:async';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/app_refresh_providers.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _owner = StateProvider<String?>((ref) => null);

class _LateRoute implements WorkoutRoutePresentation {
  int reads = 0;
  @override
  dynamic noSuchMethod(Invocation invocation) {
    reads++;
    throw StateError('stale route read');
  }
}

class _LateWorkout implements WorkoutSession {
  int reads = 0;
  @override
  dynamic noSuchMethod(Invocation invocation) {
    reads++;
    throw StateError('stale workout read');
  }
}

class _Session implements Session {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sampler implements DataViewSampler {
  final view = DataView('owner-a', _Session(), 1, 1);
  bool valid = true;
  @override
  DataView? sample(String featureOwner) =>
      valid && featureOwner == view.ownerId ? view : null;
  @override
  bool accepts(DataView captured, String featureOwner, {String? entityOwner}) =>
      valid && identical(captured, view) && featureOwner == view.ownerId;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Lane implements OwnerDomainLane {
  int generation = 0;
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #mutationGeneration) return generation;
    return super.noSuchMethod(invocation);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://127.0.0.1:9',
      publishableKey: 'test',
    );
  });
  testWidgets('late workout and route are ignored after owner changes', (
    tester,
  ) async {
    final route = Completer<WorkoutRoutePresentation>();
    final workout = Completer<WorkoutSession?>();
    final sampler = _Sampler();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
        refreshDataViewSamplerProvider.overrideWithValue(sampler),
        refreshOwnerDomainLaneProvider.overrideWithValue(_Lane()),
        workoutProvider('one').overrideWith((ref) => workout.future),
        workoutRoutePresentationProvider(
          'one',
        ).overrideWith((ref) => route.future),
      ],
    );
    addTearDown(container.dispose);
    container.read(_owner.notifier).state = 'owner-a';
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: WorkoutDetailsScreen(workoutId: 'one', showMapTiles: false),
        ),
      ),
    );
    await tester.pump();
    sampler.valid = false;
    container.read(_owner.notifier).state = 'owner-b';
    await tester.pump();
    final lateRoute = _LateRoute();
    final lateWorkout = _LateWorkout();
    route.complete(lateRoute);
    workout.complete(lateWorkout);
    await tester.pump();
    expect(find.text('Workout unavailable'), findsOneWidget);
    expect(lateRoute.reads, 0);
    expect(lateWorkout.reads, 0);
  });

  testWidgets('details never reappear after A to B to A switch', (
    tester,
  ) async {
    final route = Completer<WorkoutRoutePresentation>();
    final sampler = _Sampler();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
        refreshDataViewSamplerProvider.overrideWithValue(sampler),
        refreshOwnerDomainLaneProvider.overrideWithValue(_Lane()),
        workoutProvider('one').overrideWith((ref) async => null),
        workoutRoutePresentationProvider(
          'one',
        ).overrideWith((ref) => route.future),
      ],
    );
    addTearDown(container.dispose);
    container.read(_owner.notifier).state = 'owner-a';
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: WorkoutDetailsScreen(workoutId: 'one', showMapTiles: false),
        ),
      ),
    );
    await tester.pump();
    sampler.valid = false;
    container.read(_owner.notifier).state = 'owner-b';
    await tester.pump();
    expect(find.text('Workout unavailable'), findsOneWidget);
    container.read(_owner.notifier).state = 'owner-a';
    await tester.pump();
    expect(find.text('Workout unavailable'), findsOneWidget);
  });
  testWidgets('details opened without an owner is hidden after sign in', (
    tester,
  ) async {
    final route = Completer<WorkoutRoutePresentation>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
        workoutProvider('one').overrideWith((ref) async => null),
        workoutRoutePresentationProvider(
          'one',
        ).overrideWith((ref) => route.future),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: WorkoutDetailsScreen(workoutId: 'one', showMapTiles: false),
        ),
      ),
    );
    await tester.pump();
    container.read(_owner.notifier).state = 'new-owner';
    await tester.pump();
    expect(find.text('Workout unavailable'), findsOneWidget);
  });
  testWidgets('opening rejected view must remain unavailable after sign out', (
    tester,
  ) async {
    final sampler = _Sampler()..valid = false;
    final workout = WorkoutSession(
      id: 'one',
      userId: 'owner-a',
      activityType: 'running',
      startedAt: DateTime.utc(2026, 10, 7, 10),
      endedAt: DateTime.utc(2026, 10, 7, 10, 30),
      durationSec: 1800,
      movingTimeSec: 1800,
      distanceKm: 5.2,
      steps: 4500,
      avgSpeedKmh: 10.4,
      caloriesKcal: 350,
      mode: 'outdoor',
      createdAt: DateTime.utc(2026, 10, 7, 10, 30),
    );
    final route = Completer<WorkoutRoutePresentation>();
    final container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => ref.watch(_owner)),
        refreshDataViewSamplerProvider.overrideWithValue(sampler),
        refreshOwnerDomainLaneProvider.overrideWithValue(_Lane()),
        workoutProvider('one').overrideWith((ref) async => null),
        workoutRoutePresentationProvider(
          'one',
        ).overrideWith((ref) => route.future),
      ],
    );
    addTearDown(container.dispose);
    container.read(_owner.notifier).state = 'owner-a';
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: WorkoutDetailsScreen(
            workoutId: 'one',
            initialWorkout: workout,
            showMapTiles: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Workout unavailable'), findsOneWidget);
    container.read(_owner.notifier).state = null;
    await tester.pump();
    expect(find.byType(KineticDetailsHeader), findsNothing);
    expect(
      find.text('Workout unavailable'),
      findsOneWidget,
      reason:
          'Rejected opening custody cannot become valid just because the user signed out',
    );
  });
}
