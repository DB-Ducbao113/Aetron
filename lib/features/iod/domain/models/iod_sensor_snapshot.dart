import 'dart:math' as math;

/// A 1-second normalized epoch snapshot of multi-modal smartphone sensor telemetry.
///
/// Implements the input feature specification from:
/// 1. DeepIOD (Sensors 2024, 24(16), 5125): 1 Hz normalized epoch, 9-axis IMU,
///    ambient light sensor (lux), and GPS positioning.
/// 2. Seamless Localization (Electronics 2025, 14(13), 2598): GNSS carrier-to-noise
///    density ratio (C/N0), satellite count, and motion continuity.
class IodSensorSnapshot {
  final DateTime timestamp;

  // GNSS Telemetry (Hardware chipset via native Android GnssStatus)
  final bool hasGnssStatus;
  final int? satelliteCount;
  final int? usedInFixCount;
  final double? meanCn0DbHz;
  final double? maxCn0DbHz;
  final double? top4Cn0DbHz;

  // GPS Fix & Kinematics (Location Manager / Geolocator)
  final bool hasGpsFix;
  final double? latitude;
  final double? longitude;
  final double? horizontalAccuracy;
  final double? speed;
  final double? altitude;
  final double? heading;

  // Optical Telemetry (Photodiode via Sensor.TYPE_LIGHT)
  final bool hasLightSensor;
  final double? ambientLux;

  // Inertial & Geomagnetic Telemetry (Sensors Plus: Accel, Gyro, Mag)
  final bool hasImuData;
  final double? accelMagnitudeMean;
  final double? accelVariance;
  final double? gyroMagnitudeMean;
  final double? magneticMagnitudeMean;
  final double? magneticVariance;

  // Telephony LTE PHY Telemetry (TelephonyManager.getAllCellInfo())
  // Only available if device has active cellular radio and granted ACCESS_FINE_LOCATION.
  // Never inferred from GNSS C/N0 or other proxy signals.
  final bool hasTelephonyLte;
  final double? lteRsrpDbm;
  final double? lteRsrqDb;

  // Optical Proximity Telemetry (Sensor.TYPE_PROXIMITY)
  // Distance in cm (typically 0.0 cm for near, >= 5.0 cm for far).
  // Never inferred from screen power state.
  final bool hasProximitySensor;
  final double? proximityCm;

  // Wi-Fi / BLE RSSI Telemetry (for multi-technology transition datasets e.g. HYMN / Yoo 2025)
  final bool hasWifiScan;
  final double? meanWifiRssiDbm;
  final int? wifiAccessPointCount;
  final Map<String, double>? wifiFingerprint; // BSSID -> RSSI (dBm)
  final bool hasBleScan;
  final double? meanBleRssiDbm;
  final int? bleBeaconCount;
  final Map<String, double>? bleFingerprint; // Beacon ID/MAC -> RSSI (dBm)

  // Pedometer Telemetry
  final int stepDelta;

  // Barometric Altimeter Telemetry (iOS CMAltimeter / Android TYPE_PRESSURE via sensors_plus)
  final bool hasBarometer;
  final double? pressureHpa;
  final double? pressureDelta10sHpa;
  // Last valid reading by arrival, not the time of the whole epoch mean.
  final DateTime? lastValidPressureSensorTime;
  final DateTime? lastValidPressureReceivedAt;

  // Raw GPS silence duration (seconds since last OS location fix, if known)
  final int? gpsFixAgeSeconds;

  // Contextual flags
  final bool isNightTime;

  /// True when the day/night bit is available for this epoch.
  final bool hasDaytimeContext;
  final bool isScreenOff;

  const IodSensorSnapshot({
    required this.timestamp,
    this.hasGnssStatus = false,
    this.satelliteCount,
    this.usedInFixCount,
    this.meanCn0DbHz,
    this.maxCn0DbHz,
    this.top4Cn0DbHz,
    this.hasGpsFix = false,
    this.latitude,
    this.longitude,
    this.horizontalAccuracy,
    this.speed,
    this.altitude,
    this.heading,
    this.hasLightSensor = false,
    this.ambientLux,
    this.hasImuData = false,
    this.accelMagnitudeMean,
    this.accelVariance,
    this.gyroMagnitudeMean,
    this.magneticMagnitudeMean,
    this.magneticVariance,
    this.hasTelephonyLte = false,
    this.lteRsrpDbm,
    this.lteRsrqDb,
    this.hasProximitySensor = false,
    this.proximityCm,
    this.hasWifiScan = false,
    this.meanWifiRssiDbm,
    this.wifiAccessPointCount,
    this.wifiFingerprint,
    this.hasBleScan = false,
    this.meanBleRssiDbm,
    this.bleBeaconCount,
    this.bleFingerprint,
    this.stepDelta = 0,
    this.hasBarometer = false,
    this.pressureHpa,
    this.pressureDelta10sHpa,
    this.lastValidPressureSensorTime,
    this.lastValidPressureReceivedAt,
    this.gpsFixAgeSeconds,
    this.isNightTime = false,
    this.hasDaytimeContext = true,
    this.isScreenOff = false,
  });

  /// Factory for an empty snapshot when warming up or permissions are denied.
  factory IodSensorSnapshot.empty({DateTime? timestamp}) {
    return IodSensorSnapshot(
      timestamp: timestamp ?? DateTime.now(),
      hasDaytimeContext: false,
    );
  }

  /// Calculates total magnetic field magnitude from 3-axis readings:
  /// B = sqrt(Bx^2 + By^2 + Bz^2) (standard unit: microTesla uT).
  static double computeMagneticMagnitude(double x, double y, double z) {
    return math.sqrt(x * x + y * y + z * z);
  }

