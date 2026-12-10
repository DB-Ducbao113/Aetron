import 'dart:async';
import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_runtime_env.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_toast_pill.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

export 'kinetic_toast_pill.dart';

class _ToastEntryHandle {
  late final OverlayEntry entry;
  bool _disposed = false;

  void removeAndDispose() {
    if (_disposed) return;
    _disposed = true;
    KineticToast._clearActive(this);
    entry
      ..remove()
      ..dispose();
  }

  void handleOverlayDisposed() {
    if (_disposed) return;
    _disposed = true;
    KineticToast._clearActive(this);
    scheduleMicrotask(() {
      entry
        ..remove()
        ..dispose();
    });
  }
}

class KineticToast {
  const KineticToast._();

  static _ToastEntryHandle? _activeHandle;

  static void _clearActive(_ToastEntryHandle handle) {
    if (identical(_activeHandle, handle)) {
      _activeHandle = null;
    }
  }

  static void dismiss() {
    _activeHandle?.removeAndDispose();
  }

  static void show(
    BuildContext context,
    String message, {
    KineticToastVariant variant = KineticToastVariant.info,
    Duration duration = const Duration(seconds: 4),
    bool anchorTop = true,
  }) {
    if (!context.mounted) return;
    final OverlayState? overlay =
        Overlay.maybeOf(context, rootOverlay: true) ??
        (context is StatefulElement && context.state is OverlayState
            ? context.state as OverlayState
            : null);
    if (overlay == null) return;
    showOnOverlay(
      overlay,
      message,
      variant: variant,
      duration: duration,
      anchorTop: anchorTop,
    );
  }

  static void showOnOverlay(
    OverlayState overlay,
    String message, {
    KineticToastVariant variant = KineticToastVariant.info,
    Duration duration = const Duration(seconds: 4),
    bool anchorTop = true,
  }) {
    if (!overlay.mounted) return;
    dismiss();
    final handle = _ToastEntryHandle();
    handle.entry = OverlayEntry(
      builder: (_) => _KineticToastOverlay(
        message: message,
        variant: variant,
        duration: duration,
        anchorTop: anchorTop,
        onDismiss: handle.removeAndDispose,
        onDisposed: handle.handleOverlayDisposed,
      ),
    );
    overlay.insert(handle.entry);
    _activeHandle = handle;
  }
}

class _KineticToastOverlay extends StatefulWidget {
  const _KineticToastOverlay({
    required this.message,
    required this.variant,
    required this.duration,
    required this.anchorTop,
    required this.onDismiss,
    required this.onDisposed,
  });

  final String message;
  final KineticToastVariant variant;
  final Duration duration;
  final bool anchorTop;
  final VoidCallback onDismiss;
  final VoidCallback onDisposed;

  @override
  State<_KineticToastOverlay> createState() => _KineticToastOverlayState();
}

class _KineticToastOverlayState extends State<_KineticToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _timer;
  bool _started = false;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: KineticTokens.animNormal,
    );
    _timer = Timer(widget.duration, _dismiss);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (isFlutterTest || NativeLiquidGlass.reduceMotionOf(context)) {
      _controller.value = 1.0;
    } else {
      unawaited(_controller.forward());
    }
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _timer?.cancel();
    _timer = null;
    final skipAnim = isFlutterTest || NativeLiquidGlass.reduceMotionOf(context);
    if (!skipAnim) {
      await _controller.reverse();
    }
    if (mounted) {
      widget.onDismiss();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    _controller.dispose();
    widget.onDisposed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final pagePad = KineticTokens.horizontalPagePaddingOf(context);
    final bottomOffset =
        KineticTokens.bottomFootprintOf(context) + 12.0 + keyboardInset;
    final topOffset = math.max(72.0, viewPadding.top + 12.0);

    return Positioned(
      left: pagePad,
      right: pagePad,
      top: widget.anchorTop ? topOffset : null,
      bottom: widget.anchorTop ? null : bottomOffset,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: FadeTransition(
            opacity: _controller,
            child: Material(
              type: MaterialType.transparency,
              child: KineticToastPill(
                message: widget.message,
                variant: widget.variant,
                onDismiss: _dismiss,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
