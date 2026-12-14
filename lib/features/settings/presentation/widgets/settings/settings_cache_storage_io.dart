import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:path_provider/path_provider.dart';

const int _kMaxSafeBytes = 0x7FFFFFFFFFFFFFFF;

void _logCacheIoSkip(String label, Object error) {
  if (kDebugMode) {
    debugPrint('$label: ${error.runtimeType}');
  }
}

int _addSaturated(int total, int delta) {
  if (delta <= 0) {
    return total;
  }
  if (delta >= _kMaxSafeBytes - total) {
    return _kMaxSafeBytes;
  }
  return total + delta;
}

Future<Directory?> _resolveExistingTempDir() async {
  try {
    final tempDir = await getTemporaryDirectory();
    final exists = await tempDir.exists();
    return exists ? tempDir : null;
  } catch (error) {
    _logCacheIoSkip('Temp directory resolve skipped', error);
    return null;
  }
}

Future<({List<FileSystemEntity> entries, bool hadError})> _listDirectEntries(
  Directory dir,
) async {
  final entries = <FileSystemEntity>[];
  var hadError = false;
  try {
    final stream = dir.list(recursive: false, followLinks: false).handleError((
      Object error,
      StackTrace _,
    ) {
      hadError = true;
      _logCacheIoSkip('Cache entry list skipped', error);
    });
    await for (final entity in stream) {
      entries.add(entity);
    }
  } catch (error) {
    hadError = true;
    _logCacheIoSkip('Cache directory read skipped', error);
  }
  return (entries: entries, hadError: hadError);
}

Future<FileSystemEntityType?> _readEntityType(String path) async {
  try {
    return await FileSystemEntity.type(path, followLinks: false);
  } catch (error) {
    _logCacheIoSkip('Cache type check skipped', error);
    return null;
  }
}

Future<int> _readFileSize(String path) async {
  try {
    final stat = await File(path).stat();
    return stat.size > 0 ? stat.size : 0;
  } catch (error) {
    _logCacheIoSkip('Cache stat skipped', error);
    return 0;
  }
}

Future<bool> _deleteFile(String path) async {
  try {
    await File(path).delete();
    return true;
  } catch (error) {
    _logCacheIoSkip('Cache file delete skipped', error);
    return false;
  }
}

Future<bool> _deleteEmptyDirectory(Directory dir) async {
  try {
    await dir.delete(recursive: false);
    return true;
  } catch (error) {
    _logCacheIoSkip('Cache subdirectory delete skipped', error);
    return false;
  }
}

Future<int> _accumulateDirectoryEntries(
  List<FileSystemEntity> entries,
  List<Directory> pendingDirs,
  int initialTotal,
) async {
  var total = initialTotal;
  for (final entity in entries) {
    final type = await _readEntityType(entity.path);
    if (type == null || type == FileSystemEntityType.link) {
      continue;
    }
    if (type == FileSystemEntityType.directory) {
      pendingDirs.add(Directory(entity.path));
    } else if (type == FileSystemEntityType.file) {
      final size = await _readFileSize(entity.path);
      total = _addSaturated(total, size);
      if (total == _kMaxSafeBytes) {
        return _kMaxSafeBytes;
      }
    }
  }
  return total;
}

Future<int> readSettingsTempCacheBytes() async {
  final root = await _resolveExistingTempDir();
  if (root == null) {
    return 0;
  }
  final pendingDirs = <Directory>[root];
  var total = 0;
  while (pendingDirs.isNotEmpty) {
    final current = pendingDirs.removeLast();
    final listing = await _listDirectEntries(current);
    total = await _accumulateDirectoryEntries(
      listing.entries,
      pendingDirs,
      total,
    );
    if (total == _kMaxSafeBytes) {
      return _kMaxSafeBytes;
    }
  }
  return total;
}

Future<bool> _processDeleteEntries(
  List<FileSystemEntity> entries,
  List<Directory> walkStack,
  List<Directory> dirsToRemove,
) async {
  var allCleared = true;
  for (final entity in entries) {
    final type = await _readEntityType(entity.path);
    if (type == null) {
      allCleared = false;
      continue;
    }
    if (type == FileSystemEntityType.link) {
      continue;
    }
    if (type == FileSystemEntityType.directory) {
      final childDir = Directory(entity.path);
      walkStack.add(childDir);
      dirsToRemove.add(childDir);
    } else if (type == FileSystemEntityType.file) {
      final deleted = await _deleteFile(entity.path);
      if (!deleted) {
        allCleared = false;
      }
    }
  }
  return allCleared;
}

Future<bool> clearSettingsTempCacheDir() async {
  final root = await _resolveExistingTempDir();
  if (root == null) {
    return true;
  }
  final walkStack = <Directory>[root];
  final dirsToRemove = <Directory>[];
  var allCleared = true;
  while (walkStack.isNotEmpty) {
    final current = walkStack.removeLast();
    final listing = await _listDirectEntries(current);
    if (listing.hadError) {
      allCleared = false;
    }
    final ok = await _processDeleteEntries(
      listing.entries,
      walkStack,
      dirsToRemove,
    );
    if (!ok) {
      allCleared = false;
    }
  }
  for (final dir in dirsToRemove.reversed) {
    final removed = await _deleteEmptyDirectory(dir);
    if (!removed) {
      allCleared = false;
    }
  }
  return allCleared;
}
