import 'dart:async';

import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class NativeGlassPanelBackdrop extends StatefulWidget {
  const NativeGlassPanelBackdrop({
    super.key,
    required this.dark,
    this.cornerRadius = KineticTokens.radiusPartialSheet,
    this.flushBottom = false,
    this.capsule = false,
    this.tint,
  });
  final bool dark;
  final double cornerRadius;
  final bool flushBottom;
  final bool capsule;
  final Color? tint;
  @override
  State<NativeGlassPanelBackdrop> createState() => _NativeGlassPanelState();
}

class _NativeGlassPanelState extends State<NativeGlassPanelBackdrop> {
  MethodChannel? _channel;
  Map<String, Object>? _sent;
  Map<String, Object> _props() => {
    'kind': 'panel',
    'dark': widget.dark,
    'cornerRadius': widget.cornerRadius,
    'flushBottom': widget.flushBottom,
    'capsule': widget.capsule,
    'tint': widget.tint?.toARGB32() ?? 0,
  };
  void _created(int id) {
    if (mounted) {
      _channel = MethodChannel('aetron/liquid_glass/$id');
      unawaited(_sync());
    }
  }

  Future<void> _sync() async {
    final channel = _channel;
    final next = _props();
    if (!mounted || channel == null || mapEquals(_sent, next)) {
      return;
    }
    _sent = next;
    try {
      await channel.invokeMethod<void>('update', next);
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  @override
  void didUpdateWidget(covariant NativeGlassPanelBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    unawaited(_sync());
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final props = _props();
    _sent ??= props;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: UiKitView(
          viewType: 'aetron/liquid_glass/control',
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
          creationParams: props,
          creationParamsCodec: const StandardMessageCodec(),
          layoutDirection: Directionality.of(context),
          onPlatformViewCreated: _created,
        ),
      ),
    );
  }
}
