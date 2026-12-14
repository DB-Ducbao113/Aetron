import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final iosLiveActivityServiceProvider = Provider(
  (ref) => const IosLiveActivityService(),
);

class IosLiveActivityService {
  const IosLiveActivityService();

  static Future<void> _tail = Future<void>.value();
  Future<void> _invoke(String method, Map<String, Object> payload) {
    final next = _tail.then(
      (_) => _channel.invokeMethod<void>(method, payload),
    );
    _tail = next.then<void>((_) {}, onError: (Object e, StackTrace s) {});
    return next;
  }

  static const MethodChannel _channel = MethodChannel('aetron/live_activity');

  Future<void> syncWorkout({
    required String activityType,
    required String trackingMode,
    required String status,
    required int durationSeconds,
    required double distanceMeters,
    required double avgSpeedKmh,
    required int caloriesBurned,
    bool caloriesAvailable = false,
    bool caloriesPartial = false,
    bool caloriesLessThanOne = false,
    bool useMetricUnits = true,
    String languageCode = 'vi',
  }) async {
    if (!isSupportedPlatform) return;
    try {
      await _invoke('syncWorkout', {
        'activityType': activityType,
        'trackingMode': trackingMode,
        'status': status,
        'durationSeconds': durationSeconds,
        'distanceMeters': distanceMeters,
        'avgSpeedKmh': avgSpeedKmh,
        'caloriesBurned': caloriesBurned,
        'caloriesAvailable': caloriesAvailable,
        'caloriesPartial': caloriesPartial,
        'caloriesLessThanOne': caloriesLessThanOne,
        'useMetricUnits': useMetricUnits,
        'languageCode': languageCode,
      });
    } catch (error) {
      debugPrint('[LiveActivity] sync failed: $error');
    }
  }

  Future<void> endWorkout({
    required String activityType,
    required String trackingMode,
    required int durationSeconds,
    required double distanceMeters,
    required double avgSpeedKmh,
    required int caloriesBurned,
    bool caloriesAvailable = false,
    bool caloriesPartial = false,
    bool caloriesLessThanOne = false,
    bool useMetricUnits = true,
    String languageCode = 'vi',
  }) async {
    if (!isSupportedPlatform) return;
    try {
      await _invoke('endWorkout', {
        'activityType': activityType,
        'trackingMode': trackingMode,
        'status': 'ended',
        'durationSeconds': durationSeconds,
        'distanceMeters': distanceMeters,
        'avgSpeedKmh': avgSpeedKmh,
        'caloriesBurned': caloriesBurned,
        'caloriesAvailable': caloriesAvailable,
        'caloriesPartial': caloriesPartial,
        'caloriesLessThanOne': caloriesLessThanOne,
        'useMetricUnits': useMetricUnits,
        'languageCode': languageCode,
      });
    } catch (error) {
      debugPrint('[LiveActivity] end failed: $error');
    }
  }

  bool get isSupportedPlatform => !kIsWeb && Platform.isIOS;
}
