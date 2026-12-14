import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

const Color _kAnchorBorderWhite = Color(0xFFFFFFFF);
const Color _kStartLightFill = Color(0xFF15803D);
const Color _kStartDarkHighlight = Color(0xFF4ADE80);

class MapStartAnchorMarker extends StatelessWidget {
  const MapStartAnchorMarker({super.key, this.isVi = true});

  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final baseColor = colors.isDark ? colors.success : _kStartLightFill;
    final topColor = colors.isDark ? _kStartDarkHighlight : colors.success;
    final label = isVi ? 'Điểm xuất phát' : 'Start point';

    return Semantics(
      label: label,
      readOnly: true,
      excludeSemantics: true,
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: baseColor.withValues(alpha: 0.24),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: baseColor.withValues(alpha: 0.38),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Center(
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[baseColor, topColor],
              ),
              border: Border.all(color: _kAnchorBorderWhite, width: 2),
            ),
          ),
        ),
      ),
    );
  }
}

class MapGpsGapAnchorMarker extends StatelessWidget {
  const MapGpsGapAnchorMarker({super.key, this.isVi = true});

  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final label = isVi ? 'Điểm gián đoạn tín hiệu GPS' : 'GPS signal gap point';

    return Semantics(
      label: label,
      readOnly: true,
      excludeSemantics: true,
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.surface1,
          border: Border.all(color: colors.tertiaryText, width: 2),
        ),
        child: Center(
          child: BladeIcon(
            BladeIconName.info,
            size: 12,
            color: colors.tertiaryText,
          ),
        ),
      ),
    );
  }
}

class MapRouteObservationMarker extends StatelessWidget {
  const MapRouteObservationMarker({super.key, this.isVi = true});

  final bool isVi;

  @override
  Widget build(BuildContext context) => Semantics(
    label: isVi ? 'Điểm GPS ghi nhận' : 'Observed GPS point',
    readOnly: true,
    excludeSemantics: true,
    child: DecoratedBox(
      key: const ValueKey('live-route-observation-dot'),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.kinetic.primary,
        border: Border.all(color: _kAnchorBorderWhite, width: 2),
      ),
    ),
  );
}
