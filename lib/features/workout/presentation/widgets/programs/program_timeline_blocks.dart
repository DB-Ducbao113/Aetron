import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_metrics_formatter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_phase_palette.dart';
import 'package:flutter/foundation.dart';

@immutable
sealed class ProgramTimelineBlock {
  const ProgramTimelineBlock({
    required this.startIndex,
    required this.stepCount,
  });

  final int startIndex;
  final int stepCount;

  bool containsIndex(int? index) =>
      index != null && index >= startIndex && index < startIndex + stepCount;
}

final class SingleStepTimelineBlock extends ProgramTimelineBlock {
  const SingleStepTimelineBlock({required this.step, required super.startIndex})
    : super(stepCount: 1);

  final ProgramStep step;
}

final class RepeatGroupTimelineBlock extends ProgramTimelineBlock {
  const RepeatGroupTimelineBlock({
    required this.repeatCount,
    required this.cycleLength,
    required this.steps,
    required super.startIndex,
  }) : super(stepCount: steps.length);

  final int repeatCount;
  final int cycleLength;
  final List<ProgramStep> steps;

  List<ProgramStep> get patternSteps => steps.sublist(0, cycleLength);

  int get totalDurationSeconds =>
      steps.fold<int>(0, (sum, step) => sum + step.durationSeconds);

  String summaryLabel({required bool isVi}) {
    final parts = patternSteps
        .map((step) {
          final style = ProgramPhasePalette.of(step.phaseType, isDark: false);
          final clock = formatCompactStepClock(step.durationSeconds);
          return '${style.label(isVi: isVi)} $clock';
        })
        .join(' + ');
    return '$repeatCount× · $parts';
  }
}

bool _sameShape(ProgramStep a, ProgramStep b) =>
    a.phaseType == b.phaseType && a.durationSeconds == b.durationSeconds;

int _countRepeatingCycles(List<ProgramStep> steps, int start, int cycleLength) {
  if (start + cycleLength * 2 > steps.length) {
    return 1;
  }
  var count = 1;
  while (start + (count + 1) * cycleLength <= steps.length) {
    var matched = true;
    for (var offset = 0; offset < cycleLength; offset++) {
      if (!_sameShape(
        steps[start + offset],
        steps[start + count * cycleLength + offset],
      )) {
        matched = false;
        break;
      }
    }
    if (!matched) {
      break;
    }
    count++;
  }
  return count;
}

List<ProgramTimelineBlock> groupProgramTimelineBlocks(List<ProgramStep> steps) {
  final blocks = <ProgramTimelineBlock>[];
  var index = 0;
  while (index < steps.length) {
    final pairRepeats = _countRepeatingCycles(steps, index, 2);
    if (pairRepeats >= 2) {
      final length = pairRepeats * 2;
      blocks.add(
        RepeatGroupTimelineBlock(
          repeatCount: pairRepeats,
          cycleLength: 2,
          steps: steps.sublist(index, index + length),
          startIndex: index,
        ),
      );
      index += length;
      continue;
    }
    final singleRepeats = _countRepeatingCycles(steps, index, 1);
    if (singleRepeats >= 2) {
      blocks.add(
        RepeatGroupTimelineBlock(
          repeatCount: singleRepeats,
          cycleLength: 1,
          steps: steps.sublist(index, index + singleRepeats),
          startIndex: index,
        ),
      );
      index += singleRepeats;
      continue;
    }
    blocks.add(SingleStepTimelineBlock(step: steps[index], startIndex: index));
    index++;
  }
  return blocks;
}

String buildProgramSummarySemantics(
  StructuredRunningProgram program, {
  required bool isVi,
}) {
  final blocks = groupProgramTimelineBlocks(program.steps);
  final segments = blocks
      .map((block) {
        if (block is RepeatGroupTimelineBlock) {
          final prefix = isVi
              ? 'lặp ${block.repeatCount} lần'
              : 'repeat ${block.repeatCount} times';
          final cycle = block.patternSteps
              .map((step) {
                final style = ProgramPhasePalette.of(
                  step.phaseType,
                  isDark: false,
                );
                return '${style.label(isVi: isVi)} ${formatCompactStepClock(step.durationSeconds)}';
              })
              .join(' ');
          return '$prefix $cycle';
        }
        final single = (block as SingleStepTimelineBlock).step;
        final style = ProgramPhasePalette.of(single.phaseType, isDark: false);
        return '${style.label(isVi: isVi)} ${formatProgramMinutes(single.durationSeconds, isVi: isVi)}';
      })
      .join(', ');
  final total = formatProgramMinutes(program.totalDurationSeconds, isVi: isVi);
  if (isVi) {
    return 'Cấu trúc buổi tập: $segments. Tổng $total.';
  }
  return 'Workout structure: $segments. Total $total.';
}

List<ProgramPhaseType> uniqueProgramPhaseTypes(List<ProgramStep> steps) {
  final seen = <ProgramPhaseType>{};
  final ordered = <ProgramPhaseType>[];
  for (final step in steps) {
    if (seen.add(step.phaseType)) {
      ordered.add(step.phaseType);
    }
  }
  return ordered;
}
