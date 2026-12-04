/// Walking step-length estimates in metres per individual step.
class ResearchWalkingStepLength {
  const ResearchWalkingStepLength._();

  // The existing dynamic arm uses Renaudin Eq. (8) with Aetron's SLEDataset2
  // fit. See tooling/benchmark/renaudin_step_length_replay.py.
  static const double a = 0.13276343484996747;
  static const double b = 0.02165970371270505;
  static const double c = 0.27545807799439775;

  /// Pratama et al. (2012), §II.D Eq. (3), DOI: 10.1109/ICSEngT.2012.6339316.
  /// Static indoor Walking estimate in metres per step.
  static double? estimateHeightPriorMeters({
    required double heightMeters,
    required String profileGroup,
  }) {
    if (!heightMeters.isFinite || heightMeters <= 0) return null;
    return switch (profileGroup) {
      'male' => 0.415 * heightMeters,
      'female' => 0.413 * heightMeters,
      _ => null,
    };
  }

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
