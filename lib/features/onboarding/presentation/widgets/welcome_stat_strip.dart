import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WelcomeStatStrip extends ConsumerWidget {
  const WelcomeStatStrip({super.key});

  String _resolvePaceUnit({required bool isVi, required bool useMetric}) {
    if (isVi) {
      return useMetric ? 'phút/km' : 'phút/dặm';
    }
    return useMetric ? 'min/km' : 'min/mi';
  }

  Widget _buildSportsValue(
    bool isVi,
    TextStyle valueStyle,
    TextStyle tabularStyle,
  ) {
    return Text.rich(
      TextSpan(
        style: valueStyle,
        children: [
          TextSpan(text: '3', style: tabularStyle),
          TextSpan(text: isVi ? ' môn' : ' sports'),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildColumnCell(Widget value, String label, TextStyle labelStyle) {
    return Expanded(
      child: Semantics(
        container: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(fit: BoxFit.scaleDown, child: value),
              const SizedBox(height: 3.0),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: labelStyle),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStackedRow(Widget value, String label, TextStyle labelStyle) {
    return Semantics(
      container: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: Text(label, style: labelStyle)),
          const SizedBox(width: 8.0),
          Flexible(child: value),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
    final useMetric = ref.watch(
      metricUnitsPreferenceProvider.select(
        (async) => async.valueOrNull ?? true,
      ),
    );
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final valueStyle = KineticTypography.label.copyWith(
      fontSize: 14.0,
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
      letterSpacing: -0.1,
    );
    final tabularStyle = KineticTypography.tabular(
      valueStyle,
      platform: platform,
    );
    final labelStyle = KineticTypography.caption.copyWith(
      color: colors.textMuted,
      fontSize: 11.5,
      fontWeight: FontWeight.w500,
    );
    final paceUnit = _resolvePaceUnit(isVi: isVi, useMetric: useMetric);
    final gpsValue = Text('GPS', style: valueStyle);
    final paceValue = Text(paceUnit, style: valueStyle);
    final sportsValue = _buildSportsValue(isVi, valueStyle, tabularStyle);
    final gpsLabel = isVi ? 'Ngoài trời' : 'Outdoor';
    final paceLabel = isVi ? 'Nhịp độ' : 'Live pace';
    final sportsLabel = isVi ? 'Chạy · Đạp · Đi' : 'Run · Ride · Walk';
    final scale = MediaQuery.textScalerOf(context).scale(12.0) / 12.0;
    final safeScale = scale.isFinite ? scale : 1.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 260.0 || safeScale >= 1.55) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildStackedRow(gpsValue, gpsLabel, labelStyle),
              const SizedBox(height: 8.0),
              _buildStackedRow(paceValue, paceLabel, labelStyle),
              const SizedBox(height: 8.0),
              _buildStackedRow(sportsValue, sportsLabel, labelStyle),
            ],
          );
        }
        return Row(
          children: [
            _buildColumnCell(gpsValue, gpsLabel, labelStyle),
            const KineticHairline(axis: Axis.vertical, length: 28.0),
            _buildColumnCell(paceValue, paceLabel, labelStyle),
            const KineticHairline(axis: Axis.vertical, length: 28.0),
            _buildColumnCell(sportsValue, sportsLabel, labelStyle),
          ],
        );
      },
    );
  }
}
