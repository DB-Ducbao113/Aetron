import 'package:fitness_exercise_application/features/analytics/presentation/models/time_period.dart';

String resolveStoryEyebrow(TimePeriod period, bool isVi, int year) =>
    switch (period) {
      TimePeriod.week => isVi ? '7 ngày qua' : 'Last 7 days',
      TimePeriod.month => isVi ? '30 ngày qua' : 'Last 30 days',
      TimePeriod.year => isVi ? 'Năm $year' : 'Year $year',
    };

String _buildBreakthroughBody(
  int sessionCount,
  double percentChange,
  bool isVi,
) {
  if (percentChange.abs() > 999) {
    return isVi
        ? 'Bạn đã hoàn thành $sessionCount buổi tập, tăng hơn 999% quãng đường so với kỳ trước.'
        : 'You completed $sessionCount sessions, up over 999% in distance from the previous period.';
  }
  final pct = percentChange.abs().toStringAsFixed(0);
  return isVi
      ? 'Bạn đã hoàn thành $sessionCount buổi tập, tăng $pct% quãng đường so với kỳ trước.'
      : 'You completed $sessionCount sessions, up $pct% in distance from the previous period.';
}

(String, String) _buildPositiveStoryNarrative({
  required int sessionCount,
  required double displayDistance,
  required String distanceUnit,
  required double? percentChange,
  required bool isVi,
}) {
  if (percentChange != null && percentChange >= 15) {
    return (
      isVi
          ? 'Giai đoạn bứt phá mạnh mẽ nhất của bạn'
          : 'Your strongest endurance breakthrough',
      _buildBreakthroughBody(sessionCount, percentChange, isVi),
    );
  }
  final distText = displayDistance.isFinite
      ? displayDistance.toStringAsFixed(1)
      : '0.0';
  if (sessionCount >= 4) {
    return (
      isVi ? 'Tổng quan hoạt động trong kỳ' : 'Your training activity overview',
      isVi
          ? 'Giai đoạn này đã ghi nhận $sessionCount buổi tập, tổng quãng đường $distText $distanceUnit.'
          : '$sessionCount sessions recorded this period, totaling $distText $distanceUnit.',
    );
  }
  return (
    isVi
        ? 'Tiếp tục tích lũy quãng đường bền vững'
        : 'Consistent progress building up',
    isVi
        ? 'Đã tích lũy $distText $distanceUnit qua $sessionCount buổi tập hiệu quả.'
        : 'Accumulated $distText $distanceUnit across $sessionCount structured sessions.',
  );
}

(String, String) buildStoryBentoNarrative({
  required int sessionCount,
  required double currentDistanceKm,
  required double displayDistance,
  required String distanceUnit,
  required double? percentChange,
  required bool isVi,
}) {
  if (sessionCount == 0) {
    return (
      isVi
          ? 'Bắt đầu tuần mới tràn đầy năng lượng'
          : 'Ready for your next milestone',
      isVi
          ? 'Chưa ghi nhận hoạt động trong giai đoạn này. Hãy chọn một môn tập và bắt đầu ngay hôm nay!'
          : 'No workouts tracked yet in this timeframe. Pick a sport and lace up!',
    );
  }
  if (currentDistanceKm == 0) {
    return (
      isVi ? 'Đã ghi nhận buổi tập' : 'Workouts recorded',
      isVi
          ? 'Giai đoạn này đã ghi nhận $sessionCount buổi tập.'
          : 'Sessions recorded in this timeframe: $sessionCount.',
    );
  }
  return _buildPositiveStoryNarrative(
    sessionCount: sessionCount,
    displayDistance: displayDistance,
    distanceUnit: distanceUnit,
    percentChange: percentChange,
    isVi: isVi,
  );
}
