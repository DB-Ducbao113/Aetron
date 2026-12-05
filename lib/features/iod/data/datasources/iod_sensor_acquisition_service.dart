import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../domain/models/iod_sensor_snapshot.dart';
import 'native_sensor_platform_channel.dart';

/// Aggregates and synchronizes multi-source sensor streams into normalized
/// 1 Hz epoch snapshots as specified by DeepIOD (2024) and Yoo (2025).
class IodSensorAcquisitionService {
  final NativeSensorPlatformChannel _nativeChannel;
  final DateTime Function() _now;

  IodSensorAcquisitionService({
    NativeSensorPlatformChannel? nativeChannel,
    DateTime Function()? now,
  }) : _nativeChannel = nativeChannel ?? NativeSensorPlatformChannel(),
       _now = now ?? DateTime.now;

  // Active subscriptions
  StreamSubscription<MagnetometerEvent>? _magSub;
  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  StreamSubscription<BarometerEvent>? _barometerSub;
  StreamSubscription<GnssSatelliteData>? _gnssSub;
  StreamSubscription<LightSensorData>? _lightSub;
  Timer? _epochTimer;

  // Rolling buffers (cleared every 1-second epoch)
  final List<double> _accelMagnitudes = [];
  final List<double> _gyroMagnitudes = [];
  final List<double> _magMagnitudes = [];
  final List<double> _recentLuxReadings = [];
  final List<double> _recentPressuresHpa = [];
  final Queue<double> _pressureEpochHistory = Queue<double>();

  // Latest hardware state
  GnssSatelliteData? _latestGnss;
  double? _latestLux;
  double? _latestPressureHpa;
  DateTime? _lastValidPressureSensorTime;
  DateTime? _lastValidPressureReceivedAt;
  WifiScanData? _latestWifiScan;
  BleScanData? _latestBleScan;
  Position? _latestPosition;
  int _stepDeltaSinceLastEpoch = 0;
  int _wifiPollCounter = 0;
  bool _isRunning = false;
  int _sessionGeneration = 0;

  final _snapshotController = StreamController<IodSensorSnapshot>.broadcast();
  Stream<IodSensorSnapshot> get snapshotStream => _snapshotController.stream;

  bool get isRunning => _isRunning;

