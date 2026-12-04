import 'dart:ffi';
import 'dart:io';

import 'package:isar/isar.dart';

const _bundledIsarLibraries = {
  Abi.macosArm64: 'macos/libisar.dylib',
  Abi.macosX64: 'macos/libisar.dylib',
  Abi.linuxX64: 'linux/libisar.so',
};

bool get supportsBundledIsar =>
    _bundledIsarLibraries.containsKey(Abi.current());

Future<void> initializeBundledIsar() async {
  final abi = Abi.current();
  final library = _bundledIsarLibraries[abi];
  if (library == null) {
    throw UnsupportedError('No bundled Isar test library for $abi');
  }
  final pubCache =
      Platform.environment['PUB_CACHE'] ??
      '${Platform.environment['HOME']}/.pub-cache';
  final file = File(
    '$pubCache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/$library',
  );
  await Isar.initializeIsarCore(libraries: {abi: file.path});
}
