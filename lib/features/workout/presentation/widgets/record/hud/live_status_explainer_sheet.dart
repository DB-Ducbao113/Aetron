import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_top_bar_labels.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

Future<void> showLiveStatusExplainerSheet(
  BuildContext context, {
  required String source,
  required bool isGpsWeak,
  required bool isVi,
  String? environmentHint,
}) => showKineticGlassSheet<void>(
  context: context,
  builder: (sheetContext) => alignToRightPaneIfSplit(
    sheetContext,
    _LiveStatusExplainerSheet(
      source: source,
      isGpsWeak: isGpsWeak,
      isVi: isVi,
      environmentHint: environmentHint,
    ),
  ),
);

class _LiveStatusExplainerSheet extends StatelessWidget {
  const _LiveStatusExplainerSheet({
    required this.source,
    required this.isGpsWeak,
    required this.isVi,
    this.environmentHint,
  });

  final String source;
  final bool isGpsWeak;
  final bool isVi;
  final String? environmentHint;

  String _environmentDescription() {
    switch (environmentHint?.trim().toLowerCase()) {
      case 'outdoor':
        return isVi ? 'Ngoài trời' : 'Outdoor';
      case 'indoor':
        return isVi ? 'Trong nhà' : 'Indoor';
      case 'transition':
      case 'mixed':
        return isVi ? 'Đang chuyển tiếp' : 'Transitioning';
      default:
        return isVi ? 'Đang tự động nhận diện' : 'Detecting automatically';
    }
  }

  BladeIconName _environmentIcon() =>
      resolveRecordEnvironmentIcon(
        environmentHint: environmentHint,
        isPaused: false,
        isAutoPaused: false,
      ) ??
      BladeIconName.pulse;

  String _sourceDescription() {
    if (source == 'step_fallback') {
      return isVi
          ? 'Cảm biến bước chân trên thiết bị'
          : 'On-device step sensor';
    }
    if (source == 'unavailable') {
      return isVi
          ? 'Tạm thời chưa có nguồn đo quãng đường'
          : 'No distance source currently available';
    }
    if (isGpsWeak) {
      return isVi ? 'Định vị GPS (tín hiệu yếu)' : 'GPS positioning (weak)';
    }
    return isVi ? 'Định vị GPS ổn định' : 'GPS positioning (steady)';
  }

  String _tipDescription() {
    if (source == 'unavailable') {
      return isVi
          ? 'Di chuyển ra khu vực thoáng hoặc giữ máy ổn định khi bước đi.'
          : 'Move to an open area or keep the device steady while moving.';
    }
    if (source == 'step_fallback') {
      return isVi
          ? 'Khi ra không gian mở và GPS ổn định, quãng đường sẽ tự chuyển lại sang GPS.'
          : 'Distance switches back to GPS automatically once signal stabilizes outdoors.';
    }
    if (isGpsWeak) {
      return isVi
          ? 'Tránh mái che dày hoặc nhà cao tầng sát nhau để đường chạy mượt hơn.'
          : 'Move away from thick roofs or tall buildings for a cleaner route.';
    }
    return isVi
        ? 'Tín hiệu tốt, lộ trình và quãng đường đang được ghi nhận bình thường.'
        : 'Signal is clear. Your route and distance are recording normally.';
  }

  Widget _buildRow(
    BuildContext context,
    KineticColors colors, {
    required Widget leading,
    required String title,
    required String detail,
    required bool highContrast,
  }) => Container(
    padding: const EdgeInsets.all(12),
    decoration: ShapeDecoration(
      color: colors.glassInnerSurface(context, subtle: true),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
        side: BorderSide(
          color: highContrast
              ? colors.borderControl
              : colors.glassInnerBorder(context),
          width: highContrast ? 1.2 : 0.5,
        ),
      ),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: leading),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: KineticTypography.label.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: KineticTypography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    return KineticGlassBottomSheet(
      floating: true,
      highLegibility: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      showCloseButton: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Builder(
        builder: (sheetBodyContext) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  isVi ? 'Trạng thái ghi nhận' : 'Recording status',
                  style: KineticTypography.headlineSmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isVi
                    ? 'Thông tin môi trường và nguồn đo hiện tại.'
                    : 'Current environment and distance measurement source.',
                style: KineticTypography.bodySmall.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              _buildRow(
                sheetBodyContext,
                colors,
                leading: BladeIcon(
                  _environmentIcon(),
                  size: 16,
                  color: colors.primary,
                ),
                title: isVi ? 'Môi trường hiện tại' : 'Current environment',
                detail: _environmentDescription(),
                highContrast: highContrast,
              ),
              const SizedBox(height: 8),
              _buildRow(
                sheetBodyContext,
                colors,
                leading: RecordDistanceSourceGlyph(
                  source: source,
                  size: 16,
                  color: colors.primary,
                ),
                title: isVi ? 'Nguồn đo quãng đường' : 'Distance source',
                detail: _sourceDescription(),
                highContrast: highContrast,
              ),
              const SizedBox(height: 8),
              _buildRow(
                sheetBodyContext,
                colors,
                leading: BladeIcon(
                  BladeIconName.info,
                  size: 16,
                  color: colors.textSecondary,
                ),
                title: isVi ? 'Gợi ý tín hiệu' : 'Signal tip',
                detail: _tipDescription(),
                highContrast: highContrast,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
