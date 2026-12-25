import 'package:fitness_exercise_application/features/home/presentation/constants/training_plan_preview_catalog.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/running_programs_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticExploreRoutes extends StatelessWidget {
  final bool isVi;
  final bool useGrid;

  const KineticExploreRoutes({
    super.key,
    this.isVi = true,
    this.useGrid = false,
  });

  void _openPrograms(BuildContext context, {String? programId}) {
    Navigator.of(context).push(
      buildKineticAdaptiveRoute<void>(
        context,
        (_) => RunningProgramsScreen(initialProgramId: programId),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, KineticColors colors, double hPad) {
    final seeAllLabel = isVi ? 'Xem tất cả' : 'See all';
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                isVi ? 'Giáo án luyện tập' : 'Training plans',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.sectionTitleOf(colors),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            container: true,
            button: true,
            label: seeAllLabel,
            child: KineticPressable(
              onTap: () => _openPrograms(context),
              pressedOpacity: 0.48,
              minWidth: KineticTokens.minTouchTarget,
              minHeight: KineticTokens.minTouchTarget,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Text(
                      seeAllLabel,
                      style: KineticTypography.linkActionOf(colors),
                    ),
                  ),
                  const SizedBox(width: 2),
                  BladeIcon(
                    BladeIconName.chevR,
                    size: 15,
                    color: colors.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(
    BuildContext context,
    KineticColors colors,
    TrainingPlanPreviewSpec plan,
    double minHeight,
  ) {
    final isDark = colors.isDark;
    final title = plan.title(isVi);
    final badge = plan.badge(isVi);
    final meta = plan.meta(isVi);
    final ink = plan.ink(isDark);
    final flatTitle = title.replaceAll('\n', ' ');

    return Semantics(
      container: true,
      button: true,
      label: '$flatTitle, $badge, $meta',
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: KineticCard(
          padding: const EdgeInsets.all(KineticTokens.spaceMD),
          borderRadius: KineticTokens.radiusCard,
          borderColor: colors.highContrast ? ink : plan.border(isDark),
          gradient: plan.gradient(isDark),
          onTap: () => _openPrograms(context, programId: plan.id),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Text(
                  badge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.caption.copyWith(
                    color: ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.35,
                  ),
                ),
              ),
              const SizedBox(height: KineticTokens.spaceSM),
              ExcludeSemantics(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.headlineSmall.copyWith(
                    color: plan.titleColor(isDark),
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    height: 1.15,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              const SizedBox(height: KineticTokens.spaceSM),
              Row(
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.caption.copyWith(
                          color: ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  BladeIcon(BladeIconName.chevR, size: 12, color: ink),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTwoByTwoGrid(
    BuildContext context,
    KineticColors colors,
    double hPad,
    double cardHeight,
  ) {
    final rows = <Widget>[];
    for (var i = 0; i < kTrainingPlanPreviews.length; i += 2) {
      final hasSecond = i + 1 < kTrainingPlanPreviews.length;
      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: 10));
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildPlanCard(
                  context,
                  colors,
                  kTrainingPlanPreviews[i],
                  cardHeight,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: hasSecond
                    ? _buildPlanCard(
                        context,
                        colors,
                        kTrainingPlanPreviews[i + 1],
                        cardHeight,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad),
      child: Column(children: rows),
    );
  }

  Widget _buildHorizontalList(
    BuildContext context,
    KineticColors colors,
    double hPad,
    double cardWidth,
    double cardHeight,
  ) {
    return SizedBox(
      height: cardHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: EdgeInsets.symmetric(horizontal: hPad),
        itemCount: kTrainingPlanPreviews.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) => SizedBox(
          width: cardWidth,
          child: _buildPlanCard(
            context,
            colors,
            kTrainingPlanPreviews[index],
            cardHeight,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final cardHeight = (146.0 * textScale.clamp(1.0, 1.75)).clamp(146.0, 250.0);
    final cardWidth = (188.0 * textScale.clamp(1.0, 1.35)).clamp(188.0, 252.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(context, colors, hPad),
        if (kTrainingPlanPreviews.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            child: KineticCard(
              borderRadius: KineticTokens.radiusCard,
              child: Text(
                isVi
                    ? 'Hiện chưa có giáo án gợi ý.'
                    : 'No guided plans available right now.',
                style: KineticTypography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
          )
        else if (useGrid)
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 300 && textScale < 1.5) {
                return _buildTwoByTwoGrid(context, colors, hPad, cardHeight);
              }
              return _buildHorizontalList(
                context,
                colors,
                hPad,
                cardWidth,
                cardHeight,
              );
            },
          )
        else
          _buildHorizontalList(context, colors, hPad, cardWidth, cardHeight),
      ],
    );
  }
}
