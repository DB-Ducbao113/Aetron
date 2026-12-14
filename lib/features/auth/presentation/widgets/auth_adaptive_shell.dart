import 'dart:math' as math;

import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_header.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_language_toggle.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/widgets.dart';

class AuthAdaptiveShell extends StatelessWidget {
  const AuthAdaptiveShell({
    super.key,
    required this.title,
    required this.child,
    this.eyebrow,
    this.subtitle,
    this.leadingAction,
    this.centerContent = false,
    this.scrollController,
  });

  final String title;
  final Widget child;
  final String? eyebrow;
  final String? subtitle;
  final Widget? leadingAction;
  final bool centerContent;
  final ScrollController? scrollController;

  static const double _shortViewportHeight = 720.0;

  Widget _buildScrollableCard({
    required double leftPad,
    required double rightPad,
    required double topPad,
    required double bottomPad,
    required bool shouldCenter,
    Widget? inlineHeader,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rawMin = constraints.maxHeight - topPad - bottomPad;
        final minHeight = shouldCenter ? math.max(0.0, rawMin) : 0.0;
        final constrainedCard = ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: KineticTokens.sheetMaxWidthDuoPane,
          ),
          child: child,
        );
        final aligned = Align(
          key: const ValueKey<String>('auth-adaptive-form-slot'),
          alignment: shouldCenter ? Alignment.center : Alignment.topCenter,
          child: constrainedCard,
        );
        return SingleChildScrollView(
          controller: scrollController,
          primary: false,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(leftPad, topPad, rightPad, bottomPad),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: shouldCenter
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (inlineHeader != null)
                  Padding(
                    key: const ValueKey<String>('auth-adaptive-inline-header'),
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: inlineHeader,
                  ),
                aligned,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSplitPrimaryPane(double hPad, double bottomInset) {
    final topLeading = _leadingOrSpacer(leadingAction);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 12.0, hPad, 0.0),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: topLeading,
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final minHeight = math.max(
                0.0,
                constraints.maxHeight - bottomInset - 32.0,
              );
              return SingleChildScrollView(
                primary: false,
                padding: EdgeInsets.fromLTRB(
                  hPad + 8.0,
                  16.0,
                  hPad,
                  bottomInset + 24.0,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minHeight),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AuthHeader(
                      eyebrow: eyebrow,
                      title: title,
                      subtitle: subtitle,
                      isHeroPane: true,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _leadingOrSpacer(Widget? leading) {
    if (leading != null) {
      return leading;
    }
    return const SizedBox(height: KineticTokens.minTouchTarget);
  }

  Widget _buildSplitSecondaryPane(
    double hPad,
    double bottomInset,
    bool keyboardOpen,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 12.0, hPad, 8.0),
          child: const Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AuthLanguageToggle(),
          ),
        ),
        Expanded(
          child: _buildScrollableCard(
            leftPad: hPad,
            rightPad: hPad,
            topPad: 12.0,
            bottomPad: bottomInset + 24.0,
            shouldCenter: centerContent && !keyboardOpen,
          ),
        ),
      ],
    );
  }

  Widget _buildCompactBody(
    BuildContext context,
    double hPad,
    double bottomInset,
    bool isCompactVertical,
    bool keyboardOpen,
  ) {
    final inlineHeader = isCompactVertical
        ? AuthHeader(
            eyebrow: eyebrow,
            title: title,
            subtitle: subtitle,
            showLanguageToggle: false,
            showBrandMark: leadingAction != null,
            horizontalPadding: 0.0,
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthHeader(
          eyebrow: eyebrow,
          title: title,
          subtitle: subtitle,
          leadingAction: leadingAction,
          compactUtilityOnly: isCompactVertical,
          horizontalPadding: hPad,
        ),
        const KineticHairline(),
        Expanded(
          child: _buildScrollableCard(
            leftPad: hPad,
            rightPad: hPad,
            topPad: 16.0,
            bottomPad: bottomInset + 24.0,
            shouldCenter: centerContent && !isCompactVertical && !keyboardOpen,
            inlineHeader: inlineHeader,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final size = MediaQuery.sizeOf(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0.0;
    final hPad = KineticTokens.horizontalPagePaddingOf(context);
    final isCompactVertical =
        size.height < _shortViewportHeight || keyboardOpen;
    final compactBody = _buildCompactBody(
      context,
      hPad,
      bottomInset,
      isCompactVertical,
      keyboardOpen,
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        showBottomScrim: false,
        child: KineticAdaptiveSplitPane(
          spacing: KineticTokens.spaceMD,
          primary: _buildSplitPrimaryPane(hPad, bottomInset),
          secondary: _buildSplitSecondaryPane(hPad, bottomInset, keyboardOpen),
          compactChild: compactBody,
        ),
      ),
    );
  }
}
