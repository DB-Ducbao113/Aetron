import 'dart:collection';
import 'dart:ui' as ui;

import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_geometry.dart';
import 'package:flutter/rendering.dart';

class CachedAetronMark {
  CachedAetronMark({
    required this.primary,
    required this.secondary,
    required this.combined,
  });

  final Path primary;
  final Path secondary;
  final Path combined;
  List<ui.PathMetric>? _primaryMetrics;
  List<ui.PathMetric>? _secondaryMetrics;

  List<ui.PathMetric> get primaryMetrics =>
      _primaryMetrics ??= primary.computeMetrics().toList(growable: false);

  List<ui.PathMetric> get secondaryMetrics =>
      _secondaryMetrics ??= secondary.computeMetrics().toList(growable: false);
}

class CachedAetronWordmark {
  CachedAetronWordmark({required this.glyphs});

  final List<Path> glyphs;
  List<List<ui.PathMetric>>? _glyphMetrics;
  Path? _combined;

  List<List<ui.PathMetric>> get glyphMetrics => _glyphMetrics ??= glyphs
      .map((glyph) => glyph.computeMetrics().toList(growable: false))
      .toList(growable: false);

  Path get combined {
    final existing = _combined;
    if (existing != null) {
      return existing;
    }
    final merged = Path()..fillType = PathFillType.nonZero;
    for (final glyph in glyphs) {
      merged.addPath(glyph, Offset.zero);
    }
    _combined = merged;
    return merged;
  }
}

abstract final class AetronLogoCache {
  static const int _maxEntries = 8;

  static final Path _rawPrimary = buildRawAetronPrimaryWingPath();
  static final Path _rawSecondary = buildRawAetronSecondaryWingPath();
  static final List<Path> _rawGlyphs = buildRawAetronWordmarkGlyphs();

  static final LinkedHashMap<String, CachedAetronMark> _markEntries =
      LinkedHashMap<String, CachedAetronMark>();
  static final LinkedHashMap<String, CachedAetronWordmark> _wordmarkEntries =
      LinkedHashMap<String, CachedAetronWordmark>();

  static const double _maxCacheDimension = 1e7;

  static bool _isCacheableSize(Size size) =>
      size.width.isFinite &&
      size.height.isFinite &&
      size.width > 0.0 &&
      size.height > 0.0 &&
      size.width <= _maxCacheDimension &&
      size.height <= _maxCacheDimension;

  static String _keyFor(Size size) {
    final w = (size.width * 100).round();
    final h = (size.height * 100).round();
    return '${w}x$h';
  }

  static Matrix4 _markTransform(Size size) {
    final sx = size.width / aetronMarkWidth;
    final sy = size.height / aetronMarkHeight;
    final scale = sx < sy ? sx : sy;
    final dx =
        (size.width - aetronMarkWidth * scale) / 2.0 - aetronMarkMinX * scale;
    final dy =
        (size.height - aetronMarkHeight * scale) / 2.0 - aetronMarkMinY * scale;
    return Matrix4.translationValues(dx, dy, 0.0)
      ..scaleByDouble(scale, scale, 1.0, 1.0);
  }

  static CachedAetronMark markFor(Size size) {
    if (!_isCacheableSize(size)) {
      return CachedAetronMark(
        primary: Path(),
        secondary: Path(),
        combined: Path(),
      );
    }
    final key = _keyFor(size);
    final hit = _markEntries.remove(key);
    if (hit != null) {
      _markEntries[key] = hit;
      return hit;
    }
    final matrix = _markTransform(size).storage;
    final primary = _rawPrimary.transform(matrix);
    final secondary = _rawSecondary.transform(matrix);
    final combined = Path()
      ..fillType = PathFillType.evenOdd
      ..addPath(primary, Offset.zero)
      ..addPath(secondary, Offset.zero);
    final entry = CachedAetronMark(
      primary: primary,
      secondary: secondary,
      combined: combined,
    );
    _insertBounded(_markEntries, key, entry);
    return entry;
  }

  static CachedAetronWordmark wordmarkFor(Size size) {
    if (!_isCacheableSize(size)) {
      return CachedAetronWordmark(glyphs: const <Path>[]);
    }
    final key = _keyFor(size);
    final hit = _wordmarkEntries.remove(key);
    if (hit != null) {
      _wordmarkEntries[key] = hit;
      return hit;
    }
    final sx = size.width / aetronWordmarkWidth;
    final sy = size.height / aetronWordmarkHeight;
    final scale = sx < sy ? sx : sy;
    final dx = (size.width - aetronWordmarkWidth * scale) / 2.0 + 120.0 * scale;
    final dy = (size.height + 640.0 * scale) / 2.0;
    final skew = Matrix4.identity()..setEntry(0, 1, aetronWordmarkSkewX);
    final glyphs = List<Path>.generate(_rawGlyphs.length, (index) {
      final offset = aetronWordmarkGlyphOffsets[index];
      final matrix = Matrix4.identity()
        ..translateByDouble(dx + offset * scale, dy, 0.0, 1.0)
        ..scaleByDouble(scale, -scale, 1.0, 1.0)
        ..multiply(skew);
      return _rawGlyphs[index].transform(matrix.storage);
    }, growable: false);
    final entry = CachedAetronWordmark(glyphs: glyphs);
    _insertBounded(_wordmarkEntries, key, entry);
    return entry;
  }

  static void _insertBounded<T>(
    LinkedHashMap<String, T> map,
    String key,
    T value,
  ) {
    if (map.length >= _maxEntries) {
      map.remove(map.keys.first);
    }
    map[key] = value;
  }
}
