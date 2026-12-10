import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_page_data.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_page_item.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_split_layout.dart';
import 'package:fitness_exercise_application/shared/aetron/globe/globe_math_utils.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Scaffold, Theme;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const kWelcomeSeenPrefKey = 'aetron_welcome_seen_v1';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key, required this.onNext});

  final Future<void> Function() onNext;

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final GlobalKey _pageViewKey = GlobalKey();
  late final AnimationController _controller;
  late final PageController _pageController;

  int _currentPage = 0;
  bool _isNavigating = false;
  bool _didNavigate = false;
  bool _isAppActive = true;
  bool _reduceMotion = false;

  bool get _isLocked => _isNavigating || _didNavigate;

  bool get _hasAttachedPageController =>
      _pageController.hasClients && _pageController.positions.length == 1;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _isAppActive = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
      value: 0.25,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = NativeLiquidGlass.reduceMotionOf(context) || isFlutterTest;
    _syncAmbientAnimation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppActive = state == AppLifecycleState.resumed;
    _syncAmbientAnimation();
  }

  void _syncAmbientAnimation() {
    if (_reduceMotion || !_isAppActive) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 0.25;
      return;
    }
    if (!_controller.isAnimating) {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    _controller.dispose();
    super.dispose();
  }

  int _resolveSettledPage() {
    if (!_hasAttachedPageController) {
      return _currentPage.clamp(0, kWelcomePageCount - 1);
    }
    final raw = _pageController.page;
    if (raw == null || !raw.isFinite) {
      return _currentPage.clamp(0, kWelcomePageCount - 1);
    }
    return raw.round().clamp(0, kWelcomePageCount - 1);
  }

  void _navigateToPage(int targetIndex) {
    if (_isLocked || !_hasAttachedPageController) {
      return;
    }
    final target = targetIndex.clamp(0, kWelcomePageCount - 1);
    if (target == _resolveSettledPage()) {
      return;
    }
    if (_reduceMotion) {
      _pageController.jumpToPage(target);
      return;
    }
    unawaited(
      _pageController
          .animateToPage(
            target,
            duration: KineticTokens.animSlow,
            curve: Curves.easeOutCubic,
          )
          .catchError((Object error) => logWelcomeError('page animate', error)),
    );
  }

  Future<void> _goNext() async {
    if (_isLocked) {
      return;
    }
    final settled = _resolveSettledPage();
    if (settled >= kWelcomePageCount - 1) {
      await _completeOnboarding();
      return;
    }
    _navigateToPage(settled + 1);
  }

  void _goPrevious() {
    final settled = _resolveSettledPage();
    if (settled <= 0) {
      return;
    }
    _navigateToPage(settled - 1);
  }

  void _handleFinishError(
    Object error, {
    required bool isVi,
    required ModalRoute<dynamic>? route,
    required OverlayState? overlay,
  }) {
    logWelcomeError('finish failed', error);
    final canToast =
        mounted &&
        (route?.isCurrent ?? false) &&
        overlay != null &&
        overlay.mounted;
    if (canToast) {
      final message = isVi
          ? 'Không thể tiếp tục lúc này. Vui lòng thử lại.'
          : 'Could not continue right now. Please try again.';
      KineticToast.showOnOverlay(
        overlay,
        message,
        variant: KineticToastVariant.error,
      );
    }
    if (mounted && !_didNavigate) {
      setState(() => _isNavigating = false);
    }
  }

  Future<void> _completeOnboarding() async {
    if (_isLocked) {
      return;
    }
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    final route = ModalRoute.of(context);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    setState(() => _isNavigating = true);
    try {
      await widget.onNext();
      _didNavigate = true;
      final staysCurrent = mounted && (route?.isCurrent ?? false);
      if (staysCurrent && _isNavigating) {
        setState(() => _isNavigating = false);
      }
      if (staysCurrent) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && (route?.isCurrent ?? false) && _didNavigate) {
            setState(() => _didNavigate = false);
          }
        });
      }
    } catch (error) {
      _handleFinishError(error, isVi: isVi, route: route, overlay: overlay);
    }
  }

  Widget _buildPageView(
    List<WelcomePageData> pages,
    bool includeHero,
    double horizontalPadding,
  ) {
    return PageView.builder(
      key: _pageViewKey,
      controller: _pageController,
      physics: _isLocked ? const NeverScrollableScrollPhysics() : null,
      itemCount: pages.length,
      onPageChanged: (page) {
        final next = page.clamp(0, pages.length - 1);
        if (mounted && next != _currentPage) {
          setState(() => _currentPage = next);
        }
      },
      itemBuilder: (context, index) => WelcomePageItem(
        data: pages[index],
        animation: _controller,
        includeHero: includeHero,
        isLastPage: index == pages.length - 1,
        horizontalPadding: horizontalPadding,
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
    final pages = welcomePagesFor(isVi: isVi);
    final safeIndex = _currentPage.clamp(0, pages.length - 1);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final hPad = KineticTokens.horizontalPagePaddingOf(context);
    final layout = KineticAdaptiveLayout.of(context);
    final isDualPane = layout.isSplitHorizontal || layout.isTabletop;
    final compactExtra = MediaQuery.sizeOf(context).height < 720.0 ? 8.0 : 16.0;
    final pageView = _buildPageView(pages, !isDualPane, hPad);
    final controls = WelcomeBottomControls(
      isVi: isVi,
      isLastPage: safeIndex == pages.length - 1,
      currentPage: safeIndex,
      isNavigating: _isNavigating,
      didNavigate: _didNavigate,
      leftPad: hPad,
      rightPad: hPad,
      bottomPad: bottomInset + (isDualPane ? 14.0 : compactExtra),
      onNext: _goNext,
      onSelectPage: _navigateToPage,
    );
    if (isDualPane) {
      return WelcomeSplitLayout(
        activePage: pages[safeIndex],
        animation: _controller,
        pageView: pageView,
        bottomControls: controls,
        isVi: isVi,
        canGoBack: safeIndex > 0,
        isProcessing: _isLocked,
        isTabletop: layout.isTabletop,
        horizontalPadding: hPad,
        bottomInset: bottomInset,
        onBack: _goPrevious,
        onSkip: _completeOnboarding,
      );
    }
    return WelcomeCompactLayout(
      pageView: pageView,
      bottomControls: controls,
      isVi: isVi,
      canGoBack: safeIndex > 0,
      isProcessing: _isLocked,
      horizontalPadding: hPad,
      onBack: _goPrevious,
      onSkip: _completeOnboarding,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = resolveAetronContextColors(context);
    return CallbackShortcuts(
      bindings: buildWelcomeShortcuts(
        context,
        onPrevious: _goPrevious,
        onNext: _goNext,
        onSkip: _completeOnboarding,
      ),
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: Theme(
          data: applyAetronEffectiveColors(Theme.of(context), colors),
          child: Scaffold(
            backgroundColor: colors.background,
            body: KineticGlasslineScaffoldBody(
              showBottomScrim: false,
              child: Builder(builder: _buildContent),
            ),
          ),
        ),
      ),
    );
  }
}
