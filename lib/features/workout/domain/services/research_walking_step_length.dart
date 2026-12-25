/// Walking models return metres per individual step.
/// Record uses Pratama's height ratio. The Renaudin-form SLEDataset2 fit
/// remains available for research replays, not the active Record fallback.
class ResearchWalkingStepLength {
  const ResearchWalkingStepLength._();

  /// Pratama (2012) §II.D Eq.3; uncalibrated population estimate in metres.
  static double? pratamaMeters({required double heightMeters, String? gender}) {
    if (!heightMeters.isFinite || heightMeters <= 0) return null;
    return switch (gender?.trim().toLowerCase()) {
      'male' => 0.415 * heightMeters,
      'female' => 0.413 * heightMeters,
      _ => null,
    };
  }

  // Research-only SLEDataset2 fit of Renaudin (2012), Eq. 8.
  static const double a = 0.13276343484996747;
  static const double b = 0.02165970371270505;
  static const double c = 0.27545807799439775;

  /// Return null rather than extrapolate beyond observed session-level input
  /// ranges. OS cadence substitutes for the benchmark's spectral estimate.
  static double? estimateMeters({
    required String activityType,
    required double? heightCm,
    required int? cadenceSpm,
  }) {
    if (activityType.toLowerCase() != 'walking' ||
        heightCm == null ||
        !heightCm.isFinite ||
        heightCm < 160 ||
        heightCm > 188 ||
        cadenceSpm == null ||
        cadenceSpm < 94 ||
        cadenceSpm > 144) {
      return null;
    }
    final heightMeters = heightCm / 100;
    final frequencyHz = cadenceSpm / 60;
    return heightMeters * (a * frequencyHz + b) + c;
  }
}
