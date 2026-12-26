import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_shimmer_host.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_primitives.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_views.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/material.dart';

class KineticAchievementsSkeletonView extends StatelessWidget {
  const KineticAchievementsSkeletonView({
    super.key,
    this.shrinkWrap = false,
    this.physics,
    this.isVi,
    this.semanticsLabel,
    this.topPadding,
  });

  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final bool? isVi;
  final String? semanticsLabel;
  final double? topPadding;

  @override
  Widget build(BuildContext context) {
    final pagePad = KineticTokens.horizontalPagePaddingOf(context);
    final resolvedTop =
        topPadding ??
        (MediaQuery.paddingOf(context).top + KineticTokens.spaceMD);
    return KineticSkeletonScreenShell(
      shrinkWrap: shrinkWrap,
      physics: physics,
      isVi: isVi,
      semanticsLabel: semanticsLabel,
      padding: EdgeInsets.fromLTRB(
        pagePad,
        resolvedTop,
        pagePad,
        KineticTokens.scrollBottomPaddingOf(context),
      ),
      children: [
        const Row(
          children: [
            KineticSkeletonCircle(size: 38),
            SizedBox(width: KineticTokens.spaceSM),
            Expanded(child: KineticSkeletonBox(height: 22)),
            SizedBox(width: KineticTokens.spaceSM),
            KineticSkeletonBox(
              width: 56,
              height: 28,
              borderRadius: KineticTokens.radiusPill,
            ),
          ],
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        const KineticSkeletonCard(
          borderRadius: KineticTokens.radiusHero,
          padding: EdgeInsets.all(KineticTokens.spaceMD),
          child: Row(
            children: [
              KineticSkeletonCircle(size: 64),
              SizedBox(width: KineticTokens.spaceMD),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KineticSkeletonBox(width: 120, height: 18),
                    SizedBox(height: 8),
                    KineticSkeletonBox(
                      height: 10,
                      borderRadius: KineticTokens.radiusPill,
                    ),
                    SizedBox(height: 10),
                    KineticSkeletonBox(width: 96, height: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: KineticTokens.spaceSM),
        const KineticSkeletonCard(
          child: Row(
            children: [
              KineticSkeletonCircle(size: 40),
              SizedBox(width: KineticTokens.spaceSM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KineticSkeletonBox(width: 112, height: 14),
                    SizedBox(height: 6),
                    KineticSkeletonBox(height: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        skeletonBoxRow(
          count: 4,
          height: 32,
          radius: KineticTokens.radiusPill,
          gap: KineticTokens.spaceXS,
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        skeletonTwoByTwoGrid(height: 118, radius: KineticTokens.radiusLG),
      ],
    );
  }
}

class KineticGoalSkeletonView extends StatelessWidget {
  const KineticGoalSkeletonView({
    super.key,
    this.shrinkWrap = false,
    this.physics,
    this.isVi,
    this.semanticsLabel,
    this.topPadding,
    this.bottomPadding,
  });

  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final bool? isVi;
  final String? semanticsLabel;
  final double? topPadding;
  final double? bottomPadding;

  @override
  Widget build(BuildContext context) {
    final pagePad = KineticTokens.horizontalPagePaddingOf(context);
    final resolvedTop =
        topPadding ??
        (MediaQuery.paddingOf(context).top + KineticTokens.spaceMD);
    final resolvedBottom =
        bottomPadding ?? KineticTokens.scrollBottomPaddingOf(context);
    return KineticSkeletonScreenShell(
      shrinkWrap: shrinkWrap,
      physics: physics,
      isVi: isVi,
      semanticsLabel: semanticsLabel,
      padding: EdgeInsets.fromLTRB(
        pagePad,
        resolvedTop,
        pagePad,
        resolvedBottom,
      ),
      children: [
        skeletonBoxRow(
          count: 3,
          height: 44,
          radius: KineticTokens.radiusPill,
          gap: KineticTokens.spaceXS,
        ),
        const SizedBox(height: KineticTokens.spaceSM),
        const KineticSkeletonBox(
          height: 40,
          borderRadius: KineticTokens.radiusPill,
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        KineticSkeletonCard(
          borderRadius: KineticTokens.radiusHero,
          padding: const EdgeInsets.all(KineticTokens.spaceLG),
          child: Column(
            children: [
              const KineticSkeletonBox(width: 96, height: 14),
              const SizedBox(height: KineticTokens.spaceMD),
              const KineticSkeletonBox(
                width: 148,
                height: 48,
                borderRadius: KineticTokens.radiusMD,
              ),
              const SizedBox(height: KineticTokens.spaceMD),
              skeletonBoxRow(
                count: 2,
                height: 44,
                radius: KineticTokens.radiusPill,
                gap: KineticTokens.spaceSM,
              ),
            ],
          ),
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        KineticSkeletonCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KineticSkeletonBox(width: 108, height: 14),
              const SizedBox(height: KineticTokens.spaceSM),
              skeletonBoxRow(
                count: 4,
                height: 36,
                radius: KineticTokens.radiusPill,
                gap: KineticTokens.spaceXS,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class KineticWorkoutSummarySkeletonView extends StatelessWidget {
  const KineticWorkoutSummarySkeletonView({
    super.key,
    this.shrinkWrap = false,
    this.physics,
    this.isVi,
    this.semanticsLabel,
    this.topPadding,
  });

  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final bool? isVi;
  final String? semanticsLabel;
  final double? topPadding;

  @override
  Widget build(BuildContext context) {
    final pagePad = KineticTokens.horizontalPagePaddingOf(context);
    final resolvedTop =
        topPadding ??
        (MediaQuery.paddingOf(context).top + KineticTokens.spaceMD);
    return KineticSkeletonScreenShell(
      shrinkWrap: shrinkWrap,
      physics: physics,
      isVi: isVi,
      semanticsLabel: semanticsLabel,
      padding: EdgeInsets.fromLTRB(
        pagePad,
        resolvedTop,
        pagePad,
        KineticTokens.scrollBottomPaddingOf(context),
      ),
      children: [
        const KineticSkeletonBox(
          height: 204,
          borderRadius: KineticTokens.radiusHero,
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        const Row(
          children: [
            Expanded(child: KineticSkeletonBox(height: 22)),
            SizedBox(width: KineticTokens.spaceXL),
            KineticSkeletonBox(
              width: 72,
              height: 24,
              borderRadius: KineticTokens.radiusPill,
            ),
          ],
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        const Align(
          alignment: AlignmentDirectional.centerStart,
          child: KineticSkeletonBox(width: 144, height: 13),
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        skeletonBoxRow(
          count: 3,
          height: 76,
          radius: KineticTokens.radiusLG,
          gap: 10,
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        KineticSkeletonCard(child: skeletonTwoByTwoGrid(height: 58)),
        const SizedBox(height: KineticTokens.spaceMD),
        skeletonBoxRow(
          count: 2,
          height: KineticTokens.buttonHeight,
          radius: KineticTokens.radiusPill,
          gap: KineticTokens.spaceSM,
        ),
      ],
    );
  }
}

class KineticWelcomeSkeletonView extends StatelessWidget {
  const KineticWelcomeSkeletonView({super.key, this.isVi, this.semanticsLabel});

  final bool? isVi;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    if (isVi == null &&
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
            null) {
      return Consumer(
        builder: (context, ref, _) =>
            _build(context, ref.watch(appLanguageProvider) == AppLanguage.vi),
      );
    }
    return _build(
      context,
      isVi ?? (Localizations.maybeLocaleOf(context)?.languageCode == 'vi'),
    );
  }

  Widget _build(BuildContext context, bool vietnamese) {
    final pagePad = KineticTokens.horizontalPagePaddingOf(context);
    final label =
        semanticsLabel ??
        (vietnamese ? 'Đang tải nội dung' : 'Loading content');
    return Semantics(
      label: label,
      liveRegion: true,
      excludeSemantics: true,
      child: KineticShimmerHost(
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: pagePad,
              vertical: KineticTokens.spaceLG,
            ),
            child: const Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: KineticSkeletonBox(
                    width: 56,
                    height: 28,
                    borderRadius: KineticTokens.radiusPill,
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: NeverScrollableScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          KineticSkeletonCircle(size: 132),
                          SizedBox(height: KineticTokens.spaceXL),
                          KineticSkeletonBox(width: 210, height: 24),
                          SizedBox(height: KineticTokens.spaceSM),
                          KineticSkeletonBox(width: 248, height: 14),
                          SizedBox(height: KineticTokens.spaceXS),
                          KineticSkeletonBox(width: 184, height: 14),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(height: KineticTokens.spaceMD),
                KineticSkeletonBox(
                  width: 84,
                  height: 8,
                  borderRadius: KineticTokens.radiusPill,
                ),
                SizedBox(height: KineticTokens.spaceMD),
                KineticSkeletonBox(
                  height: KineticTokens.buttonHeightHero,
                  borderRadius: KineticTokens.radiusPill,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class KineticSetupFlowSkeletonView extends StatelessWidget {
  const KineticSetupFlowSkeletonView({
    super.key,
    this.isVi,
    this.semanticsLabel,
  });

  final bool? isVi;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    if (isVi == null &&
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
            null) {
      return Consumer(
        builder: (context, ref, _) =>
            _build(context, ref.watch(appLanguageProvider) == AppLanguage.vi),
      );
    }
    return _build(
      context,
      isVi ?? (Localizations.maybeLocaleOf(context)?.languageCode == 'vi'),
    );
  }

  Widget _build(BuildContext context, bool vietnamese) {
    final pagePad = KineticTokens.horizontalPagePaddingOf(context);
    final label =
        semanticsLabel ??
        (vietnamese ? 'Đang chuẩn bị hồ sơ' : 'Preparing profile');
    return Semantics(
      label: label,
      liveRegion: true,
      excludeSemantics: true,
      child: KineticShimmerHost(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(pagePad),
              child: const KineticSkeletonCard(
                borderRadius: KineticTokens.radiusXXL,
                padding: EdgeInsets.all(KineticTokens.spaceLG),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: KineticSkeletonBox(width: 152, height: 22),
                    ),
                    SizedBox(height: KineticTokens.spaceXS),
                    KineticSkeletonBox(height: 13),
                    SizedBox(height: KineticTokens.spaceLG),
                    KineticSkeletonBox(
                      height: 52,
                      borderRadius: KineticTokens.radiusLG,
                    ),
                    SizedBox(height: KineticTokens.spaceMD),
                    KineticSkeletonBox(
                      height: KineticTokens.buttonHeightHero,
                      borderRadius: KineticTokens.radiusPill,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
