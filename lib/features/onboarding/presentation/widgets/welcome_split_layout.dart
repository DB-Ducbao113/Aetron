import 'dart:math' as math;

import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_language_toggle.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_hero_painter.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_page_data.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_page_dots.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_top_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

bool canHandleWelcomeShortcut(BuildContext context) {
  final focusedWidget = FocusManager.instance.primaryFocus?.context?.widget;
  final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
  return focusedWidget is! EditableText && isCurrent;
}

Map<ShortcutActivator, VoidCallback> buildWelcomeShortcuts(
  BuildContext context, {
  required VoidCallback onPrevious,
  required VoidCallback onNext,
  required VoidCallback onSkip,
}) {
  void run(VoidCallback action) {
    if (canHandleWelcomeShortcut(context)) {
      action();
    }
  }

  return <ShortcutActivator, VoidCallback>{
    const SingleActivator(LogicalKeyboardKey.arrowLeft): () => run(onPrevious),
    const SingleActivator(LogicalKeyboardKey.arrowRight): () => run(onNext),
    const SingleActivator(LogicalKeyboardKey.escape): () => run(onSkip),
  };
}

void logWelcomeError(String tag, Object error) {
  if (kDebugMode) {
    debugPrint('[WelcomeScreen] $tag: ${error.runtimeType}');
  }
}

class WelcomeBottomControls extends StatelessWidget {
  const WelcomeBottomControls({
    super.key,
    required this.isVi,
    required this.isLastPage,
    required this.currentPage,
    required this.isNavigating,
    required this.didNavigate,
    required this.leftPad,
    required this.rightPad,
    required this.bottomPad,
    required this.onNext,
    required this.onSelectPage,
  });

  final bool isVi;
  final bool isLastPage;
  final int currentPage;
  final bool isNavigating;
  final bool didNavigate;
  final double leftPad;
  final double rightPad;
  final double bottomPad;
  final VoidCallback onNext;
  final ValueChanged<int> onSelectPage;

  String _resolveLabel() {
    if (isLastPage) {
      return isVi ? 'Bắt đầu ngay' : 'Get started';
    }
    return isVi ? 'Tiếp tục' : 'Next';
  }

  @override
  Widget build(BuildContext context) {
    final iconName = isLastPage ? BladeIconName.check : BladeIconName.arrow;
    final enabled = !isNavigating && !didNavigate;

    return Padding(
      padding: EdgeInsets.fromLTRB(leftPad, 8.0, rightPad, bottomPad),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KineticButton(
                label: _resolveLabel(),
                icon: BladeIcon.iconDataFor(iconName),
                isLoading: isNavigating,
                height: KineticTokens.buttonHeightHero,
                onPressed: enabled ? onNext : null,
              ),
              const SizedBox(height: 6.0),
              WelcomePageDots(
                count: kWelcomePageCount,
                current: currentPage,
                isVi: isVi,
                enabled: enabled,
                onSelectPage: onSelectPage,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WelcomeSplitLayout extends StatelessWidget {
  const WelcomeSplitLayout({
    super.key,
    required this.activePage,
    required this.animation,
    required this.pageView,
    required this.bottomControls,
    required this.isVi,
    required this.canGoBack,
    required this.isProcessing,
    required this.horizontalPadding,
    required this.bottomInset,
    required this.onBack,
    required this.onSkip,
    this.isTabletop = false,
  });

  final WelcomePageData activePage;
  final Animation<double> animation;
  final Widget pageView;
  final Widget bottomControls;
  final bool isVi;
  final bool canGoBack;
  final bool isProcessing;
  final double horizontalPadding;
  final double bottomInset;
  final VoidCallback onBack;
  final VoidCallback onSkip;
  final bool isTabletop;

  Widget _buildTrailingActions() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AuthLanguageToggle(),
        const SizedBox(width: 6.0),
        Flexible(
          child: WelcomeSkipButton(
            isVi: isVi,
            isProcessing: isProcessing,
            onSkip: onSkip,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final headerPadding = EdgeInsets.fromLTRB(
      horizontalPadding,
      10.0,
      horizontalPadding,
      6.0,
    );
    final heroBottomPadding = isTabletop ? 8.0 : bottomInset + 16.0;
    final primaryPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: headerPadding,
          child: Row(
            children: [
              if (canGoBack) ...[
                WelcomeBackButton(
                  isVi: isVi,
                  isProcessing: isProcessing,
                  onBack: onBack,
                ),
                const SizedBox(width: 8.0),
              ],
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: WelcomeBrandBadge(
                    condensed: false,
                    canGoBack: canGoBack,
                  ),
                ),
              ),
              if (isTabletop) ...[
                const SizedBox(width: 8.0),
                _buildTrailingActions(),
              ],
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8.0,
              horizontalPadding,
              heroBottomPadding,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = math.min(
                  constraints.maxWidth,
                  constraints.maxHeight,
                );
                final heroSide = side.isFinite
                    ? math.max(0.0, math.min(side, 380.0))
                    : 280.0;
                return Center(
                  child: SizedBox.square(
                    dimension: heroSide,
                    child: WelcomeHeroView(
                      data: activePage,
                      height: heroSide,
                      animation: animation,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );

    final secondaryPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isTabletop)
          Padding(
            padding: headerPadding,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: _buildTrailingActions(),
            ),
          ),
        Expanded(child: pageView),
        bottomControls,
      ],
    );

    return KineticAdaptiveSplitPane(
      spacing: KineticTokens.spaceMD,
      primary: primaryPane,
      secondary: secondaryPane,
    );
  }
}

class WelcomeCompactLayout extends StatelessWidget {
  const WelcomeCompactLayout({
    super.key,
    required this.pageView,
    required this.bottomControls,
    required this.isVi,
    required this.canGoBack,
    required this.isProcessing,
    required this.horizontalPadding,
    required this.onBack,
    required this.onSkip,
  });

  final Widget pageView;
  final Widget bottomControls;
  final bool isVi;
  final bool canGoBack;
  final bool isProcessing;
  final double horizontalPadding;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WelcomeTopBar(
          isVi: isVi,
          canGoBack: canGoBack,
          isProcessing: isProcessing,
          horizontalPadding: horizontalPadding,
          onBack: onBack,
          onSkip: onSkip,
        ),
        Expanded(child: pageView),
        bottomControls,
      ],
    );
  }
}
