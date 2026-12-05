/// Static walking-only personal-height model reported by Pratama, Widyawan,
/// and Hidayat (2012), *Smartphone-based Pedestrian Dead Reckoning as an
/// Indoor Positioning System*, Eq. (3), and subsequently described in
/// Sensors 2015, 15(12), 29827: step metres = k × person height metres,
/// with k=0.415 male and k=0.413 female.
///
/// This is an optional estimator, NOT an independent measurement of distance.
/// It does not infer profile sex/gender, presume a height, predict Running or
/// Cycling step length, or create a native Android sensor reading. The caller
/// still needs actual Android TYPE_STEP_COUNTER capture spans, unique interval
/// ownership and a versioned client/worker source contract before activation.
enum PratamaWalkingCoefficient { male, female }

class PratamaWalkingStepLength {
  static const double maleHeightRatio = 0.415;
  static const double femaleHeightRatio = 0.413;

  static double? metresPerStep({
    required double? heightCm,
    required PratamaWalkingCoefficient? coefficient,
  }) {
    if (heightCm == null ||
        !heightCm.isFinite ||
        heightCm <= 0 ||
        coefficient == null) {
      return null;
    }
    final heightMetres = heightCm / 100;
    final ratio = switch (coefficient) {
      PratamaWalkingCoefficient.male => maleHeightRatio,
      PratamaWalkingCoefficient.female => femaleHeightRatio,
    };
    final length = ratio * heightMetres;
    return length.isFinite && length > 0 ? length : null;
  }

  static double? intervalMetres({
    required int? nativeStepDelta,
    required double? heightCm,
    required PratamaWalkingCoefficient? coefficient,
    required bool isWalking,
  }) {
    if (!isWalking || nativeStepDelta == null || nativeStepDelta <= 0) {
      return null;
    }
    final length = metresPerStep(heightCm: heightCm, coefficient: coefficient);
    if (length == null) return null;
    final metres = nativeStepDelta * length;
    return metres.isFinite && metres > 0 ? metres : null;
  }
}
