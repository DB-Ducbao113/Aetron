import 'dart:ui';

const double aetronMarkMinX = -52.87649;
const double aetronMarkMinY = 208.96629;
const double aetronMarkWidth = 1215.9102;
const double aetronMarkHeight = 866.06742;

const double aetronWordmarkWidth = 4420.0;
const double aetronWordmarkHeight = 820.0;
const double aetronWordmarkSkewX = 0.19;

const List<double> aetronWordmarkGlyphOffsets = <double>[
  0.0,
  755.0,
  1395.0,
  2050.0,
  2720.0,
  3545.0,
];

Path buildRawAetronPrimaryWingPath() {
  return Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(697, 254)
    ..lineTo(804, 431)
    ..lineTo(408, 1030)
    ..lineTo(163, 1030)
    ..lineTo(264.15722, 883)
    ..lineTo(-7.84278, 883)
    ..lineTo(25.95103, 815)
    ..lineTo(310.95103, 815)
    ..lineTo(357.74485, 747)
    ..lineTo(161.74485, 747)
    ..lineTo(195.53866, 679)
    ..lineTo(404.53866, 679)
    ..lineTo(451.33247, 611)
    ..lineTo(187.33247, 611)
    ..lineTo(221.12629, 543)
    ..lineTo(498.12629, 543)
    ..close();
}

Path buildRawAetronSecondaryWingPath() {
  return Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(820, 458)
    ..lineTo(1118, 1030)
    ..lineTo(885, 1030)
    ..lineTo(843, 946)
    ..lineTo(685, 946)
    ..lineTo(566, 832)
    ..lineTo(785, 832)
    ..lineTo(684, 638)
    ..close();
}

Path _buildGlyphA() {
  return Path()
    ..fillType = PathFillType.nonZero
    ..moveTo(0, 0)
    ..lineTo(295, 706)
    ..lineTo(445, 706)
    ..lineTo(725, 0)
    ..lineTo(552, 0)
    ..lineTo(342, 578)
    ..lineTo(395, 578)
    ..lineTo(175, 0)
    ..close()
    ..moveTo(220, 128)
    ..lineTo(285, 250)
    ..lineTo(570, 250)
    ..lineTo(525, 128)
    ..close();
}

Path _buildGlyphE() {
  return Path()
    ..fillType = PathFillType.nonZero
    ..moveTo(64, 0)
    ..lineTo(64, 706)
    ..lineTo(222, 706)
    ..lineTo(222, 0)
    ..close()
    ..moveTo(-20, 0)
    ..lineTo(22, 134)
    ..lineTo(580, 134)
    ..lineTo(580, 0)
    ..close()
    ..moveTo(8, 294)
    ..lineTo(48, 424)
    ..lineTo(530, 424)
    ..lineTo(530, 294)
    ..close()
    ..moveTo(40, 572)
    ..lineTo(78, 706)
    ..lineTo(590, 706)
    ..lineTo(590, 572)
    ..close();
}

Path _buildGlyphT() {
  return Path()
    ..fillType = PathFillType.nonZero
    ..moveTo(241, 0)
    ..lineTo(241, 696)
    ..lineTo(398, 696)
    ..lineTo(398, 0)
    ..close()
    ..moveTo(10, 569)
    ..lineTo(48, 706)
    ..lineTo(628, 706)
    ..lineTo(594, 569)
    ..close();
}

