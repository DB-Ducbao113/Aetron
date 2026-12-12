import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

Route<T> buildKineticAdaptiveRoute<T>(
  BuildContext context,
  WidgetBuilder builder, {
  RouteSettings? settings,
  bool fullscreenDialog = false,
}) {
  final platform = Theme.of(context).platform;
  if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
    return CupertinoPageRoute<T>(
      builder: builder,
      settings: settings,
      fullscreenDialog: fullscreenDialog,
    );
  }
  return PageRouteBuilder<T>(
    settings: settings,
    fullscreenDialog: fullscreenDialog,
    pageBuilder: (routeContext, _, _) => builder(routeContext),
    transitionDuration: KineticTokens.animNormal,
    reverseTransitionDuration: KineticTokens.animFast,
    transitionsBuilder: (routeContext, animation, _, child) {
      if (KineticTokens.reduceMotionOf(routeContext)) {
        return child;
      }
      return FadeTransition(
        opacity: CurveTween(
          curve: KineticTokens.motionPageCurve,
        ).animate(animation),
        child: child,
      );
    },
  );
}

const PageTransitionsTheme kineticPageTransitionsTheme = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: KineticPageTransition(),
    TargetPlatform.iOS: KineticIOSPageTransition(),
    TargetPlatform.macOS: KineticPageTransition(),
    TargetPlatform.linux: KineticPageTransition(),
    TargetPlatform.windows: KineticPageTransition(),
    TargetPlatform.fuchsia: KineticPageTransition(),
  },
);

class KineticPageTransition extends PageTransitionsBuilder {
  const KineticPageTransition();

  static final Animatable<double> _fadeTween = CurveTween(
    curve: KineticTokens.motionPageCurve,
  );

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (KineticTokens.reduceMotionOf(context)) {
      return child;
    }
    return FadeTransition(opacity: animation.drive(_fadeTween), child: child);
  }
}

class KineticIOSPageTransition extends CupertinoPageTransitionsBuilder {
  const KineticIOSPageTransition();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (KineticTokens.reduceMotionOf(context)) {
      return child;
    }
    return super.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
