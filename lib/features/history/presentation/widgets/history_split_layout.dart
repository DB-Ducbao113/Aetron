import 'dart:math' as math;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_coverage_cache.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_workout_detail_preview.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_top_bar.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

typedef HistoryViewSlot = ({
  Widget body,
  int count,
  bool calendarOpen,
  VoidCallback? onCalendarTap,
});

HistoryViewSlot buildHistoryEmptyViewSlot(
  Widget body, {
  required VoidCallback onResetScroll,
}) {
  onResetScroll();
  return (body: body, count: 0, calendarOpen: false, onCalendarTap: null);
}

HistoryViewSlot buildHistoryStatusSlot({
  required double hPad,
  required double topPad,
  required double bottomPad,
  required AppLanguage currentLang,
  required bool isOffline,
  required double topGap,
  required Widget content,
  required VoidCallback onResetScroll,
}) => buildHistoryEmptyViewSlot(
  HistoryStatusScroll(
    hPad: hPad,
    topPad: topPad,
    bottomPad: bottomPad,
    currentLang: currentLang,
    isOffline: isOffline,
    topGap: topGap,
    showInlineTitle: false,
    content: content,
  ),
  onResetScroll: onResetScroll,
);

WorkoutSession? resolveSelectedHistoryWorkout(
  List<WorkoutSession> items,
  String? activeId,
) {
  if (items.isEmpty) {
    return null;
  }
  if (activeId == null) {
    return items.first;
  }
  for (final item in items) {
    if (item.id == activeId) {
      return item;
    }
  }
  return items.first;
}

class HistoryStatusScroll extends StatelessWidget {
  final double hPad;
  final double topPad;
  final double bottomPad;
  final AppLanguage currentLang;
  final bool isOffline;
  final double topGap;
  final bool showInlineTitle;
  final Widget content;

  const HistoryStatusScroll({
    super.key,
    required this.hPad,
    this.topPad = KineticTokens.spaceSM,
    required this.bottomPad,
    required this.currentLang,
    required this.isOffline,
    required this.topGap,
    this.showInlineTitle = true,
    required this.content,
  });

  @override
  Widget build(BuildContext context) {
    final showBannerRow = showInlineTitle || isOffline;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, bottomPad),
          sliver: SliverList.list(
            children: [
              if (showBannerRow)
                KineticHistoryTopBar(
                  totalCount: 0,
                  currentLang: currentLang,
                  isOffline: isOffline,
                  showTitleRow: showInlineTitle,
                ),
              SizedBox(height: topGap),
              content,
            ],
          ),
        ),
      ],
    );
  }
}

class HistorySplitLayout extends StatelessWidget {
  final KineticLayoutMetrics metrics;
  final Widget masterPane;
  final WorkoutSession? selectedWorkout;
  final HistoryCoverageCache coverageCache;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final double hPad;
  final double topPad;
  final double bottomPad;

  const HistorySplitLayout({
    super.key,
    required this.metrics,
    required this.masterPane,
    required this.selectedWorkout,
    required this.coverageCache,
    required this.useMetricUnits,
    required this.currentLang,
    required this.hPad,
    this.topPad = KineticTokens.spaceSM,
    required this.bottomPad,
  });

  @override
  Widget build(BuildContext context) {
    final detailPane = NotificationListener<ScrollNotification>(
      onNotification: (_) => true,
      child: SingleChildScrollView(
        primary: false,
        padding: EdgeInsetsDirectional.fromSTEB(0, topPad, hPad, bottomPad),
        child: HistoryWorkoutDetailPreview(
          workout: selectedWorkout,
          coverageCache: coverageCache,
          useMetricUnits: useMetricUnits,
          currentLang: currentLang,
        ),
      ),
    );
    final rightInset = MediaQuery.viewPaddingOf(context).right;
    final honorCrease =
        metrics.hasHinge ||
        metrics.creaseGap >= KineticAdaptiveLayout.minCreaseBuffer;
    return LayoutBuilder(
      builder: (context, constraints) {
        final leftOffset = math.max(
          0.0,
          metrics.size.width - constraints.maxWidth - rightInset,
        );
        if (honorCrease && leftOffset > 1.0) {
          final gap = math.min(metrics.creaseGap, constraints.maxWidth);
          final maxLeft = math.max(0.0, constraints.maxWidth - gap);
          final leftWidth = (metrics.primaryPaneExtent - leftOffset).clamp(
            0.0,
            maxLeft,
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: leftWidth, child: masterPane),
              SizedBox(width: gap),
              Expanded(child: detailPane),
            ],
          );
        }
        return KineticAdaptiveSplitPane(
          spacing: KineticTokens.spaceMD,
          primaryFlex: 5,
          secondaryFlex: 5,
          primary: masterPane,
          secondary: detailPane,
        );
      },
    );
  }
}

class AnimatedHistorySliver extends StatefulWidget {
  final String transitionId;
  final Duration duration;
  final Widget sliver;

  const AnimatedHistorySliver({
    super.key,
    required this.transitionId,
    required this.duration,
    required this.sliver,
  });

  @override
  State<AnimatedHistorySliver> createState() => _AnimatedHistorySliverState();
}

class _AnimatedHistorySliverState extends State<AnimatedHistorySliver>
    with SingleTickerProviderStateMixin {
  static final Animatable<double> _fadeTween = CurveTween(
    curve: Curves.easeOutCubic,
  );
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    );
    _opacity = _controller.drive(_fadeTween);
  }

  @override
  void didUpdateWidget(covariant AnimatedHistorySliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
      if (widget.duration == Duration.zero) {
        _controller.value = 1.0;
      }
    }
    if (oldWidget.transitionId != widget.transitionId) {
      if (widget.duration == Duration.zero || isFlutterTest) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SliverFadeTransition(opacity: _opacity, sliver: widget.sliver);
}

class HistoryErrorStatePanel extends StatelessWidget {
  final AppLanguage currentLang;
  final VoidCallback onRetry;

  const HistoryErrorStatePanel({
    super.key,
    required this.currentLang,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final isVi = currentLang == AppLanguage.vi;
    return KineticStatePanel(
      tone: KineticStateTone.error,
      title: isVi ? 'Không thể tải lịch sử tập' : 'History unavailable',
      message: isVi
          ? 'Vui lòng kiểm tra kết nối và thử tải lại.'
          : 'Check your connection and try again.',
      retryLabel: isVi ? 'Thử lại' : 'Retry',
      language: currentLang,
      onRetry: onRetry,
    );
  }
}
