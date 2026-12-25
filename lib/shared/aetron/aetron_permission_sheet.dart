import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AetronPermissionKind { location, camera, photos, motion }

bool _resolvePermissionVietnamese(BuildContext context, bool? isVietnamese) {
  if (isVietnamese != null) {
    return isVietnamese;
  }
  final scope = context
      .findAncestorWidgetOfExactType<UncontrolledProviderScope>();
  if (scope != null) {
    return scope.container.read(appLanguageProvider) == AppLanguage.vi;
  }
  return Localizations.maybeLocaleOf(context)?.languageCode == 'vi';
}

Future<bool> showAetronPermissionSheet(
  BuildContext context, {
  required AetronPermissionKind kind,
  String? actionLabel,
  String? notNowLabel,
  bool? isVietnamese,
  bool highLegibility = false,
}) async {
  final isVi = _resolvePermissionVietnamese(context, isVietnamese);
  final result = await showKineticGlassSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _AetronPermissionSheet(
      kind: kind,
      actionLabel: actionLabel ?? (isVi ? 'Tiếp tục' : 'Continue'),
      notNowLabel: notNowLabel ?? (isVi ? 'Để sau' : 'Not now'),
      isVietnamese: isVi,
      highLegibility: highLegibility,
      onCancel: () {
        if (ModalRoute.of(sheetContext)?.isCurrent ?? false) {
          Navigator.of(sheetContext).pop(false);
        }
      },
      onContinue: () {
        if (ModalRoute.of(sheetContext)?.isCurrent ?? false) {
          Navigator.of(sheetContext).pop(true);
        }
      },
    ),
  );
  return result ?? false;
}

class _PermissionCopy {
  const _PermissionCopy({
    required this.icon,
    required this.title,
    required this.summary,
    required this.note,
  });

  final BladeIconName icon;
  final String title;
  final String summary;
  final String note;
}

class _AetronPermissionSheet extends StatelessWidget {
  const _AetronPermissionSheet({
    required this.kind,
    required this.actionLabel,
    required this.notNowLabel,
    required this.isVietnamese,
    required this.onCancel,
    required this.onContinue,
    this.highLegibility = false,
  });

  final AetronPermissionKind kind;
  final String actionLabel;
  final String notNowLabel;
  final bool isVietnamese;
  final VoidCallback onCancel;
  final VoidCallback onContinue;
  final bool highLegibility;

  static const Map<AetronPermissionKind, _PermissionCopy> _viCopy = {
    AetronPermissionKind.location: _PermissionCopy(
      icon: BladeIconName.pin,
      title: 'Bật định vị GPS',
      summary:
          'Định vị giúp ghi lại lộ trình, khoảng cách, tốc độ và tín hiệu GPS chính xác khi tập ngoài trời.',
      note: 'Chỉ sử dụng khi đang có buổi tập.',
    ),
    AetronPermissionKind.camera: _PermissionCopy(
      icon: BladeIconName.cam,
      title: 'Bật máy ảnh',
      summary:
          'Quyền máy ảnh giúp bạn chụp ảnh đại diện trực tiếp trong Aetron.',
      note: 'Chỉ sử dụng khi bạn chọn cập nhật ảnh đại diện.',
    ),
    AetronPermissionKind.photos: _PermissionCopy(
      icon: BladeIconName.layers,
      title: 'Bật thư viện ảnh',
      summary: 'Quyền thư viện ảnh giúp bạn chọn ảnh đại diện từ thiết bị.',
      note: 'Chỉ sử dụng cho ảnh bạn đã chọn.',
    ),
    AetronPermissionKind.motion: _PermissionCopy(
      icon: BladeIconName.run,
      title: 'Bật dữ liệu chuyển động',
      summary:
          'Quyền chuyển động hỗ trợ đếm bước chân khi không có GPS hoặc khi chạy trên máy.',
      note: 'Chỉ sử dụng trong suốt buổi tập.',
    ),
  };

  static const Map<AetronPermissionKind, _PermissionCopy> _enCopy = {
    AetronPermissionKind.location: _PermissionCopy(
      icon: BladeIconName.pin,
      title: 'Enable location',
      summary:
          'Location keeps your route, distance, pace, and GPS signal accurate during outdoor workouts.',
      note: 'Used only while a workout is active.',
    ),
    AetronPermissionKind.camera: _PermissionCopy(
      icon: BladeIconName.cam,
      title: 'Enable camera',
      summary:
          'Camera access lets you take a profile photo directly in Aetron.',
      note: 'Used only when you choose to update your profile image.',
    ),
    AetronPermissionKind.photos: _PermissionCopy(
      icon: BladeIconName.layers,
      title: 'Enable photo library',
      summary:
          'Photo access lets you choose a profile image from your library.',
      note: 'Used only for the image you select.',
    ),
    AetronPermissionKind.motion: _PermissionCopy(
      icon: BladeIconName.run,
      title: 'Enable motion data',
      summary:
          'Motion access supports step tracking when GPS is unavailable or not needed.',
      note: 'Used only during a workout session.',
    ),
  };

  _PermissionCopy _resolveCopy() => (isVietnamese ? _viCopy : _enCopy)[kind]!;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final copy = _resolveCopy();
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final leadingGlyph = kind == AetronPermissionKind.photos && isIOS
        ? NativeSfSymbol(
            symbol: 'photo.on.rectangle',
            size: 26,
            color: colors.primary,
            strokeWidth: 1.7,
            fallback: Icon(
              CupertinoIcons.photo_on_rectangle,
              size: 26,
              color: colors.primary,
            ),
          )
        : BladeIcon(copy.icon, color: colors.primary, size: 26);

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final cancelButton = KineticButton(
      label: notNowLabel,
      variant: KineticButtonVariant.secondary,
      height: KineticTokens.buttonHeightHero,
      onPressed: onCancel,
    );
    final continueButton = KineticButton(
      label: actionLabel,
      icon: BladeIcon.iconDataFor(BladeIconName.arrow),
      variant: KineticButtonVariant.primary,
      height: KineticTokens.buttonHeightHero,
      onPressed: onContinue,
    );

    return KineticGlassBottomSheet(
      floating: true,
      highLegibility: highLegibility,
      borderRadius: KineticTokens.radiusPartialSheet,
      showCloseButton: true,
      onClose: onCancel,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
      child: Builder(
        builder: (sheetBodyContext) => SingleChildScrollView(
          primary: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: ShapeDecoration(
                  color: colors.glassInnerTint(
                    sheetBodyContext,
                    colors.primary,
                    opaqueFallback: colors.primaryTint,
                  ),
                  shape: KineticTokens.squircleBorder(
                    KineticTokens.radiusLG,
                    side: BorderSide(
                      color: colors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                child: Center(child: leadingGlyph),
              ),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  copy.title,
                  style: KineticTypography.headlineSmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                copy.summary,
                style: KineticTypography.bodyMedium.copyWith(
                  color: colors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                copy.note,
                style: KineticTypography.bodySmall.copyWith(
                  color: colors.textMutedOnGlass,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 22),
              LayoutBuilder(
                builder: (_, constraints) {
                  if (textScale >= 1.35 || constraints.maxWidth < 280) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        continueButton,
                        const SizedBox(height: 10),
                        cancelButton,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(flex: 4, child: cancelButton),
                      const SizedBox(width: 10),
                      Expanded(flex: 5, child: continueButton),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
