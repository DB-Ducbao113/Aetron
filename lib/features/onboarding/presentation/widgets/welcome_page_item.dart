import 'dart:math' as math;

import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_copy_card.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_hero_painter.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_page_data.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_stat_strip.dart';
import 'package:flutter/widgets.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';

class WelcomePageItem extends StatelessWidget {
  const WelcomePageItem({
    super.key,
    required this.data,
    required this.animation,
    required this.includeHero,
    required this.isLastPage,
    required this.horizontalPadding,
  });

  final WelcomePageData data;
  final Animation<double> animation;
  final bool includeHero;
  final bool isLastPage;
  final double horizontalPadding;

  double _resolveHeroHeight(double maxHeight) {
    if (!maxHeight.isFinite || maxHeight <= 0.0) {
      return 140.0;
    }
    if (maxHeight < 340.0) {
      return (maxHeight * 0.28).clamp(88.0, 118.0);
    }
    if (maxHeight < 480.0) {
      return (maxHeight * 0.30).clamp(120.0, 172.0);
    }
    return (maxHeight * 0.36).clamp(172.0, 296.0);
  }

  @override
  Widget build(BuildContext context) {
    final footer = isLastPage ? const WelcomeStatStrip() : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHeight = constraints.maxHeight;
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final title = TextPainter(
          text: TextSpan(
            text: data.titlePrefix + data.titleAccent + data.titleSuffix,
            style: welcomeTitleStyle(context.kinetic),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final availableInset = math.max(
          0.0,
          (maxWidth - title.minIntrinsicWidth - 2.0) / 2.0,
        );
        title.dispose();
        final innerInset = math.min(
          KineticTokens.spaceMD,
          availableInset / 2.0,
        );
        final outerInset = math.min(
          horizontalPadding,
          math.max(0.0, availableInset - innerInset),
        );
        final card = WelcomeCopyCard(
          data: data,
          footer: footer,
          horizontalInset: innerInset,
        );

        final safeMinHeight = maxHeight.isFinite
            ? math.max(0.0, maxHeight - 16.0)
            : 0.0;
        if (!includeHero) {
          return SingleChildScrollView(
            primary: false,
            padding: EdgeInsets.symmetric(
              horizontal: outerInset,
              vertical: 8.0,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: safeMinHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460.0),
                  child: card,
                ),
              ),
            ),
          );
        }
        final heroHeight = _resolveHeroHeight(maxHeight);
        return SingleChildScrollView(
          primary: false,
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WelcomeHeroView(
                data: data,
                height: heroHeight,
                animation: animation,
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: outerInset),
                child: card,
              ),
            ],
          ),
        );
      },
    );
  }
}
