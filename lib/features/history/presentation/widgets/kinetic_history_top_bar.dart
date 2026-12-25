import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_card_formatter.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_offline_banner.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_scroll_edge_header.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

double historyHeaderHeightOf(BuildContext context) {
  final topInset = MediaQuery.paddingOf(context).top;
  final scaler = MediaQuery.textScalerOf(context);
  final titleHeight =
      scaler.scale(11.0) * 1.2 + 2.0 + scaler.scale(28.0) * 1.22;
  return topInset + math.max(KineticTokens.minTouchTarget, titleHeight) + 16.0;
}

class HistoryTopScrollEdge extends StatelessWidget {
  final bool visible;
  final AppLanguage currentLang;
  final double horizontalPadding;
  final int totalCount;
  final bool isCalendarOpen;
  final VoidCallback? onCalendarTap;

  const HistoryTopScrollEdge({
    super.key,
    required this.visible,
    required this.currentLang,
    required this.horizontalPadding,
    this.totalCount = 0,
    this.isCalendarOpen = false,
    this.onCalendarTap,
  });

  Widget? _buildTrailing(
    BuildContext context,
    KineticColors colors,
    bool isVi,
  ) {
    final showBadge =
        totalCount > 0 && MediaQuery.textScalerOf(context).scale(1.0) < 1.35;
    final calendarTap = onCalendarTap;
    if (!showBadge && calendarTap == null) {
      return null;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showBadge)
          Padding(
            padding: EdgeInsetsDirectional.only(
              end: calendarTap != null ? KineticTokens.spaceXS : 0,
            ),
            child: buildHistoryCountBadge(
              context,
              colors,
              totalCount: totalCount,
              isVi: isVi,
            ),
          ),
        if (calendarTap != null)
          buildHistoryCalendarButton(
            colors,
            isVi: isVi,
            isCalendarOpen: isCalendarOpen,
            blurBackdrop: !visible,
            onPressed: calendarTap,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: KineticScrollEdgeHeader(
        eyebrow: isVi ? 'Hoạt động đã lưu' : 'Saved activities',
        title: AppTranslations.get('workout_history', currentLang),
        centerTitle: false,
        largeTitle: true,
        scrolled: visible,
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          8.0,
          horizontalPadding,
          8.0,
        ),
        trailing: _buildTrailing(context, colors, isVi),
      ),
    );
  }
}

Widget buildHistoryCountBadge(
  BuildContext context,
  KineticColors colors, {
  required int totalCount,
  required bool isVi,
}) {
  final highContrast =
      colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
  final platform = Theme.of(context).platform;
  final unit = isVi ? 'buổi' : formatHistoryEnglishWorkoutWord(totalCount);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: colors.primaryTint,
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      border: highContrast
          ? Border.all(color: colors.borderControl, width: 1.25)
          : null,
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        '$totalCount $unit',
        maxLines: 1,
        style: KineticTypography.tabular(
          KineticTypography.caption.copyWith(
            color: colors.primary,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
          platform: platform,
        ),
      ),
    ),
  );
}

Widget buildHistoryCalendarButton(
  KineticColors colors, {
  required bool isVi,
  required bool isCalendarOpen,
  required VoidCallback onPressed,
  bool blurBackdrop = true,
}) => KineticGlassIconButton(
  label: isVi ? 'Chế độ lịch' : 'Calendar view',
  size: KineticTokens.minTouchTarget,
  visualSize: KineticTokens.minTouchTarget,
  active: isCalendarOpen,
  blurBackdrop: blurBackdrop,
  onPressed: onPressed,
  icon: BladeIcon(
    BladeIconName.cal,
    size: 19,
    color: isCalendarOpen ? colors.primary : colors.textPrimary,
    strokeWidth: 1.75,
  ),
);

class KineticHistoryTopBar extends StatelessWidget {
  final int totalCount;
  final AppLanguage currentLang;
  final bool isOffline;
  final VoidCallback? onCalendarTap;
  final bool isCalendarOpen;
  final bool showTitleRow;

  const KineticHistoryTopBar({
    super.key,
    required this.totalCount,
    required this.currentLang,
    this.isOffline = false,
    this.onCalendarTap,
    this.isCalendarOpen = false,
    this.showTitleRow = true,
  });

  Widget _buildCountBadge(
    BuildContext context,
    KineticColors colors,
    bool isVi,
  ) => buildHistoryCountBadge(
    context,
    colors,
    totalCount: totalCount,
    isVi: isVi,
  );

  Widget _buildOfflineBanner(BuildContext context) {
    final banner = KineticOfflineBanner(language: currentLang);
    final hasScope =
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
        null;
    if (hasScope) {
      return banner;
    }
    return ProviderScope(child: banner);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackBadge = textScale >= 1.35;
    final calendarTap = onCalendarTap;
    final showInlineBadge = totalCount > 0 && !stackBadge;
    final showStackedBadge = totalCount > 0 && stackBadge;

    if (!showTitleRow && !showStackedBadge && !isOffline) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTitleRow)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isVi ? 'Hoạt động đã lưu' : 'Saved activities',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KineticTypography.tabEyebrowOf(colors),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          AppTranslations.get('workout_history', currentLang),
                          style: KineticTypography.tabTitleOf(colors),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (showInlineBadge || calendarTap != null)
                const SizedBox(width: KineticTokens.spaceSM),
              if (showInlineBadge)
                Flexible(
                  flex: 0,
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(
                      end: calendarTap != null ? KineticTokens.spaceXS : 0,
                    ),
                    child: _buildCountBadge(context, colors, isVi),
                  ),
                ),
              if (calendarTap != null)
                buildHistoryCalendarButton(
                  colors,
                  isVi: isVi,
                  isCalendarOpen: isCalendarOpen,
                  onPressed: calendarTap,
                ),
            ],
          ),
        if (showStackedBadge) ...[
          if (showTitleRow) const SizedBox(height: KineticTokens.spaceXXS),
          _buildCountBadge(context, colors, isVi),
        ],
        if (isOffline) ...[
          if (showTitleRow || showStackedBadge)
            const SizedBox(height: KineticTokens.spaceXS),
          _buildOfflineBanner(context),
        ],
      ],
    );
  }
}
