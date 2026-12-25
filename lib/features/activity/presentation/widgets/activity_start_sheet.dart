import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_environment_hint.dart';
import 'package:fitness_exercise_application/features/activity/presentation/widgets/activity_sport_option.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ActivityStartSheet extends StatelessWidget {
  const ActivityStartSheet({
    super.key,
    required this.selectedOption,
    required this.isVi,
    required this.isGpsReady,
    required this.isCompactHeight,
    required this.floatingOverMap,
    required this.onSelectSport,
    required this.onGpsTap,
    required this.onOpenPrograms,
    required this.onStartWorkout,
  });

  final ActivitySportOption selectedOption;
  final bool isVi;
  final bool isGpsReady;
  final bool isCompactHeight;
  final bool floatingOverMap;
  final ValueChanged<String> onSelectSport;
  final VoidCallback onGpsTap;
  final VoidCallback onOpenPrograms;
  final VoidCallback onStartWorkout;

  @override
  Widget build(BuildContext context) {
    final outerRadius = floatingOverMap
        ? KineticTokens.radiusHero
        : KineticTokens.radiusCardLarge;
    final innerRadius = KineticTokens.concentricRadius(outerRadius, 16);
    final verticalPad = isCompactHeight ? 12.0 : 14.0;
    final gap = isCompactHeight ? 8.0 : 10.0;
    final ctaHeight = isCompactHeight
        ? 50.0
        : KineticTokens.liveMotionControlMin;

    return KineticCard(
      useLiquidGlass: floatingOverMap,
      allowChromeGlass: floatingOverMap,
      borderRadius: outerRadius,
      padding: EdgeInsets.fromLTRB(16, verticalPad, 16, verticalPad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ActivitySportSegmentedBar(
            selectedType: selectedOption.type,
            isVi: isVi,
            onSelectSport: onSelectSport,
          ),
          SizedBox(height: gap),
          ActivityEnvironmentHint(
            activityType: selectedOption.type,
            isGpsReady: isGpsReady,
            isVi: isVi,
            onGpsTap: onGpsTap,
          ),
          if (selectedOption.type == 'running') ...[
            SizedBox(height: gap - 2),
            const KineticHairline(),
            _GuidedProgramsRow(
              isVi: isVi,
              borderRadius: innerRadius,
              onTap: onOpenPrograms,
            ),
            SizedBox(height: gap - 2),
          ] else
            SizedBox(height: gap),
          KineticButton(
            label: activityStartLabel(selectedOption.type, isVi: isVi),
            icon: BladeIcon.iconDataFor(BladeIconName.play),
            height: ctaHeight,
            onPressed: onStartWorkout,
          ),
        ],
      ),
    );
  }
}

class _ActivitySportSegmentedBar extends StatelessWidget {
  const _ActivitySportSegmentedBar({
    required this.selectedType,
    required this.isVi,
    required this.onSelectSport,
  });

  final String selectedType;
  final bool isVi;
  final ValueChanged<String> onSelectSport;

  Widget _buildSegment({
    required KineticColors colors,
    required ActivitySportOption option,
    required bool isSelected,
    bool expanded = true,
  }) {
    final label = option.label(isVi: isVi);
    void handleTap() {
      if (isSelected) {
        return;
      }
      HapticFeedback.selectionClick();
      onSelectSport(option.type);
    }

    final segment = Semantics(
      button: true,
      selected: isSelected,
      label: label,
      excludeSemantics: true,
      onTap: handleTap,
      child: KineticPressable(
        key: Key('sport-pill-${option.type}'),
        onTap: handleTap,
        pressedOpacity: 0.72,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.segmentedLabel.copyWith(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? colors.textPrimary : colors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
    return expanded ? Expanded(child: segment) : segment;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final selectedIndex = kActivitySportOptions
        .indexWhere((option) => option.type == selectedType)
        .clamp(0, kActivitySportOptions.length - 1);
    final trackColor = colors.glassInnerSurface(context, subtle: true);
    final borderColor = highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final fitsRow = kActivitySportOptions.every((option) {
          final painter = TextPainter(
            text: TextSpan(
              text: option.label(isVi: isVi),
              style: KineticTypography.segmentedLabel.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            textDirection: Directionality.of(context),
            textScaler: textScaler,
          )..layout();
          final fits =
              painter.width + 16 <=
              constraints.maxWidth / kActivitySportOptions.length;
          painter.dispose();
          return fits;
        });
        return Semantics(
          container: true,
          label: isVi ? 'Chọn môn tập' : 'Choose activity',
          child: Container(
            constraints: const BoxConstraints(
              minHeight: KineticTokens.minTouchTarget,
            ),
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
              border: Border.all(
                color: borderColor,
                width: highContrast ? 1.5 : 0.5,
              ),
            ),
            child: !fitsRow
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final option in kActivitySportOptions)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: option.type == selectedType
                                ? colors.surface2
                                : null,
                            borderRadius: BorderRadius.circular(
                              KineticTokens.radiusPill,
                            ),
                          ),
                          child: _buildSegment(
                            colors: colors,
                            option: option,
                            isSelected: option.type == selectedType,
                            expanded: false,
                          ),
                        ),
                    ],
                  )
                : Stack(
                    children: [
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: KineticSlidingSelection(
                            index: selectedIndex,
                            count: kActivitySportOptions.length,
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final option in kActivitySportOptions)
                            _buildSegment(
                              colors: colors,
                              option: option,
                              isSelected: option.type == selectedType,
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _GuidedProgramsRow extends StatelessWidget {
  const _GuidedProgramsRow({
    required this.isVi,
    required this.borderRadius,
    required this.onTap,
  });

  final bool isVi;
  final double borderRadius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final title = isVi
        ? 'Giáo án chạy có hướng dẫn'
        : 'Guided running programs';

    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        pressedOpacity: 0.62,
        borderRadius: BorderRadius.circular(borderRadius),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          children: [
            BladeIcon(BladeIconName.route, size: 16, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isVi ? 'Giáo án chạy' : 'Running programs',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.label.copyWith(
                  fontSize: 12.5,
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 4),
            BladeIcon(
              BladeIconName.chevR,
              size: 16,
              color: colors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
