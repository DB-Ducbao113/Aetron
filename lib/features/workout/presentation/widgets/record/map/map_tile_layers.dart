import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_type_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

const String _kSatelliteImageryUrl =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
const String _kSatelliteBoundariesUrl =
    'https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}';
const String _kStreetsUrl =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}';
const String _kUserAgentPackageName = 'com.aetron.app';
const int _kMaxNativeZoom = 18;
const int _kTileKeepBuffer = 3;

const ColorFilter _kDarkStreetsColorFilter = ColorFilter.matrix(<double>[
  -0.82,
  0.0,
  0.0,
  0.0,
  218.0,
  0.0,
  -0.80,
  0.0,
  0.0,
  224.0,
  0.0,
  0.0,
  -0.76,
  0.0,
  234.0,
  0.0,
  0.0,
  0.0,
  1.0,
  0.0,
]);

List<Widget> buildAetronMapTileLayers(
  AppMapType type, {
  bool isDark = false,
  ErrorTileCallBack? errorTileCallback,
}) {
  switch (type) {
    case AppMapType.satellite:
      return <Widget>[
        TileLayer(
          key: const ValueKey('aetron-tile-satellite-imagery'),
          urlTemplate: _kSatelliteImageryUrl,
          userAgentPackageName: _kUserAgentPackageName,
          maxNativeZoom: _kMaxNativeZoom,
          keepBuffer: _kTileKeepBuffer,
          errorTileCallback: errorTileCallback,
        ),
        TileLayer(
          key: const ValueKey('aetron-tile-satellite-boundaries'),
          urlTemplate: _kSatelliteBoundariesUrl,
          userAgentPackageName: _kUserAgentPackageName,
          maxNativeZoom: _kMaxNativeZoom,
          keepBuffer: _kTileKeepBuffer,
          errorTileCallback: errorTileCallback,
        ),
      ];
    case AppMapType.streets:
      final streetsLayer = TileLayer(
        key: const ValueKey('aetron-tile-streets'),
        urlTemplate: _kStreetsUrl,
        userAgentPackageName: _kUserAgentPackageName,
        maxNativeZoom: _kMaxNativeZoom,
        keepBuffer: _kTileKeepBuffer,
        errorTileCallback: errorTileCallback,
      );
      if (!isDark) {
        return <Widget>[streetsLayer];
      }
      return <Widget>[
        ColorFiltered(
          colorFilter: _kDarkStreetsColorFilter,
          child: streetsLayer,
        ),
      ];
  }
}

class MapAttributionBadge extends StatelessWidget {
  const MapAttributionBadge({super.key, required this.isVi});

  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final baseFill = colors.surface1;
    final restAlpha = colors.isDark ? 0.80 : 0.86;
    final fillColor = baseFill.withValues(
      alpha: highContrast ? 0.96 : restAlpha,
    );
    final borderColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final label = isVi
        ? 'Dữ liệu bản đồ: Esri, ArcGIS'
        : 'Map data: Esri, ArcGIS';

    return IgnorePointer(
      child: Semantics(
        label: label,
        readOnly: true,
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: fillColor,
            shape: KineticTokens.squircleBorder(
              8,
              side: BorderSide(
                color: borderColor,
                width: highContrast ? 1.2 : 0.5,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    'Esri · ArcGIS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.caption.copyWith(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
