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
}
