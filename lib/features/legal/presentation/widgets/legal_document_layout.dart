import 'dart:async';
import 'dart:math' as math;

import 'package:fitness_exercise_application/core/legal/legal_documents.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_adaptive_views.dart';
import 'package:fitness_exercise_application/features/legal/presentation/widgets/legal_document_body.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/widgets.dart';

const String kLegalLastUpdatedVi = 'Tháng 7, 2026';
const String kLegalLastUpdatedEn = 'July 2026';

class LegalDocumentLayout extends StatefulWidget {
  const LegalDocumentLayout({
    super.key,
    required this.title,
    required this.lastUpdated,
    required this.sections,
    required this.lang,
    this.showDisclaimer = true,
  });

  static String lastUpdatedFor(AppLanguage lang) =>
      lang == AppLanguage.vi ? kLegalLastUpdatedVi : kLegalLastUpdatedEn;

  final String title;
  final String lastUpdated;
  final List<LegalDocumentSection> sections;
  final AppLanguage lang;
  final bool showDisclaimer;

  @override
  State<LegalDocumentLayout> createState() => _LegalDocumentLayoutState();
}

class _LegalDocumentLayoutState extends State<LegalDocumentLayout> {
  late final ScrollController _scrollController;
  late final ScrollController _tocScrollController;
  late List<GlobalKey> _sectionKeys;
  bool _scrolled = false;
  bool _tocScrolled = false;
  bool _scrollSyncScheduled = false;
  int _activeSectionIndex = 0;
  bool _didPop = false;

  @override
  void initState() {
    super.initState();
    _sectionKeys = _createSectionKeys(widget.sections.length);
    _scrollController = ScrollController(
      onAttach: (_) => _scheduleScrollSync(),
      onDetach: (_) => _scheduleScrollSync(),
    )..addListener(_handleScroll);
    _tocScrollController = ScrollController(
      onAttach: (_) => _scheduleScrollSync(),
      onDetach: (_) => _scheduleScrollSync(),
    )..addListener(_handleTocScroll);
  }

  @override
  void didUpdateWidget(covariant LegalDocumentLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    final keysInvalid =
        oldWidget.sections.length != widget.sections.length ||
        oldWidget.title != widget.title;
    if (keysInvalid) {
      _sectionKeys = _createSectionKeys(widget.sections.length);
      final maxIndex = math.max(0, widget.sections.length - 1);
      _activeSectionIndex = _activeSectionIndex.clamp(0, maxIndex);
    }
    if (keysInvalid ||
        oldWidget.sections != widget.sections ||
        oldWidget.lang != widget.lang) {
      _scheduleScrollSync();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _tocScrollController.removeListener(_handleTocScroll);
    _scrollController.dispose();
    _tocScrollController.dispose();
    super.dispose();
  }

  List<GlobalKey> _createSectionKeys(int count) =>
      List<GlobalKey>.generate(count, (_) => GlobalKey());

  void _scheduleScrollSync() {
    if (_scrollSyncScheduled || !mounted) {
      return;
    }
    _scrollSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollSyncScheduled = false;
      if (!mounted) {
        return;
      }
      _handleScroll();
      _handleTocScroll();
    });
  }

  void _resetMainScrollState() {
    if (_scrolled || _activeSectionIndex != 0) {
      setState(() {
        _scrolled = false;
        _activeSectionIndex = 0;
      });
    }
  }

  void _handleScroll() {
    if (!mounted) {
      return;
    }
    if (_scrollController.positions.length != 1) {
      _resetMainScrollState();
      return;
    }
    final offset = _scrollController.offset;
    if (!offset.isFinite) {
      return;
    }
    final nextScrolled = offset > 4.0;
    final nextActive = resolveLegalActiveSectionIndex(_sectionKeys);
    if (nextScrolled != _scrolled || nextActive != _activeSectionIndex) {
      setState(() {
        _scrolled = nextScrolled;
        _activeSectionIndex = nextActive;
      });
    }
  }

  void _handleTocScroll() {
    if (!mounted) {
      return;
    }
    if (_tocScrollController.positions.length != 1) {
      if (_tocScrolled) {
        setState(() => _tocScrolled = false);
      }
      return;
    }
    final offset = _tocScrollController.offset;
    if (!offset.isFinite) {
      return;
    }
    final nextScrolled = offset > 4.0;
    if (nextScrolled != _tocScrolled) {
      setState(() => _tocScrolled = nextScrolled);
    }
  }

  void _jumpToSection(int index) {
    if (!mounted || index < 0 || index >= _sectionKeys.length) {
      return;
    }
    final targetContext = _sectionKeys[index].currentContext;
    if (!isLegalTargetRenderReady(targetContext)) {
      return;
    }
    if (_activeSectionIndex != index) {
      setState(() => _activeSectionIndex = index);
    }
    final reduceMotion =
        NativeLiquidGlass.reduceMotionOf(context) || isFlutterTest;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 300);
    unawaited(
      Scrollable.ensureVisible(
        targetContext!,
        duration: duration,
        curve: Curves.easeOutCubic,
        alignment: resolveLegalJumpAlignment(context, _scrollController),
      ).catchError((Object error) {
        if (kDebugMode) {
          debugPrint('[LegalJump] ${error.runtimeType}');
        }
      }),
    );
  }

  void _handleBack() {
    if (!mounted || _didPop) {
      return;
    }
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final isCurrent = route?.isCurrent ?? false;
    if (navigator.mounted && isCurrent && navigator.canPop()) {
      _didPop = true;
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = widget.lang == AppLanguage.vi;
    final hPad = KineticTokens.horizontalPagePaddingOf(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final topClearance = resolveLegalHeaderClearance(context);
    final isSplit = KineticAdaptiveLayout.of(context).isSplitHorizontal;
    final body = LegalDocumentBody(
      title: widget.title,
      lastUpdated: widget.lastUpdated,
      sections: widget.sections,
      sectionKeys: _sectionKeys,
      lang: widget.lang,
      showDisclaimer: widget.showDisclaimer,
      includeInlineToc: !isSplit,
      activeSectionIndex: _activeSectionIndex,
      onSelectSection: _jumpToSection,
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        showBottomScrim: false,
        topSafeArea: false,
        child: isSplit
            ? LegalSplitView(
                title: widget.title,
                lang: widget.lang,
                sections: widget.sections,
                activeSectionIndex: _activeSectionIndex,
                scrolled: _scrolled,
                tocScrolled: _tocScrolled,
                horizontalPadding: hPad,
                trailingPadding: hPad,
                topClearance: topClearance,
                bottomInset: bottomInset,
                scrollController: _scrollController,
                tocScrollController: _tocScrollController,
                body: body,
                onBack: _handleBack,
                onSelectSection: _jumpToSection,
              )
            : LegalCompactView(
                title: widget.title,
                isVi: isVi,
                scrolled: _scrolled,
                horizontalPadding: hPad,
                topClearance: topClearance,
                bottomInset: bottomInset,
                scrollController: _scrollController,
                body: body,
                onBack: _handleBack,
              ),
      ),
    );
  }
}
