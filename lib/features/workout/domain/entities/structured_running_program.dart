enum ProgramPhaseType { warmup, run, walk, tempo, sprint, cooldown }

class ProgramStep {
  final String id;
  final String titleEn;
  final String titleVi;
  final int durationSeconds;
  final ProgramPhaseType phaseType;
  final bool isWalking;
  final double? targetPaceMinSecKm; // e.g. 300.0 (5:00/km)
  final double? targetPaceMaxSecKm; // e.g. 360.0 (6:00/km)
  final String targetPaceDisplay;
  final String targetHrZone;
  final String targetCadence;
  final String tipEn;
  final String tipVi;

  const ProgramStep({
    required this.id,
    required this.titleEn,
    required this.titleVi,
    required this.durationSeconds,
    required this.phaseType,
    bool? isWalking,
    this.targetPaceMinSecKm,
    this.targetPaceMaxSecKm,
    required this.targetPaceDisplay,
    required this.targetHrZone,
    this.targetCadence = '165-175 spm',
    required this.tipEn,
    required this.tipVi,
  }) : isWalking = isWalking ?? phaseType == ProgramPhaseType.walk;
}

class StructuredRunningProgram {
  final String id;
  final String titleKey;
  final String badgeEn;
  final String badgeVi;
  final String targetDistance;
  final String targetPace;
  final String targetZone;
  final String cadence;
  final String descriptionEn;
  final String descriptionVi;
  final List<String> instructionsEn;
  final List<String> instructionsVi;
  final List<ProgramStep> steps;

  const StructuredRunningProgram({
    required this.id,
    required this.titleKey,
    required this.badgeEn,
    required this.badgeVi,
    required this.targetDistance,
    required this.targetPace,
    required this.targetZone,
    required this.cadence,
    required this.descriptionEn,
    required this.descriptionVi,
    required this.instructionsEn,
    required this.instructionsVi,
    required this.steps,
  });

  int get totalDurationSeconds =>
      steps.fold<int>(0, (sum, step) => sum + step.durationSeconds);
}
