import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:latlong2/latlong.dart';

class WorkoutSensorBootstrapper {
  const WorkoutSensorBootstrapper();

  WorkoutSessionState applyLastKnownPosition({
    required WorkoutSessionState current,
    required double latitude,
    required double longitude,
  }) {
    final latLng = LatLng(latitude, longitude);
    return current.copyWith(initialPosition: latLng, currentLatLng: latLng);
  }

  WorkoutSessionState applyGpsStartupFailure(
    WorkoutSessionState current,
    String errorMessage,
  ) {
    // Acquisition failure is neither environment evidence nor permission to
    // accumulate motion distance. Record's shared arbiter decides availability.
    return current.copyWith(errorMessage: errorMessage, isGpsSignalWeak: true);
  }

  WorkoutSessionState applyStepStartupFailure(
    WorkoutSessionState current,
    String errorMessage,
  ) {
    return current.copyWith(errorMessage: errorMessage);
  }
}