Path _buildGlyphR() {
  return Path()
    ..fillType = PathFillType.nonZero
    ..moveTo(188, 291)
    ..lineTo(188, 407)
    ..lineTo(337, 407)
    ..quadraticBezierTo(384, 407, 409.5, 431.0)
    ..quadraticBezierTo(435, 455, 435, 496)
    ..quadraticBezierTo(435, 534, 410.0, 559.0)
    ..quadraticBezierTo(385, 584, 338, 584)
    ..lineTo(188, 584)
    ..lineTo(188, 706)
    ..lineTo(356, 706)
    ..quadraticBezierTo(426, 706, 479.0, 679.5)
    ..quadraticBezierTo(532, 653, 562.0, 606.0)
    ..quadraticBezierTo(592, 559, 592, 498)
    ..quadraticBezierTo(592, 436, 562.0, 389.5)
    ..quadraticBezierTo(532, 343, 478.0, 317.0)
    ..quadraticBezierTo(424, 291, 351, 291)
    ..close()
    ..moveTo(68, 0)
    ..lineTo(68, 706)
    ..lineTo(225, 706)
    ..lineTo(225, 0)
    ..close()
    ..moveTo(452, 0)
    ..lineTo(232, 304)
    ..lineTo(376, 343)
    ..lineTo(638, 0)
    ..close();
}

Path _buildGlyphO() {
  return Path()
    ..fillType = PathFillType.nonZero
    ..moveTo(405, -12)
    ..quadraticBezierTo(325, -12, 257.5, 16.0)
    ..quadraticBezierTo(190, 44, 139.0, 94.0)
    ..quadraticBezierTo(88, 144, 60.0, 210.5)
    ..quadraticBezierTo(32, 277, 32, 354)
    ..quadraticBezierTo(32, 432, 60.0, 498.0)
    ..quadraticBezierTo(88, 564, 138.0, 613.5)
    ..quadraticBezierTo(188, 663, 255.5, 690.5)
    ..quadraticBezierTo(323, 718, 403, 718)
    ..quadraticBezierTo(482, 718, 549.5, 690.5)
    ..quadraticBezierTo(617, 663, 667.5, 613.5)
    ..quadraticBezierTo(718, 564, 746.0, 497.5)
    ..quadraticBezierTo(774, 431, 774, 353)
    ..quadraticBezierTo(774, 276, 746.0, 209.5)
    ..quadraticBezierTo(718, 143, 668.0, 93.5)
    ..quadraticBezierTo(618, 44, 550.5, 16.0)
    ..quadraticBezierTo(483, -12, 405, -12)
    ..close()
    ..moveTo(403, 131)
    ..quadraticBezierTo(466, 131, 513.5, 159.0)
    ..quadraticBezierTo(561, 187, 587.0, 237.5)
    ..quadraticBezierTo(613, 288, 613, 354)
    ..quadraticBezierTo(613, 404, 598.0, 444.5)
    ..quadraticBezierTo(583, 485, 555.0, 514.5)
    ..quadraticBezierTo(527, 544, 488.5, 559.5)
    ..quadraticBezierTo(450, 575, 403, 575)
    ..quadraticBezierTo(340, 575, 292.5, 547.5)
    ..quadraticBezierTo(245, 520, 219.0, 470.5)
    ..quadraticBezierTo(193, 421, 193, 354)
    ..quadraticBezierTo(193, 304, 208.0, 263.0)
    ..quadraticBezierTo(223, 222, 250.5, 192.5)
    ..quadraticBezierTo(278, 163, 317.0, 147.0)
    ..quadraticBezierTo(356, 131, 403, 131)
    ..close();
}

Path _buildGlyphN() {
  return Path()
    ..fillType = PathFillType.nonZero
    ..moveTo(68, 0)
    ..lineTo(68, 706)
    ..lineTo(178, 706)
    ..lineTo(225, 565)
    ..lineTo(225, 0)
    ..close()
    ..moveTo(555, 0)
    ..lineTo(139, 533)
    ..lineTo(178, 706)
    ..lineTo(594, 173)
    ..close()
    ..moveTo(555, 0)
    ..lineTo(513, 141)
    ..lineTo(513, 706)
    ..lineTo(670, 706)
    ..lineTo(670, 0)
    ..close();
}

List<Path> buildRawAetronWordmarkGlyphs() {
  return <Path>[
    _buildGlyphA(),
    _buildGlyphE(),
    _buildGlyphT(),
    _buildGlyphR(),
    _buildGlyphO(),
    _buildGlyphN(),
  ];
}
