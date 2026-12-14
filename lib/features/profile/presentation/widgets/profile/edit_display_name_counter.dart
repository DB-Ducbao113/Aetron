import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

const int kDisplayNameRecommendedLength = 24;
const int kDisplayNameDefaultMaxLength = 30;

class EditDisplayNameCounter extends StatelessWidget {
  const EditDisplayNameCounter({
    super.key,
    required this.controller,
    required this.currentLang,
    this.maxLength = kDisplayNameDefaultMaxLength,
  });

  final TextEditingController controller;
  final AppLanguage currentLang;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final advisoryText = isVi
        ? 'Nên giữ dưới 24 ký tự để hiển thị trọn vẹn trên thẻ hồ sơ.'
        : 'Keep under 24 characters so it fits cleanly on your profile card.';

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (_, value, _) {
        final length = value.text.characters.length;
        final isAtLimit = length >= maxLength;
        final isLong = length > kDisplayNameRecommendedLength;
        final tone = isAtLimit
            ? colors.dangerText
            : (isLong ? colors.tertiaryText : colors.textMuted);
        return Padding(
          padding: const EdgeInsets.only(top: 6, left: 2, right: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: isLong
                    ? Text(
                        advisoryText,
                        style: KineticTypography.caption.copyWith(
                          color: tone,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(width: 8),
              Text(
                '$length / $maxLength',
                style: KineticTypography.caption.copyWith(
                  color: tone,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: KineticTypography.tabularFigures,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
