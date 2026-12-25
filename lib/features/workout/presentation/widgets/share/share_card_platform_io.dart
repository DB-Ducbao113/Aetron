import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';

const String _filePrefix = 'aetron_workout_share_';
const String _fileExtension = '.png';

enum PlatformSaveOutcome { saved, webShared, dismissed, permissionDenied }

String _nextFileName() =>
    '$_filePrefix${DateTime.now().microsecondsSinceEpoch}$_fileExtension';

Future<void> _cleanupStaleShareFiles(
  Directory directory,
  String keepName,
) async {
  try {
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final name = p.basename(entity.path);
      final isStale =
          name != keepName &&
          name.startsWith(_filePrefix) &&
          name.endsWith(_fileExtension);
      if (isStale) {
        await entity.delete();
      }
    }
  } on Object {
    return;
  }
}

Future<void> sharePngBytes({
  required Uint8List bytes,
  required String caption,
  required Rect origin,
}) async {
  final tempDir = await getTemporaryDirectory();
  final fileName = _nextFileName();
  final file = File(p.join(tempDir.path, fileName));
  await file.writeAsBytes(bytes, flush: true);
  await _cleanupStaleShareFiles(tempDir, fileName);
  final shareFile = XFile(file.path, mimeType: 'image/png', name: fileName);
  await Share.shareXFiles(
    [shareFile],
    text: caption,
    sharePositionOrigin: origin,
  );
}

Future<PlatformSaveOutcome> savePngBytes({
  required Uint8List bytes,
  required String caption,
  required Rect origin,
}) async {
  final permission = await PhotoManager.requestPermissionExtend();
  if (!permission.isAuth && !permission.hasAccess) {
    return PlatformSaveOutcome.permissionDenied;
  }
  await PhotoManager.editor.saveImage(bytes, filename: _nextFileName());
  return PlatformSaveOutcome.saved;
}
