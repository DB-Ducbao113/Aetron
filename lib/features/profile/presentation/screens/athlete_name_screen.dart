import 'dart:async';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_route_helper.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/athlete_name_card.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AthleteNameScreen extends ConsumerStatefulWidget {
  const AthleteNameScreen({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  ConsumerState<AthleteNameScreen> createState() => _AthleteNameScreenState();
}

class _AthleteNameScreenState extends ConsumerState<AthleteNameScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _nameFocusNode = FocusNode();
  final _scrollController = ScrollController();
  bool _isSaving = false;
  bool _isLoggingOut = false;
  bool _scrolled = false;
  String? _errorMessage;

  bool get _isBusy => _isSaving || _isLoggingOut;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _nameController.dispose();
    _nameFocusNode.dispose();
    super.dispose();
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

  void _handleSaveFailure(Object error, String friendlyError) {
    if (kDebugMode) {
      debugPrint(
        '[AthleteNameScreen] Name update failed: ${error.runtimeType}',
      );
    }
    if (mounted) {
      setState(() => _errorMessage = friendlyError);
    }
  }

  Future<void> _continue() async {
    final valid = _formKey.currentState?.validate() ?? false;
    if (_isBusy || !valid) {
      return;
    }
    dismissSetupKeyboard();
    final route = ModalRoute.of(context);
    final initialUserId = readSafeSetupUser()?.id;
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    final friendlyError = isVi
        ? 'Không thể lưu tên. Vui lòng thử lại.'
        : 'Could not save your name. Please try again.';
    final trimmedName = _nameController.text.trim();
    var didPop = false;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(data: {'display_name': trimmedName}),
      );
      final sameUser = readSafeSetupUser()?.id == initialUserId;
      final isCurrent = route?.isCurrent ?? false;
      if (mounted && isCurrent && sameUser) {
        didPop = true;
        widget.onComplete();
      }
    } catch (error) {
      _handleSaveFailure(error, friendlyError);
    } finally {
      if (mounted && !didPop) {
        setState(() => _isSaving = false);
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

  Widget _buildLogoutAction(KineticColors colors, bool isVi) {
    final button = KineticGlassIconButton(
      size: KineticTokens.minTouchTarget,
      visualSize: KineticTokens.iconControlVisualSize,
      blurBackdrop: !_scrolled,
      label: isVi ? 'Đăng xuất' : 'Sign out',
      icon: BladeIcon(
        BladeIconName.logout,
        color: colors.textSecondary,
        size: 18,
        strokeWidth: 1.7,
      ),
      onPressed: () => unawaited(_handleLogout()),
    );
    if (!_isBusy) {
      return button;
    }
    return Semantics(
      enabled: false,
      child: IgnorePointer(child: Opacity(opacity: 0.45, child: button)),
    );
  }

  Widget _buildScrollableBody({
    required BoxConstraints constraints,
    required double hPad,
    required double topPad,
    required double bottomPad,
    required bool isVi,
  }) {
    final availableHeight = constraints.maxHeight - topPad - bottomPad;
    final minHeight = availableHeight.isFinite
        ? math.max(0.0, availableHeight)
        : 0.0;

    return SingleChildScrollView(
      controller: _scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, bottomPad),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, minHeight: minHeight),
          child: IntrinsicHeight(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                KineticEntrance(
                  index: 1,
                  child: AthleteNameCard(
                    formKey: _formKey,
                    controller: _nameController,
                    focusNode: _nameFocusNode,
                    isVi: isVi,
                    enabled: !_isBusy,
                    errorMessage: _errorMessage,
                    onSubmitted: _continue,
                  ),
                ),
                const SizedBox(height: KineticTokens.spaceLG),
                const Spacer(flex: 2),
                KineticEntrance(
                  index: 2,
                  child: KineticButton(
                    label: isVi ? 'Tiếp tục' : 'Continue',
                    variant: KineticButtonVariant.primary,
                    isLoading: _isSaving,
                    onPressed: _isBusy ? null : _continue,
                    height: KineticTokens.buttonHeightHero,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLanguageProvider);
    final isVi = lang == AppLanguage.vi;
    final colors = context.kinetic;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final headerInset = estimateProfileHeaderInset(context, hasEyebrow: true);
    final viewBottom = MediaQuery.viewPaddingOf(context).bottom;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomPad = math.max(viewBottom, keyboardInset) + 24.0;

    return Scaffold(
      backgroundColor: colors.background,
      resizeToAvoidBottomInset: false,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: dismissSetupKeyboard,
        child: KineticGlasslineScaffoldBody(
          topSafeArea: false,
          showBottomScrim: false,
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, constraints) => _buildScrollableBody(
                  constraints: constraints,
                  hPad: hPad,
                  topPad: headerInset + 16.0,
                  bottomPad: bottomPad,
                  isVi: isVi,
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: KineticScrollEdgeHeader(
                  eyebrow: isVi ? 'Bắt đầu' : 'Get started',
                  title: isVi ? 'Thiết lập vận động viên' : 'Athlete setup',
                  scrolled: _scrolled,
                  padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 8),
                  trailing: _buildLogoutAction(colors, isVi),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
