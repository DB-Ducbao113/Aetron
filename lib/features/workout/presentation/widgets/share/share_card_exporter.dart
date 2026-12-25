import 'dart:ui' as ui;

import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_platform_web.dart'
    if (dart.library.io) 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_platform_io.dart'
    as share_platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

const double _capturePixelRatio = 3.0;
const Rect _fallbackPopoverRect = Rect.fromLTWH(1, 1, 1, 1);

enum ShareDispatchOutcome { shared, aborted, captureFailed, failed }

enum ShareSaveOutcome {
  saved,
  webShared,
  dismissed,
  aborted,
  permissionDenied,
  captureFailed,
  failed,
}

Rect _sanitizeOrigin(Rect origin) {
  if (origin.isFinite && origin.width > 0 && origin.height > 0) {
    return origin;
  }
  return _fallbackPopoverRect;
}

Rect? _rectFromContext(BuildContext? context) {
  if (context == null || !context.mounted) {
    return null;
  }
  final renderObject = context.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.hasSize) {
    return null;
  }
  final size = renderObject.size;
  if (!size.width.isFinite ||
      !size.height.isFinite ||
      size.width <= 0 ||
      size.height <= 0) {
    return null;
  }
  final origin = renderObject.localToGlobal(Offset.zero);
  final rect = origin & size;
  return rect.isFinite ? rect : null;
}

Rect resolveSharePositionOrigin({
  GlobalKey? anchorKey,
  BuildContext? fallbackContext,
}) {
  final anchorRect = _rectFromContext(anchorKey?.currentContext);
  if (anchorRect != null) {
    return anchorRect;
  }
  final sheetRect = _rectFromContext(fallbackContext);
  if (sheetRect != null) {
    return sheetRect;
  }
  if (fallbackContext != null && fallbackContext.mounted) {
    final viewport = MediaQuery.maybeSizeOf(fallbackContext);
    if (viewport != null &&
        viewport.width.isFinite &&
        viewport.height.isFinite &&
        viewport.width > 0 &&
        viewport.height > 0) {
      return Rect.fromCenter(
        center: Offset(viewport.width / 2, viewport.height / 2),
        width: 1,
        height: 1,
      );
    }
  }
  return _fallbackPopoverRect;
}

RenderRepaintBoundary? _boundaryFor(GlobalKey captureKey) {
  final context = captureKey.currentContext;
  if (context == null || !context.mounted) {
    return null;
  }
  final renderObject = context.findRenderObject();
  if (renderObject is! RenderRepaintBoundary ||
      !renderObject.attached ||
      !renderObject.hasSize) {
    return null;
  }
  final size = renderObject.size;
  if (!size.width.isFinite ||
      !size.height.isFinite ||
      size.width <= 0 ||
      size.height <= 0) {
    return null;
  }
  return renderObject;
}

bool _requiresNextFrame(RenderRepaintBoundary? boundary) {
  if (boundary == null || !boundary.hasSize) {
    return true;
  }
  return kDebugMode && boundary.debugNeedsPaint;
}

Future<RenderRepaintBoundary?> _waitForBoundary(
  GlobalKey captureKey,
  bool Function() isMounted,
) async {
  WidgetsBinding.instance.ensureVisualUpdate();
  await WidgetsBinding.instance.endOfFrame;
  if (!isMounted()) {
    return null;
  }
  final boundary = _boundaryFor(captureKey);
  return _requiresNextFrame(boundary) ? null : boundary;
}

Future<Uint8List?> _rasterizeBoundary(RenderRepaintBoundary boundary) async {
  final image = await boundary.toImage(pixelRatio: _capturePixelRatio);
  try {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      return null;
    }
    return byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
  } finally {
    image.dispose();
  }
}

Future<Uint8List?> _captureWithOptionalRetry(
  GlobalKey captureKey,
  RenderRepaintBoundary boundary, {
  required bool allowRetry,
  required bool Function() isMounted,
}) async {
  try {
    return await _rasterizeBoundary(boundary);
  } on Object catch (error) {
    if (!allowRetry) {
      _logFailure('Capture', error);
      return null;
    }
    final nextBoundary = await _waitForBoundary(captureKey, isMounted);
    if (nextBoundary == null) {
      return null;
    }
    try {
      return await _rasterizeBoundary(nextBoundary);
    } on Object catch (retryError) {
      _logFailure('Capture', retryError);
      return null;
    }
  }
}

void _logFailure(String stage, Object error) {
  if (kDebugMode) {
    debugPrint('[SharePoster] $stage failed: ${error.runtimeType}');
  }
}

Future<Uint8List?> captureShareCardPng(
  GlobalKey captureKey, {
  required bool Function() isMounted,
}) async {
  if (!isMounted()) {
    return null;
  }
  var boundary = _boundaryFor(captureKey);
  var waitedFrame = false;
  if (_requiresNextFrame(boundary)) {
    waitedFrame = true;
    boundary = await _waitForBoundary(captureKey, isMounted);
  }
  if (boundary == null || !isMounted()) {
    return null;
  }
  return _captureWithOptionalRetry(
    captureKey,
    boundary,
    allowRetry: !waitedFrame,
    isMounted: isMounted,
  );
}

Future<ShareDispatchOutcome> shareWorkoutCardImage({
  required GlobalKey captureKey,
  required String caption,
  required Rect origin,
  required bool Function() isMounted,
}) async {
  final safeOrigin = _sanitizeOrigin(origin);
  final bytes = await captureShareCardPng(captureKey, isMounted: isMounted);
  if (!isMounted()) {
    return ShareDispatchOutcome.aborted;
  }
  if (bytes == null || bytes.isEmpty) {
    return ShareDispatchOutcome.captureFailed;
  }
  try {
    await share_platform.sharePngBytes(
      bytes: bytes,
      caption: caption,
      origin: safeOrigin,
    );
    return ShareDispatchOutcome.shared;
  } on Object catch (error) {
    _logFailure('Share', error);
    return ShareDispatchOutcome.failed;
  }
}

ShareSaveOutcome _mapSaveOutcome(
  share_platform.PlatformSaveOutcome raw,
) => switch (raw) {
  share_platform.PlatformSaveOutcome.saved => ShareSaveOutcome.saved,
  share_platform.PlatformSaveOutcome.webShared => ShareSaveOutcome.webShared,
  share_platform.PlatformSaveOutcome.dismissed => ShareSaveOutcome.dismissed,
  share_platform.PlatformSaveOutcome.permissionDenied =>
    ShareSaveOutcome.permissionDenied,
};

Future<ShareSaveOutcome> saveWorkoutCardImage({
  required GlobalKey captureKey,
  required String caption,
  required Rect origin,
  required bool Function() isMounted,
}) async {
  final safeOrigin = _sanitizeOrigin(origin);
  final bytes = await captureShareCardPng(captureKey, isMounted: isMounted);
  if (!isMounted()) {
    return ShareSaveOutcome.aborted;
  }
  if (bytes == null || bytes.isEmpty) {
    return ShareSaveOutcome.captureFailed;
  }
  try {
    final result = await share_platform.savePngBytes(
      bytes: bytes,
      caption: caption,
      origin: safeOrigin,
    );
    return _mapSaveOutcome(result);
  } on Object catch (error) {
    _logFailure('Save', error);
    return ShareSaveOutcome.failed;
  }
}
