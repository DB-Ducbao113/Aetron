import 'dart:ffi';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:isar/isar.dart';

const schemas = [
  LocalWorkoutSchema,
  LocalGPSPointSchema,
  LocalStepIntervalSchema,
];

Future<void> initializeCopiedIsar() async {
  if (!Platform.isMacOS) return;
  final cache =
      Platform.environment['PUB_CACHE'] ??
      '${Platform.environment['HOME']}/.pub-cache';
  final library =
      Platform.environment['AETRON_P8_ISAR_LIBRARY'] ??
      '$cache/hosted/pub.dev/isar_flutter_libs-3.1.0+1/macos/libisar.dylib';
  await Isar.initializeIsarCore(
    libraries: {Abi.macosArm64: library, Abi.macosX64: library},
  );
}

Future<T> readCopiedIsar<T>(
  File input,
  Future<T> Function(Isar db, String snapshotHash) read,
) async {
  final originalHash = await sha256.bind(input.openRead()).first;
  final scratch = Directory.systemTemp.createTempSync('p8-copied-isar-');
  Isar? db;
  try {
    final copied = input.copySync('${scratch.path}/default.isar');
    if ((await sha256.bind(copied.openRead()).first) != originalHash) {
      throw StateError('Isar export changed while being copied');
    }
    db = await Isar.open(schemas, directory: scratch.path, inspector: false);
    final result = await read(db, originalHash.toString());
    if ((await sha256.bind(input.openRead()).first) != originalHash) {
      throw StateError('Isar export changed during inspection');
    }
    return result;
  } finally {
    await db?.close();
    scratch.deleteSync(recursive: true);
  }
}
