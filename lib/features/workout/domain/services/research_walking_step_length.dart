/// Walking step-length estimate in metres per individual step.
///
/// Uses Pratama et al. (2012), §II.D Eq. (3), DOI: 10.1109/ICSEngT.2012.6339316
/// (`0.415 * H` male, `0.413 * H` female). Unsourced Aetron OLS fits were
/// removed from canonical runtime under D2 (WP-11).
class ResearchWalkingStepLength {
  const ResearchWalkingStepLength._();

  /// Pratama et al. (2012), §II.D Eq. (3), DOI: 10.1109/ICSEngT.2012.6339316.
  /// Static Walking step-length estimate in metres per step.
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
}
