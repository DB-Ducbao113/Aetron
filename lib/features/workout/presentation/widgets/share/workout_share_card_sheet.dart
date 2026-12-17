import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_action_bar.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_aspect_selector.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_caption_builder.dart'
    as caption_builder;
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_canvas.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_exporter.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_metrics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_sheet_feedback.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_sheet_header.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_sheet_shell.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class WorkoutShareCardSheet extends StatefulWidget {
  const WorkoutShareCardSheet({
    super.key,
    this.ownerUserId,
    required this.activityType,
    required this.distanceKm,
    required this.durationSeconds,
    required this.avgSpeedKmh,
    required this.calories,
    this.coverage,
    this.isCoverageMalformed = false,
    required this.steps,
    required this.useMetricUnits,
    required this.currentLang,
    this.startedAt,
  });

  final String? ownerUserId;
  final String activityType;
  final double distanceKm;
  final int durationSeconds;
  final double avgSpeedKmh;
  final int calories;
  final MeasurementCoverage? coverage;
  final bool isCoverageMalformed;
  final int steps;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final DateTime? startedAt;

  static String buildShareCaption({
    required String activityType,
    required double distanceKm,
    required int durationSeconds,
    required double avgSpeedKmh,
    required int calories,
    MeasurementCoverage? coverage,
    bool isCoverageMalformed = false,
    required bool useMetricUnits,
    required AppLanguage currentLang,
  }) => caption_builder.buildShareCaption(
    activityType: activityType,
    distanceKm: distanceKm,
    durationSeconds: durationSeconds,
    avgSpeedKmh: avgSpeedKmh,
    calories: calories,
    coverage: coverage,
    isCoverageMalformed: isCoverageMalformed,
    useMetricUnits: useMetricUnits,
    currentLang: currentLang,
  );

  @override
  State<WorkoutShareCardSheet> createState() => _WorkoutShareCardSheetState();
}

