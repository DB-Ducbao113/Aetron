import 'dart:async';
import 'dart:math' as math;
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/core/services/session_revocation_guard.dart';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_keyboard_done_bar.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_form_controller.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_submission.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_top_bar.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({
    super.key,
    this.existingProfile,
    this.hideDisplayNameField = false,
  });

  final UserProfile? existingProfile;
  final bool hideDisplayNameField;

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  late final ProfileSetupFieldBundle _fields;
  late String _selectedGender;
  bool _isSaving = false;
  bool _isUpdatingUnits = false;
  bool _isLoggingOut = false;
  bool _scrolled = false;
  bool _hasNumericFocus = false;
  bool _hasInitializedUnits = false;
  bool _hasUserEditedBiometrics = false;
  bool _suppressBiometricEdits = false;

  bool get _isBusy => _isSaving || _isUpdatingUnits || _isLoggingOut;

  @override
  void initState() {
    super.initState();
    final metricPrefAsync = ref.read(metricUnitsPreferenceProvider);
    final useMetricUnits = metricPrefAsync.valueOrNull ?? true;
    _hasInitializedUnits = metricPrefAsync is AsyncData<bool>;
    _fields = ProfileSetupFieldBundle(
      initialDisplayName: extractInitialDisplayName(readSafeSetupUser()),
    );
    _runWithoutEditTracking(
      () => _fields.populate(widget.existingProfile, useMetricUnits),
    );
    _selectedGender = normalizeSetupGender(widget.existingProfile?.gender);
    for (final controller in _fields.biometricControllers) {
      controller.addListener(_handleBiometricEdited);
    }
    for (final node in _fields.numericFocusNodes) {
      node.addListener(_handleNumericFocusChange);
    }
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    for (final controller in _fields.biometricControllers) {
      controller.removeListener(_handleBiometricEdited);
    }
    for (final node in _fields.numericFocusNodes) {
      node.removeListener(_handleNumericFocusChange);
    }
    _fields.dispose();
    super.dispose();
  }

  void _runWithoutEditTracking(VoidCallback action) {
    _suppressBiometricEdits = true;
    try {
      action();
    } finally {
      _suppressBiometricEdits = false;
    }
  }

  void _handleBiometricEdited() {
    if (mounted && !_suppressBiometricEdits) {
      _hasUserEditedBiometrics = true;
    }
  }

  void _handleScroll() {
    if (!mounted || _scrollController.positions.length != 1) {
      return;
    }
    final offset = _scrollController.offset;
    if (!offset.isFinite) {
      return;
    }
    final next = offset > 4.0;
    if (next != _scrolled) {
      setState(() => _scrolled = next);
    }
  }

  void _handleNumericFocusChange() {
    if (!mounted) {
      return;
    }
    final next = _fields.numericFocusNodes.any((node) => node.hasFocus);
    if (next != _hasNumericFocus) {
      setState(() => _hasNumericFocus = next);
    }
  }

  void _handleMetricPrefLoaded(AsyncValue<bool>? _, AsyncValue<bool> next) {
    if (_hasInitializedUnits) {
      return;
    }
    if (next case AsyncData(:final value)) {
      _hasInitializedUnits = true;
      if (widget.existingProfile != null && !_hasUserEditedBiometrics) {
        _runWithoutEditTracking(
          () => _fields.populate(widget.existingProfile, value),
        );
      }
    }
  }

  Future<void> _saveProfile() async {
    final valid = _formKey.currentState?.validate() ?? false;
    if (_isBusy || !valid) {
      return;
    }
    dismissSetupKeyboard();
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final container = ProviderScope.containerOf(context, listen: false);
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    final existing = widget.existingProfile;
    final useMetricUnits =
        ref.read(metricUnitsPreferenceProvider).valueOrNull ?? true;
    var didPop = false;
    setState(() => _isSaving = true);
    try {
      await persistProfileSetup(
        fields: _fields,
        existing: existing,
        useMetricUnits: useMetricUnits,
        gender: _selectedGender,
        container: container,
      );
      showSetupOverlayToast(
        overlay,
        profileSetupSuccessMessage(isVi: isVi, isEditing: existing != null),
        KineticToastVariant.success,
      );
      didPop = completeProfileSetupNavigation(navigator, route);
    } catch (error) {
      if (error is SessionRevokedException ||
          error is AccountCleanupException) {
        if (navigator.mounted) {
          navigator.pushNamedAndRemoveUntil<void>(
            AppRouteNames.auth,
            (_) => false,
          );
          didPop = true;
        }
        showSetupOverlayToast(
          overlay,
          isVi
              ? 'Phiên đăng nhập đã kết thúc. Vui lòng đăng nhập lại.'
              : 'Your session has ended. Please sign in again.',
          KineticToastVariant.error,
        );
        return;
      }
      final message = isVi
          ? 'Chưa thể lưu hồ sơ. Vui lòng thử lại.'
          : 'Could not save your profile. Please try again.';
      reportProfileSetupFailure(
        tag: 'Save failed',
        error: error,
        overlay: overlay,
        message: message,
      );
    } finally {
      if (mounted && !didPop) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _setUseMetricUnits(bool useMetricUnits) async {
    if (_isBusy) {
      return;
    }
    final currentlyMetric =
        ref.read(metricUnitsPreferenceProvider).valueOrNull ?? true;
    if (currentlyMetric == useMetricUnits) {
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    _hasInitializedUnits = true;
    setState(() => _isUpdatingUnits = true);
    try {
      await persistMetricUnitsChoice(container, useMetricUnits);
      if (mounted) {
        _runWithoutEditTracking(
          () => _fields.convertDisplayedUnits(toMetric: useMetricUnits),
        );
      }
    } catch (error) {
      final message = isVi
          ? 'Chưa thể đổi đơn vị. Vui lòng thử lại.'
          : 'Could not switch units. Please try again.';
      reportProfileSetupFailure(
        tag: 'Unit update failed',
        error: error,
        overlay: overlay,
        message: message,
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingUnits = false);
      }
    }
  }

  Future<void> _handleLogout() async {
    if (_isBusy) {
      return;
    }
    var didNavigate = false;
    setState(() => _isLoggingOut = true);
    try {
      didNavigate = await confirmSetupLogout(context);
    } finally {
      if (mounted && !didNavigate) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<bool>>(
      metricUnitsPreferenceProvider,
      _handleMetricPrefLoaded,
    );
    final currentLang = ref.watch(appLanguageProvider);
    final isEditing = widget.existingProfile != null;
    final useMetricUnits =
        ref.watch(metricUnitsPreferenceProvider).valueOrNull ?? true;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final headerInset = estimateProfileSetupHeaderInset(
      context,
      currentLang,
      hPad,
    );
    final viewBottom = MediaQuery.viewPaddingOf(context).bottom;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final showDoneBar = isIOS && _hasNumericFocus && keyboardInset > 0;
    final accessoryGap = showDoneBar ? 48.0 : 0.0;
    final bottomPad =
        math.max(viewBottom, keyboardInset) +
        accessoryGap +
        KineticTokens.spaceXL;

    return ProfileSetupScaffoldShell(
      showDoneBar: showDoneBar,
      keyboardInset: keyboardInset,
      isVi: currentLang == AppLanguage.vi,
      onDismissKeyboard: dismissSetupKeyboard,
      header: ProfileSetupTopBar(
        currentLang: currentLang,
        isEditing: isEditing,
        scrolled: _scrolled,
        actionsEnabled: !_isBusy,
        horizontalPadding: hPad,
        onBack: () => trySafeMaybePop(context),
        onLogout: () => unawaited(_handleLogout()),
      ),
      body: ProfileSetupScrollBody(
        formKey: _formKey,
        scrollController: _scrollController,
        fields: _fields,
        currentLang: currentLang,
        useMetricUnits: useMetricUnits,
        isEditing: isEditing,
        hideDisplayNameField: widget.hideDisplayNameField,
        isSaving: _isSaving,
        isBusy: _isBusy,
        selectedGender: _selectedGender,
        horizontalPadding: hPad,
        topPadding: headerInset + KineticTokens.spaceSM,
        bottomPadding: bottomPad,
        onUnitsChanged: (value) => unawaited(_setUseMetricUnits(value)),
        onGenderChanged: (value) => setState(() => _selectedGender = value),
        onSubmit: _saveProfile,
      ),
    );
  }
}
