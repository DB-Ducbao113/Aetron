import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_shimmer_host.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_primitives.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Widget skeletonBoxRow({
  required int count,
  required double height,
  double radius = KineticTokens.radiusMD,
  double gap = KineticTokens.spaceSM,
}) => Row(
  children: [
    for (var i = 0; i < count; i++) ...[
      Expanded(
        child: KineticSkeletonBox(height: height, borderRadius: radius),
      ),
      if (i < count - 1) SizedBox(width: gap),
    ],
  ],
);

Widget skeletonTwoByTwoGrid({
  required double height,
  double radius = KineticTokens.radiusMD,
  double gap = KineticTokens.spaceSM,
}) => Column(
  children: [
    skeletonBoxRow(count: 2, height: height, radius: radius, gap: gap),
    SizedBox(height: gap),
    skeletonBoxRow(count: 2, height: height, radius: radius, gap: gap),
  ],
);

class KineticSkeletonScreenShell extends StatelessWidget {
  const KineticSkeletonScreenShell({
    super.key,
    required this.children,
    this.shrinkWrap = false,
    this.physics,
    this.isVi,
    this.semanticsLabel,
    this.padding,
  });

  final List<Widget> children;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final bool? isVi;
  final String? semanticsLabel;
  final EdgeInsetsGeometry? padding;

  Widget _buildShell(BuildContext context, bool vietnamese) {
    final pagePad = KineticTokens.horizontalPagePaddingOf(context);
    final resolvedPadding =
        padding ??
        EdgeInsets.fromLTRB(
          pagePad,
          KineticTokens.spaceMD,
          pagePad,
          KineticTokens.scrollBottomPaddingOf(context),
        );
    final label =
        semanticsLabel ??
        (vietnamese ? 'Đang tải nội dung' : 'Loading content');
    return Semantics(
      label: label,
      liveRegion: true,
      excludeSemantics: true,
      child: KineticShimmerHost(
        child: ListView(
          shrinkWrap: shrinkWrap,
          physics: physics ?? const AlwaysScrollableScrollPhysics(),
          padding: resolvedPadding,
          children: children,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isVi != null) {
      return _buildShell(context, isVi!);
    }
    final hasScope =
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
        null;
    if (hasScope) {
      return Consumer(
        builder: (context, ref, _) => _buildShell(
          context,
          ref.watch(appLanguageProvider) == AppLanguage.vi,
        ),
      );
    }
    final localeVi = Localizations.maybeLocaleOf(context)?.languageCode == 'vi';
    return _buildShell(context, localeVi);
  }
}

class KineticHomeSkeletonView extends StatelessWidget {
  const KineticHomeSkeletonView({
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
    padding: EdgeInsets.fromLTRB(
      KineticTokens.horizontalPagePaddingOf(context),
      MediaQuery.paddingOf(context).top + KineticTokens.spaceMD,
      KineticTokens.horizontalPagePaddingOf(context),
      KineticTokens.scrollBottomPaddingOf(context),
    ),
    children: [
      const Row(
        children: [
          KineticSkeletonCircle(size: 44),
          SizedBox(width: KineticTokens.spaceSM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KineticSkeletonBox(width: 112, height: 12),
                SizedBox(height: 6),
                KineticSkeletonBox(width: 148, height: 18),
              ],
            ),
          ),
          SizedBox(width: KineticTokens.spaceXS),
          KineticSkeletonCircle(size: 38),
        ],
      ),
      const SizedBox(height: KineticTokens.spaceMD),
      KineticSkeletonCard(
        borderRadius: KineticTokens.radiusHero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Expanded(child: KineticSkeletonBox(height: 16)),
                SizedBox(width: KineticTokens.spaceXL),
                KineticSkeletonBox(width: 64, height: 16),
              ],
            ),
            const SizedBox(height: KineticTokens.spaceSM),
            const KineticSkeletonBox(
              height: 10,
              borderRadius: KineticTokens.radiusPill,
            ),
            const SizedBox(height: KineticTokens.spaceMD),
            skeletonBoxRow(
              count: 7,
              height: 28,
              radius: KineticTokens.radiusSM,
              gap: 6,
            ),
          ],
        ),
      ),
      const SizedBox(height: KineticTokens.spaceMD),
      KineticSkeletonCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const KineticSkeletonBox(
              height: 148,
              borderRadius: KineticTokens.radiusCard,
            ),
            Padding(
              padding: const EdgeInsets.all(KineticTokens.spaceMD),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Expanded(child: KineticSkeletonBox(height: 18)),
                      SizedBox(width: KineticTokens.spaceXL),
                      KineticSkeletonBox(width: 64, height: 14),
                    ],
                  ),
                  const SizedBox(height: KineticTokens.spaceSM),
                  skeletonBoxRow(count: 3, height: 36, gap: 8),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: KineticTokens.spaceMD),
      const Row(
        children: [
          Expanded(child: KineticSkeletonCard(height: 112)),
          SizedBox(width: KineticTokens.spaceSM),
          Expanded(child: KineticSkeletonCard(height: 112)),
        ],
      ),
    ],
  );
}

class KineticAnalyticsSkeletonView extends StatelessWidget {
  const KineticAnalyticsSkeletonView({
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
          KineticSkeletonBox(width: 140, height: 26),
          Spacer(),
          KineticSkeletonCircle(size: 36),
        ],
      ),
      const SizedBox(height: KineticTokens.spaceSM),
      const KineticSkeletonBox(
        height: 44,
        borderRadius: KineticTokens.radiusPill,
      ),
      const SizedBox(height: KineticTokens.spaceMD),
      const KineticSkeletonCard(
        padding: EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KineticSkeletonBox(width: 168, height: 18),
            SizedBox(height: 10),
            KineticSkeletonBox(height: 14),
            SizedBox(height: KineticTokens.spaceMD),
            KineticSkeletonBox(
              height: 56,
              borderRadius: KineticTokens.radiusMD,
            ),
          ],
        ),
      ),
      const SizedBox(height: KineticTokens.spaceMD),
      skeletonTwoByTwoGrid(height: 88, radius: KineticTokens.radiusLG),
      const SizedBox(height: KineticTokens.spaceMD),
      const KineticSkeletonCard(
        padding: EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KineticSkeletonBox(width: 150, height: 16),
            SizedBox(height: KineticTokens.spaceMD),
            KineticSkeletonBox(
              height: 112,
              borderRadius: KineticTokens.radiusMD,
            ),
          ],
        ),
      ),
    ],
  );
}