class _WorkoutShareCardSheetState extends State<WorkoutShareCardSheet>
    with SingleTickerProviderStateMixin {
  final GlobalKey _captureKey = GlobalKey();
  final GlobalKey _shareButtonKey = GlobalKey();
  final GlobalKey _saveButtonKey = GlobalKey();

  late final DateTime _fallbackStartedAt;
  late final AnimationController _enterController;
  late final Animation<double> _enterScale;

  ShareCardTheme _selectedTheme = ShareCardTheme.aetronBlue;
  ShareCardAspect _selectedAspect = ShareCardAspect.portrait;
  ShareActionKind _activeAction = ShareActionKind.none;
  bool _entranceStarted = false;

  bool get _isVi => widget.currentLang == AppLanguage.vi;
  bool get _isBusy => _activeAction != ShareActionKind.none;
  bool _checkMounted() => mounted && _ownerIsCurrent;

  String? _openingOwner;
  bool _ownerInvalidated = false;
  ProviderContainer? _ownerContainer;
  ProviderSubscription<String?>? _ownerSubscription;
  bool _ownerAvailable = true;

  String? _readOwner() {
    try {
      final owner = _ownerContainer?.read(currentUserIdProvider);
      _ownerAvailable = true;
      return owner;
    } catch (_) {
      // A preview can have a scope without an initialized auth adapter.
      _ownerAvailable = false;
      return null;
    }
  }

  bool get _ownerIsCurrent =>
      !_ownerInvalidated && _readOwner() == _openingOwner && _ownerAvailable;

  void _closeForOwnerChange() {
    if (_ownerInvalidated) return;
    setState(() => _ownerInvalidated = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      final navigator = Navigator.of(context);
      if (route != null && route.isActive && !route.isFirst) {
        navigator.removeRoute(route);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
        null) {
      _ownerContainer = ProviderScope.containerOf(context, listen: false);
    }
    _openingOwner = widget.ownerUserId ?? _readOwner();
    _ownerSubscription = _ownerContainer?.listen<String?>(
      currentUserIdProvider,
      (_, next) {
        if (next != _openingOwner) _closeForOwnerChange();
      },
      onError: (_, _) {
        if (_ownerAvailable) _closeForOwnerChange();
      },
    );
    _fallbackStartedAt = DateTime.now();
    _enterController = AnimationController(
      vsync: this,
      duration: KineticTokens.motionCardEntrance,
    );
    _enterScale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _enterController,
        curve: KineticTokens.motionEntranceCurve,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final skip = isFlutterTest || NativeLiquidGlass.reduceMotionOf(context);
    if (skip) {
      _entranceStarted = true;
      if (_enterController.value != 1.0) {
        _enterController.stop();
        _enterController.value = 1.0;
      }
      return;
    }
    if (!_entranceStarted) {
      _entranceStarted = true;
      unawaited(_enterController.forward());
    }
  }

  @override
  void dispose() {
    _ownerSubscription?.close();
    _enterController.dispose();
    super.dispose();
  }

  ShareCardMetrics _resolveMetrics() => ShareCardMetrics.resolve(
    activityType: widget.activityType,
    distanceKm: widget.distanceKm,
    durationSeconds: widget.durationSeconds,
    avgSpeedKmh: widget.avgSpeedKmh,
    calories: widget.calories,
    steps: widget.steps,
    useMetricUnits: widget.useMetricUnits,
    currentLang: widget.currentLang,
    coverage: widget.coverage,
    isCoverageMalformed: widget.isCoverageMalformed,
    startedAt: widget.startedAt ?? _fallbackStartedAt,
  );

  String _currentCaption() => caption_builder.formatShareCaptionFromMetrics(
    _resolveMetrics(),
    currentLang: widget.currentLang,
  );

  void _handleClose() {
    if (mounted) {
      Navigator.maybeOf(context)?.maybePop();
    }
  }

  void _handleThemeChanged(ShareCardTheme theme) {
    if (_isBusy) {
      return;
    }
    setState(() => _selectedTheme = theme);
  }

  void _handleAspectChanged(ShareCardAspect aspect) {
    if (_isBusy) {
      return;
    }
    setState(() => _selectedAspect = aspect);
  }

  Future<void> _runExportAction(
    ShareActionKind kind,
    GlobalKey anchorKey,
    Future<ShareToastSpec?> Function(String caption, Rect origin) runner,
  ) async {
    if (_isBusy || !_checkMounted()) {
      return;
    }
    final overlay = captureShareToastOverlay(context);
    final origin = resolveSharePositionOrigin(
      anchorKey: anchorKey,
      fallbackContext: context,
    );
    final caption = _currentCaption();
    setState(() => _activeAction = kind);
    try {
      final feedback = await runner(caption, origin);
      if (_checkMounted() && feedback != null) {
        showShareToast(overlay, feedback);
      }
    } finally {
      if (mounted) {
        setState(() => _activeAction = ShareActionKind.none);
      }
    }
  }

  Future<void> _handleShare() => _runExportAction(
    ShareActionKind.share,
    _shareButtonKey,
    (caption, origin) async {
      final outcome = await shareWorkoutCardImage(
        captureKey: _captureKey,
        caption: caption,
        origin: origin,
        isMounted: _checkMounted,
      );
      return shareDispatchToastSpec(outcome, isVi: _isVi);
    },
  );

  Future<void> _handleSave() => _runExportAction(
    ShareActionKind.save,
    _saveButtonKey,
    (caption, origin) async {
      final outcome = await saveWorkoutCardImage(
        captureKey: _captureKey,
        caption: caption,
        origin: origin,
        isMounted: _checkMounted,
      );
      return shareSaveToastSpec(outcome, isVi: _isVi);
    },
  );

  Future<void> _handleCopyCaption() => _runExportAction(
    ShareActionKind.copy,
    _shareButtonKey,
    (caption, _) => copyShareCaption(caption, isVi: _isVi),
  );

  Widget _buildPreview(ShareCardMetrics metrics, {double? maxHeight}) =>
      ScaleTransition(
        scale: _enterScale,
        child: ShareCardCanvas(
          captureKey: _captureKey,
          metrics: metrics,
          theme: _selectedTheme,
          aspect: _selectedAspect,
          isVi: _isVi,
          maxHeight: maxHeight,
        ),
      );

  Widget _buildControls() => ShareSheetControls(
    selectedTheme: _selectedTheme,
    selectedAspect: _selectedAspect,
    activeAction: _activeAction,
    shareButtonKey: _shareButtonKey,
    saveButtonKey: _saveButtonKey,
    isVi: _isVi,
    onThemeChanged: _handleThemeChanged,
    onAspectChanged: _handleAspectChanged,
    onShare: _handleShare,
    onSave: _handleSave,
    onCopy: _handleCopyCaption,
  );

  @override
  Widget build(BuildContext context) {
    final owner = _readOwner();
    if (_ownerInvalidated || owner != _openingOwner) {
      if (!_ownerInvalidated) _closeForOwnerChange();
      return const SizedBox.shrink();
    }
    final metrics = _resolveMetrics();
    final layout = KineticAdaptiveLayout.of(context);
    final screenSize = MediaQuery.sizeOf(context);
    final controls = _buildControls();

    if (shouldUseWideShareShell(layout, screenSize)) {
      return ShareSheetWideShell(
        layout: layout,
        isVi: _isVi,
        onClose: _handleClose,
        previewBuilder: (maxHeight) =>
            _buildPreview(metrics, maxHeight: maxHeight),
        controls: controls,
      );
    }

    return KineticGlassBottomSheet(
      floating: true,
      showHandle: true,
      showCloseButton: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      onClose: _handleClose,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShareSheetHeader(isVi: _isVi),
            const SizedBox(height: 14),
            Center(child: _buildPreview(metrics)),
            const SizedBox(height: 16),
            controls,
          ],
        ),
      ),
    );
  }
}
