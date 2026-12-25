import 'package:flutter/widgets.dart';

@immutable
class NativeAccessibilityState {
  const NativeAccessibilityState({
    this.reduceTransparency = false,
    this.darkerSystemColors = false,
    this.reduceMotion = false,
    this.differentiateWithoutColor = false,
    this.onOffSwitchLabels = false,
    this.buttonShapesEnabled = false,
    this.boldText = false,
  });

  final bool reduceTransparency;
  final bool darkerSystemColors;
  final bool reduceMotion;
  final bool differentiateWithoutColor;
  final bool onOffSwitchLabels;
  final bool buttonShapesEnabled;
  final bool boldText;

  factory NativeAccessibilityState.fromMap(Object? raw) {
    if (raw is! Map) {
      return const NativeAccessibilityState();
    }
    return NativeAccessibilityState(
      reduceTransparency: raw['reduceTransparency'] == true,
      darkerSystemColors: raw['darkerSystemColors'] == true,
      reduceMotion: raw['reduceMotion'] == true,
      differentiateWithoutColor: raw['differentiateWithoutColor'] == true,
      onOffSwitchLabels: raw['onOffSwitchLabels'] == true,
      buttonShapesEnabled: raw['buttonShapesEnabled'] == true,
      boldText: raw['boldText'] == true,
    );
  }

  NativeAccessibilityState copyWith({
    bool? reduceTransparency,
    bool? darkerSystemColors,
    bool? reduceMotion,
    bool? differentiateWithoutColor,
    bool? onOffSwitchLabels,
    bool? buttonShapesEnabled,
    bool? boldText,
  }) => NativeAccessibilityState(
    reduceTransparency: reduceTransparency ?? this.reduceTransparency,
    darkerSystemColors: darkerSystemColors ?? this.darkerSystemColors,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    differentiateWithoutColor:
        differentiateWithoutColor ?? this.differentiateWithoutColor,
    onOffSwitchLabels: onOffSwitchLabels ?? this.onOffSwitchLabels,
    buttonShapesEnabled: buttonShapesEnabled ?? this.buttonShapesEnabled,
    boldText: boldText ?? this.boldText,
  );

  @override
  bool operator ==(Object other) =>
      other is NativeAccessibilityState &&
      other.reduceTransparency == reduceTransparency &&
      other.darkerSystemColors == darkerSystemColors &&
      other.reduceMotion == reduceMotion &&
      other.differentiateWithoutColor == differentiateWithoutColor &&
      other.onOffSwitchLabels == onOffSwitchLabels &&
      other.buttonShapesEnabled == buttonShapesEnabled &&
      other.boldText == boldText;

  @override
  int get hashCode => Object.hash(
    reduceTransparency,
    darkerSystemColors,
    reduceMotion,
    differentiateWithoutColor,
    onOffSwitchLabels,
    buttonShapesEnabled,
    boldText,
  );
}

class NativeAccessibilityScope
    extends InheritedNotifier<ValueNotifier<NativeAccessibilityState>> {
  const NativeAccessibilityScope({
    super.key,
    required ValueNotifier<NativeAccessibilityState> super.notifier,
    required super.child,
  });

  static NativeAccessibilityState? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<NativeAccessibilityScope>()
      ?.notifier
      ?.value;
}

class NativeLiquidGlassScope extends InheritedWidget {
  const NativeLiquidGlassScope({
    super.key,
    required this.enabled,
    required super.child,
  });

  final bool enabled;

  static bool? maybeEnabledOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<NativeLiquidGlassScope>()
      ?.enabled;

  @override
  bool updateShouldNotify(NativeLiquidGlassScope oldWidget) =>
      enabled != oldWidget.enabled;
}

class GlassSurfaceScope extends InheritedWidget {
  const GlassSurfaceScope({
    super.key,
    required this.insideGlass,
    required super.child,
  });

  final bool insideGlass;

  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<GlassSurfaceScope>()
          ?.insideGlass ??
      false;

  static bool isInsideGlass(BuildContext context) => of(context);

  @override
  bool updateShouldNotify(GlassSurfaceScope oldWidget) =>
      insideGlass != oldWidget.insideGlass;
}
