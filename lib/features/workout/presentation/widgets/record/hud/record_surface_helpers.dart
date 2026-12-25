import 'dart:async';

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

Widget buildRecordMapSurface({
  required double radius,
  required Color backgroundColor,
  required Color borderColor,
  required bool highContrast,
  required bool opaque,
  required EdgeInsetsGeometry padding,
  required Widget child,
  double sigma = KineticTokens.blurPill,
  List<BoxShadow>? shadows,
  bool emphasis = false,
}) {
  if (opaque) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: backgroundColor,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: borderColor, width: highContrast ? 1.5 : 1.0),
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
  return KineticGlassSurface(
    borderRadius: radius,
    sigma: sigma,
    backgroundColor: backgroundColor,
    borderColor: borderColor,
    shadows: shadows,
    emphasis: emphasis,
    padding: padding,
    child: child,
  );
}

bool popRecordRouteIfCurrent<T>(BuildContext context, [T? result]) {
  final navigator = Navigator.maybeOf(context);
  final route = ModalRoute.of(context);
  final canPop =
      navigator != null &&
      navigator.mounted &&
      (route?.isCurrent ?? false) &&
      navigator.canPop();
  if (!canPop) {
    return false;
  }
  navigator.pop<T>(result);
  return true;
}

void guardRecordAsync(Future<void> future, String tag) {
  unawaited(
    future.catchError((Object error) {
      if (kDebugMode) {
        debugPrint('[$tag] ${error.runtimeType}');
      }
    }),
  );
}

bool shouldStackRecordActions(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1.0) >= 1.35 ||
    MediaQuery.sizeOf(context).width < 340.0;

Future<void> openRecordSettingsSafely(
  Future<bool> Function() openSettings,
) async {
  try {
    await openSettings();
  } catch (error) {
    if (kDebugMode) {
      debugPrint('[RecordOpenSettings] ${error.runtimeType}');
    }
  }
}
