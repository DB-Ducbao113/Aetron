import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_route_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_theme_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme, ThemeMode;
import 'package:flutter/services.dart' show HapticFeedback;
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
              KineticDragSelection<AppLanguage>(
                axis: Axis.vertical,
                itemSpacing: 10.0,
                showLensOnlyWhileDragging: true,
                lensRadius: KineticTokens.concentricRadius(
                  KineticTokens.radiusPartialSheet,
                  KineticTokens.spaceMD,
                ),
                snapshot: SelectionSnapshot<AppLanguage>(
                  items: const [
                    SelectionItem(id: AppLanguage.vi, label: 'Tiếng Việt'),
                    SelectionItem(id: AppLanguage.en, label: 'English'),
                  ],
                  visualMatchIds: {currentLang},
                  lensAnchorId: currentLang,
                ),
                feedback: HapticFeedback.selectionClick,
                commitFeedback: true,
                notifySameValue: true,
                onCommit: (next) => safePopSettingsRoute(ctx, next),
                itemBuilder: (context, view) {
                  final highlighted =
                      view.isCommittedMatch || view.isPreviewCandidate;
                  final isVietnamese = view.id == AppLanguage.vi;
                  return KeyedSubtree(
                    key: view.layoutKey,
                    child: KineticGlassOptionTile(
                      leading: _buildMonogramBadge(
                        ctx,
                        isVietnamese ? 'VI' : 'EN',
                        highlighted,
                      ),
                      title: isVietnamese ? 'Tiếng Việt' : 'English',
                      isSelected: highlighted,
                      showChevron: false,
                      onTap: () => safePopSettingsRoute(ctx, view.id),
                    ),
                  );
                },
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
              KineticDragSelection<bool>(
                axis: Axis.vertical,
                itemSpacing: 10.0,
                showLensOnlyWhileDragging: true,
                lensRadius: KineticTokens.concentricRadius(
                  KineticTokens.radiusPartialSheet,
                  KineticTokens.spaceMD,
                ),
                snapshot: SelectionSnapshot<bool>(
                  items: [
                    SelectionItem(id: true, label: isVi ? 'Hệ mét' : 'Metric'),
                    SelectionItem(
                      id: false,
                      label: isVi ? 'Hệ Anh' : 'Imperial',
                    ),
                  ],
                  visualMatchIds: {useMetricUnits},
                  lensAnchorId: useMetricUnits,
                ),
                feedback: HapticFeedback.selectionClick,
                commitFeedback: true,
                notifySameValue: true,
                onCommit: (next) => safePopSettingsRoute(ctx, next),
                itemBuilder: (context, view) {
                  final highlighted =
                      view.isCommittedMatch || view.isPreviewCandidate;
                  final isMetric = view.id;
                  return KeyedSubtree(
                    key: view.layoutKey,
                    child: KineticGlassOptionTile(
                      leading: _buildUnitIconBadge(
                        colors,
                        isMetric ? BladeIconName.units : BladeIconName.pulse,
                      ),
                      title: isMetric
                          ? (isVi ? 'Hệ mét' : 'Metric')
                          : (isVi ? 'Hệ Anh' : 'Imperial'),
                      subtitle: isMetric ? metricSubtitle : imperialSubtitle,
                      isSelected: highlighted,
                      showChevron: false,
                      onTap: () => safePopSettingsRoute(ctx, isMetric),
                    ),
                  );
                },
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
