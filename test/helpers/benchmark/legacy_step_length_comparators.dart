/// Historical Aetron step-length OLS fits and cohort-mean fallbacks.
/// Removed from canonical runtime (`lib/`) under D2 (WP-11) because their
/// coefficients were fitted by Aetron on SLEDataset2 / RBDS rather than sourced
/// from Renaudin et al. (2012). Retained solely as benchmark comparators.
class LegacyResearchWalkingStepLength {
  const LegacyResearchWalkingStepLength._();

  static const double a = 0.13276343484996747;
  static const double b = 0.02165970371270505;
  static const double c = 0.27545807799439775;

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

class LegacyResearchRunningStepLength {
  const LegacyResearchRunningStepLength._();

  static const double a = 0.3210564550962659;
  static const double b = 0.7252540911327735;
  static const double c = -1.680950042382748;

  static double? estimateMeters({
    required String activityType,
    required double? heightCm,
    required int? cadenceSpm,
  }) {
    if (activityType.toLowerCase() != 'running' ||
        heightCm == null ||
        !heightCm.isFinite ||
        heightCm < 162.7 ||
        heightCm > 187.2 ||
        cadenceSpm == null ||
        cadenceSpm < 143 ||
        cadenceSpm > 223) {
      return null;
    }
    final length = heightCm / 100 * (a * cadenceSpm / 60 + b) + c;
    return length.isFinite && length > 0 ? length : null;
  }
}

class LegacyResearchStepLengthFallback {
  const LegacyResearchStepLengthFallback._();

  static const walkingMeanFrequencyHz = 1.8835808833567846;
  static const walkingMeanStepMeters = 0.754066389702336;
  static const runningMeanFrequencyHz = 2.868713395240551;
  static const runningMeanStepMeters = 1.213448418900747;

  static double? estimateMeters({
    required String activityType,
    required double? heightCm,
  }) {
    final height = heightCm;
    final validHeight = height != null && height.isFinite;
    switch (activityType.toLowerCase()) {
      case 'walking':
        if (validHeight && height >= 160 && height <= 188) {
          return height /
                  100 *
                  (LegacyResearchWalkingStepLength.a *
                          walkingMeanFrequencyHz +
                      LegacyResearchWalkingStepLength.b) +
              LegacyResearchWalkingStepLength.c;
        }
        return walkingMeanStepMeters;
      case 'running':
        if (validHeight && height >= 162.7 && height <= 187.2) {
          final length =
              height /
                  100 *
                  (LegacyResearchRunningStepLength.a *
                          runningMeanFrequencyHz +
                      LegacyResearchRunningStepLength.b) +
              LegacyResearchRunningStepLength.c;
          if (length.isFinite && length > 0) return length;
        }
        return runningMeanStepMeters;
      case 'cycling':
        return 0;
      default:
        return null;
    }
  }
}

double legacyComputeStrideLength({
  required String activityType,
  double? heightCm,
  String? gender,
}) {
  final research = LegacyResearchStepLengthFallback.estimateMeters(
    activityType: activityType,
    heightCm: heightCm,
  );
  if (research != null) return research;
  final normalized = gender?.trim().toLowerCase();
  final normGender = (normalized == 'female' || normalized == 'male')
      ? normalized
      : null;
  final isRunning = activityType.toLowerCase().contains('run');
  if (heightCm == null || !heightCm.isFinite || heightCm <= 0) {
    if (isRunning) return normGender == 'female' ? 0.85 : 0.93;
    return normGender == 'female' ? 0.68 : 0.73;
  }
  final factor = isRunning
      ? (normGender == 'female' ? 0.62 : 0.67)
      : (normGender == 'female' ? 0.40 : 0.43);
  return (heightCm * factor / 100).clamp(0.50, 1.50);
}
