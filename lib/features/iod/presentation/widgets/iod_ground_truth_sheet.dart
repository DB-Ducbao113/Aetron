import 'dart:async';

import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';

import 'package:fitness_exercise_application/features/iod/domain/models/indoor_outdoor_state.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod/iod_qa_mode_banner.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod_ground_truth_components.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

const EdgeInsets _kSheetPadding = EdgeInsets.fromLTRB(
  KineticTokens.spaceMD,
  KineticTokens.spaceSM,
  KineticTokens.spaceMD,
  KineticTokens.spaceLG,
);

class IodGroundTruthSheet extends ConsumerStatefulWidget {
  const IodGroundTruthSheet({super.key, this.isVi = true});

  final bool isVi;

  @override
  ConsumerState<IodGroundTruthSheet> createState() =>
      _IodGroundTruthSheetState();
}

class _IodGroundTruthSheetState extends ConsumerState<IodGroundTruthSheet> {
  final TextEditingController _noteController = TextEditingController();
  bool _isExporting = false;
  bool _isClosing = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _closeSheet() {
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

  void _selectGroundTruth(GroundTruthEnvironment env) {
    final trimmed = _noteController.text.trim();
    unawaited(
      ref
          .read(iodControllerProvider.notifier)
          .markGroundTruth(env, note: trimmed.isNotEmpty ? trimmed : null),
    );
  }

  Rect _fallbackShareOrigin() {
    final viewport = MediaQuery.sizeOf(context);
    final cx = viewport.width.isFinite && viewport.width > 0.0
        ? viewport.width / 2.0
        : 0.5;
    final cy = viewport.height.isFinite && viewport.height > 0.0
        ? viewport.height / 2.0
        : 0.5;
    return Rect.fromCenter(center: Offset(cx, cy), width: 1.0, height: 1.0);
  }

  Rect _resolveShareOrigin() {
    final renderObject = context.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      final size = renderObject.size;
      final hasArea =
          size.width.isFinite &&
          size.height.isFinite &&
          size.width > 0.0 &&
          size.height > 0.0;
      if (hasArea) {
        final origin = renderObject.localToGlobal(Offset.zero);
        if (origin.dx.isFinite && origin.dy.isFinite) {
          return origin & size;
        }
      }
    }
    return _fallbackShareOrigin();
  }

  void _showToast(
    OverlayState? overlay,
    String message,
    KineticToastVariant variant,
  ) {
    if (overlay == null || !overlay.mounted) {
      return;
    }
    KineticToast.showOnOverlay(overlay, message, variant: variant);
  }

  void _addExportFile(List<XFile> files, String? path) {
    if (path != null && path.isNotEmpty) {
      files.add(XFile(path));
    }
  }

  Future<List<XFile>?> _collectExportFiles() async {
    final notifier = ref.read(iodControllerProvider.notifier);
    final csvPath = await notifier.exportCsv();
    if (!mounted || _isClosing) {
      return null;
    }
    final jsonPath = await notifier.exportJson();
    if (!mounted || _isClosing) {
      return null;
    }
    final files = <XFile>[];
    _addExportFile(files, csvPath);
    _addExportFile(files, jsonPath);
    return files;
  }

  Future<void> _exportData() async {
    if (_isExporting || _isClosing) {
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final shareOrigin = _resolveShareOrigin();
    final emptyMsg = widget.isVi
        ? 'Chưa có dữ liệu phiên để xuất.'
        : 'No session data to export yet.';
    final errorMsg = widget.isVi
        ? 'Không thể xuất dữ liệu. Vui lòng thử lại.'
        : 'Unable to export data. Please try again.';
    setState(() => _isExporting = true);
    try {
      final files = await _collectExportFiles();
      if (files == null) {
        return;
      }
      if (files.isEmpty) {
        _showToast(overlay, emptyMsg, KineticToastVariant.info);
        return;
      }
      await Share.shareXFiles(
        files,
        text: 'Aetron Benchmark Dataset (${files.length})',
        sharePositionOrigin: shareOrigin,
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint('IOD export failed: ${error.runtimeType}');
      }
      _showToast(overlay, errorMsg, KineticToastVariant.error);
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Widget _buildActions(BuildContext context, double maxWidth) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackVertically =
        maxWidth < 340.0 || (textScale.isFinite && textScale >= 1.35);
    final exportBtn = KineticButton(
      label: widget.isVi ? 'Xuất CSV / JSON' : 'Export Data',
      icon: BladeIcon.iconDataFor(BladeIconName.share),
      variant: KineticButtonVariant.secondary,
      isLoading: _isExporting,
      preferNativeGlass: false,
      onPressed: _isExporting ? null : _exportData,
    );
    final doneBtn = KineticButton(
      label: widget.isVi ? 'Hoàn tất' : 'Done',
      variant: KineticButtonVariant.primary,
      preferNativeGlass: false,
      onPressed: _closeSheet,
    );
    if (stackVertically) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          doneBtn,
          const SizedBox(height: KineticTokens.spaceXS),
          exportBtn,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: exportBtn),
        const SizedBox(width: KineticTokens.spaceSM),
        Expanded(child: doneBtn),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final title = widget.isVi
        ? 'Đánh dấu Môi trường (Ground Truth)'
        : 'Mark Ground Truth Environment';
    final sectionLabel = widget.isVi
        ? 'CHỌN NHÃN MÔI TRƯỜNG THỰC TẾ:'
        : 'SELECT REFERENCE GROUND TRUTH:';
    final noteHint = widget.isVi
        ? 'Ghi chú bổ sung (VD: Qua cửa kính, xuống hầm)'
        : 'Add context note (e.g. glass door, basement)';

    return KineticGlassBottomSheet(
      floating: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      showCloseButton: true,
      onClose: _closeSheet,
      padding: _kSheetPadding,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          primary: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IodQaModeBanner(isVi: widget.isVi),
              const SizedBox(height: KineticTokens.spaceXS),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: KineticTypography.sectionTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: KineticTokens.spaceXS),
              IodLiveDiagnosticSection(isVi: widget.isVi),
              const SizedBox(height: KineticTokens.spaceMD),
              Semantics(
                header: true,
                child: Text(
                  sectionLabel,
                  style: KineticTypography.sectionEyebrow.copyWith(
                    color: colors.textMutedOnGlass,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: KineticTokens.spaceXS),
              IodGroundTruthChipSelector(
                isVi: widget.isVi,
                onSelect: _selectGroundTruth,
              ),
              const SizedBox(height: KineticTokens.spaceSM),
              KineticTextField(
                controller: _noteController,
                placeholder: noteHint,
                semanticsLabel: noteHint,
                clearable: true,
                borderRadius: KineticTokens.radiusMD,
              ),
              const SizedBox(height: KineticTokens.spaceMD),
              _buildActions(context, constraints.maxWidth),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> openIodGroundTruthSheet(
  BuildContext context, {
  required bool isVi,
}) {
  if (!kIodGroundTruthControlsEnabled) {
    return Future<void>.value();
  }
  if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
    return Future<void>.value();
  }
  return showKineticGlassSheet<void>(
    context: context,
    builder: (_) => IodGroundTruthSheet(isVi: isVi),
  );
}
