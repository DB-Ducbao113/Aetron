import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart' show TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';

class GoalDirectValueSheet extends StatefulWidget {
  const GoalDirectValueSheet({
    super.key,
    required this.goalType,
    required this.initialValue,
    required this.minValue,
    required this.maxValue,
    required this.unitLabel,
    required this.accent,
    required this.isVi,
    required this.onApply,
  });

  final GoalType goalType;
  final String initialValue;
  final double minValue;
  final double maxValue;
  final String unitLabel;
  final Color accent;
  final bool isVi;
  final ValueChanged<double> onApply;

  @override
  State<GoalDirectValueSheet> createState() => _GoalDirectValueSheetState();
}

class _GoalDirectValueSheetState extends State<GoalDirectValueSheet> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  String? _errorText;
  bool _isClosing = false;

  bool get _allowDecimal => widget.goalType == GoalType.distance;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _controller = TextEditingController(text: widget.initialValue)
      ..selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.initialValue.length,
      );
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  (double, double) _normalizedBounds() {
    final safeMin = sanitizeGoalValue(widget.minValue, fallback: 0.0);
    final safeMax = sanitizeGoalValue(widget.maxValue, fallback: safeMin);
    final upper = safeMax < safeMin ? safeMin : safeMax;
    return (safeMin, upper);
  }

  String _placeholderText() => switch (widget.goalType) {
    GoalType.distance => '12.5',
    GoalType.workouts => '5',
    GoalType.calories => '25000',
  };

  String _helperHint(String minLabel, String maxLabel) {
    final unit = widget.unitLabel;
    if (_allowDecimal) {
      return widget.isVi
          ? 'Phạm vi $minLabel–$maxLabel $unit · Hỗ trợ số lẻ, ví dụ 12.5'
          : 'Range $minLabel–$maxLabel $unit · Decimals supported, e.g. 12.5';
    }
    return widget.isVi
        ? 'Phạm vi $minLabel–$maxLabel $unit'
        : 'Range $minLabel–$maxLabel $unit';
  }

  void _cancel() {
    if (_isClosing || !mounted) {
      return;
    }
    final navigator = Navigator.of(context);
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    if (navigator.mounted && isCurrent) {
      _isClosing = true;
      navigator.pop();
    }
  }

  static final RegExp _commaThousandsRx = RegExp(r'^[+-]?\d{1,3}(?:,\d{3})+$');

  double? _parseTargetInput(String raw) {
    final trimmed = raw.trim();
    if (!_allowDecimal) {
      return double.tryParse(trimmed.replaceAll(',', ''));
    }
    final lastComma = trimmed.lastIndexOf(',');
    final lastDot = trimmed.lastIndexOf('.');
    final String normalized;
    if (lastComma >= 0 && lastDot >= 0) {
      normalized = lastComma > lastDot
          ? trimmed.replaceAll('.', '').replaceAll(',', '.')
          : trimmed.replaceAll(',', '');
    } else if (_commaThousandsRx.hasMatch(trimmed)) {
      normalized = trimmed.replaceAll(',', '');
    } else {
      normalized = trimmed.replaceAll(',', '.');
    }
    return double.tryParse(normalized);
  }

  void _submit() {
    if (_isClosing || !mounted) {
      return;
    }
    final (safeMin, upper) = _normalizedBounds();
    final parsed = _parseTargetInput(_controller.text);
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      setState(() {
        _errorText = widget.isVi
            ? 'Vui lòng nhập một số hợp lệ lớn hơn 0.'
            : 'Please enter a valid number greater than 0.';
      });
      return;
    }
    if (parsed < safeMin || parsed > upper) {
      final minLabel = formatGoalTargetValue(safeMin, widget.goalType);
      final maxLabel = formatGoalTargetValue(upper, widget.goalType);
      final unit = widget.unitLabel;
      setState(() {
        _errorText = widget.isVi
            ? 'Nhập giá trị từ $minLabel đến $maxLabel $unit.'
            : 'Enter a value between $minLabel and $maxLabel $unit.';
      });
      return;
    }
    final navigator = Navigator.of(context);
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    if (!navigator.mounted || !isCurrent) {
      return;
    }
    _isClosing = true;
    widget.onApply(parsed);
    navigator.pop();
  }

  void _handleChanged(String _) {
    if (_isClosing || !mounted || _errorText == null) {
      return;
    }
    setState(() => _errorText = null);
  }

  Widget _buildHeader(KineticColors colors, Color ink, String title) {
    return Semantics(
      header: true,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: ink.withValues(alpha: colors.isDark ? 0.18 : 0.12),
              shape: BoxShape.circle,
            ),
            child: BladeIcon(BladeIconName.edit, size: 16, color: ink),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.unitLabel.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: ink,
                letterSpacing: 0.15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stacked = textScale >= 1.35 || MediaQuery.sizeOf(context).width < 340;
    final cancelButton = KineticButton(
      label: widget.isVi ? 'Hủy' : 'Cancel',
      variant: KineticButtonVariant.secondary,
      height: KineticTokens.buttonHeight,
      onPressed: _cancel,
    );
    final applyButton = KineticButton(
      label: widget.isVi ? 'Áp dụng mục tiêu' : 'Apply target',
      icon: BladeIcon.iconDataFor(BladeIconName.check),
      variant: KineticButtonVariant.primary,
      height: KineticTokens.buttonHeightPrimary,
      onPressed: _submit,
    );
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [applyButton, const SizedBox(height: 10), cancelButton],
      );
    }
    return Row(
      children: [
        Expanded(child: cancelButton),
        const SizedBox(width: 10),
        Expanded(flex: 2, child: applyButton),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = isGoalHighContrast(context, colors);
    final glassInk = resolveGlassSheetAccentInk(
      widget.goalType,
      colors,
      highContrast: highContrast,
    );
    final (safeMin, upper) = _normalizedBounds();
    final minLabel = formatGoalTargetValue(safeMin, widget.goalType);
    final maxLabel = formatGoalTargetValue(upper, widget.goalType);
    final title = widget.isVi
        ? 'Nhập chính xác mục tiêu'
        : 'Enter exact target';

    return KineticGlassBottomSheet(
      floating: true,
      showCloseButton: true,
      onClose: _cancel,
      borderRadius: KineticTokens.radiusPartialSheet,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(colors, glassInk, title),
            const SizedBox(height: KineticTokens.spaceSM),
            KineticTextField(
              controller: _controller,
              focusNode: _focusNode,
              autofocus: true,
              keyboardType: TextInputType.numberWithOptions(
                decimal: _allowDecimal,
              ),
              textInputAction: TextInputAction.done,
              placeholder: _placeholderText(),
              helperText: _helperHint(minLabel, maxLabel),
              errorText: _errorText,
              semanticsLabel: title,
              style: KineticTypography.tabular(
                KineticTypography.displayLarge.copyWith(
                  fontSize: 28,
                  color: colors.textPrimary,
                ),
                platform: platform,
              ),
              suffix: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  widget.unitLabel,
                  style: KineticTypography.label.copyWith(
                    color: glassInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              onChanged: _handleChanged,
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: KineticTokens.spaceLG),
            _buildActions(context),
          ],
        ),
      ),
    );
  }
}
