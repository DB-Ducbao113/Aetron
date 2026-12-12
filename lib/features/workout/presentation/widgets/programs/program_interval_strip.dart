import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_metrics_formatter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_phase_palette.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_timeline_blocks.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class _StepPreviousIntent extends Intent {
  const _StepPreviousIntent();
}

class _StepNextIntent extends Intent {
  const _StepNextIntent();
}

class ProgramIntervalStrip extends StatelessWidget {
  const ProgramIntervalStrip({
    super.key,
    required this.program,
    required this.isVi,
    this.barHeight = 8.0,
    this.selectedIndex,
    this.onStepSelected,
  });

  final StructuredRunningProgram program;
  final bool isVi;
  final double barHeight;
  final int? selectedIndex;
  final ValueChanged<int>? onStepSelected;

  static const Map<ShortcutActivator, Intent> _shortcuts = {
    SingleActivator(LogicalKeyboardKey.arrowLeft): _StepPreviousIntent(),
    SingleActivator(LogicalKeyboardKey.arrowRight): _StepNextIntent(),
  };

  int _resolveIndexAtDx(double dx, double width) {
    final steps = program.steps;
    if (steps.isEmpty || width <= 0) {
      return 0;
    }
    final total = program.totalDurationSeconds;
    if (total <= 0) {
      return 0;
    }
    final targetSecond = (dx / width).clamp(0.0, 1.0) * total;
    var elapsed = 0;
    for (var i = 0; i < steps.length; i++) {
      elapsed += steps[i].durationSeconds;
      if (targetSecond <= elapsed) {
        return i;
      }
    }
    return steps.length - 1;
  }

  void _stepBy(int delta) {
    final handler = onStepSelected;
    final count = program.steps.length;
    if (handler == null || count == 0) {
      return;
    }
    final current = selectedIndex;
    final int next;
    if (current == null) {
      next = delta > 0 ? 0 : count - 1;
    } else {
      next = (current + delta).clamp(0, count - 1);
    }
    if (next != current) {
      HapticFeedback.selectionClick();
      handler(next);
    }
  }

  void _selectAt(double dx, double width) {
    final handler = onStepSelected;
    if (handler == null || program.steps.isEmpty) {
      return;
    }
    final index = _resolveIndexAtDx(dx, width);
    if (index != selectedIndex) {
      HapticFeedback.selectionClick();
      handler(index);
    }
  }

  Widget _buildSegment({
    required ProgramStep step,
    required int index,
    required KineticColors colors,
    required bool highContrast,
    required double radius,
  }) {
    final style = ProgramPhasePalette.of(step.phaseType, isDark: colors.isDark);
    final isSelected = selectedIndex == index;
    final dimmed = selectedIndex != null && !isSelected;
    final segRadius = BorderRadius.circular(radius);
    final hairlineBorder = highContrast
        ? style.stripBorder
        : style.stripBorder.withValues(alpha: colors.isDark ? 0.36 : 0.28);
    return Expanded(
      flex: step.durationSeconds > 0 ? step.durationSeconds : 1,
      child: Opacity(
        opacity: dimmed ? 0.42 : 1.0,
        child: ClipRRect(
          borderRadius: segRadius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: style.stripFill,
              borderRadius: segRadius,
              border: Border.all(
                color: isSelected ? colors.textPrimary : hairlineBorder,
                width: isSelected ? 1.8 : (highContrast ? 1.0 : 0.5),
              ),
            ),
            child: CustomPaint(
              painter: ProgramPhasePatternPainter(
                pattern: style.pattern,
                color: style.patternInk,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBar(KineticColors colors, {required bool highContrast}) {
    final steps = program.steps;
    final radius = barHeight >= 16 ? 5.0 : 2.5;
    return SizedBox(
      height: barHeight,
      child: Row(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(width: 1.5),
            _buildSegment(
              step: steps[i],
              index: i,
              colors: colors,
              highContrast: highContrast,
              radius: radius,
            ),
          ],
        ],
      ),
    );
  }

  String _interactiveLabel() {
    final index = selectedIndex;
    if (index != null && index >= 0 && index < program.steps.length) {
      final step = program.steps[index];
      final title = isVi ? step.titleVi : step.titleEn;
      final clock = formatCompactStepClock(step.durationSeconds);
      return '$title, $clock (${index + 1}/${program.steps.length})';
    }
    return buildProgramSummarySemantics(program, isVi: isVi);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final bar = _buildBar(colors, highContrast: highContrast);
    if (onStepSelected == null) {
      return Semantics(
        container: true,
        label: buildProgramSummarySemantics(program, isVi: isVi),
        excludeSemantics: true,
        child: bar,
      );
    }
    final hint = isVi
        ? 'Chạm, kéo ngang hoặc dùng phím mũi tên để xem từng hiệp'
        : 'Tap, drag horizontally, or use arrow keys to inspect intervals';
    return Semantics(
      container: true,
      slider: true,
      label: _interactiveLabel(),
      hint: hint,
      onIncrease: () => _stepBy(1),
      onDecrease: () => _stepBy(-1),
      child: _FocusableStripHost(
        enabled: program.steps.isNotEmpty,
        shortcuts: _shortcuts,
        onStep: _stepBy,
        child: LayoutBuilder(
          builder: (context, constraints) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) =>
                _selectAt(details.localPosition.dx, constraints.maxWidth),
            onHorizontalDragUpdate: (details) =>
                _selectAt(details.localPosition.dx, constraints.maxWidth),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: KineticTokens.minTouchTarget,
              ),
              child: Center(child: bar),
            ),
          ),
        ),
      ),
    );
  }
}

class _FocusableStripHost extends StatefulWidget {
  const _FocusableStripHost({
    required this.enabled,
    required this.shortcuts,
    required this.onStep,
    required this.child,
  });

  final bool enabled;
  final Map<ShortcutActivator, Intent> shortcuts;
  final ValueChanged<int> onStep;
  final Widget child;

  @override
  State<_FocusableStripHost> createState() => _FocusableStripHostState();
}

class _FocusableStripHostState extends State<_FocusableStripHost> {
  bool _focused = false;

  @override
  void didUpdateWidget(covariant _FocusableStripHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _focused) {
      _focused = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final ringColor = colors.highContrast
        ? colors.borderControl
        : colors.primary;
    final content = _focused
        ? DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
              border: Border.all(color: ringColor, width: 2.0),
            ),
            child: widget.child,
          )
        : widget.child;
    return FocusableActionDetector(
      enabled: widget.enabled,
      shortcuts: widget.shortcuts,
      onShowFocusHighlight: (value) {
        if (_focused != value) {
          setState(() => _focused = value);
        }
      },
      actions: {
        _StepPreviousIntent: CallbackAction<_StepPreviousIntent>(
          onInvoke: (_) {
            widget.onStep(-1);
            return null;
          },
        ),
        _StepNextIntent: CallbackAction<_StepNextIntent>(
          onInvoke: (_) {
            widget.onStep(1);
            return null;
          },
        ),
      },
      child: content,
    );
  }
}
