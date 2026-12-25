import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

double safeNonNegativeFinite(double value) =>
    value.isFinite && value > 0.0 ? value : 0.0;

int safeNonNegativeInt(int value) => value < 0 ? 0 : value;

String formatLiveCalories(int? calories, {bool lessThanOne = false}) {
  if (calories == null) return '—';
  // Only the unrounded energy disclosure can establish a sub-one estimate.
  return lessThanOne ? '<1' : '${safeNonNegativeInt(calories)}';
}

double safeUnitProgress(num current, num total) {
  final c = current.toDouble();
  final t = total.toDouble();
  if (!c.isFinite || !t.isFinite || t <= 0.0 || c <= 0.0) {
    return 0.0;
  }
  final ratio = c / t;
  if (!ratio.isFinite) {
    return 0.0;
  }
  return ratio.clamp(0.0, 1.0).toDouble();
}

@immutable
class FormattedLiveDistance {
  const FormattedLiveDistance({
    required this.valueText,
    required this.unitText,
    required this.statusNote,
    required this.semanticValue,
  });

  final String valueText;
  final String unitText;
  final String? statusNote;
  final String semanticValue;
}

FormattedLiveDistance formatLiveDistance({
  required double distanceMeters,
  required bool useMetricUnits,
  required String distanceSource,
  required bool isVi,
}) {
  final rawKm = distanceMeters / 1000.0;
  final isValid = WorkoutFormatters.canDisplayDistance(distanceKm: rawKm);
  final safeKm = isValid ? rawKm : 0.0;
  final unavailable = distanceSource == 'unavailable' || !isValid;
  if (unavailable && safeKm <= 0.0) {
    final label = isVi ? 'Chưa đo' : 'Unavailable';
    return FormattedLiveDistance(
      valueText: '—',
      unitText: '',
      statusNote: label,
      semanticValue: label,
    );
  }
  final converted = useMetricUnits ? safeKm : WorkoutFormatters.kmToMi(safeKm);
  final display = safeNonNegativeFinite(converted).toStringAsFixed(2);
  final unit = WorkoutFormatters.distanceUnitLabel(
    useMetric: useMetricUnits,
  ).toUpperCase();
  final pausedLabel = isVi ? 'Tạm dừng đo' : 'Paused measuring';
  final note = unavailable ? pausedLabel : null;
  final semantic = note == null ? '$display $unit' : '$display $unit, $note';
  return FormattedLiveDistance(
    valueText: display,
    unitText: unit,
    statusNote: note,
    semanticValue: semantic,
  );
}

Color resolveRecordActivityAccent(
  String activityType,
  KineticColors colors, {
  required bool highContrast,
  AppLanguage lang = AppLanguage.vi,
}) => ActivityVisualSpec.resolve(
  activityType,
  colors: colors,
  lang: lang,
  highContrast: highContrast,
).accentColor;

Color resolveRecordSuccessInk(
  KineticColors colors, {
  required bool highContrast,
}) => colors.isDark || colors.highContrast || highContrast
    ? colors.successText
    : const Color(0xFF166534);

Color resolveRecordWarningInk(
  KineticColors colors, {
  required bool highContrast,
}) => colors.isDark || colors.highContrast || highContrast
    ? colors.tertiaryText
    : const Color(0xFF92400E);

Color resolveRecordDangerInk(
  KineticColors colors, {
  required bool highContrast,
}) => colors.isDark || colors.highContrast || highContrast
    ? colors.dangerText
    : const Color(0xFFB91C1C);

Color resolveMapGlassFill(
  KineticColors colors, {
  required bool opaque,
  double lightAlpha = 0.90,
  double darkAlpha = 0.86,
}) {
  if (opaque) {
    return colors.surface1;
  }
  final baseAlpha = (colors.isDark ? darkAlpha : lightAlpha).clamp(0.0, 1.0);
  final minFloor = colors.isDark ? 0.82 : 0.86;
  final scaled = KineticTokens.scaleGlassAlpha(baseAlpha);
  final alpha = scaled < minFloor ? minFloor : scaled;
  return colors.surface1.withValues(alpha: alpha);
}

Color resolveMapGlassBorder(
  KineticColors colors, {
  required bool highContrast,
  Color? accent,
}) {
  if (highContrast) {
    return colors.borderControl;
  }
  if (accent != null) {
    return accent.withValues(alpha: 0.55);
  }
  return colors.isDark ? const Color(0x2EFFFFFF) : const Color(0x2E172436);
}

void announceRecordPolite(BuildContext context, String message) {
  final trimmed = message.trim();
  if (trimmed.isEmpty || isFlutterTest || !context.mounted) {
    return;
  }
  final view = View.maybeOf(context);
  if (view == null) {
    return;
  }
  guardRecordAsync(
    SemanticsService.sendAnnouncement(
      view,
      trimmed,
      Directionality.of(context),
    ),
    'RecordAnnouncement',
  );
}

Widget alignToRightPaneIfSplit(BuildContext context, Widget child) {
  final metrics = KineticAdaptiveLayout.of(context);
  if (!metrics.isSplitHorizontal || metrics.secondaryPaneExtent <= 0.0) {
    return child;
  }
  return Align(
    alignment: AlignmentDirectional.centerEnd,
    child: SizedBox(width: metrics.secondaryPaneExtent, child: child),
  );
}

class RecordDistanceSourceGlyph extends StatelessWidget {
  const RecordDistanceSourceGlyph({
    super.key,
    required this.source,
    required this.size,
    required this.color,
  });

  final String source;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (source == 'step_fallback') {
      return BladeIcon(BladeIconName.walk, size: size, color: color);
    }
    if (source == 'unavailable') {
      return ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(painter: _SlashedLocationPainter(color: color)),
        ),
      );
    }
    return BladeIcon(BladeIconName.gps, size: size, color: color);
  }
}

class _SlashedLocationPainter extends CustomPainter {
  const _SlashedLocationPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    if (!s.isFinite || s <= 0.0) {
      return;
    }
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.13).clamp(1.2, 2.2)
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(Offset(s * 0.5, s * 0.44), s * 0.24, stroke);
    canvas.drawLine(
      Offset(s * 0.16, s * 0.84),
      Offset(s * 0.84, s * 0.16),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _SlashedLocationPainter oldDelegate) =>
      oldDelegate.color != color;
}

class RecordDirectionArrow extends StatelessWidget {
  const RecordDirectionArrow({
    super.key,
    required this.upward,
    required this.size,
    required this.color,
  });

  final bool upward;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RotatedBox(
      quarterTurns: upward ? 3 : 1,
      child: BladeIcon(BladeIconName.arrow, size: size, color: color),
    ),
  );
}
