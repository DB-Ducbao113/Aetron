import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/native_sensor_platform_channel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  test('disposing idle IOD leaves the native scanner alone', () {
    final native = _BleStopCounter();
    final service = IodSensorAcquisitionService(nativeChannel: native);

    service.stop();
    service.dispose();

    expect(native.stops, 0);
  });

  final fixture =
      jsonDecode(
            File(
              'docs/research/wp12_shared_replay_fixture_20261201.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final origin = DateTime.parse(fixture['origin_utc'] as String);
  final cases = (fixture['cases'] as List).cast<Map<String, dynamic>>();
  final timeline =
      (cases.firstWhere((c) => c['id'] == 'C04-walking-A-B')['events'] as List)
          .cast<Map<String, dynamic>>();
  DateTime stamp(int ms) => origin.add(Duration(milliseconds: ms));

  const referenceReceipt = 2900;
  Position positionAt(int receipt) {
    final event = timeline.firstWhere((e) => e['receipt_ms'] == receipt);
    return Position(
      timestamp: stamp(event['capture_ms'] as int),
      latitude: (event['lat'] as num).toDouble(),
      longitude: 106,
      accuracy: 5,
      altitude: 10,
      altitudeAccuracy: 3,
      heading: 0,
      headingAccuracy: 5,
      speed: 2,
      speedAccuracy: 0.2,
    );
  }

  for (final (receipt, reason) in [
    (2910, 'same capture-time conflict'),
    (2930, 'reversed capture'),
    (2970, 'future capture'),
  ]) {
    test('IOD keeps the same recent GPS cache across $reason', () {
      var now = stamp(referenceReceipt);
      final service = IodSensorAcquisitionService(now: () => now);
      addTearDown(service.dispose);
      final first = positionAt(referenceReceipt);
      service.updatePosition(first);
      expect(service.snapshotNow().latitude, first.latitude);

      now = stamp(receipt);
      service.updatePosition(positionAt(receipt));
      final snapshot = service.snapshotNow();
      expect(snapshot.hasGpsFix, isTrue);
      expect(snapshot.latitude, first.latitude);
      expect(snapshot.gpsFixAgeSeconds, 0);
    });
  }
  test(
    'duplicate, new fix, stale cache and reset retain capture semantics',
    () {
      var now = stamp(referenceReceipt);
      final service = IodSensorAcquisitionService(
        nativeChannel: NativeSensorPlatformChannel(isAndroidOverride: false),
        now: () => now,
      );
      addTearDown(service.dispose);
      final first = positionAt(2910);
      service.updatePosition(first);
      service.updatePosition(first); // exact duplicate
      service.updatePosition(positionAt(referenceReceipt)); // conflict reversed
      expect(service.snapshotNow().latitude, first.latitude);
      now = stamp(9000);
      expect(service.snapshotNow().hasGpsFix, isFalse);
      final newer = positionAt(2970);
      service.updatePosition(newer);
      expect(service.snapshotNow().latitude, newer.latitude);
      now = stamp(3000); // Backward wall clock hides the future cached fix.
      service.updatePosition(first);
      expect(service.snapshotNow().hasGpsFix, isFalse);
      service.stop();
      service.updatePosition(first);
      expect(service.snapshotNow().latitude, first.latitude);
    },
  );
}

class _BleStopCounter extends NativeSensorPlatformChannel {
  var stops = 0;

  @override
  Future<bool> stopBleScan() async {
    stops++;
    return true;
  }
}
