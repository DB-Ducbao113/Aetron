import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class HomeRecentSkeleton extends StatelessWidget {
  final double mapHeight;
  final bool isVi;

  const HomeRecentSkeleton({
    super.key,
    this.mapHeight = 140.0,
    this.isVi = true,
  });

  Widget _metricPlaceholder() => const Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        KineticSkeletonBox(width: 62, height: 18),
        SizedBox(height: 6),
        KineticSkeletonBox(width: 44, height: 11),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final loadingLabel = isVi
        ? 'Đang tải hoạt động gần đây'
        : 'Loading recent activity';

    return Semantics(
      container: true,
      label: loadingLabel,
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 2),
          child: KineticShimmerHost(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    KineticSkeletonBox(width: 148, height: 18),
                    KineticSkeletonBox(width: 68, height: 14),
                  ],
                ),
                const SizedBox(height: 10),
                KineticSkeletonCard(
                  borderRadius: KineticTokens.radiusHero,
                  padding: const EdgeInsets.all(KineticTokens.spaceMD),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Row(
                        children: [
                          KineticSkeletonCircle(size: 36),
                          SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                KineticSkeletonBox(width: 136, height: 14),
                                SizedBox(height: 6),
                                KineticSkeletonBox(width: 92, height: 11),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: KineticTokens.spaceSM),
                      KineticSkeletonBox(
                        height: mapHeight,
                        borderRadius: KineticTokens.radiusMD,
                      ),
                      const SizedBox(height: 13),
                      Row(
                        children: [
                          _metricPlaceholder(),
                          const SizedBox(width: 10),
                          _metricPlaceholder(),
                          const SizedBox(width: 10),
                          _metricPlaceholder(),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
