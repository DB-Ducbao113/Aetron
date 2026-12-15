import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';

class Geo extends GeolocatorPlatform {
  int listens = 0, cancels = 0;
  late final events = StreamController<Position>.broadcast(
    onListen: () {
      listens++;
    },
    onCancel: () {
      cancels++;
    },
  );
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      events.stream;
}

class Location extends LocationTrackingService {
  Completer<void>? permission;
  @override
  Future<void> ensurePermissionsOrThrow() async {
    await permission?.future;
  }
}

Position fix() => Position(
  latitude: 10,
  longitude: 106,
  timestamp: DateTime.now(),
  accuracy: 10,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 1,
  speedAccuracy: .1,
);
Future<void> drain() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GeolocatorPlatform original;
  late Geo geo;
  late Location location;
  setUp(() {
    original = GeolocatorPlatform.instance;
    geo = Geo();
    GeolocatorPlatform.instance = geo;
    location = Location();
  });
  tearDown(() async {
    location.stopTracking();
    await drain();
    await geo.events.close();
    GeolocatorPlatform.instance = original;
  });
  for (final mode in ['Walking', 'Running', 'Cycling']) {
    test('$mode stop while permission awaits cannot resurrect GPS', () async {
      location.permission = Completer<void>();
      final starting = location.startTracking(mode);
      await drain();
      location.stopTracking();
      location.permission!.complete();
      await starting;
      await drain();
      expect(
        geo.listens,
        0,
        reason: 'Stop invalidates an asynchronous start generation',
      );
    });
    test(
      '$mode acquisition cancellation while permission awaits stays canceled',
      () async {
        location.permission = Completer<void>();
        final acquisition = location.acquireStartupLock(activityType: mode);
        await drain();
        location.cancelStartupLock();
        location.permission!.complete();
        expect(await acquisition, isNull);
        await drain();
        expect(geo.listens, 0);
      },
    );
    test(
      '$mode transferred source stops exactly once and ignores subsequent callbacks',
      () async {
        final acquisition = location.acquireStartupLock(activityType: mode);
        await drain();
        geo.events.add(fix());
        await drain();
        location.takeStartupLock(activityType: mode);
        await acquisition;
        final captures = <Position>[];
        final sub = location.positionStream.listen(captures.add);
        geo.events.add(fix());
        await drain();
        await location.startTracking(mode);
        await drain();
        expect(captures.length, 1);
        location.stopTracking();
        await drain();
        geo.events.add(fix());
        await drain();
        expect(captures.length, 1);
        expect(geo.cancels, 1);
        await sub.cancel();
      },
    );
  }
  test(
    'handoff caps a burst at 64 and signals a missing observation boundary',
    () async {
      final acquisition = location.acquireStartupLock(activityType: 'Walking');
      await drain();
      location.takeStartupLock(activityType: 'Walking');
      await acquisition;
      final offered = List.generate(70, (_) => fix());
      for (final point in offered) {
        geo.events.add(point);
      }
      await drain();
      final received = <Position>[], errors = <Object>[];
      final sub = location.positionStream.listen(
        received.add,
        onError: errors.add,
      );
      await location.startTracking('Walking');
      await drain();
      expect(received, offered.skip(6).toList());
      expect(
        errors.single.toString(),
        contains('gps_startup_handoff_truncated'),
      );
      expect(startupGpsReceipt(received.first), isNotNull);
      await sub.cancel();
    },
  );
  test(
    'handoff expires receipts beyond the five second live admission window',
    () async {
      final acquisition = location.acquireStartupLock(activityType: 'Walking');
      await drain();
      location.takeStartupLock(activityType: 'Walking');
      await acquisition;
      geo.events.add(fix());
      await drain();
      await Future<void>.delayed(const Duration(milliseconds: 5100));
      final fresh = fix();
      geo.events.add(fresh);
      await drain();
      final received = <Position>[], errors = <Object>[];
      final sub = location.positionStream.listen(
        received.add,
        onError: errors.add,
      );
      await location.startTracking('Walking');
      await drain();
      expect(received, [fresh]);
      expect(errors, hasLength(1));
      await sub.cancel();
    },
  );
  test(
    'native startup end preserves late queued fix before a replacement source',
    () async {
      final acquisition = location.acquireStartupLock(activityType: 'Running');
      await drain();
      location.takeStartupLock(activityType: 'Running');
      await acquisition;
      final late = fix();
      geo.events.add(late);
      await drain();
      await geo.events.close();
      await drain();
      geo = Geo();
      GeolocatorPlatform.instance = geo;
      final received = <Position>[];
      final sub = location.positionStream.listen(received.add);
      await location.startTracking('Running');
      await drain();
      expect(received, [late]);
      expect(geo.listens, 1);
      await sub.cancel();
    },
  );
}
