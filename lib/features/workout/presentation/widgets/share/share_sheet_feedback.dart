import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_exporter.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

typedef ShareToastSpec = ({String message, KineticToastVariant variant});

OverlayState? captureShareToastOverlay(BuildContext context) {
  if (!context.mounted) {
    return null;
  }
  return Overlay.maybeOf(context, rootOverlay: true) ??
      Navigator.maybeOf(context, rootNavigator: true)?.overlay;
}

void showShareToast(OverlayState? overlay, ShareToastSpec spec) {
  if (overlay == null || !overlay.mounted) {
    return;
  }
  KineticToast.showOnOverlay(overlay, spec.message, variant: spec.variant);
}

ShareToastSpec? shareDispatchToastSpec(
  ShareDispatchOutcome outcome, {
  required bool isVi,
}) => switch (outcome) {
  ShareDispatchOutcome.shared || ShareDispatchOutcome.aborted => null,
  ShareDispatchOutcome.captureFailed => (
    message: isVi
        ? 'Không thể tạo ảnh buổi tập lúc này.'
        : 'Unable to prepare the workout image right now.',
    variant: KineticToastVariant.error,
  ),
  ShareDispatchOutcome.failed => (
    message: isVi
        ? 'Không thể mở bảng chia sẻ lúc này.'
        : 'Unable to open the share sheet right now.',
    variant: KineticToastVariant.error,
  ),
};

ShareToastSpec? shareSaveToastSpec(
  ShareSaveOutcome outcome, {
  required bool isVi,
}) => switch (outcome) {
  ShareSaveOutcome.dismissed || ShareSaveOutcome.aborted => null,
  ShareSaveOutcome.saved => (
    message: isVi
        ? 'Đã lưu ảnh buổi tập vào thư viện ảnh.'
        : 'Workout image saved to Photos.',
    variant: KineticToastVariant.success,
  ),
  ShareSaveOutcome.webShared => (
    message: isVi
        ? 'Ảnh buổi tập đã sẵn sàng để lưu.'
        : 'Workout image is ready to save.',
    variant: KineticToastVariant.success,
  ),
  ShareSaveOutcome.permissionDenied => (
    message: isVi
        ? 'Vui lòng cấp quyền truy cập ảnh để lưu.'
        : 'Please allow photo access to save.',
    variant: KineticToastVariant.warning,
  ),
  ShareSaveOutcome.captureFailed => (
    message: isVi
        ? 'Không thể tạo ảnh buổi tập lúc này.'
        : 'Unable to prepare the workout image right now.',
    variant: KineticToastVariant.error,
  ),
  ShareSaveOutcome.failed => (
    message: isVi
        ? 'Không thể lưu ảnh buổi tập lúc này.'
        : 'Unable to save the workout image right now.',
    variant: KineticToastVariant.error,
  ),
};

ShareToastSpec shareCopyToastSpec({
  required bool succeeded,
  required bool isVi,
}) {
  if (succeeded) {
    return (
      message: isVi
          ? 'Đã sao chép nội dung buổi tập.'
          : 'Workout caption copied.',
      variant: KineticToastVariant.success,
    );
  }
  return (
    message: isVi
        ? 'Không thể sao chép nội dung lúc này.'
        : 'Unable to copy the caption right now.',
    variant: KineticToastVariant.error,
  );
}

Future<ShareToastSpec> copyShareCaption(
  String caption, {
  required bool isVi,
}) async {
  try {
    await Clipboard.setData(ClipboardData(text: caption));
    return shareCopyToastSpec(succeeded: true, isVi: isVi);
  } on Object {
    return shareCopyToastSpec(succeeded: false, isVi: isVi);
  }
}
