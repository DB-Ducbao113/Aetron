import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_primitives.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_views.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/material.dart';

class KineticCalendarSkeletonView extends StatelessWidget {
  const KineticCalendarSkeletonView({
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
      const Row(
        children: [
          KineticSkeletonBox(width: 160, height: 26),
          Spacer(),
          KineticSkeletonBox(
            width: 52,
            height: 26,
            borderRadius: KineticTokens.radiusPill,
          ),
        ],
      ),
      const SizedBox(height: KineticTokens.spaceSM),
      skeletonBoxRow(
        count: 4,
        height: 36,
        radius: KineticTokens.radiusPill,
        gap: KineticTokens.spaceXS,
      ),
      const SizedBox(height: 10),
      const KineticSkeletonBox(
        height: 44,
        borderRadius: KineticTokens.radiusPill,
      ),
      const SizedBox(height: KineticTokens.spaceSM),
      KineticSkeletonCard(child: skeletonTwoByTwoGrid(height: 58)),
      const SizedBox(height: KineticTokens.spaceMD),
      for (var i = 0; i < 3; i++) ...[
        const KineticSkeletonCard(
          child: Row(
            children: [
              KineticSkeletonBox(
                width: 44,
                height: 44,
                borderRadius: KineticTokens.radiusMD,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KineticSkeletonBox(width: 120, height: 16),
                    SizedBox(height: 8),
                    KineticSkeletonBox(height: 12),
                  ],
                ),
              ),
              SizedBox(width: 12),
              KineticSkeletonBox(width: 52, height: 22),
            ],
          ),
        ),
        if (i < 2) const SizedBox(height: KineticTokens.spaceSM),
      ],
    ],
  );
}

class KineticProfileSkeletonView extends StatelessWidget {
  const KineticProfileSkeletonView({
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
      const Row(
        children: [
          KineticSkeletonBox(width: 136, height: 26),
          Spacer(),
          KineticSkeletonCircle(size: 44),
        ],
      ),
      const SizedBox(height: KineticTokens.spaceMD),
      const KineticSkeletonCard(
        padding: EdgeInsets.all(18),
        child: Row(
          children: [
            KineticSkeletonCircle(size: 72),
            SizedBox(width: KineticTokens.spaceMD),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KineticSkeletonBox(width: 128, height: 20),
                  SizedBox(height: 8),
                  KineticSkeletonBox(width: 96, height: 12),
                  SizedBox(height: 10),
                  KineticSkeletonBox(width: 112, height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: KineticTokens.spaceSM),
      KineticSkeletonCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const KineticSkeletonBox(width: 132, height: 16),
            const SizedBox(height: KineticTokens.spaceMD),
            skeletonTwoByTwoGrid(height: 60),
          ],
        ),
      ),
      const SizedBox(height: KineticTokens.spaceMD),
      const Align(
        alignment: AlignmentDirectional.centerStart,
        child: KineticSkeletonBox(width: 124, height: 14),
      ),
      const SizedBox(height: 10),
      for (var i = 0; i < 3; i++) ...[
        const KineticSkeletonCard(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              KineticSkeletonBox(
                width: 36,
                height: 36,
                borderRadius: KineticTokens.radiusMD,
              ),
              SizedBox(width: 12),
              Expanded(child: KineticSkeletonBox(height: 16)),
              SizedBox(width: 12),
              KineticSkeletonCircle(size: 16),
            ],
          ),
        ),
        if (i < 2) const SizedBox(height: KineticTokens.spaceXS),
      ],
    ],
  );
}
