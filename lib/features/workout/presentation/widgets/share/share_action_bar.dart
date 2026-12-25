import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_aspect_selector.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_theme_selector.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

const double _stackBreakpointWidth = 290.0;
const double _stackFontScaleThreshold = 20.0;

enum ShareActionKind { none, share, save, copy }

IconData _platformIcon(BladeIconName name, {required bool isIOS}) =>
    isIOS ? BladeIcon.iosIconDataFor(name) : BladeIcon.iconDataFor(name);

String _actionSemanticLabel({
  required bool isLoading,
  required String idleLabel,
  required String busyLabel,
}) => isLoading ? busyLabel : idleLabel;

class ShareSheetControls extends StatelessWidget {
  const ShareSheetControls({
    super.key,
    required this.selectedTheme,
    required this.selectedAspect,
    required this.activeAction,
    required this.shareButtonKey,
    required this.saveButtonKey,
    required this.isVi,
    required this.onThemeChanged,
    required this.onAspectChanged,
    required this.onShare,
    required this.onSave,
    required this.onCopy,
  });

  final ShareCardTheme selectedTheme;
  final ShareCardAspect selectedAspect;
  final ShareActionKind activeAction;
  final GlobalKey shareButtonKey;
  final GlobalKey saveButtonKey;
  final bool isVi;
  final ValueChanged<ShareCardTheme> onThemeChanged;
  final ValueChanged<ShareCardAspect> onAspectChanged;
  final VoidCallback onShare;
  final VoidCallback onSave;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final enabled = activeAction == ShareActionKind.none;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShareThemeSelector(
          selected: selectedTheme,
          enabled: enabled,
          isVi: isVi,
          onChanged: onThemeChanged,
        ),
        const SizedBox(height: 12),
        ShareAspectSelector(
          selected: selectedAspect,
          enabled: enabled,
          isVi: isVi,
          onChanged: onAspectChanged,
        ),
        const SizedBox(height: 16),
        ShareActionBar(
          shareButtonKey: shareButtonKey,
          saveButtonKey: saveButtonKey,
          activeAction: activeAction,
          isVi: isVi,
          onShare: onShare,
          onSave: onSave,
          onCopy: onCopy,
        ),
      ],
    );
  }
}

class ShareActionBar extends StatelessWidget {
  const ShareActionBar({
    super.key,
    required this.shareButtonKey,
    required this.saveButtonKey,
    required this.activeAction,
    required this.isVi,
    required this.onShare,
    required this.onSave,
    required this.onCopy,
  });

  final GlobalKey shareButtonKey;
  final GlobalKey saveButtonKey;
  final ShareActionKind activeAction;
  final bool isVi;
  final VoidCallback onShare;
  final VoidCallback onSave;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final isBusy = activeAction != ShareActionKind.none;
    final isSharing = activeAction == ShareActionKind.share;
    final isSaving = activeAction == ShareActionKind.save;
    final isCopying = activeAction == ShareActionKind.copy;
    final scaledBody = MediaQuery.textScalerOf(context).scale(14.0);
    final shareLabel = isVi ? 'Chia sẻ...' : 'Share...';
    final saveLabel = isVi ? 'Lưu ảnh' : 'Save image';
    final copyLabel = isVi ? 'Sao chép' : 'Copy text';
    final shareButton = KineticButton(
      key: shareButtonKey,
      label: shareLabel,
      semanticLabel: _actionSemanticLabel(
        isLoading: isSharing,
        idleLabel: shareLabel,
        busyLabel: isVi ? 'Đang chuẩn bị chia sẻ' : 'Preparing to share',
      ),
      icon: _platformIcon(BladeIconName.export, isIOS: isIOS),
      variant: KineticButtonVariant.primary,
      isLoading: isSharing,
      onPressed: isBusy ? null : onShare,
    );
    final saveButton = KineticButton(
      key: saveButtonKey,
      label: saveLabel,
      semanticLabel: _actionSemanticLabel(
        isLoading: isSaving,
        idleLabel: saveLabel,
        busyLabel: isVi ? 'Đang lưu ảnh' : 'Saving image',
      ),
      icon: _platformIcon(BladeIconName.download, isIOS: isIOS),
      variant: KineticButtonVariant.secondary,
      isLoading: isSaving,
      onPressed: isBusy ? null : onSave,
    );
    final copyButton = KineticButton(
      label: copyLabel,
      semanticLabel: _actionSemanticLabel(
        isLoading: isCopying,
        idleLabel: copyLabel,
        busyLabel: isVi ? 'Đang sao chép' : 'Copying text',
      ),
      icon: _platformIcon(BladeIconName.doc, isIOS: isIOS),
      variant: KineticButtonVariant.secondary,
      isLoading: isCopying,
      onPressed: isBusy ? null : onCopy,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackSecondary =
            constraints.maxWidth < _stackBreakpointWidth ||
            scaledBody > _stackFontScaleThreshold;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            shareButton,
            const SizedBox(height: 10),
            if (stackSecondary) ...[
              saveButton,
              const SizedBox(height: 10),
              copyButton,
            ] else
              Row(
                children: [
                  Expanded(child: saveButton),
                  const SizedBox(width: 10),
                  Expanded(child: copyButton),
                ],
              ),
          ],
        );
      },
    );
  }
}
