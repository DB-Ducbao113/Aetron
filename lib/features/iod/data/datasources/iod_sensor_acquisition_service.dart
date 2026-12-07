import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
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

  // Reuses the acquisition subscriptions; no second IMU listener or detector.
  final _motionController =
      StreamController<MotionSensorObservation>.broadcast();
  Stream<MotionSensorObservation> get motionStream => _motionController.stream;

  /// Optional vector evidence from the same subscriptions, before magnitude
  /// reduction. No additional sensor subscription or sampling policy.
  final _motionVectorController =
      StreamController<
        ({
          MotionSensorKind kind,
          DateTime timestamp,
          double x,
          double y,
          double z,
        })
      >.broadcast();
  Stream<
    ({MotionSensorKind kind, DateTime timestamp, double x, double y, double z})
  >
  get motionVectorStream => _motionVectorController.stream;

  void _emitVector(
    MotionSensorKind kind,
    DateTime at,
    double x,
    double y,
    double z,
  ) {
    if (_isRunning && _motionVectorController.hasListener) {
      _motionVectorController.add((
        kind: kind,
        timestamp: at,
        x: x,
        y: y,
        z: z,
      ));
    }
  }

  void _emitMotion(MotionSensorKind kind, DateTime capture, double magnitude) {
    if (_isRunning &&
        _motionController.hasListener &&
        !_motionController.isClosed &&
        !capture.isAfter(_now()) &&
        magnitude.isFinite) {
      _motionController.add((
        kind: kind,
        timestamp: capture,
        magnitude: magnitude,
      ));
    }
  }

  bool get isRunning => _isRunning;

  bool _validateMotion = false;

  /// Workout rhythm needs 20 Hz IMU capture; ordinary IOD keeps its rate.
  void startWorkoutMotion() {
    _validateMotion = true;
    start();
  }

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
          _emitVector(
            MotionSensorKind.magneticField,
            event.timestamp,
            event.x,
            event.y,
            event.z,
          );
          _emitMotion(MotionSensorKind.magneticField, event.timestamp, mag);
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
      _accelSub =
          userAccelerometerEventStream(
            samplingPeriod: _validateMotion
                ? const Duration(milliseconds: 50)
                : SensorInterval.normalInterval,
          ).listen(
            (event) {
              final mag = IodSensorSnapshot.computeVectorMagnitude(
                event.x,
                event.y,
                event.z,
              );
              _accelMagnitudes.add(mag);
              _emitVector(
                MotionSensorKind.acceleration,
                event.timestamp,
                event.x,
                event.y,
                event.z,
              );
              _emitMotion(MotionSensorKind.acceleration, event.timestamp, mag);
            },
            onError: (e) {
              debugPrint(
                '[IodAcquisition] Accelerometer stream unavailable: $e',
              );
            },
          );
    } catch (e) {
      debugPrint('[IodAcquisition] Accelerometer listener failed: $e');
    }

    // 3. Subscribe to IMU Gyroscope
    try {
      _gyroSub =
          gyroscopeEventStream(
            samplingPeriod: _validateMotion
                ? const Duration(milliseconds: 50)
                : SensorInterval.normalInterval,
          ).listen(
            (event) {
              final mag = IodSensorSnapshot.computeVectorMagnitude(
                event.x,
                event.y,
                event.z,
              );
              _gyroMagnitudes.add(mag);
              _emitVector(
                MotionSensorKind.rotation,
                event.timestamp,
                event.x,
                event.y,
                event.z,
              );
              _emitMotion(MotionSensorKind.rotation, event.timestamp, mag);
            },
            onError: (e) {
              debugPrint('[IodAcquisition] Gyroscope stream unavailable: $e');
            },
          );
    } catch (e) {
      debugPrint('[IodAcquisition] Gyroscope listener failed: $e');
    }

    // iOS reports unsupported CMAltimeter during EventChannel activation,
    // before a stream's onError can receive it. Probe before subscribing.
    unawaited(_startBarometer(_sessionGeneration));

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

  Future<void> _startBarometer(int generation) async {
    try {
      final available = await _nativeChannel.checkAvailability();
      if (!_isRunning ||
          generation != _sessionGeneration ||
          available['hasBarometer'] == false ||
          available['canReadBarometer'] == false) {
        return;
      }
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
    _validateMotion = false;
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
    _motionController.close();
    _motionVectorController.close();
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
    // Barometer is an on-change stream. A cached reading may be reused for
    // display only while its actual receipt is within two 1-Hz epochs;
    // otherwise it cannot support an indoor/outdoor rule or a 10-second
    // pressure change. The interval is a transport freshness guard.
    final pressureReceivedAt = _lastValidPressureReceivedAt;
    final pressureFresh =
        pressureReceivedAt != null &&
        !now.difference(pressureReceivedAt).isNegative &&
        now.difference(pressureReceivedAt) <= const Duration(seconds: 2);
    final double? pressureHpa = !pressureFresh
        ? null
        : _recentPressuresHpa.isNotEmpty
        ? _computeMean(_recentPressuresHpa)
        : _latestPressureHpa;
    double? pressureDelta10sHpa;
    // Ten *previous* consecutive 1-Hz epochs are required for an actual
    // 10-second delta. An uninitialized or interrupted history is unknown.
    if (pressureHpa != null && _pressureEpochHistory.length == 10) {
      pressureDelta10sHpa = pressureHpa - _pressureEpochHistory.first;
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

    // Contextual day/night indicator:
    // When GPS coordinates are available, computes astronomical solar elevation angle.
    // If solar elevation > -6.0 degrees (civil twilight boundary), daytime is active.
    // When GPS is unacquired, falls back to local wall-clock window [06:00, 18:30].
    final bool isNight;
    if (pos != null && pos.latitude != 0.0 && pos.longitude != 0.0) {
      final solarElev = calculateSolarElevationDeg(
        latitude: pos.latitude,
        longitude: pos.longitude,
        utcTime: now.toUtc(),
      );
      isNight = solarElev <= -6.0;
    } else {
      final hour = now.hour + (now.minute / 60.0);
      isNight = hour < 6.0 || hour >= 18.5;
    }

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
      speed: pos?.speed,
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
    } else {
      _pressureEpochHistory.clear();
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

  /// Day of year calculation (1..366)
  static int _dayOfYear(DateTime date) {
    const daysBeforeMonth = [
      0,
      31,
      59,
      90,
      120,
      151,
      181,
      212,
      243,
      273,
      304,
      334,
    ];
    final isLeap =
        (date.year % 4 == 0 && date.year % 100 != 0) || (date.year % 400 == 0);
    int doy = daysBeforeMonth[date.month - 1] + date.day;
    if (isLeap && date.month > 2) doy++;
    return doy;
  }

  /// Computes approximate solar elevation angle in degrees above the horizon.
  ///
  /// Elevation > -6.0 deg defines civil daylight; <= -6.0 deg defines civil twilight / night.
  static double calculateSolarElevationDeg({
    required double latitude,
    required double longitude,
    required DateTime utcTime,
  }) {
    final doy = _dayOfYear(utcTime);
    final fractionalHour =
        utcTime.hour + (utcTime.minute / 60.0) + (utcTime.second / 3600.0);

    // Solar declination (degrees)
    final b = 2.0 * math.pi * (doy - 81) / 365.0;
    final declinationRad = math.asin(
      math.sin(23.44 * math.pi / 180.0) * math.sin(b),
    );

    // Equation of time in minutes
    final eotMinutes =
        9.87 * math.sin(2.0 * b) - 7.53 * math.cos(b) - 1.5 * math.sin(b);

    // True solar time in hours
    final solarTimeHours =
        fractionalHour + (longitude / 15.0) + (eotMinutes / 60.0);

    // Solar hour angle in radians
    final hourAngleRad = (solarTimeHours - 12.0) * 15.0 * math.pi / 180.0;

    final latRad = latitude * math.pi / 180.0;
    final sinElev =
        math.sin(latRad) * math.sin(declinationRad) +
        math.cos(latRad) * math.cos(declinationRad) * math.cos(hourAngleRad);

    final elevRad = math.asin(sinElev.clamp(-1.0, 1.0));
    return elevRad * 180.0 / math.pi;
  }
}