  /// Calculates 3D acceleration magnitude:
  /// a = sqrt(ax^2 + ay^2 + az^2) (standard unit: m/s^2).
  static double computeVectorMagnitude(double x, double y, double z) {
    return math.sqrt(x * x + y * y + z * z);
  }

  /// Checks if ambient light is strongly suggestive of direct or diffuse daylight
  /// (> 1,000 lux typical outdoor daylight on an overcast/sunny day).
  bool get isDaylightStrong => (ambientLux ?? 0.0) >= 1000.0;

  /// Checks if GNSS carrier-to-noise ratio indicates strong direct satellite line-of-sight.
  /// (>= 35 dB-Hz threshold for strong line-of-sight signals).
  bool get hasStrongSatelliteSignals => (top4Cn0DbHz ?? 0.0) >= 35.0;

  /// Checks if GPS fix has high uncertainty radius (> 35 meters).
  bool get isGpsWeak =>
      !hasGpsFix ||
      horizontalAccuracy == null ||
      horizontalAccuracy! > 35.0 ||
      (satelliteCount != null && satelliteCount! < 4);

  Map<String, dynamic> toJson() {
    return {
      'timestamp': timestamp.toUtc().toIso8601String(),
      'has_gnss_status': hasGnssStatus,
      'satellite_count': satelliteCount,
      'used_in_fix_count': usedInFixCount,
      'mean_cn0_dbhz': meanCn0DbHz,
      'max_cn0_dbhz': maxCn0DbHz,
      'top4_cn0_dbhz': top4Cn0DbHz,
      'has_gps_fix': hasGpsFix,
      'latitude': latitude,
      'longitude': longitude,
      'horizontal_accuracy': horizontalAccuracy,
      'speed': speed,
      'altitude': altitude,
      'heading': heading,
      'has_light_sensor': hasLightSensor,
      'ambient_lux': ambientLux,
      'has_imu_data': hasImuData,
      'accel_magnitude_mean': accelMagnitudeMean,
      'accel_variance': accelVariance,
      'gyro_magnitude_mean': gyroMagnitudeMean,
      'magnetic_magnitude_mean': magneticMagnitudeMean,
      'magnetic_variance': magneticVariance,
      'step_delta': stepDelta,
      'has_barometer': hasBarometer,
      'pressure_hpa': pressureHpa,
      'pressure_delta_10s_hpa': pressureDelta10sHpa,
      if (lastValidPressureSensorTime case final time?)
        'last_valid_pressure_sensor_time': time.toIso8601String(),
      if (lastValidPressureReceivedAt case final time?)
        'last_valid_pressure_received_at': time.toIso8601String(),
      'gps_fix_age_seconds': gpsFixAgeSeconds,
      'is_night_time': hasDaytimeContext ? isNightTime : null,
      'has_daytime_context': hasDaytimeContext,
      'is_screen_off': isScreenOff,
    };
  }

  factory IodSensorSnapshot.fromJson(Map<String, dynamic> json) {
    return IodSensorSnapshot(
      timestamp: DateTime.parse(json['timestamp'] as String),
      hasGnssStatus: json['has_gnss_status'] as bool? ?? false,
      satelliteCount: json['satellite_count'] as int?,
      usedInFixCount: json['used_in_fix_count'] as int?,
      meanCn0DbHz: (json['mean_cn0_dbhz'] as num?)?.toDouble(),
      maxCn0DbHz: (json['max_cn0_dbhz'] as num?)?.toDouble(),
      top4Cn0DbHz: (json['top4_cn0_dbhz'] as num?)?.toDouble(),
      hasGpsFix: json['has_gps_fix'] as bool? ?? false,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      horizontalAccuracy: (json['horizontal_accuracy'] as num?)?.toDouble(),
      speed: (json['speed'] as num?)?.toDouble(),
      altitude: (json['altitude'] as num?)?.toDouble(),
      heading: (json['heading'] as num?)?.toDouble(),
      hasLightSensor: json['has_light_sensor'] as bool? ?? false,
      ambientLux: (json['ambient_lux'] as num?)?.toDouble(),
      hasImuData: json['has_imu_data'] as bool? ?? false,
      accelMagnitudeMean: (json['accel_magnitude_mean'] as num?)?.toDouble(),
      accelVariance: (json['accel_variance'] as num?)?.toDouble(),
      gyroMagnitudeMean: (json['gyro_magnitude_mean'] as num?)?.toDouble(),
      magneticMagnitudeMean: (json['magnetic_magnitude_mean'] as num?)
          ?.toDouble(),
      magneticVariance: (json['magnetic_variance'] as num?)?.toDouble(),
      stepDelta: json['step_delta'] as int? ?? 0,
      hasBarometer: json['has_barometer'] as bool? ?? false,
      pressureHpa: (json['pressure_hpa'] as num?)?.toDouble(),
      pressureDelta10sHpa: (json['pressure_delta_10s_hpa'] as num?)?.toDouble(),
      lastValidPressureSensorTime: DateTime.tryParse(
        json['last_valid_pressure_sensor_time'] as String? ?? '',
      ),
      lastValidPressureReceivedAt: DateTime.tryParse(
        json['last_valid_pressure_received_at'] as String? ?? '',
      ),
      gpsFixAgeSeconds: json['gps_fix_age_seconds'] as int?,
      isNightTime: json['is_night_time'] as bool? ?? false,
      hasDaytimeContext:
          json['has_daytime_context'] != false && json['is_night_time'] is bool,
      isScreenOff: json['is_screen_off'] as bool? ?? false,
    );
  }
}
