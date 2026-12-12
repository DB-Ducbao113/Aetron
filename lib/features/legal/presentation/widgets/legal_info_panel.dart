import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class LegalInfoPanel extends StatelessWidget {
  const LegalInfoPanel({
    super.key,
    this.title,
    this.message,
    this.lang = AppLanguage.en,
  });

  final String? title;
  final String? message;
  final AppLanguage lang;

  String _resolveTitle() {
    final custom = title;
    if (custom != null) {
      return custom;
    }
    return lang == AppLanguage.vi
        ? 'Cảnh báo Sức khỏe & Thể thao'
        : 'Fitness & Health Disclaimer';
  }

  String _resolveMessage() {
    final custom = message;
    if (custom != null) {
      return custom;
    }
    return lang == AppLanguage.vi
        ? 'Aetron được thiết kế để hỗ trợ theo dõi và phân tích các hoạt động thể thao cá nhân. Ứng dụng không phải là thiết bị y tế và không đưa ra lời khuyên, chẩn đoán hay phác đồ điều trị y khoa. Bạn nên tham khảo ý kiến bác sĩ trước khi bắt đầu hoặc thay đổi bất kỳ chương trình tập luyện cường độ cao nào.'
        : 'Aetron is designed to help you track and understand your fitness activities. It is not a medical device and does not provide medical advice, diagnosis, or treatment. Always consult a physician before starting any vigorous exercise program.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final borderColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;

    final resolvedTitle = _resolveTitle();
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colors.surface1,
          shape: KineticTokens.squircleBorder(
            KineticTokens.radiusLG,
            side: BorderSide(
              color: borderColor,
              width: highContrast ? 1.5 : 0.5,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(KineticTokens.spaceMD),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox.square(
                dimension: 32.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryTint,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: BladeIcon(
                      BladeIconName.info,
                      color: colors.primary,
                      size: 18.0,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: resolvedTitle.trim().isNotEmpty,
                      child: Text(
                        resolvedTitle,
                        style: KineticTypography.headlineSmall.copyWith(
                          color: colors.textPrimary,
                          fontSize: 15.0,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    Text(
                      _resolveMessage(),
                      style: KineticTypography.bodyMedium.copyWith(
                        color: colors.textSecondary,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
