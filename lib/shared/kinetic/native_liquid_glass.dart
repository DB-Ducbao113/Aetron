import 'dart:async';

import 'package:fitness_exercise_application/shared/kinetic/kinetic_color_values.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_accessibility_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

export 'native_accessibility_scope.dart';
export 'native_glass_panel.dart';

abstract final class NativeLiquidGlass {
  static const _capabilities = MethodChannel('aetron/liquid_glass');
  static bool _available = false;

  static final ValueNotifier<NativeAccessibilityState> accessibilityNotifier =
      ValueNotifier<NativeAccessibilityState>(const NativeAccessibilityState());

  static bool get available => _available;

  static Future<Object?> _handleIncomingCall(MethodCall call) async {
    if (call.method == 'accessibilityChanged') {
      accessibilityNotifier.value = NativeAccessibilityState.fromMap(
        call.arguments,
      );
    }
    return null;
  }

  static Future<void> initialize() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    _capabilities.setMethodCallHandler(_handleIncomingCall);
    try {
      _available =
          await _capabilities
              .invokeMethod<bool>('isAvailable')
              .timeout(const Duration(seconds: 2)) ??
          false;
    } on Exception {
      _available = false;
    }
    if (kDebugMode) {
      debugPrint('[LiquidGlass] UIKit available: $_available');
    }
  }

  static Future<void> syncAccessibilityState() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      final raw = await _capabilities
          .invokeMethod<Object?>('getAccessibilityState')
          .timeout(const Duration(seconds: 2));
      if (raw is Map) {
        accessibilityNotifier.value = NativeAccessibilityState.fromMap(raw);
      }
    } on PlatformException catch (error) {
      if (kDebugMode) {
        debugPrint('[LiquidGlass] a11y sync: ${error.code}');
      }
    } on MissingPluginException {
      return;
    } on TimeoutException {
      return;
    }
  }

  static NativeAccessibilityState accessibilityOf(BuildContext context) =>
      NativeAccessibilityScope.maybeOf(context) ?? accessibilityNotifier.value;

  static bool reduceTransparencyOf(BuildContext context) =>
      accessibilityOf(context).reduceTransparency;

  static bool darkerSystemColorsOf(BuildContext context) =>
      accessibilityOf(context).darkerSystemColors;

  static bool increaseContrastOf(BuildContext context) =>
      (MediaQuery.maybeHighContrastOf(context) ?? false) ||
      darkerSystemColorsOf(context);

  static bool reduceMotionOf(BuildContext context) =>
      KineticTokens.reduceMotionOf(context) ||
      accessibilityOf(context).reduceMotion;

  static bool differentiateWithoutColorOf(BuildContext context) =>
      accessibilityOf(context).differentiateWithoutColor;

  static bool onOffSwitchLabelsOf(BuildContext context) =>
      accessibilityOf(context).onOffSwitchLabels;

  static bool buttonShapesEnabledOf(BuildContext context) =>
      accessibilityOf(context).buttonShapesEnabled;

  static bool boldTextOf(BuildContext context) =>
      (MediaQuery.maybeBoldTextOf(context) ?? false) ||
      accessibilityOf(context).boldText;

  static bool enabledOf(BuildContext context) {
    if (NativeLiquidGlassScope.maybeEnabledOf(context) == false ||
        GlassSurfaceScope.isInsideGlass(context)) {
      return false;
    }
    final a11y = accessibilityOf(context);
    return _available &&
        Theme.of(context).platform == TargetPlatform.iOS &&
        !increaseContrastOf(context) &&
        !a11y.reduceTransparency;
  }
}

Map<String, Object?> _cloneProperties(Map<String, Object?> source) {
  final copy = <String, Object?>{};
  for (final entry in source.entries) {
    final value = entry.value;
    copy[entry.key] = value is List ? List<Object?>.of(value) : value;
  }
  return copy;
}

bool _valuesEqual(Object? a, Object? b) {
  if (a is List && b is List) {
    return listEquals(a, b);
  }
  return a == b;
}

bool _propertiesEqual(Map<String, Object?> a, Map<String, Object?> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (final key in a.keys) {
    if (!b.containsKey(key) || !_valuesEqual(a[key], b[key])) {
      return false;
    }
  }
  return true;
}

class NativeGlassControl extends StatefulWidget {
  const NativeGlassControl({
    super.key,
    required this.properties,
    required this.onTap,
  });

  final Map<String, Object?> properties;
  final ValueChanged<int> onTap;

  @override
  State<NativeGlassControl> createState() => _NativeGlassControlState();
}

class _NativeGlassControlState extends State<NativeGlassControl> {
  MethodChannel? _channel;
  Map<String, Object?>? _sentProperties;

  void _created(int id) {
    if (!mounted) {
      return;
    }
    final channel = MethodChannel('aetron/liquid_glass/$id');
    _channel = channel;
    channel.setMethodCallHandler(_handleControlCall);
    final sent = _sentProperties;
    if (sent == null || !_propertiesEqual(sent, widget.properties)) {
      unawaited(_update());
    }
  }

  Future<Object?> _handleControlCall(MethodCall call) async {
    if (mounted && call.method == 'tap' && call.arguments is int) {
      widget.onTap(call.arguments as int);
    }
    return null;
  }

  Future<void> _update() async {
    final channel = _channel;
    if (channel == null) {
      return;
    }
    _sentProperties = _cloneProperties(widget.properties);
    try {
      await channel.invokeMethod<void>('update', widget.properties);
    } on PlatformException catch (error) {
      if (kDebugMode) {
        debugPrint('[LiquidGlass] update: ${error.code}');
      }
    } on MissingPluginException {
      return;
    }
  }

  @override
  void didUpdateWidget(covariant NativeGlassControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_channel != null &&
        !_propertiesEqual(oldWidget.properties, widget.properties)) {
      unawaited(_update());
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _sentProperties ??= _cloneProperties(widget.properties);
    return UiKitView(
      viewType: 'aetron/liquid_glass/control',
      gestureRecognizers:
          widget.properties['kind'] == 'dock' ||
              widget.properties['kind'] == 'segmented'
          ? <Factory<OneSequenceGestureRecognizer>>{
              Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
            }
          : const <Factory<OneSequenceGestureRecognizer>>{},
      creationParams: widget.properties,
      creationParamsCodec: const StandardMessageCodec(),
      layoutDirection: Directionality.of(context),
      onPlatformViewCreated: _created,
    );
  }
}

class NativeGlassSegmentedControl extends StatelessWidget {
  const NativeGlassSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.symbols = const [],
  });

  final List<String> labels;
  final List<String> symbols;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return NativeGlassControl(
      properties: {
        'kind': 'segmented',
        'labelList': List<String>.unmodifiable(labels),
        'symbolList': List<String>.unmodifiable(symbols),
        'labels': labels.join('|'),
        'symbols': symbols.join('|'),
        'selected': selectedIndex,
        'accent': colors.primary.toARGB32(),
        'foreground': colors.textPrimary.toARGB32(),
        'dark': colors.isDark,
        'reduceMotion': NativeLiquidGlass.reduceMotionOf(context),
      },
      onTap: onChanged,
    );
  }
}
