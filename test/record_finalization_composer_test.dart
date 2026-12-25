import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_session_finalization_composer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final pointA = LatLng(10, 106);
  final pointB = LatLng(10.001, 106);

  WorkoutSessionState state({
    required List<List<LatLng>> route,
    required List<List<LatLng>> smoothed,
  }) => WorkoutSessionState(
    status: RecordingState.active,
    activityType: 'Running',
    trackingMode: 'outdoor',
    routeSegments: route,
    smoothedRouteSegments: smoothed,
  );

  test(
    'checkpoint and finalization share immutable nonempty route segments',
    () {
      final raw = <List<LatLng>>[
        [],
        [pointA],
        [pointB],
      ];
      final snapshot = RecordSessionFinalizationComposer.immutableRouteSegments(
        state(route: raw, smoothed: const []),
      );
      expect(snapshot, [
        [pointA],
        [pointB],
      ]);
      raw[1].add(pointB);
      expect(snapshot[0], [pointA]);
      expect(() => snapshot.add([pointA]), throwsUnsupportedError);
      expect(() => snapshot.first.add(pointB), throwsUnsupportedError);
    },
  );

  test('smoothed route takes precedence without mixing raw geometry', () {
    final snapshot = RecordSessionFinalizationComposer.immutableRouteSegments(
      state(
        route: [
          [pointA, pointB],
        ],
        smoothed: [
          [],
          [pointA],
        ],
      ),
    );
    expect(snapshot, [
      [pointA],
    ]);
  });
}
