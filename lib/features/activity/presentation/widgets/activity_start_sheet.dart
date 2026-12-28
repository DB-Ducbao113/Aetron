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

  BoxDecoration _buildLensDecoration(
    BuildContext context,
    KineticColors colors,
    bool highContrast,
  ) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    if (highContrast || reduceTransparency) {
      return BoxDecoration(
        color: colors.surface1,
        border: Border.all(color: colors.primary, width: 1.5),
        borderRadius: pillRadius,
      );
    }
    return BoxDecoration(
      color: isIOS || colors.isDark ? colors.recessedPill : colors.surface1,
      border: Border.all(
        color: colors.isDark
            ? const Color(0x1AFFFFFF)
            : const Color.fromRGBO(60, 60, 67, 0.12),
        width: 0.75,
      ),
      borderRadius: pillRadius,
    );
  }

  Widget _buildSegment({
    required KineticColors colors,
    required ActivitySportOption option,
    required SelectionItemView<String> view,
  }) {
    final label = option.label(isVi: isVi);
    final highlighted = view.isCommittedMatch || view.isPreviewCandidate;
    return Container(
      key: view.layoutKey,
      constraints: const BoxConstraints(
        minHeight: KineticTokens.minTouchTarget - 6,
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: KeyedSubtree(
        key: Key('sport-pill-${option.type}'),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.segmentedLabel.copyWith(
            fontSize: 13,
            fontWeight: highlighted ? FontWeight.w700 : FontWeight.w600,
            color: highlighted ? colors.textPrimary : colors.textSecondary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final hasMatch = kActivitySportOptions.any(
      (option) => option.type == selectedType,
    );
    final activeType = hasMatch ? selectedType : kActivitySportOptions.first.type;
    final trackColor = colors.glassInnerSurface(context, subtle: true);
    final borderColor = highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);
    final optionByType = {
      for (final option in kActivitySportOptions) option.type: option,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScaler = MediaQuery.textScalerOf(context);
        final innerWidth = constraints.maxWidth - 10;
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
              painter.width + 18 <= innerWidth / kActivitySportOptions.length;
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
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
              border: Border.all(
                color: borderColor,
                width: highContrast ? 1.5 : 0.5,
              ),
            ),
            child: KineticDragSelection<String>(
              axis: fitsRow ? Axis.horizontal : Axis.vertical,
              expandItems: fitsRow,
              lensRadius: KineticTokens.radiusPill,
              lensDecoration: _buildLensDecoration(
                context,
                colors,
                highContrast,
              ),
              snapshot: SelectionSnapshot<String>(
                items: [
                  for (final option in kActivitySportOptions)
                    SelectionItem<String>(
                      id: option.type,
                      label: option.label(isVi: isVi),
                    ),
                ],
                visualMatchIds: {activeType},
                lensAnchorId: activeType,
              ),
              feedback: HapticFeedback.selectionClick,
              commitFeedback: true,
              notifySameValue: false,
              isSameValue: (id) => id == activeType,
              onCommit: onSelectSport,
              itemBuilder: (context, view) => _buildSegment(
                colors: colors,
                option: optionByType[view.id]!,
                view: view,
              ),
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
