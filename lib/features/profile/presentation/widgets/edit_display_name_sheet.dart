import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/edit_display_name_counter.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_recovery_parts.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_safe_user_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const int _kDisplayNameHardMaxLength = 30;

Future<bool?> showEditDisplayNameSheet(
  BuildContext context, {
  String? currentName,
}) {
  return showKineticGlassSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => EditDisplayNameSheet(initialName: currentName),
  );
}

class EditDisplayNameSheet extends ConsumerStatefulWidget {
  const EditDisplayNameSheet({super.key, this.initialName});

  final String? initialName;

  @override
  ConsumerState<EditDisplayNameSheet> createState() =>
      _EditDisplayNameSheetState();
}

class _EditDisplayNameSheetState extends ConsumerState<EditDisplayNameSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameFocusNode = FocusNode();
  late final TextEditingController _nameController;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final metadata = getSafeProfileUser()?.userMetadata;
    final fallbackName =
        metadata?['display_name']?.toString() ??
        metadata?['full_name']?.toString() ??
        metadata?['name']?.toString() ??
        '';
    _nameController = TextEditingController(
      text: widget.initialName?.trim() ?? fallbackName.trim(),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocusNode.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final lang = ref.read(appLanguageProvider);
    final fallbackError = lang == AppLanguage.vi
        ? 'Không thể lưu tên gọi. Vui lòng thử lại.'
        : 'Could not update display name. Try again.';
    final newName = _nameController.text.trim();
    var didPop = false;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(data: {'display_name': newName}),
      );
      if (mounted) {
        didPop = true;
        Navigator.of(context).pop(true);
      }
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = sanitizeProfileAuthError(
            error.message,
            fallbackError,
          );
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = fallbackError);
      }
    } finally {
      if (mounted && !didPop) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildActions(BuildContext context, AppLanguage lang) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stacked = textScale >= 1.35 || MediaQuery.sizeOf(context).width < 340;
    final cancelButton = KineticButton(
      label: AppTranslations.get('cancel', lang),
      variant: KineticButtonVariant.secondary,
      onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
    );
    final saveButton = KineticButton(
      label: AppTranslations.get('save_changes', lang),
      icon: BladeIcon.iconDataFor(BladeIconName.check),
      variant: KineticButtonVariant.primary,
      isLoading: _isSaving,
      onPressed: _isSaving ? null : _saveName,
    );
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [saveButton, const SizedBox(height: 10), cancelButton],
      );
    }
    return Row(
      children: [
        Expanded(child: cancelButton),
        const SizedBox(width: KineticTokens.spaceSM),
        Expanded(flex: 2, child: saveButton),
      ],
    );
  }

  String? _validateName(String? value, AppLanguage lang, bool isVi) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return AppTranslations.get('display_name_empty', lang);
    }
    if (trimmed.length < 2) {
      return isVi
          ? 'Tên hiển thị phải có ít nhất 2 ký tự'
          : 'Display name must have at least 2 characters';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;
    final subtitle = isVi
        ? 'Tên này hiển thị trên trang chủ và hồ sơ của bạn.'
        : 'Shown on your home screen and profile.';

    return KineticGlassBottomSheet(
      floating: true,
      showCloseButton: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      padding: const EdgeInsets.fromLTRB(
        KineticTokens.spaceLG,
        10,
        KineticTokens.spaceLG,
        KineticTokens.spaceLG,
      ),
      child: SingleChildScrollView(
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: ShapeDecoration(
                        color: colors.primary.withValues(
                          alpha: colors.isDark ? 0.18 : 0.12,
                        ),
                        shape: KineticTokens.squircleBorder(
                          KineticTokens.radiusMD,
                        ),
                      ),
                      child: Center(
                        child: BladeIcon(
                          BladeIconName.user,
                          color: colors.primary,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: KineticTokens.spaceSM),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppTranslations.get(
                              'edit_display_name',
                              currentLang,
                            ),
                            textAlign: TextAlign.start,
                            style: KineticTypography.pageTitleCompact.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            textAlign: TextAlign.start,
                            style: KineticTypography.bodySmall.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: KineticTokens.spaceLG),
                KineticFormField(
                  controller: _nameController,
                  focusNode: _nameFocusNode,
                  autofocus: true,
                  clearable: true,
                  enabled: !_isSaving,
                  maxLength: _kDisplayNameHardMaxLength,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.name],
                  label: AppTranslations.get('display_name', currentLang),
                  placeholder: AppTranslations.get(
                    'display_name_hint',
                    currentLang,
                  ),
                  style: KineticTypography.bodyLarge.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  prefix: BladeIcon(
                    BladeIconName.user,
                    color: colors.primary,
                    size: 18,
                  ),
                  validator: (value) => _validateName(value, currentLang, isVi),
                  onSubmitted: (_) => _saveName(),
                ),
                EditDisplayNameCounter(
                  controller: _nameController,
                  currentLang: currentLang,
                  maxLength: _kDisplayNameHardMaxLength,
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: KineticTokens.spaceSM),
                  ProfileRecoveryBanner(message: _errorMessage!, isError: true),
                ],
                const SizedBox(height: KineticTokens.spaceLG),
                _buildActions(context, currentLang),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
