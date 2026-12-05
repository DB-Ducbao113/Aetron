import 'dart:async';

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_sensor_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _SelectionProbe implements StepTrackingService {
  final events = StreamController<WorkoutStepUpdate>.broadcast();
  bool? researchRequested;
  String? requestedActivity;

  @override
  Stream<WorkoutStepUpdate> get updateStream => events.stream;

  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {
    requestedActivity = activityType;
    researchRequested = useResearchImu;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final activity in ['Walking', 'Running']) {
    test('Record selects native pedometer for $activity', () async {
      final service = _SelectionProbe();
      final subscription = await const WorkoutSensorController()
          .startWorkoutStepTracking(
            stepService: service,
            onStepUpdate: (_) {},
            activityType: activity,
          );
      try {
        expect(service.requestedActivity, activity.toLowerCase());
        expect(service.researchRequested, isFalse);
      } finally {
        await subscription.cancel();
        await service.events.close();
      }
    });
  }
}
