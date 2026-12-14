import 'dart:async';
import 'dart:io';

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/activity/presentation/screens/activity_screen.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:fitness_exercise_application/features/history/presentation/screens/calendar_screen.dart';
import 'package:fitness_exercise_application/features/home/presentation/screens/home_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_screen.dart';
import 'package:fitness_exercise_application/features/shell/presentation/providers/main_tab_controller_provider.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_floating_sidebar.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/shell_fade_indexed_stack.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/shell_minimize_dock_host.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MainShell extends ConsumerStatefulWidget {
  final int initialIndex;

  const MainShell({super.key, this.initialIndex = 0});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  // Keep tab indices [0..4] stable for cross-tab callers across the app:
  // 0 = Home, 1 = Record/Activity (center CTA), 2 = History, 3 = Analytics, 4 = Profile.
  final _profileScrollController = ScrollController();
  late final _screens = [
    const HomeScreen(),
    const ActivityScreen(),
    const CalendarScreen(),
    const StatsScreen(),
    ProfileScreen(scrollController: _profileScrollController),
  ];
  final Set<int> _visitedTabs = {};
  HttpServer? _debugServer;

  @override
  void initState() {
    super.initState();
    _visitedTabs.add(ref.read(mainTabControllerProvider));
    WidgetsBinding.instance.addObserver(this);
    unawaited(NativeLiquidGlass.syncAccessibilityState());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(mainTabControllerProvider.notifier).state =
            widget.initialIndex;
      }
    });
    if (!kIsWeb && kDebugMode && kDebugBypassAuth) {
      _startDebugServer();
    }
  }

  void _startDebugServer() async {
    try {
      _debugServer = await HttpServer.bind(InternetAddress.anyIPv4, 8888);
      _debugServer!.listen((request) async {
        final path = request.uri.path;
        if (path == '/tab') {
          final indexStr = request.uri.queryParameters['index'];
          final idx = int.tryParse(indexStr ?? '');
          if (idx != null && idx >= 0 && idx < 5 && mounted) {
            ref.read(mainTabControllerProvider.notifier).state = idx;
            request.response.statusCode = HttpStatus.ok;
            request.response.write('OK: switched to tab $idx');
            await request.response.close();
            return;
          }
        } else if (path == '/theme') {
          final modeStr = request.uri.queryParameters['mode'];
          if (modeStr == 'dark') {
            await ref
                .read(themeModeProvider.notifier)
                .setThemeMode(ThemeMode.dark);
            request.response.statusCode = HttpStatus.ok;
            request.response.write('OK: switched to dark mode');
            await request.response.close();
            return;
          } else if (modeStr == 'light') {
            await ref
                .read(themeModeProvider.notifier)
                .setThemeMode(ThemeMode.light);
            request.response.statusCode = HttpStatus.ok;
            request.response.write('OK: switched to light mode');
            await request.response.close();
            return;
          }
        } else if (path == '/lang') {
          final code = request.uri.queryParameters['code'];
          if (code == 'vi' || code == 'en') {
            await ref
                .read(appLanguageProvider.notifier)
                .setLanguage(code == 'vi' ? AppLanguage.vi : AppLanguage.en);
            request.response.statusCode = HttpStatus.ok;
            request.response.write('OK: switched to lang $code');
            await request.response.close();
            return;
          }
        } else if (path == '/map') {
          final type = request.uri.queryParameters['type'];
          if (type == 'streets' || type == 'satellite') {
            await ref
                .read(appMapTypeProvider.notifier)
                .setMapType(
                  type == 'streets' ? AppMapType.streets : AppMapType.satellite,
                );
            request.response.statusCode = HttpStatus.ok;
            request.response.write('OK: switched map to $type');
            await request.response.close();
            return;
          }
        }
        request.response.statusCode = HttpStatus.badRequest;
        request.response.write('Bad request');
        await request.response.close();
      });
    } catch (e) {
      debugPrint('[MainShell] Debug server failed: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(NativeLiquidGlass.syncAccessibilityState());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debugServer?.close(force: true);
    _profileScrollController.dispose();
    super.dispose();
  }

  void _onTabSelected(int index, {bool fromNative = false}) {
    if (ref.read(mainTabControllerProvider) != index) {
      if (!fromNative) {
        HapticFeedback.selectionClick();
      }
      ref.read(mainTabControllerProvider.notifier).state = index;
      return;
    }
    _scrollActiveTabToTop();
  }

  void _scrollActiveTabToTop() {
    final controller = ref.read(mainTabControllerProvider) == 4
        ? _profileScrollController
        : PrimaryScrollController.maybeOf(context);
    if (controller == null || controller.positions.length != 1) {
      return;
    }
    if (controller.offset <= 0.0) {
      return;
    }
    if (NativeLiquidGlass.reduceMotionOf(context)) {
      controller.jumpTo(0.0);
      return;
    }
    unawaited(
      controller.animateTo(
        0.0,
        duration: KineticTokens.animSlow,
        curve: KineticTokens.animCurve,
      ),
    );
  }

  DateTime? _lastBackPressTime;

  void _handlePopInvoked(bool didPop, int currentIndex, AppLanguage lang) {
    if (didPop) return;
    if (currentIndex != 0) {
      _onTabSelected(0);
      return;
    }
    final now = DateTime.now();
    final elapsed = _lastBackPressTime == null
        ? null
        : now.difference(_lastBackPressTime!);
    if (elapsed == null || elapsed > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      final message = lang == AppLanguage.vi
          ? 'Nhấn lần nữa để thoát ứng dụng'
          : 'Press back again to exit';
      KineticToast.show(context, message, duration: const Duration(seconds: 2));
      return;
    }
    SystemNavigator.pop();
  }

  void _handleTabChange(int? previous, int next) {
    final isFirstVisit = !_visitedTabs.contains(next);
    _visitedTabs.add(next);
    final needsRefresh = next == historyTabIndex || next == analyticsTabIndex;
    if (previous != next && isFirstVisit && needsRefresh) {
      unawaited(ref.read(workoutListProvider.notifier).refresh());
    }
  }

  Widget _buildTabStack(int currentIndex) {
    return ShellFadeIndexedStack(
      index: currentIndex,
      children: [
        for (var i = 0; i < _screens.length; i++)
          TickerMode(
            enabled: i == currentIndex,
            child: _visitedTabs.contains(i) || i == currentIndex
                ? _screens[i]
                : const SizedBox.expand(),
          ),
      ],
    );
  }

  Widget _buildAdaptiveScaffold(
    BuildContext context,
    BoxConstraints constraints,
    int currentIndex,
    EdgeInsets viewPadding,
    Widget tabStack,
  ) {
    final features = MediaQuery.maybeDisplayFeaturesOf(context) ?? const [];
    final useSidebar = KineticAdaptiveLayout.resolve(
      size: constraints.biggest,
      viewPadding: viewPadding,
      displayFeatures: features,
    ).isSplitHorizontal;
    final leftInset = useSidebar
        ? AetronFloatingSidebar.reservedLeftInset(viewPadding)
        : 0.0;
    return ShellMinimizeDockHost(
      backgroundColor: context.kinetic.background,
      useSidebar: useSidebar,
      currentIndex: currentIndex,
      onChanged: _onTabSelected,
      onNativeChanged: (i) => _onTabSelected(i, fromNative: true),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: EdgeInsets.only(left: leftInset),
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: useSidebar,
              child: tabStack,
            ),
          ),
          if (useSidebar)
            Positioned(
              left: 0.0,
              top: 0.0,
              bottom: 0.0,
              child: AetronFloatingSidebar(
                currentIndex: currentIndex,
                onChanged: _onTabSelected,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(mainTabControllerProvider);
    ref.listen<int>(mainTabControllerProvider, _handleTabChange);
    final currentLang = ref.watch(appLanguageProvider);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final tabStack = _buildTabStack(currentIndex);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) =>
          _handlePopInvoked(didPop, currentIndex, currentLang),
      child: LayoutBuilder(
        builder: (ctx, constraints) => _buildAdaptiveScaffold(
          ctx,
          constraints,
          currentIndex,
          viewPadding,
          tabStack,
        ),
      ),
    );
  }
}
