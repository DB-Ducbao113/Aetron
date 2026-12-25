import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_running_step_length.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/research_walking_step_length.dart';

/// Owner of recording-specific anthropometric inputs. Scientific fallbacks
/// remain explicit and are never represented as measured personal calibration.
final class RecordAthleteProfile {
  double weightKg = kMeasurementDefaultFallbackWeightKg;
  WeightProvenance weightProvenance = WeightProvenance.defaultFallback60kg;
  double? heightCm;
  String? gender;

  void update({double? weightKg, double? heightCm, String? gender}) {
    if (weightKg != null &&
        weightKg.isFinite &&
        weightKg > 0 &&
        weightKg <= kMeasurementMaxWeightKg) {
      this.weightKg = weightKg;
      weightProvenance = WeightProvenance.userProfile;
    }
    if (heightCm != null && heightCm > 0) this.heightCm = heightCm;
    final normalized = switch (gender?.trim().toLowerCase()) {
      'male' => 'male',
      'female' => 'female',
      _ => null,
    };
    if (normalized != null) this.gender = normalized;
  }

  static double startupStrideLength({
    required String activityType,
    double? heightCm,
    String? gender,
  }) => activityType.toLowerCase() == 'walking' && heightCm != null
      ? ResearchWalkingStepLength.pratamaMeters(
              heightMeters: heightCm / 100,
              gender: gender,
            ) ??
            0
      : 0;

  double? pedestrianStepMetres({
    required String activityType,
    required int cadenceSpm,
    double? calibratedRunningMetres,
  }) {
    final activity = activityType.toLowerCase();
    if (activity == 'walking') {
      return heightCm == null
          ? null
          : ResearchWalkingStepLength.pratamaMeters(
              heightMeters: heightCm! / 100,
              gender: gender,
            );
    }
    if (activity != 'running') return null;
    return calibratedRunningMetres ??
        ResearchRunningStepLength.estimateMeters(
          activityType: activityType,
          heightCm: heightCm,
          cadenceSpm: cadenceSpm,
        );
  }

  UserProfile calorieProfile(String userId) => UserProfile(
    id: 'active-session',
    userId: userId,
    weightKg: weightKg,
    heightCm: (heightCm ?? 170).clamp(50.0, 250.0),
    legacyAge: 0,
    gender: gender ?? 'male',
    createdAt: DateTime.fromMillisecondsSinceEpoch(0),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
  );
}
