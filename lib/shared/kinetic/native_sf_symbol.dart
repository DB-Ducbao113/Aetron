import 'dart:async';
import 'package:fitness_exercise_application/shared/kinetic/blade_icon_symbols.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_runtime_env.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const MethodChannel _symbolChannel = MethodChannel('aetron/liquid_glass');
const int _maxCacheEntries = 256;
final Map<String, MemoryImage?> _symbolCache = <String, MemoryImage?>{};
final Map<String, Future<MemoryImage?>> _pendingLoads = {};
const Set<String> _mirroredSymbols = {
  'chevron.forward',
  'chevron.backward',
  'arrow.forward',
  'arrow.backward',
  'rectangle.portrait.and.arrow.right',
  'arrow.up.forward.square',
  'arrow.up.left.and.arrow.down.right',
  'paperplane.fill',
};

double _quantize(double value, double min, double max) =>
    ((value.isFinite ? value : min).clamp(min, max) * 2.0).round() / 2.0;

int _resolveWeight(FontWeight weight, double? stroke) => switch (stroke) {
  null => weight.value,
  <= 1.35 => 300,
  <= 1.75 => 400,
  <= 2.05 => 500,
  _ => 600,
};

Future<MemoryImage?> _fetchSymbol(
  String key,
  String symbol,
  double size,
  int weight,
  double scale, {
  required bool bold,
}) => _pendingLoads.putIfAbsent(key, () async {
  try {
    final bytes = await _symbolChannel.invokeMethod<Uint8List>('renderSymbol', {
      'symbol': symbol,
      'size': size,
      'weight': weight,
      'scale': scale,
      'bold': bold,
    });
    final provider = bytes != null && bytes.isNotEmpty
        ? MemoryImage(bytes, scale: scale)
        : null;
    _symbolCache.remove(key);
    while (_symbolCache.length >= _maxCacheEntries) {
      _symbolCache.remove(_symbolCache.keys.first);
    }
    _symbolCache[key] = provider;
    return provider;
  } on PlatformException catch (error) {
    if (kDebugMode) debugPrint('[NativeSfSymbol] $symbol: ${error.code}');
    return null;
  } on MissingPluginException catch (error) {
    if (kDebugMode) debugPrint('[NativeSfSymbol] $symbol: ${error.message}');
    return null;
  } finally {
    _pendingLoads.remove(key);
  }
});

class NativeSfSymbol extends StatefulWidget {
  const NativeSfSymbol({
    super.key,
    required this.symbol,
    required this.size,
    required this.color,
    required this.fallback,
    this.weight = FontWeight.w400,
    this.strokeWidth,
    this.matchTextDirection,
  });

  final String symbol;
  final double size;
  final Color color;
  final Widget fallback;
  final FontWeight weight;
  final double? strokeWidth;
  final bool? matchTextDirection;

  @override
  State<NativeSfSymbol> createState() => _NativeSfSymbolState();
}

class _NativeSfSymbolState extends State<NativeSfSymbol> {
  String? _activeKey;

  bool _isIOSRuntime(BuildContext context) =>
      !kIsWeb &&
      !isFlutterTest &&
      defaultTargetPlatform == TargetPlatform.iOS &&
      Theme.of(context).platform == TargetPlatform.iOS;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSymbol();
  }

  @override
  void didUpdateWidget(covariant NativeSfSymbol oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSymbol();
  }

  void _syncSymbol() {
    final symbol = widget.symbol.trim();
    if (!_isIOSRuntime(context) || symbol.isEmpty) {
      _activeKey = null;
      return;
    }
    final pointSize = _quantize(widget.size, 8.0, 128.0);
    final dpr = _quantize(MediaQuery.devicePixelRatioOf(context), 1.0, 4.0);
    final weightValue = _resolveWeight(widget.weight, widget.strokeWidth);
    final boldEnabled = NativeLiquidGlass.boldTextOf(context);
    final boldFlag = boldEnabled ? 1 : 0;
    final key = '$symbol|$pointSize|$weightValue|$dpr|$boldFlag';
    if (_activeKey == key && _symbolCache.containsKey(key)) return;
    _activeKey = key;
    if (!_symbolCache.containsKey(key)) {
      unawaited(
        _fetchSymbol(
          key,
          symbol,
          pointSize,
          weightValue,
          dpr,
          bold: boldEnabled,
        ).then((provider) {
          if (mounted && _activeKey == key && provider != null) setState(() {});
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = _activeKey;
    if (!_isIOSRuntime(context) ||
        key == null ||
        !_symbolCache.containsKey(key)) {
      return widget.fallback;
    }
    final provider = _symbolCache.remove(key);
    _symbolCache[key] = provider;
    if (provider == null) return widget.fallback;
    return Image(
      image: provider,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      color: widget.color,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      matchTextDirection:
          widget.matchTextDirection ??
          _mirroredSymbols.contains(widget.symbol.trim()),
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => widget.fallback,
    );
  }
}

Widget buildNativeMappedIcon({
  required bool isIOS,
  required IconData icon,
  required double size,
  required Color color,
  double strokeWidth = 1.8,
}) {
  final fallbackIcon = isIOS ? iosFallbackIconForIconData(icon) : icon;
  final fallback = Icon(fallbackIcon, size: size, color: color);
  final symbol = isIOS
      ? (iosSymbolForIconData(icon) ?? iosSymbolForIconData(fallbackIcon))
      : null;
  if (symbol == null) {
    return fallback;
  }
  return NativeSfSymbol(
    symbol: symbol,
    size: size,
    color: color,
    strokeWidth: strokeWidth,
    fallback: fallback,
  );
}
