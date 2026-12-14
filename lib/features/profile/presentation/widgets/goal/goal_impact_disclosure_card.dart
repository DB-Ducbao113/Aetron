import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_benchmark_calculator.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class GoalImpactDisclosureCard extends StatefulWidget {
  const GoalImpactDisclosureCard({
    super.key,
    required this.goalType,
    required this.period,
    required this.targetValue,
    required this.useMetricUnits,
    required this.accent,
    required this.isVi,
    this.initiallyExpanded = false,
  });

  final GoalType goalType;
  final GoalPeriod period;
  final double targetValue;
  final bool useMetricUnits;
  final Color accent;
  final bool isVi;
  final bool initiallyExpanded;

  @override
  State<GoalImpactDisclosureCard> createState() =>
      _GoalImpactDisclosureCardState();
}

class _GoalImpactDisclosureCardState extends State<GoalImpactDisclosureCard> {
  late bool _expanded;
  bool _userToggled = false;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  void didUpdateWidget(covariant GoalImpactDisclosureCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_userToggled &&
        oldWidget.initiallyExpanded != widget.initiallyExpanded) {
      _expanded = widget.initiallyExpanded;
    }
  }

  void _toggle() {
    setState(() {
      _userToggled = true;
      _expanded = !_expanded;
    });
  }

  String _stateHint() {
    if (_expanded) {
      return widget.isVi ? 'Thu gọn chi tiết' : 'Collapse details';
    }
    return widget.isVi ? 'Xem chi tiết' : 'Show details';
  }

  Widget _buildHeader({
    required KineticColors colors,
    required Duration duration,
  }) {
    final title = widget.isVi
        ? 'Ý nghĩa & hiệu quả thực tế'
        : 'Real-world performance impact';
    return Semantics(
      button: true,
      expanded: _expanded,
      label: '$title. ${_stateHint()}',
      excludeSemantics: true,
      onTap: _toggle,
      child: KineticPressable(
        onTap: _toggle,
        haptic: true,
        pressedOpacity: 0.72,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: colors.surface2,
                shape: BoxShape.circle,
              ),
              child: BladeIcon(
                BladeIconName.target,
                size: 14,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: KineticTypography.label.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                      letterSpacing: 0.0,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            AnimatedRotation(
              turns: _expanded ? 0.25 : 0.0,
              duration: duration,
              curve: KineticTokens.animCurve,
              child: BladeIcon(
                BladeIconName.chevR,
                size: 16,
                color: colors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow({
    required KineticColors colors,
    required TargetPlatform platform,
    required BladeIconName icon,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: colors.surface2,
            borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
          ),
          child: BladeIcon(icon, size: 14, color: colors.textSecondary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.tabular(
              KineticTypography.bodySmall.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
                height: 1.35,
              ),
              platform: platform,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final duration = NativeLiquidGlass.reduceMotionOf(context)
        ? Duration.zero
        : KineticTokens.animNormal;
    final benchmark = computeGoalBenchmark(
      type: widget.goalType,
      period: widget.period,
      targetValue: widget.targetValue,
      useMetricUnits: widget.useMetricUnits,
      isVi: widget.isVi,
    );

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusHero,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(colors: colors, duration: duration),
          const SizedBox(height: 6),
          const KineticHairline(indent: 36),
          const SizedBox(height: 6),
          _buildRow(
            colors: colors,
            platform: platform,
            icon: BladeIconName.cal,
            description: benchmark.schedule,
          ),
          AnimatedSize(
            duration: duration,
            curve: KineticTokens.animCurve,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 10),
                      const KineticHairline(indent: 36),
                      const SizedBox(height: 10),
                      _buildRow(
                        colors: colors,
                        platform: platform,
                        icon: BladeIconName.pin,
                        description: benchmark.landmark,
                      ),
                      const SizedBox(height: 8),
                      _buildRow(
                        colors: colors,
                        platform: platform,
                        icon: BladeIconName.flame,
                        description: benchmark.calorieImpact,
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
