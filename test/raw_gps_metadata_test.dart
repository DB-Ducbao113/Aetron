import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';

import 'helpers/native_isar_library.dart';

void main() {
  test(
    'raw GPS metadata survives isolated Isar storage and offline mapping',
    () async {
      await initializeBundledIsar();
      final directory = await Directory.systemTemp.createTemp(
        'aetron-raw-gps-',
      );
      final isar = await Isar.open(
        [LocalGPSPointSchema],
        directory: directory.path,
        name: 'raw_metadata',
        inspector: false,
      );
      final capture = DateTime.utc(2026, 12, 7);
      final receipt = capture.add(const Duration(seconds: 2));
      final point = LocalGPSPoint()
        ..sessionId = 'metadata-session'
        ..timestamp = capture
        ..receivedAt = receipt
        ..latitude = 10
        ..longitude = 106
        ..speed = -1
        ..accuracy = -1
        ..heading = -1
        ..headingAccuracy = 4
        ..speedAccuracy = 0.5
        ..altitudeAccuracy = 2
        ..isMocked = true
        ..confidence = 'low';
      final legacy = LocalGPSPoint()
        ..sessionId = 'legacy-session'
        ..timestamp = capture
        ..latitude = 11
        ..longitude = 107
        ..confidence = 'high';
      try {
        await isar.writeTxn(() => isar.localGPSPoints.putAll([point, legacy]));
        final restored = (await isar.localGPSPoints.get(point.id))!;
        final json = LocalDB.rawGpsPointToPayload(restored).toJson();
        expect(json['timestamp'], capture.toIso8601String());
        expect(json['received_at'], receipt.toIso8601String());
        expect(json['speed'], -1);
        expect(json['accuracy'], -1);
        expect(json['heading'], -1);
        expect(json['heading_accuracy'], 4);
        expect(json['speed_accuracy'], 0.5);
        expect(json['altitude_accuracy'], 2);
        expect(json['is_mocked'], true);
        final old = (await isar.localGPSPoints.get(legacy.id))!;
        final oldJson = LocalDB.rawGpsPointToPayload(old).toJson();
        for (final key in [
          'received_at',
          'heading_accuracy',
          'speed_accuracy',
          'altitude_accuracy',
          'is_mocked',
        ]) {
          expect(oldJson[key], isNull, reason: key);
        }
      } finally {
        await isar.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test('two hours of raw GPS persist across an Isar reopen', () async {
    await initializeBundledIsar();
    final directory = await Directory.systemTemp.createTemp('aetron-long-raw-');
    Future<Isar> open() => Isar.open(
      [LocalGPSPointSchema],
      directory: directory.path,
      name: 'long_raw',
      inspector: false,
    );
    var isar = await open();
    final database = File('${directory.path}/long_raw.isar');
    final initialBytes = await database.length();
    final capture = DateTime.utc(2026, 12, 7);
    final timer = Stopwatch()..start();
    try {
      const count = 7201;
      for (var start = 0; start < count; start += 300) {
        final points = [
          for (var i = start; i < start + 300 && i < count; i++)
            LocalGPSPoint()
              ..sessionId = 'two-hour-raw'
              ..timestamp = capture.add(Duration(seconds: i))
              ..receivedAt = capture.add(
                Duration(seconds: i, milliseconds: 100),
              )
              ..latitude = 10
              ..longitude = 106
              ..speed = 0
              ..accuracy = 3
              ..heading = -1
              ..speedAccuracy = 0.5
              ..isMocked = true
              ..confidence = 'high',
        ];
        await isar.writeTxn(() => isar.localGPSPoints.putAll(points));
      }
      timer.stop();
      await isar.close();
      final bytes = await database.length();
      isar = await open();
      expect(await isar.localGPSPoints.count(), count);
      final last = (await isar.localGPSPoints.get(count))!;
      expect(last.timestamp.toUtc(), capture.add(const Duration(hours: 2)));
      expect(
        last.receivedAt?.toUtc(),
        capture.add(const Duration(hours: 2, milliseconds: 100)),
      );
      expect(last.isMocked, true);
      // Host filesystem/storage measurement only; not phone performance.
      // ignore: avoid_print
      print(
        'Isar host: $count rows, ${bytes - initialBytes} bytes growth, '
        '${timer.elapsedMilliseconds} ms batched write',
      );
    } finally {
      if (isar.isOpen) await isar.close();
      await directory.delete(recursive: true);
    }
  });
}
