import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:share_plus/share_plus.dart';

const String _filePrefix = 'aetron_workout_share_';
const String _fileExtension = '.png';

enum PlatformSaveOutcome { saved, webShared, dismissed, permissionDenied }

String _nextFileName() =>
    '$_filePrefix${DateTime.now().microsecondsSinceEpoch}$_fileExtension';

Future<void> sharePngBytes({
  required Uint8List bytes,
  required String caption,
  required Rect origin,
}) async {
  final file = XFile.fromData(
    bytes,
    mimeType: 'image/png',
    name: _nextFileName(),
  );
  await Share.shareXFiles([file], text: caption, sharePositionOrigin: origin);
}

Future<PlatformSaveOutcome> savePngBytes({
  required Uint8List bytes,
  required String caption,
  required Rect origin,
}) async {
  final file = XFile.fromData(
    bytes,
    mimeType: 'image/png',
    name: _nextFileName(),
  );
  final result = await Share.shareXFiles(
    [file],
    text: caption,
    sharePositionOrigin: origin,
  );
  if (result.status == ShareResultStatus.dismissed) {
    return PlatformSaveOutcome.dismissed;
  }
  return PlatformSaveOutcome.webShared;
}
