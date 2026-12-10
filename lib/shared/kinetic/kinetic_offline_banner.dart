import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class KineticOfflineBanner extends ConsumerWidget {
  final AppLanguage? language;

  const KineticOfflineBanner({super.key, this.language});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final lang = language ?? ref.watch(appLanguageProvider);
    final isVi = lang == AppLanguage.vi;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final message = isVi
        ? 'Chế độ ngoại tuyến — Hiển thị dữ liệu đã lưu'
        : 'Offline mode — Showing saved data';

    return Semantics(
      liveRegion: true,
      container: true,
      label: message,
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: ShapeDecoration(
          color: colors.offlineBannerFill,
          shape: KineticTokens.squircleBorder(
            KineticTokens.radiusMD,
            side: BorderSide(
              color: colors.offlineBannerBorder,
              width: highContrast ? 1.5 : 1.0,
            ),
          ),
        ),
        child: Row(
          children: [
            NativeSfSymbol(
              symbol: 'wifi.slash',
              size: 18,
              color: colors.tertiaryText,
              strokeWidth: 1.8,
              fallback: Icon(
                CupertinoIcons.wifi_slash,
                color: colors.tertiaryText,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: KineticTypography.label.copyWith(
                  color: colors.tertiaryText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
