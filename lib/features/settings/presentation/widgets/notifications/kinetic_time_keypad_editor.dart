import 'package:fitness_exercise_application/features/settings/presentation/widgets/notifications/kinetic_time_wheel_editor.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class KineticTimeKeypadEditor extends StatelessWidget {
  const KineticTimeKeypadEditor({
    super.key,
    required this.hourController,
    required this.minuteController,
    required this.hourFocus,
    required this.minuteFocus,
    required this.isVi,
    required this.errorText,
    required this.onAdjustHour,
    required this.onAdjustMinute,
    required this.onHourChanged,
    required this.onMinuteChanged,
    required this.onSubmitted,
  });

  final TextEditingController hourController;
  final TextEditingController minuteController;
  final FocusNode hourFocus;
  final FocusNode minuteFocus;
  final bool isVi;
  final String? errorText;
  final ValueChanged<int> onAdjustHour;
  final ValueChanged<int> onAdjustMinute;
  final ValueChanged<String> onHourChanged;
  final ValueChanged<String> onMinuteChanged;
  final VoidCallback onSubmitted;

  Widget _buildErrorBanner(KineticColors colors, bool highContrast) {
    final fillAlpha = colors.isDark ? 0.18 : 0.12;
    final errorBorder = highContrast
        ? Border.all(color: colors.borderControl, width: 1.5)
        : null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: colors.dangerText.withValues(alpha: fillAlpha),
        borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
        border: errorBorder,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BladeIcon(BladeIconName.info, size: 15.0, color: colors.dangerText),
          const SizedBox(width: 6.0),
          Flexible(
            child: Text(
              errorText!,
              style: KineticTypography.bodySmall.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelperText(KineticColors colors, TargetPlatform platform) {
    final baseStyle = KineticTypography.bodySmall.copyWith(
      color: colors.textMutedOnGlass,
    );
    final digitsStyle = KineticTypography.tabular(
      baseStyle,
      platform: platform,
    );
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(text: isVi ? 'Giờ ' : 'Hour '),
          TextSpan(text: '00–23', style: digitsStyle),
          TextSpan(text: isVi ? ' · Phút ' : ' · Min '),
          TextSpan(text: '00–59', style: digitsStyle),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final hasError = errorText != null && errorText!.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildHelperText(colors, platform),
        const SizedBox(height: 6.0),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: _KeypadColumn(
                controller: hourController,
                focusNode: hourFocus,
                label: isVi ? 'Giờ' : 'Hour',
                incrementKey: const ValueKey('time-hour-inc'),
                decrementKey: const ValueKey('time-hour-dec'),
                incrementLabel: isVi ? 'Tăng giờ' : 'Increase hour',
                decrementLabel: isVi ? 'Giảm giờ' : 'Decrease hour',
                textInputAction: TextInputAction.next,
                onIncrement: () => onAdjustHour(1),
                onIncrementFast: () => onAdjustHour(3),
                onDecrement: () => onAdjustHour(-1),
                onDecrementFast: () => onAdjustHour(-3),
                onChanged: onHourChanged,
                onSubmitted: (_) => minuteFocus.requestFocus(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10.0, 0.0, 10.0, 22.0),
              child: Text(
                ':',
                style: KineticTypography.tabular(
                  KineticTypography.displayLarge.copyWith(
                    fontSize: 32.0,
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                  platform: platform,
                ),
              ),
            ),
            Flexible(
              child: _KeypadColumn(
                controller: minuteController,
                focusNode: minuteFocus,
                label: isVi ? 'Phút' : 'Minute',
                incrementKey: const ValueKey('time-minute-inc'),
                decrementKey: const ValueKey('time-minute-dec'),
                incrementLabel: isVi ? 'Tăng phút' : 'Increase minute',
                decrementLabel: isVi ? 'Giảm phút' : 'Decrease minute',
                textInputAction: TextInputAction.done,
                onIncrement: () => onAdjustMinute(1),
                onIncrementFast: () => onAdjustMinute(5),
                onDecrement: () => onAdjustMinute(-1),
                onDecrementFast: () => onAdjustMinute(-5),
                onChanged: onMinuteChanged,
                onSubmitted: (_) => onSubmitted(),
              ),
            ),
          ],
        ),
        if (hasError) ...[
          const SizedBox(height: 10.0),
          _buildErrorBanner(colors, highContrast),
        ],
      ],
    );
  }
}

class _KeypadColumn extends StatelessWidget {
  const _KeypadColumn({
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.incrementKey,
    required this.decrementKey,
    required this.incrementLabel,
    required this.decrementLabel,
    required this.textInputAction,
    required this.onIncrement,
    required this.onIncrementFast,
    required this.onDecrement,
    required this.onDecrementFast,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final Key incrementKey;
  final Key decrementKey;
  final String incrementLabel;
  final String decrementLabel;
  final TextInputAction textInputAction;
  final VoidCallback onIncrement;
  final VoidCallback onIncrementFast;
  final VoidCallback onDecrement;
  final VoidCallback onDecrementFast;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        KineticTimeStepButton(
          key: incrementKey,
          up: true,
          label: incrementLabel,
          onTap: onIncrement,
          onLongPress: onIncrementFast,
        ),
        const SizedBox(height: 2.0),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 76.0, maxWidth: 96.0),
          child: KineticTextField(
            controller: controller,
            focusNode: focusNode,
            semanticsLabel: label,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            textInputAction: textInputAction,
            borderRadius: KineticTokens.radiusLG,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8.0,
              vertical: 6.0,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            style: KineticTypography.tabular(
              KineticTypography.displayLarge.copyWith(
                fontSize: 28.0,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
              platform: platform,
            ),
            onChanged: onChanged,
            onSubmitted: onSubmitted,
          ),
        ),
        const SizedBox(height: 2.0),
        KineticTimeStepButton(
          key: decrementKey,
          up: false,
          label: decrementLabel,
          onTap: onDecrement,
          onLongPress: onDecrementFast,
        ),
        const SizedBox(height: 2.0),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.unitLabel.copyWith(
            color: colors.textMutedOnGlass,
          ),
        ),
      ],
    );
  }
}
