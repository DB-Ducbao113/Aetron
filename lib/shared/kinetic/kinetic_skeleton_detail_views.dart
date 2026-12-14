import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_primitives.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_views.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/material.dart';

class KineticActivitySkeletonView extends StatelessWidget {
  const KineticActivitySkeletonView({
    super.key,
    this.shrinkWrap = false,
    this.physics,
    this.isVi,
  });

  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final bool? isVi;

  @override
  Widget build(BuildContext context) {
    final pagePad = KineticTokens.horizontalPagePaddingOf(context);
    return KineticSkeletonScreenShell(
      shrinkWrap: shrinkWrap,
      physics: physics,
      isVi: isVi,
      padding: EdgeInsets.fromLTRB(
        pagePad,
        KineticTokens.spaceXS,
        pagePad,
        KineticTokens.scrollBottomPaddingOf(context),
      ),
      children: [
        for (var i = 0; i < 3; i++) ...[
          const KineticSkeletonCard(
            child: Row(
              children: [
                KineticSkeletonBox(
                  width: 48,
                  height: 48,
                  borderRadius: KineticTokens.radiusLG,
                ),
                SizedBox(width: KineticTokens.spaceMD),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KineticSkeletonBox(width: 116, height: 18),
                      SizedBox(height: 8),
                      KineticSkeletonBox(height: 12),
                    ],
                  ),
                ),
                SizedBox(width: KineticTokens.spaceSM),
                KineticSkeletonCircle(size: 24),
              ],
            ),
          ),
          if (i < 2) const SizedBox(height: KineticTokens.spaceSM),
        ],
      ],
    );
  }
}

class KineticWorkoutDetailsSkeletonView extends StatelessWidget {
  const KineticWorkoutDetailsSkeletonView({
    super.key,
    this.shrinkWrap = false,
    this.physics,
    this.isVi,
  });

  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final bool? isVi;

  @override
  Widget build(BuildContext context) => KineticSkeletonScreenShell(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
    children: [
      const KineticSkeletonBox(
        height: 220,
        borderRadius: KineticTokens.radiusHero,
      ),
      const SizedBox(height: KineticTokens.spaceMD),
      skeletonBoxRow(
        count: 3,
        height: 76,
        radius: KineticTokens.radiusLG,
        gap: 10,
      ),
      const SizedBox(height: KineticTokens.spaceMD),
      KineticSkeletonCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const KineticSkeletonBox(width: 132, height: 18),
            const SizedBox(height: 14),
            for (var i = 0; i < 4; i++) ...[
              const Row(
                children: [
                  KineticSkeletonBox(width: 48, height: 14),
                  Spacer(),
                  KineticSkeletonBox(width: 68, height: 14),
                  Spacer(),
                  KineticSkeletonBox(width: 56, height: 14),
                ],
              ),
              if (i < 3) const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    ],
  );
}

class KineticSettingsSkeletonView extends StatelessWidget {
  const KineticSettingsSkeletonView({
    super.key,
    this.shrinkWrap = false,
    this.physics,
    this.isVi,
  });

  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final bool? isVi;

  Widget _buildRow() => const Row(
    children: [
      KineticSkeletonBox(width: 32, height: 32),
      SizedBox(width: KineticTokens.spaceSM),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KineticSkeletonBox(width: 112, height: 14),
            SizedBox(height: 5),
            KineticSkeletonBox(height: 11),
          ],
        ),
      ),
      SizedBox(width: 10),
      KineticSkeletonBox(
        width: 40,
        height: 22,
        borderRadius: KineticTokens.radiusPill,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final pagePad = KineticTokens.horizontalPagePaddingOf(context);
    return KineticSkeletonScreenShell(
      shrinkWrap: shrinkWrap,
      physics: physics,
      isVi: isVi,
      padding: EdgeInsets.fromLTRB(
        pagePad,
        KineticTokens.spaceXS,
        pagePad,
        KineticTokens.scrollBottomPaddingOf(context),
      ),
      children: [
        for (var group = 0; group < 3; group++) ...[
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: KineticSkeletonBox(width: 128, height: 14),
          ),
          const SizedBox(height: KineticTokens.spaceXS),
          KineticSkeletonCard(
            padding: const EdgeInsets.all(KineticTokens.spaceSM),
            borderRadius: KineticTokens.radiusInsetGrouped,
            child: Column(
              children: [
                for (var row = 0; row < 3; row++) ...[
                  _buildRow(),
                  if (row < 2) const SizedBox(height: 10),
                ],
              ],
            ),
          ),
          if (group < 2) const SizedBox(height: KineticTokens.spaceMD),
        ],
      ],
    );
  }
}
