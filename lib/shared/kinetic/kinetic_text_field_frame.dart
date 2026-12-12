import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class KineticTextFieldFrame extends StatelessWidget {
  const KineticTextFieldFrame({
    super.key,
    required this.child,
    required this.focused,
    required this.enabled,
    required this.highContrast,
    required this.reduceMotion,
    this.borderRadius = KineticTokens.radiusMD,
    required this.contentPadding,
    required this.isMultiline,
    required this.showClearButton,
    required this.surfaceWrapper,
    required this.onClear,
    this.label,
    this.errorText,
    this.helperText,
    this.prefix,
    this.suffix,
  });

  final Widget child;
  final bool focused;
  final bool enabled;
  final bool highContrast;
  final bool reduceMotion;
  final double borderRadius;
  final EdgeInsetsGeometry contentPadding;
  final bool isMultiline;
  final bool showClearButton;
  final Widget Function(Widget surface) surfaceWrapper;
  final VoidCallback onClear;
  final String? label;
  final String? errorText;
  final String? helperText;
  final Widget? prefix;
  final Widget? suffix;

  BorderSide _resolveBorderSide(
    KineticColors colors,
    bool hasError,
    bool isHighContrast,
  ) {
    if (hasError) {
      return BorderSide(color: colors.dangerText, width: 1.5);
    }
    if (focused) {
      return BorderSide(color: colors.accentFill, width: 1.5);
    }
    if (isHighContrast) {
      return BorderSide(color: colors.borderControl, width: 1.5);
    }
    return BorderSide.none;
  }

  List<BoxShadow>? _resolveFocusShadows(
    KineticColors colors,
    bool hasError,
    bool isHighContrast,
  ) {
    if (!focused || isHighContrast) {
      return null;
    }
    final haloColor = hasError ? colors.error : colors.primary;
    return [
      BoxShadow(
        color: haloColor.withValues(alpha: 0.24),
        spreadRadius: 3.0,
        blurRadius: 0.0,
      ),
    ];
  }

  Widget _buildClearButton(BuildContext context, KineticColors colors) {
    final chipColor = colors.isDark
        ? const Color(0x47EBEBF5)
        : const Color(0x3D3C3C43);
    final isVi = Localizations.maybeLocaleOf(context)?.languageCode == 'vi';
    return Semantics(
      button: true,
      label: isVi ? 'Xóa văn bản' : 'Clear text',
      excludeSemantics: true,
      onTap: onClear,
      child: KineticPressable(
        onTap: onClear,
        haptic: true,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        pressedOpacity: 0.56,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(
          child: Container(
            width: 20.0,
            height: 20.0,
            decoration: BoxDecoration(
              color: chipColor,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            ),
            child: Center(
              child: BladeIcon(
                BladeIconName.x,
                size: 12.0,
                color: colors.surface1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget? _buildCaption(
    BuildContext context,
    KineticColors colors,
    bool hasError,
  ) {
    if (hasError) {
      return Padding(
        padding: const EdgeInsets.only(top: 6.0, left: 2.0, right: 2.0),
        child: Semantics(
          liveRegion: true,
          child: Text(
            errorText!,
            style: KineticTypography.bodySmall.copyWith(
              color: colors.dangerText,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }
    final helper = helperText;
    if (helper == null || helper.isEmpty) {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6.0, left: 2.0, right: 2.0),
      child: Text(
        helper,
        style: KineticTypography.bodySmall.copyWith(
          color: GlassSurfaceScope.isInsideGlass(context)
              ? colors.textMutedOnGlass
              : colors.textMuted,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final hasError = errorText != null && errorText!.isNotEmpty;
    final isHighContrast = highContrast || colors.highContrast;
    final fillColor = colors.isDark
        ? const Color(0x33787880)
        : const Color(0x14787880);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 150);
    final resolvedPad = contentPadding.resolve(Directionality.of(context));
    final verticalPad = EdgeInsets.only(
      top: resolvedPad.top,
      bottom: resolvedPad.bottom,
    );
    final outerRight = showClearButton && suffix == null
        ? math.min(resolvedPad.right, 2.0)
        : resolvedPad.right;
    final outerPad = EdgeInsets.only(left: resolvedPad.left, right: outerRight);
    final rowAlignment = isMultiline
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.center;
    final surface = surfaceWrapper(
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48.0),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          padding: outerPad,
          decoration: ShapeDecoration(
            color: fillColor,
            shadows: _resolveFocusShadows(colors, hasError, isHighContrast),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(borderRadius),
              side: _resolveBorderSide(colors, hasError, isHighContrast),
            ),
          ),
          child: Row(
            crossAxisAlignment: rowAlignment,
            children: [
              if (prefix != null) ...[
                Padding(padding: verticalPad, child: prefix!),
                const SizedBox(width: 10.0),
              ],
              Expanded(
                child: Padding(padding: verticalPad, child: child),
              ),
              if (showClearButton) _buildClearButton(context, colors),
              if (suffix != null) ...[
                SizedBox(width: showClearButton ? 2.0 : 8.0),
                Padding(padding: verticalPad, child: suffix!),
              ],
            ],
          ),
        ),
      ),
    );
    final caption = _buildCaption(context, colors, hasError);
    final fieldLabel = label;
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (fieldLabel != null && fieldLabel.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6.0, left: 2.0, right: 2.0),
            child: Text(
              fieldLabel,
              style: KineticTypography.label.copyWith(
                color: hasError ? colors.dangerText : colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        surface,
        ?caption,
      ],
    );
    return enabled ? body : Opacity(opacity: 0.56, child: body);
  }
}

AlignmentGeometry _resolvePlaceholderAlignment(
  TextAlign textAlign,
  bool isMultiline,
) => switch (textAlign) {
  TextAlign.center => isMultiline ? Alignment.topCenter : Alignment.center,
  TextAlign.left => isMultiline ? Alignment.topLeft : Alignment.centerLeft,
  TextAlign.right => isMultiline ? Alignment.topRight : Alignment.centerRight,
  TextAlign.end =>
    isMultiline ? AlignmentDirectional.topEnd : AlignmentDirectional.centerEnd,
  _ =>
    isMultiline
        ? AlignmentDirectional.topStart
        : AlignmentDirectional.centerStart,
};

Widget buildKineticPlaceholderSlot({
  required Widget editable,
  required bool showPlaceholder,
  required String? placeholder,
  required int? maxLines,
  required bool isMultiline,
  required TextAlign textAlign,
  required TextStyle style,
  required Color mutedColor,
}) {
  return Stack(
    alignment: _resolvePlaceholderAlignment(textAlign, isMultiline),
    children: [
      if (showPlaceholder && placeholder != null && placeholder.isNotEmpty)
        IgnorePointer(
          child: SizedBox(
            width: double.infinity,
            child: Text(
              placeholder,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              textAlign: textAlign,
              style: style.copyWith(color: mutedColor),
            ),
          ),
        ),
      editable,
    ],
  );
}
