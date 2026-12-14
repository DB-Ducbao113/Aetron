import 'package:fitness_exercise_application/shared/kinetic/kinetic_sheet_drag_host.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

Future<T?> showKineticSheetRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required Color barrierColor,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useSafeArea = false,
  String? barrierLabel,
}) {
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  final resolvedLabel =
      barrierLabel ??
      Localizations.of<MaterialLocalizations>(
        context,
        MaterialLocalizations,
      )?.modalBarrierDismissLabel ??
      'Dismiss';
  return Navigator.of(context).push<T>(
    _KineticSheetRoute<T>(
      builder: builder,
      sheetBarrierColor: barrierColor,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      useSafeArea: useSafeArea,
      reduceMotion: reduceMotion,
      resolvedBarrierLabel: resolvedLabel,
    ),
  );
}

class _KineticSheetRoute<T> extends PopupRoute<T> {
  _KineticSheetRoute({
    required this.builder,
    required this.sheetBarrierColor,
    required this.isDismissible,
    required this.enableDrag,
    required this.useSafeArea,
    required this.reduceMotion,
    required this.resolvedBarrierLabel,
  });

  static final Animatable<Offset> _enterSlideTween = Tween<Offset>(
    begin: const Offset(0.0, 1.0),
    end: Offset.zero,
  ).chain(CurveTween(curve: const Cubic(0.22, 1.0, 0.36, 1.0)));

  static final Animatable<Offset> _exitSlideTween = Tween<Offset>(
    begin: const Offset(0.0, 1.0),
    end: Offset.zero,
  ).chain(CurveTween(curve: const Cubic(0.32, 0.72, 0.0, 1.0)));

  final WidgetBuilder builder;
  final Color sheetBarrierColor;
  final bool isDismissible;
  final bool enableDrag;
  final bool useSafeArea;
  final bool reduceMotion;
  final String resolvedBarrierLabel;

  @override
  Color get barrierColor => sheetBarrierColor;

  @override
  bool get barrierDismissible => isDismissible;

  @override
  String get barrierLabel => resolvedBarrierLabel;

  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 360);

  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 260);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final content = KineticSheetDragHost(
      enableDrag: enableDrag,
      isDismissible: isDismissible,
      reduceMotion: reduceMotion,
      child: Material(
        type: MaterialType.transparency,
        child: Builder(builder: builder),
      ),
    );
    final wrapped = useSafeArea
        ? SafeArea(bottom: false, child: content)
        : content;
    return Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(width: double.infinity, child: wrapped),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduceMotion) {
      return child;
    }
    final tween = animation.status == AnimationStatus.reverse
        ? _exitSlideTween
        : _enterSlideTween;
    return SlideTransition(position: animation.drive(tween), child: child);
  }
}