  /// Starts listening to available hardware sensors and initiates the 1 Hz epoch loop.
  void start() {
    if (_isRunning) return;
    _isRunning = true;
    _sessionGeneration++;
    _clearBuffers();
    _clearHardwareCache();

    // 1. Subscribe to IMU Magnetometer
    try {
      _magSub = magnetometerEventStream().listen(
        (event) {
          final mag = IodSensorSnapshot.computeMagneticMagnitude(
            event.x,
            event.y,
            event.z,
          );
          _magMagnitudes.add(mag);
        },
        onError: (e) {
          debugPrint('[IodAcquisition] Magnetometer stream unavailable: $e');
        },
      );
    } catch (e) {
      debugPrint('[IodAcquisition] Magnetometer listener failed: $e');
    }

    // 2. Subscribe to IMU Accelerometer
    try {
      _accelSub = userAccelerometerEventStream().listen(
        (event) {
          final mag = IodSensorSnapshot.computeVectorMagnitude(
            event.x,
            event.y,
            event.z,
          );
          _accelMagnitudes.add(mag);
        },
        onError: (e) {
          debugPrint('[IodAcquisition] Accelerometer stream unavailable: $e');
        },
      );
    } catch (e) {
      debugPrint('[IodAcquisition] Accelerometer listener failed: $e');
    }

    // 3. Subscribe to IMU Gyroscope
    try {
      _gyroSub = gyroscopeEventStream().listen(
        (event) {
          final mag = IodSensorSnapshot.computeVectorMagnitude(
            event.x,
            event.y,
            event.z,
          );
          _gyroMagnitudes.add(mag);
        },
        onError: (e) {
          debugPrint('[IodAcquisition] Gyroscope stream unavailable: $e');
        },
      );
    } catch (e) {
      debugPrint('[IodAcquisition] Gyroscope listener failed: $e');
    }

    // 3b. Subscribe to Barometer (iOS CMAltimeter / Android TYPE_PRESSURE)
    try {
      _barometerSub = barometerEventStream().listen(
        (event) {
          if (event.pressure.isFinite && event.pressure > 100.0) {
            _latestPressureHpa = event.pressure;
            _lastValidPressureSensorTime = event.timestamp.toUtc();
            _lastValidPressureReceivedAt = _now().toUtc();
            _recentPressuresHpa.add(event.pressure);
          }
        },
        onError: (e) {
          _latestPressureHpa = null;
          _lastValidPressureSensorTime = null;
          _lastValidPressureReceivedAt = null;
          _recentPressuresHpa.clear();
          debugPrint('[IodAcquisition] Barometer stream unavailable: $e');
        },
      );
    } catch (e) {
      debugPrint('[IodAcquisition] Barometer listener failed: $e');
    }

    // 4. Subscribe to Android Native GNSS status (C/N0 & satellites)
    try {
      _gnssSub = _nativeChannel.gnssStatusStream.listen(
        (data) {
          _latestGnss = data;
        },
        onError: (e) {
          _latestGnss = null;
          debugPrint('[IodAcquisition] GNSS channel unavailable: $e');
        },
      );
    } catch (e) {
      debugPrint('[IodAcquisition] GNSS listener failed: $e');
    }

    // 5. Subscribe to Android Native Light sensor (Lux)
    try {
      _lightSub = _nativeChannel.lightSensorStream.listen(
        (data) {
          if (data.lux.isFinite && data.lux >= 0) {
            _latestLux = data.lux;
            _recentLuxReadings.add(data.lux);
          } else {
            _latestLux = null;
            _recentLuxReadings.clear();
          }
        },
        onError: (e) {
          _latestLux = null;
          _recentLuxReadings.clear();
          debugPrint('[IodAcquisition] Light sensor channel unavailable: $e');
        },
      );
    } catch (e) {
      debugPrint('[IodAcquisition] Light sensor listener failed: $e');
    }

    // 6. Start 1 Hz Normalized Sampling Timer
    _epochTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _emitCurrentEpochSnapshot();
    });

    // 7. Ensure genuine BLE scanner is active on Android (Yoo 2025)
    _nativeChannel.startBleScan();
  }

  /// Ingests a new GPS Position update from the location provider.
  void updatePosition(Position position) {
    final capturedAt = position.timestamp;
    final previous = _latestPosition;
    if (capturedAt.isAfter(_now()) ||
        (previous != null && !capturedAt.isAfter(previous.timestamp))) {
      return;
    }
    _latestPosition = position;
  }

  /// Ingests step counter delta from the pedometer.
  void addStepDelta(int delta) {
    if (delta > 0) {
      _stepDeltaSinceLastEpoch += delta;
    }
  }

  /// Stops acquisition and releases all sensor listeners.
  void stop() {
    final wasRunning = _isRunning;
    _isRunning = false;
    _sessionGeneration++;
    _epochTimer?.cancel();
    _epochTimer = null;

    _magSub?.cancel();
    _magSub = null;
    _accelSub?.cancel();
    _accelSub = null;
    _gyroSub?.cancel();
    _gyroSub = null;
    _barometerSub?.cancel();
    _barometerSub = null;
    _gnssSub?.cancel();
    _gnssSub = null;
    _lightSub?.cancel();
    _lightSub = null;

    // Release native BLE scanning and clear volatile cache
    if (wasRunning) unawaited(_nativeChannel.stopBleScan());

    _clearBuffers();
    _clearHardwareCache();
  }

  void dispose() {
    stop();
    _snapshotController.close();
  }

  void _clearBuffers() {
    _accelMagnitudes.clear();
    _gyroMagnitudes.clear();
    _magMagnitudes.clear();
    _recentLuxReadings.clear();
    _recentPressuresHpa.clear();
    _stepDeltaSinceLastEpoch = 0;
  }

  void _clearHardwareCache() {
    _latestGnss = null;
    _latestLux = null;
    _latestPressureHpa = null;
    _lastValidPressureSensorTime = null;
    _lastValidPressureReceivedAt = null;
    _pressureEpochHistory.clear();
    _latestWifiScan = null;
    _latestBleScan = null;
    _latestPosition = null;
    _wifiPollCounter = 0;
  }

  // Health policy only: align with the recording pipeline's 5 s raw-GPS
  // outage definition. This is not a DeepIOD classification threshold.
  bool _fresh(DateTime value, DateTime now) {
    final age = now.difference(value);
    return !age.isNegative && age < const Duration(seconds: 5);
  }

  /// Aggregates readings over the last 1-second interval into an IodSensorSnapshot.
  IodSensorSnapshot snapshotNow({DateTime? timestamp}) {
    final now = timestamp ?? _now();

    // Accelerometer stats
    final double? accelMean = _accelMagnitudes.isNotEmpty
        ? _computeMean(_accelMagnitudes)
        : null;
    final double? accelVar = _accelMagnitudes.length >= 2
        ? _computeVariance(_accelMagnitudes, accelMean!)
        : null;

    // Gyroscope stats
    final double? gyroMean = _gyroMagnitudes.isNotEmpty
        ? _computeMean(_gyroMagnitudes)
        : null;

    // Magnetometer stats
    final double? magMean = _magMagnitudes.isNotEmpty
        ? _computeMean(_magMagnitudes)
        : null;
    final double? magVar = _magMagnitudes.length >= 2
        ? _computeVariance(_magMagnitudes, magMean!)
        : null;

    // Light sensor stats
    final double? ambientLux = _recentLuxReadings.isNotEmpty
        ? _computeMean(_recentLuxReadings)
        : _latestLux; // Android TYPE_LIGHT is an on-change sensor.

    // Barometer stats (hPa) & 10-second vertical pressure delta
    final double? pressureHpa = _recentPressuresHpa.isNotEmpty
        ? _computeMean(_recentPressuresHpa)
        : _latestPressureHpa;
    double? pressureDelta10sHpa;
    if (pressureHpa != null) {
      if (_pressureEpochHistory.isNotEmpty) {
        pressureDelta10sHpa = pressureHpa - _pressureEpochHistory.first;
      } else {
        pressureDelta10sHpa = 0.0;
      }
    }

    // GPS fix & silence age
    final cachedPosition = _latestPosition;
    int? gpsFixAgeSec;
    if (cachedPosition != null) {
      final rawAge = now.difference(cachedPosition.timestamp);
      if (!rawAge.isNegative) {
        gpsFixAgeSec = rawAge.inSeconds;
      }
    }
    final pos = cachedPosition != null && _fresh(cachedPosition.timestamp, now)
        ? cachedPosition
        : null;
    final cachedGnss = _latestGnss;
    final gnss = cachedGnss != null && _fresh(cachedGnss.timestamp, now)
        ? cachedGnss
        : null;
    final hasFix = pos != null;
    final speed = pos?.speed;
    final speedAccuracy = pos?.speedAccuracy;
    // geolocator_apple omits invalid speed fields; Position.fromMap defaults
    // both to zero. On Apple that pair is ambiguous, not evidence of rest.
    // Preserve nonzero speed with valid zero accuracy, and measured zero with
    // positive accuracy. Native (0,0) needs presence bits to disambiguate.
    final hasSpeed =
        speed != null &&
        speed.isFinite &&
        speed >= 0 &&
        (_nativeChannel.isAndroid ||
            (speedAccuracy != null &&
                speedAccuracy.isFinite &&
                speedAccuracy >= 0 &&
                (speed != 0 || speedAccuracy != 0)));

    final utc = now.toUtc();
    final hasDaytimeContext =
        pos != null &&
        pos.latitude.isFinite &&
        pos.latitude.abs() <= 90 &&
        pos.longitude.isFinite &&
        pos.longitude.abs() <= 180 &&
        utc.year >= 1901 &&
        utc.year <= 2099;
    // USNO civil twilight uses the geometric solar center at −6°.
    final isNight =
        hasDaytimeContext &&
        calculateSolarElevationDeg(
              latitude: pos.latitude,
              longitude: pos.longitude,
              utcTime: utc,
            ) <=
            -6;

    return IodSensorSnapshot(
      timestamp: now,
      hasGnssStatus: gnss != null,
      satelliteCount: gnss?.satelliteCount,
      usedInFixCount: gnss?.usedInFixCount,
      meanCn0DbHz: gnss?.meanCn0DbHz,
      maxCn0DbHz: gnss?.maxCn0DbHz,
      top4Cn0DbHz: gnss?.top4Cn0DbHz,
      hasGpsFix: hasFix,
      latitude: pos?.latitude,
      longitude: pos?.longitude,
      horizontalAccuracy: pos?.accuracy,
      speed: hasSpeed ? speed : null,
      altitude: pos?.altitude,
      heading: pos?.heading,
      hasLightSensor: ambientLux != null,
      ambientLux: ambientLux,
      hasImuData: accelMean != null || magMean != null,
      accelMagnitudeMean: accelMean,
      accelVariance: accelVar,
      gyroMagnitudeMean: gyroMean,
      magneticMagnitudeMean: magMean,
      magneticVariance: magVar,
      hasWifiScan: _latestWifiScan?.hasScan ?? false,
      meanWifiRssiDbm: _latestWifiScan?.meanRssiDbm,
      wifiAccessPointCount: _latestWifiScan?.count,
      wifiFingerprint: _latestWifiScan?.fingerprint,
      hasBleScan: _latestBleScan?.hasScan ?? false,
      meanBleRssiDbm: _latestBleScan?.meanRssiDbm,
      bleBeaconCount: _latestBleScan?.count,
      bleFingerprint: _latestBleScan?.fingerprint,
      stepDelta: _stepDeltaSinceLastEpoch,
      hasBarometer: pressureHpa != null,
      pressureHpa: pressureHpa,
      pressureDelta10sHpa: pressureDelta10sHpa,
      lastValidPressureSensorTime: _lastValidPressureSensorTime,
      lastValidPressureReceivedAt: _lastValidPressureReceivedAt,
      gpsFixAgeSeconds: gpsFixAgeSec,
      isNightTime: isNight,
      hasDaytimeContext: hasDaytimeContext,
    );
  }

  void _emitCurrentEpochSnapshot() {
    if (!_isRunning || _snapshotController.isClosed) return;

    // Periodically poll Wi-Fi and BLE scans on Android every 5 seconds
    _wifiPollCounter++;
    if (_wifiPollCounter % 5 == 0 && _nativeChannel.isAndroid) {
      final generation = _sessionGeneration;
      _nativeChannel
          .getLatestWifiScan()
          .then((wifiData) {
            if (_isRunning && generation == _sessionGeneration) {
              _latestWifiScan = wifiData;
            }
          })
          .catchError((_) {});

      _nativeChannel
          .getLatestBleScan()
          .then((bleData) {
            if (_isRunning && generation == _sessionGeneration) {
              _latestBleScan = bleData;
            }
          })
          .catchError((_) {});
    }

    final snapshot = snapshotNow();
    if (snapshot.pressureHpa != null) {
      _pressureEpochHistory.addLast(snapshot.pressureHpa!);
      while (_pressureEpochHistory.length > 10) {
        _pressureEpochHistory.removeFirst();
      }
    }
    _snapshotController.add(snapshot);

    // Reset intra-epoch accumulators for next 1s window
    _accelMagnitudes.clear();
    _gyroMagnitudes.clear();
    _magMagnitudes.clear();
    _recentLuxReadings.clear();
    _recentPressuresHpa.clear();
    _stepDeltaSinceLastEpoch = 0;
  }

  double _computeMean(List<double> values) {
    if (values.isEmpty) return 0.0;
    double sum = 0.0;
    for (final v in values) {
      sum += v;
    }
    return sum / values.length;
  }

  double _computeVariance(List<double> values, double mean) {
    if (values.length < 2) return 0.0;
    double sumSquaredDiff = 0.0;
    for (final v in values) {
      final diff = v - mean;
      sumSquaredDiff += diff * diff;
    }
    return sumSquaredDiff / (values.length - 1);
  }

  /// NOAA day workbook, Calculations columns F–V and AB–AE.
  /// Returns geometric elevation before atmospheric refraction.
  /// https://gml.noaa.gov/grad/solcalc/calcdetails.html
  static double calculateSolarElevationDeg({
    required double latitude,
    required double longitude,
    required DateTime utcTime,
  }) {
    const degreesToRadians = math.pi / 180;
    final utc = utcTime.toUtc();
    final julianDay =
        2440587.5 + utc.microsecondsSinceEpoch / Duration.microsecondsPerDay;
    final century = (julianDay - 2451545) / 36525;
    final meanLongitude =
        (280.46646 + century * (36000.76983 + century * 0.0003032)) % 360;
    final anomaly =
        (357.52911 + century * (35999.05029 - 0.0001537 * century)) *
        degreesToRadians;
    final eccentricity =
        0.016708634 - century * (0.000042037 + 0.0000001267 * century);
    final center =
        math.sin(anomaly) *
            (1.914602 - century * (0.004817 + 0.000014 * century)) +
        math.sin(2 * anomaly) * (0.019993 - 0.000101 * century) +
        math.sin(3 * anomaly) * 0.000289;
    final omega = (125.04 - 1934.136 * century) * degreesToRadians;
    final apparentLongitude =
        (meanLongitude + center - 0.00569 - 0.00478 * math.sin(omega)) *
        degreesToRadians;
    final obliquityArcSeconds =
        21.448 - century * (46.815 + century * (0.00059 - century * 0.001813));
    final meanObliquity = 23 + (26 + obliquityArcSeconds / 60) / 60;
    final obliquity =
        (meanObliquity + 0.00256 * math.cos(omega)) * degreesToRadians;
    final declination = math.asin(
      math.sin(obliquity) * math.sin(apparentLongitude),
    );
    final y = math.pow(math.tan(obliquity / 2), 2);
    final longitudeRad = meanLongitude * degreesToRadians;
    final equationOfTime =
        4 *
        (y * math.sin(2 * longitudeRad) -
            2 * eccentricity * math.sin(anomaly) +
            4 *
                eccentricity *
                y *
                math.sin(anomaly) *
                math.cos(2 * longitudeRad) -
            0.5 * y * y * math.sin(4 * longitudeRad) -
            1.25 * eccentricity * eccentricity * math.sin(2 * anomaly)) /
        degreesToRadians;
    final utcMinutes =
        (utc.microsecondsSinceEpoch % Duration.microsecondsPerDay) /
        Duration.microsecondsPerMinute;
    final trueSolarMinutes =
        (utcMinutes + equationOfTime + 4 * longitude) % 1440;
    final hourAngle = (trueSolarMinutes / 4 - 180) * degreesToRadians;
    final lat = latitude * degreesToRadians;
    final cosZenith =
        math.sin(lat) * math.sin(declination) +
        math.cos(lat) * math.cos(declination) * math.cos(hourAngle);
    return 90 - math.acos(cosZenith.clamp(-1, 1)) / degreesToRadians;
  }
}
