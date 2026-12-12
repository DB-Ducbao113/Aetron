import 'package:flutter/material.dart';

enum ShareCardTheme { aetronBlue, cleanWhite, obsidian, arcticMist }

@immutable
class ShareCardPalette {
  const ShareCardPalette({
    required this.swatchColor,
    required this.bgColors,
    required this.borderColor,
    required this.accentColor,
    required this.pillBackground,
    required this.primaryInk,
    required this.secondaryInk,
    required this.dividerInk,
    required this.ringColor,
    required this.sheenColor,
  });

  final Color swatchColor;
  final List<Color> bgColors;
  final Color borderColor;
  final Color accentColor;
  final Color pillBackground;
  final Color primaryInk;
  final Color secondaryInk;
  final Color dividerInk;
  final Color ringColor;
  final Color sheenColor;
}

const ShareCardPalette _aetronBluePalette = ShareCardPalette(
  swatchColor: Color(0xFF0052B4),
  bgColors: [Color(0xFF0052B4), Color(0xFF003E91)],
  borderColor: Color(0xFF003882),
  accentColor: Color(0xFFFFFFFF),
  pillBackground: Color(0x26FFFFFF),
  primaryInk: Color(0xFFFFFFFF),
  secondaryInk: Color(0xEBFFFFFF),
  dividerInk: Color(0x3DFFFFFF),
  ringColor: Color(0x24FFFFFF),
  sheenColor: Color(0x14FFFFFF),
);

const ShareCardPalette _cleanWhitePalette = ShareCardPalette(
  swatchColor: Color(0xFFFFFFFF),
  bgColors: [Color(0xFFFFFFFF), Color(0xFFF5F7FB)],
  borderColor: Color(0xFFCBD5E1),
  accentColor: Color(0xFF0B57D0),
  pillBackground: Color(0xFFEAF3FF),
  primaryInk: Color(0xFF0F172A),
  secondaryInk: Color(0xFF334155),
  dividerInk: Color(0xFFD8E1EC),
  ringColor: Color(0x180B57D0),
  sheenColor: Color(0x0D0B57D0),
);

const ShareCardPalette _obsidianPalette = ShareCardPalette(
  swatchColor: Color(0xFF142131),
  bgColors: [Color(0xFF0A111B), Color(0xFF162435)],
  borderColor: Color(0xFF283A4F),
  accentColor: Color(0xFF93C5FD),
  pillBackground: Color(0x2493C5FD),
  primaryInk: Color(0xFFFFFFFF),
  secondaryInk: Color(0xE0E2E8F0),
  dividerInk: Color(0x36FFFFFF),
  ringColor: Color(0x2293C5FD),
  sheenColor: Color(0x1493C5FD),
);

const ShareCardPalette _arcticMistPalette = ShareCardPalette(
  swatchColor: Color(0xFFBFD9FA),
  bgColors: [Color(0xFFE8F2FF), Color(0xFFF6FAFF)],
  borderColor: Color(0xFFAAC9EC),
  accentColor: Color(0xFF0B57D0),
  pillBackground: Color(0xFFDCEBFF),
  primaryInk: Color(0xFF0F172A),
  secondaryInk: Color(0xFF334155),
  dividerInk: Color(0xFFC7DAEF),
  ringColor: Color(0x1C0B57D0),
  sheenColor: Color(0x100B57D0),
);

ShareCardPalette resolveShareCardPalette(ShareCardTheme theme) =>
    switch (theme) {
      ShareCardTheme.aetronBlue => _aetronBluePalette,
      ShareCardTheme.cleanWhite => _cleanWhitePalette,
      ShareCardTheme.obsidian => _obsidianPalette,
      ShareCardTheme.arcticMist => _arcticMistPalette,
    };

String shareCardThemeLabel(ShareCardTheme theme, {required bool isVi}) =>
    switch (theme) {
      ShareCardTheme.aetronBlue => isVi ? 'Xanh Aetron' : 'Aetron Blue',
      ShareCardTheme.cleanWhite => isVi ? 'Trắng Tinh Khôi' : 'Clean White',
      ShareCardTheme.obsidian => isVi ? 'Đá Obsidian' : 'Obsidian',
      ShareCardTheme.arcticMist => isVi ? 'Sương Bắc Cực' : 'Arctic Mist',
    };
