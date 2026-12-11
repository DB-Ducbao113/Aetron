import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_athlete_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('profile custody distinguishes default and user-observed weight', () {
    final profile = RecordAthleteProfile();
    expect(profile.weightKg, kMeasurementDefaultFallbackWeightKg);
    expect(profile.weightProvenance, WeightProvenance.defaultFallback60kg);
    profile.update(weightKg: -1, heightCm: 0, gender: 'other');
    expect(profile.weightProvenance, WeightProvenance.defaultFallback60kg);
    expect(profile.heightCm, isNull);
    expect(profile.gender, isNull);
    profile.update(weightKg: 72, heightCm: 178, gender: ' FEMALE ');
    expect(profile.weightKg, 72);
    expect(profile.weightProvenance, WeightProvenance.userProfile);
    expect(profile.heightCm, 178);
    expect(profile.gender, 'female');
    profile.update(weightKg: double.nan);
    expect(profile.weightKg, 72);
  });

  test(
    'walking uses height-based estimate; running can use personal calibration',
    () {
      final profile = RecordAthleteProfile();
      expect(
        profile.pedestrianStepMetres(activityType: 'Walking', cadenceSpm: 90),
        isNull,
      );
      profile.update(heightCm: 175, gender: 'male');
      final walking = profile.pedestrianStepMetres(
        activityType: 'Walking',
        cadenceSpm: 90,
      );
      expect(walking, greaterThan(0));
      expect(
        profile.pedestrianStepMetres(
          activityType: 'Running',
          cadenceSpm: 155,
          calibratedRunningMetres: 1.15,
        ),
        1.15,
      );
      expect(
        profile.pedestrianStepMetres(activityType: 'Cycling', cadenceSpm: 90),
        isNull,
      );
      expect(
        RecordAthleteProfile.startupStrideLength(
          activityType: 'Running',
          heightCm: 175,
        ),
        0,
      );
    },
  );

  test('calorie profile follows the same fallback and height clamp', () {
    final profile = RecordAthleteProfile();
    expect(profile.calorieProfile('user-1').weightKg, 60);
    expect(profile.calorieProfile('user-1').heightCm, 170);
    profile.update(weightKg: 75, heightCm: 270, gender: 'male');
    final snapshot = profile.calorieProfile('user-1');
    expect(snapshot.userId, 'user-1');
    expect(snapshot.weightKg, 75);
    expect(snapshot.heightCm, 250);
    expect(snapshot.gender, 'male');
  });
}
