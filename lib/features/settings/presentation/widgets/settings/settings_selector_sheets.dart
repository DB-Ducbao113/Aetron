import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_route_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_theme_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme, ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _buildMonogramBadge(BuildContext context, String code, bool selected) {
  final colors = context.kinetic;
  final platform = Theme.of(context).platform;
  final highContrast =
      colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
  final tintAlpha = colors.isDark ? 0.16 : 0.10;
  final bg = selected
      ? colors.accentFill
      : colors.primary.withValues(alpha: tintAlpha);
  final fg = selected ? const Color(0xFFFFFFFF) : colors.textPrimary;
  final borderSide = !selected && highContrast
      ? BorderSide(color: colors.borderControl, width: 1.5)
      : BorderSide.none;
  return Container(
    width: 34.0,
    height: 34.0,
    decoration: ShapeDecoration(
      color: bg,
      shape: KineticTokens.squircleBorder(
        KineticTokens.radiusSM,
        side: borderSide,
      ),
    ),
    child: Center(
      child: Text(
        code,
        maxLines: 1,
        style: KineticTypography.tabular(
          KineticTypography.unitLabel.copyWith(
            color: fg,
            fontSize: 12.0,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
          platform: platform,
        ),
      ),
    ),
  );
}

Widget _buildUnitIconBadge(KineticColors colors, BladeIconName icon) {
  return Container(
    width: 34.0,
    height: 34.0,
    decoration: ShapeDecoration(
      color: colors.primary.withValues(alpha: colors.isDark ? 0.18 : 0.12),
      shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
    ),
    child: Center(child: BladeIcon(icon, color: colors.primary, size: 18.0)),
  );
}

Future<AppLanguage?> showSettingsLanguageSheet(
  BuildContext context, {
  required AppLanguage currentLang,
}) {
  return showKineticGlassSheet<AppLanguage>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final colors = ctx.kinetic;
      final isVi = currentLang == AppLanguage.vi;
      return KineticGlassBottomSheet(
        floating: true,
        showCloseButton: true,
        borderRadius: KineticTokens.radiusPartialSheet,
        padding: const EdgeInsets.fromLTRB(20.0, 10.0, 20.0, 20.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppTranslations.get('select_language', currentLang),
                style: KineticTypography.headlineMedium.copyWith(
                  fontSize: 18.0,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16.0),
              KineticGlassOptionTile(
                leading: _buildMonogramBadge(ctx, 'VI', isVi),
                title: 'Tiếng Việt',
                isSelected: isVi,
                showChevron: false,
                onTap: () => safePopSettingsRoute(ctx, AppLanguage.vi),
              ),
              const SizedBox(height: 10.0),
              KineticGlassOptionTile(
                leading: _buildMonogramBadge(ctx, 'EN', !isVi),
                title: 'English',
                isSelected: !isVi,
                showChevron: false,
                onTap: () => safePopSettingsRoute(ctx, AppLanguage.en),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<bool?> showSettingsUnitSheet(
  BuildContext context, {
  required AppLanguage currentLang,
  required bool useMetricUnits,
}) {
  return showKineticGlassSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final colors = ctx.kinetic;
      final isVi = currentLang == AppLanguage.vi;
      final title = isVi ? 'Chọn hệ đơn vị' : 'Select Units';
      final metricSubtitle = isVi
          ? 'km · m · km/h · phút/km'
          : 'km · m · km/h · min/km';
      final imperialSubtitle = isVi
          ? 'mi · ft · mph · phút/mi'
          : 'mi · ft · mph · min/mi';
      return KineticGlassBottomSheet(
        floating: true,
        showCloseButton: true,
        borderRadius: KineticTokens.radiusPartialSheet,
        padding: const EdgeInsets.fromLTRB(20.0, 10.0, 20.0, 20.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: KineticTypography.headlineMedium.copyWith(
                  fontSize: 18.0,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16.0),
              KineticGlassOptionTile(
                leading: _buildUnitIconBadge(colors, BladeIconName.units),
                title: isVi ? 'Hệ mét' : 'Metric',
                subtitle: metricSubtitle,
                isSelected: useMetricUnits,
                showChevron: false,
                onTap: () => safePopSettingsRoute(ctx, true),
              ),
              const SizedBox(height: 10.0),
              KineticGlassOptionTile(
                leading: _buildUnitIconBadge(colors, BladeIconName.pulse),
                title: isVi ? 'Hệ Anh' : 'Imperial',
                subtitle: imperialSubtitle,
                isSelected: !useMetricUnits,
                showChevron: false,
                onTap: () => safePopSettingsRoute(ctx, false),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> pickAndSaveSettingsLanguage(
  BuildContext context,
  WidgetRef ref,
  AppLanguage currentLang,
) async {
  final next = await showSettingsLanguageSheet(
    context,
    currentLang: currentLang,
  );
  if (next != null && next != currentLang && context.mounted) {
    await ref.read(appLanguageProvider.notifier).setLanguage(next);
  }
}

Future<bool?> pickAndSaveSettingsUnits(
  BuildContext context, {
  required AppLanguage currentLang,
  required bool useMetricUnits,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final next = await showSettingsUnitSheet(
    context,
    currentLang: currentLang,
    useMetricUnits: useMetricUnits,
  );
  if (next == null || next == useMetricUnits) {
    return null;
  }
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(kMetricUnitsPrefKey, next);
  container.invalidate(metricUnitsPreferenceProvider);
  return next;
}

Future<void> pickAndSaveSettingsTheme(
  BuildContext context,
  WidgetRef ref, {
  required AppLanguage currentLang,
  required ThemeMode currentMode,
}) async {
  final next = await showSettingsThemeSheet(
    context,
    currentLang: currentLang,
    currentMode: currentMode,
  );
  if (next != null && next != currentMode && context.mounted) {
    await ref.read(themeModeProvider.notifier).setThemeMode(next);
  }
}
