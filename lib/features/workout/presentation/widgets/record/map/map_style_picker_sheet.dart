import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_style_option_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/map/map_type_provider.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const EdgeInsets _kSheetPadding = EdgeInsets.fromLTRB(
  KineticTokens.spaceMD,
  KineticTokens.spaceSM,
  KineticTokens.spaceMD,
  KineticTokens.spaceLG,
);

Future<void> showAetronMapStylePicker({
  required BuildContext context,
  required AppMapType currentType,
  required AppLanguage currentLang,
  ValueChanged<AppMapType>? onFallbackSelect,
}) {
  if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
    return Future<void>.value();
  }
  HapticFeedback.lightImpact();
  final container = hasAetronProviderScope(context)
      ? ProviderScope.containerOf(context, listen: false)
      : null;
  return showKineticGlassSheet<void>(
    context: context,
    builder: (sheetContext) => alignToRightPaneIfSplit(
      sheetContext,
      _MapStylePickerSheet(
        currentType: currentType,
        currentLang: currentLang,
        onSelectType: (type) async {
          if (container != null) {
            await container.read(appMapTypeProvider.notifier).setMapType(type);
          } else {
            onFallbackSelect?.call(type);
          }
        },
      ),
    ),
  );
}

class _MapStylePickerSheet extends StatefulWidget {
  const _MapStylePickerSheet({
    required this.currentType,
    required this.currentLang,
    required this.onSelectType,
  });

  final AppMapType currentType;
  final AppLanguage currentLang;
  final Future<void> Function(AppMapType type) onSelectType;

  @override
  State<_MapStylePickerSheet> createState() => _MapStylePickerSheetState();
}

class _MapStylePickerSheetState extends State<_MapStylePickerSheet> {
  bool _isBusy = false;
  bool _isClosing = false;

  void _safeClose() {
    if (_isClosing || !mounted) {
      return;
    }
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    final navigator = Navigator.of(context);
    if (!isCurrent || !navigator.mounted || !navigator.canPop()) {
      return;
    }
    _isClosing = true;
    navigator.pop();
  }

  Future<void> _handleSelect(AppMapType type) async {
    if (_isBusy || _isClosing) {
      return;
    }
    setState(() => _isBusy = true);
    try {
      await widget.onSelectType(type);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Map style update failed: ${error.runtimeType}');
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
    _safeClose();
  }

  Widget _buildHeader(BuildContext context, KineticColors colors, bool isVi) {
    final headerTitle = isVi ? 'Chọn kiểu bản đồ' : 'Select map style';
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.glassInnerTint(
              context,
              colors.primary,
              opaqueFallback: colors.primaryTint,
            ),
          ),
          child: Center(
            child: BladeIcon(
              BladeIconName.layers,
              color: colors.primary,
              size: 19,
            ),
          ),
        ),
        const SizedBox(width: KineticTokens.spaceSM),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              headerTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.sectionTitle.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOptions(AppMapType activeType, bool isVi, double innerRadius) =>
      KineticDragSelection<AppMapType>(
        axis: Axis.vertical,
        itemSpacing: KineticTokens.spaceXS,
        showLensOnlyWhileDragging: true,
        lensRadius: innerRadius,
        snapshot: SelectionSnapshot<AppMapType>(
          items: [
            SelectionItem<AppMapType>(
              id: AppMapType.satellite,
              label: isVi ? 'Ảnh vệ tinh 3D' : '3D satellite imagery',
              enabled: !_isBusy,
            ),
            SelectionItem<AppMapType>(
              id: AppMapType.streets,
              label: isVi ? 'Đường phố rõ nét' : 'Clean street map',
              enabled: !_isBusy,
            ),
          ],
          visualMatchIds: {activeType},
          lensAnchorId: activeType,
        ),
        feedback: HapticFeedback.selectionClick,
        commitFeedback: true,
        notifySameValue: true,
        onCommit: (type) => _handleSelect(type),
        itemBuilder: (context, view) {
          final isSat = view.id == AppMapType.satellite;
          final highlighted = view.isCommittedMatch || view.isPreviewCandidate;
          return KeyedSubtree(
            key: view.layoutKey,
            child: MapStyleOptionCard(
              optionKey: Key(
                isSat ? 'map-style-option-satellite' : 'map-style-option-streets',
              ),
              iconName: isSat ? BladeIconName.globe : BladeIconName.map,
              title: isSat
                  ? (isVi ? 'Ảnh vệ tinh 3D' : '3D satellite imagery')
                  : (isVi ? 'Đường phố rõ nét' : 'Clean street map'),
              subtitle: isSat
                  ? (isVi
                        ? 'Ảnh chụp thực tế độ phân giải cao'
                        : 'Photorealistic aerial satellite imagery')
                  : (isVi
                        ? 'Bản đồ đường xá, công viên tinh tế'
                        : 'Clean minimal street and sports map'),
              badge: isSat
                  ? (isVi ? 'Chân thực' : 'Realistic')
                  : (isVi ? 'Rõ nét' : 'Clean'),
              isSelected: highlighted,
              enabled: !_isBusy,
              radius: innerRadius,
              onTap: () => _handleSelect(view.id),
            ),
          );
        },
      );

  Widget _buildContent(
    BuildContext context,
    AppLanguage activeLang,
    AppMapType activeType,
  ) {
    final colors = context.kinetic;
    final isVi = activeLang == AppLanguage.vi;
    final innerRadius = KineticTokens.concentricRadius(
      KineticTokens.radiusPartialSheet,
      KineticTokens.spaceMD,
    );

    return KineticGlassBottomSheet(
      floating: true,
      highLegibility: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      maxHeightFactor: 0.80,
      showCloseButton: true,
      onClose: _safeClose,
      padding: _kSheetPadding,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          primary: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context, colors, isVi),
                const SizedBox(height: KineticTokens.spaceMD),
                _buildOptions(activeType, isVi, innerRadius),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!hasAetronProviderScope(context)) {
      return _buildContent(context, widget.currentLang, widget.currentType);
    }
    return Consumer(
      builder: (context, ref, _) => _buildContent(
        context,
        ref.watch(appLanguageProvider),
        ref.watch(appMapTypeProvider),
      ),
    );
  }
}
