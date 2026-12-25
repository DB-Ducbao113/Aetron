import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/pratama_walking_step_length.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Pratama static walking ratio is height in metres, not centimetres', () {
    expect(
      PratamaWalkingStepLength.metresPerStep(
        heightCm: 170,
        coefficient: PratamaWalkingCoefficient.male,
      ),
      closeTo(0.7055, 1e-12),
    );
    expect(
      PratamaWalkingStepLength.metresPerStep(
        heightCm: 160,
        coefficient: PratamaWalkingCoefficient.female,
      ),
      closeTo(0.6608, 1e-12),
    );
  });

  test(
    'native positive walking count multiplies only individually chosen ratio',
    () {
      expect(
        PratamaWalkingStepLength.intervalMetres(
          nativeStepDelta: 20,
          heightCm: 170,
          coefficient: PratamaWalkingCoefficient.male,
          isWalking: true,
        ),
        closeTo(14.11, 1e-12),
      );
    },
  );

  test(
    'unknown profile and missing native evidence never become default metres',
    () {
      for (final invalid in <double?>[
        null,
        double.nan,
        double.infinity,
        double.negativeInfinity,
        -1,
        0,
      ]) {
        expect(
          PratamaWalkingStepLength.metresPerStep(
            heightCm: invalid,
            coefficient: PratamaWalkingCoefficient.male,
          ),
          isNull,
        );
      }
      expect(
        PratamaWalkingStepLength.metresPerStep(
          heightCm: 170,
          coefficient: null,
        ),
        isNull,
      );
      for (final stepDelta in <int?>[null, -1, 0]) {
        expect(
          PratamaWalkingStepLength.intervalMetres(
            nativeStepDelta: stepDelta,
            heightCm: 170,
            coefficient: PratamaWalkingCoefficient.male,
            isWalking: true,
          ),
          isNull,
        );
      }
    },
  );

  test('running and cycling never use the static Walking coefficient', () {
    expect(
      PratamaWalkingStepLength.intervalMetres(
        nativeStepDelta: 100,
        heightCm: 170,
        coefficient: PratamaWalkingCoefficient.male,
        isWalking: false,
      ),
      isNull,
    );
  });
}
