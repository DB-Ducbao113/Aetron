import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_timeline_blocks.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_timeline_repeat_node.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_timeline_step_node.dart';
import 'package:flutter/material.dart';

class ProgramInteractiveTimeline extends StatefulWidget {
  const ProgramInteractiveTimeline({
    super.key,
    required this.program,
    required this.currentLang,
    this.useMetric = true,
    this.highlightedStepIndex,
    this.onStepFocused,
  });

  final StructuredRunningProgram program;
  final AppLanguage currentLang;
  final bool useMetric;
  final int? highlightedStepIndex;
  final ValueChanged<int>? onStepFocused;

  @override
  State<ProgramInteractiveTimeline> createState() =>
      _ProgramInteractiveTimelineState();
}

class _ProgramInteractiveTimelineState
    extends State<ProgramInteractiveTimeline> {
  final Set<int> _expandedStarts = <int>{};
  late List<ProgramTimelineBlock> _blocks;

  @override
  void initState() {
    super.initState();
    _blocks = groupProgramTimelineBlocks(widget.program.steps);
    _expandBlockContaining(widget.highlightedStepIndex);
  }

  @override
  void didUpdateWidget(covariant ProgramInteractiveTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    final programChanged =
        oldWidget.program.id != widget.program.id ||
        oldWidget.program.steps.length != widget.program.steps.length;
    if (programChanged) {
      _blocks = groupProgramTimelineBlocks(widget.program.steps);
      _expandedStarts.clear();
    }
    if (programChanged ||
        oldWidget.highlightedStepIndex != widget.highlightedStepIndex) {
      _expandBlockContaining(widget.highlightedStepIndex);
    }
  }

  void _expandBlockContaining(int? stepIndex) {
    if (stepIndex == null) {
      return;
    }
    for (final block in _blocks) {
      if (block is RepeatGroupTimelineBlock && block.containsIndex(stepIndex)) {
        _expandedStarts.add(block.startIndex);
      }
    }
  }

  void _toggleGroup(int startIndex) {
    setState(() {
      if (!_expandedStarts.remove(startIndex)) {
        _expandedStarts.add(startIndex);
      }
    });
  }

  Widget _buildBlock(
    ProgramTimelineBlock block, {
    required bool isLast,
    required bool isVi,
  }) {
    if (block is RepeatGroupTimelineBlock) {
      return ProgramTimelineRepeatNode(
        group: block,
        isLast: isLast,
        isVi: isVi,
        useMetric: widget.useMetric,
        isExpanded: _expandedStarts.contains(block.startIndex),
        highlightedStepIndex: widget.highlightedStepIndex,
        onToggle: () => _toggleGroup(block.startIndex),
        onStepFocused: widget.onStepFocused,
      );
    }
    final single = block as SingleStepTimelineBlock;
    return ProgramTimelineStepNode(
      step: single.step,
      isLast: isLast,
      isVi: isVi,
      useMetric: widget.useMetric,
      isHighlighted: widget.highlightedStepIndex == single.startIndex,
      onTap: widget.onStepFocused == null
          ? null
          : () => widget.onStepFocused!(single.startIndex),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.currentLang == AppLanguage.vi;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _blocks.length; i++)
          _buildBlock(_blocks[i], isLast: i == _blocks.length - 1, isVi: isVi),
      ],
    );
  }
}
