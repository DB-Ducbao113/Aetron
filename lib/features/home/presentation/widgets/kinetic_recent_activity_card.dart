import 'package:fitness_exercise_application/features/home/presentation/widgets/recent_workout_item.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticRecentActivityCard extends StatelessWidget {
  final List<WorkoutSession> workouts;
  final bool useMetricUnits;
  final bool isVi;
  final VoidCallback onSeeAllTap;
  final ValueChanged<String> onWorkoutTap;
  final VoidCallback onStartFirstWorkoutTap;
  final bool showMapTiles;
  final double mapHeight;

  const KineticRecentActivityCard({
    super.key,
    required this.workouts,
    required this.useMetricUnits,
    this.isVi = true,
    required this.onSeeAllTap,
    required this.onWorkoutTap,
    required this.onStartFirstWorkoutTap,
    this.showMapTiles = true,
    this.mapHeight = 140.0,
  });

  Widget _buildSeeAllButton(KineticColors colors) {
    final label = isVi ? 'Xem tất cả' : 'See all';
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: KineticPressable(
        onTap: onSeeAllTap,
        pressedOpacity: 0.48,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Text(label, style: KineticTypography.linkActionOf(colors)),
            ),
            const SizedBox(width: 2),
            BladeIcon(BladeIconName.chevR, size: 15, color: colors.primary),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyCard(KineticColors colors) {
    return KineticCard(
      borderRadius: KineticTokens.radiusHero,
      padding: const EdgeInsets.all(KineticTokens.spaceXL),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colors.primaryTint,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: BladeIcon(
                  BladeIconName.run,
                  color: colors.primary,
                  size: 24,
                ),
              ),
            ),
            const SizedBox(height: KineticTokens.spaceSM),
            Text(
              isVi ? 'Chưa có buổi tập nào' : 'No recent activities',
              textAlign: TextAlign.center,
              style: KineticTypography.headlineSmall.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: KineticTokens.spaceXXS),
            Text(
              isVi
                  ? 'Bắt đầu buổi tập đầu tiên để lưu lộ trình và theo dõi tiến độ mỗi tuần.'
                  : 'Record your first workout to view routes and track your weekly progress.',
              textAlign: TextAlign.center,
              style: KineticTypography.bodySmall.copyWith(
                color: colors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: KineticTokens.spaceMD),
            KineticButton(
              label: isVi ? 'Bắt đầu tập ngay' : 'Start first workout',
              icon: BladeIcon.iconDataFor(BladeIconName.play),
              isFullWidth: false,
              onPressed: onStartFirstWorkoutTap,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final hasWorkouts = workouts.isNotEmpty;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    isVi ? 'Hoạt động gần đây' : 'Recent activity',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.sectionTitleOf(colors),
                  ),
                ),
              ),
              if (hasWorkouts) ...[
                const SizedBox(width: 8),
                _buildSeeAllButton(colors),
              ],
            ],
          ),
          if (!hasWorkouts) const SizedBox(height: 10),
          if (hasWorkouts)
            RecentWorkoutItem(
              workout: workouts.first,
              useMetricUnits: useMetricUnits,
              isVi: isVi,
              showMapTiles: showMapTiles,
              mapHeight: mapHeight,
              onTap: () => onWorkoutTap(workouts.first.id),
            )
          else
            _buildEmptyCard(colors),
        ],
      ),
    );
  }
}
