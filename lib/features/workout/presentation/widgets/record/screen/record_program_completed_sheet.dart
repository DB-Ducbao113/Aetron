import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

void showRecordProgramCompletedSheet(
  BuildContext context, {
  required String programTitle,
  required bool isVi,
  required VoidCallback onFinishPressed,
}) {
  guardRecordAsync(
    showKineticGlassSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (modalContext) {
        final colors = modalContext.kinetic;
        final title = isVi ? 'Hoàn thành giáo án' : 'Program completed';
        final body = isVi
            ? 'Bạn đã hoàn thành toàn bộ các hiệp của "$programTitle". Bạn muốn làm gì tiếp theo?'
            : 'You completed all intervals of "$programTitle". What would you like to do next?';
        return alignToRightPaneIfSplit(
          modalContext,
          KineticGlassBottomSheet(
            floating: true,
            highLegibility: true,
            borderRadius: KineticTokens.radiusPartialSheet,
            showHandle: false,
            showCloseButton: true,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.successText,
                        ),
                        child: SizedBox.square(
                          dimension: 52,
                          child: Center(
                            child: BladeIcon(
                              BladeIconName.trophy,
                              color: colors.onPrimary,
                              size: 26,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            textAlign: TextAlign.start,
                            style: KineticTypography.headlineMedium.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    body,
                    textAlign: TextAlign.start,
                    style: KineticTypography.bodyMedium.copyWith(
                      color: colors.textSecondary,
                      height: 1.42,
                    ),
                  ),
                  const SizedBox(height: 20),
                  KineticButton(
                    label: isVi ? 'Tiếp tục chạy tự do' : 'Continue free run',
                    icon: BladeIcon.iconDataFor(BladeIconName.play),
                    variant: KineticButtonVariant.primary,
                    height: 50,
                    preferNativeGlass: false,
                    onPressed: () => popRecordRouteIfCurrent(modalContext),
                  ),
                  const SizedBox(height: 10),
                  KineticButton(
                    label: isVi
                        ? 'Kết thúc và xem kết quả'
                        : 'Finish and view summary',
                    icon: BladeIcon.iconDataFor(BladeIconName.flag),
                    variant: KineticButtonVariant.secondary,
                    height: KineticTokens.buttonHeightHero,
                    preferNativeGlass: false,
                    onPressed: () {
                      if (popRecordRouteIfCurrent(modalContext)) {
                        onFinishPressed();
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
    'RecordProgramCompleted',
  );
}
