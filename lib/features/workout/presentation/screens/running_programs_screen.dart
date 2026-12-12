import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/constants/running_programs_catalog.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_guide_sheet.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/programs/program_metrics_formatter.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RunningProgramsScreen extends ConsumerStatefulWidget {
  const RunningProgramsScreen({super.key, this.initialProgramId});

  final String? initialProgramId;

  static final List<StructuredRunningProgram> programs =
      kRunningProgramsCatalog;

  static void showProgramGuide(
    BuildContext context,
    StructuredRunningProgram program,
  ) {
    showRunningProgramGuideSheet(context, program);
  }

  static String shortLevelLabel(StructuredRunningProgram prog, bool isVi) =>
      formatProgramLevel(prog, isVi);

  static String shortDistanceLabel(
    StructuredRunningProgram prog, {
    bool useMetric = true,
  }) => formatProgramDistance(prog, useMetric: useMetric);

  static String shortPaceLabel(
    StructuredRunningProgram prog, {
    bool useMetric = true,
  }) => formatProgramPace(prog, useMetric: useMetric);

  static String shortZoneLabel(StructuredRunningProgram prog) =>
      formatProgramZone(prog);

  @override
  ConsumerState<RunningProgramsScreen> createState() =>
      _RunningProgramsScreenState();
}

class _RunningProgramsScreenState extends ConsumerState<RunningProgramsScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _scrolled = false;
  Animation<double>? _routeAnimation;
  AnimationStatusListener? _routeStatusListener;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    if (widget.initialProgramId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scheduleInitialGuide();
      });
    }
  }

  @override
  void dispose() {
    _detachRouteListener();
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (_scrollController.positions.length != 1) {
      return;
    }
    final next = _scrollController.offset > 4.0;
    if (next != _scrolled) {
      setState(() => _scrolled = next);
    }
  }

  void _detachRouteListener() {
    final animation = _routeAnimation;
    final listener = _routeStatusListener;
    if (animation != null && listener != null) {
      animation.removeStatusListener(listener);
    }
    _routeAnimation = null;
    _routeStatusListener = null;
  }

  void _scheduleInitialGuide() {
    if (!mounted) {
      return;
    }
    final target = findProgramById(
      RunningProgramsScreen.programs,
      widget.initialProgramId,
    );
    if (target == null) {
      return;
    }
    final animation = ModalRoute.of(context)?.animation;
    if (animation != null && !animation.isCompleted) {
      void listener(AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          _detachRouteListener();
          if (mounted) {
            RunningProgramsScreen.showProgramGuide(context, target);
          }
        }
      }

      _routeAnimation = animation;
      _routeStatusListener = listener;
      animation.addStatusListener(listener);
      return;
    }
    RunningProgramsScreen.showProgramGuide(context, target);
  }

  void _startProgram(StructuredRunningProgram program) {
    Navigator.of(context).push(
      buildProgramAdaptiveRoute<void>(
        context,
        (_) => RecordScreen(
          activityType: 'running',
          requireGps: true,
          guidedProgram: program,
        ),
      ),
    );
  }

  Widget _buildCard(
    StructuredRunningProgram program,
    AppLanguage currentLang,
    bool useMetric,
  ) {
    return ProgramCard(
      program: program,
      currentLang: currentLang,
      useMetric: useMetric,
      onGuideTap: () =>
          RunningProgramsScreen.showProgramGuide(context, program),
      onStartTap: () => _startProgram(program),
    );
  }

  Widget _buildSplitList({
    required AppLanguage currentLang,
    required bool useMetric,
    required double hPad,
    required double topInset,
    required double bottomInset,
  }) {
    final items = RunningProgramsScreen.programs;
    final rowCount = (items.length + 1) ~/ 2;
    return ListView.separated(
      controller: _scrollController,
      padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
      itemCount: rowCount,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, rowIndex) {
        final left = items[rowIndex * 2];
        final rightIndex = rowIndex * 2 + 1;
        final right = rightIndex < items.length ? items[rightIndex] : null;
        return KineticAdaptiveSplitPane(
          spacing: KineticTokens.spaceMD,
          primary: Padding(
            padding: EdgeInsets.only(left: hPad),
            child: _buildCard(left, currentLang, useMetric),
          ),
          secondary: Padding(
            padding: EdgeInsets.only(right: hPad),
            child: right == null
                ? const SizedBox.shrink()
                : _buildCard(right, currentLang, useMetric),
          ),
        );
      },
    );
  }

  Widget _buildCompactList({
    required AppLanguage currentLang,
    required bool useMetric,
    required double hPad,
    required double topInset,
    required double bottomInset,
  }) {
    final items = RunningProgramsScreen.programs;
    return ListView.separated(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(hPad, topInset, hPad, bottomInset),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) =>
          _buildCard(items[index], currentLang, useMetric),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);
    final useMetric = ref.watch(
      metricUnitsPreferenceProvider.select((value) => value.value ?? true),
    );
    final isVi = currentLang == AppLanguage.vi;
    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final metrics = KineticAdaptiveLayout.of(context);
    final topPadding = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom + 24.0;
    final listTopInset = topPadding + 68.0;

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        topSafeArea: false,
        showBottomScrim: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: metrics.isSplitHorizontal
                  ? _buildSplitList(
                      currentLang: currentLang,
                      useMetric: useMetric,
                      hPad: hPad,
                      topInset: listTopInset,
                      bottomInset: bottomInset,
                    )
                  : _buildCompactList(
                      currentLang: currentLang,
                      useMetric: useMetric,
                      hPad: hPad,
                      topInset: listTopInset,
                      bottomInset: bottomInset,
                    ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: KineticScrollEdgeHeader(
                title: AppTranslations.get('runner_programs', currentLang),
                centerTitle: true,
                softEdge: false,
                scrolled: _scrolled,
                padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 8),
                leading: KineticGlassIconButton(
                  size: KineticTokens.minTouchTarget,
                  visualSize: KineticTokens.iconControlVisualSize,
                  blurBackdrop: !_scrolled,
                  label: isVi ? 'Quay lại' : 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: BladeIcon(
                    BladeIconName.chevL,
                    color: colors.textPrimary,
                    size: 18,
                    strokeWidth: 1.8,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
