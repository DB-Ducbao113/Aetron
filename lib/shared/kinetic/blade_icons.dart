import 'package:fitness_exercise_application/shared/kinetic/blade_icon_symbols.dart'
    as blade_symbols;
import 'package:fitness_exercise_application/shared/kinetic/blade_icon_symbols.dart'
    show BladeIconName;
import 'package:fitness_exercise_application/shared/kinetic/blade_sport_painter.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

export 'blade_icon_symbols.dart';

class BladeIcon extends StatelessWidget {
  const BladeIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.color,
    this.strokeWidth,
    this.excludeFromSemantics = true,
  });

  final BladeIconName name;
  final double size;
  final Color? color;
  final double? strokeWidth;
  final bool excludeFromSemantics;

  static String sfSymbolFor(BladeIconName name, {bool active = false}) =>
      blade_symbols.sfSymbolFor(name, active: active);

  static IconData iconDataFor(BladeIconName name) => switch (name) {
    BladeIconName.home => LucideIcons.house,
    BladeIconName.pulse => LucideIcons.activity,
    BladeIconName.rec => LucideIcons.circle_dot,
    BladeIconName.cal => LucideIcons.calendar,
    BladeIconName.user => LucideIcons.user,
    BladeIconName.bell => LucideIcons.bell,
    BladeIconName.gear => LucideIcons.settings,
    BladeIconName.hist => LucideIcons.clock_arrow_left,
    BladeIconName.run => Icons.directions_run_rounded,
    BladeIconName.bike => Icons.directions_bike_rounded,
    BladeIconName.walk => Icons.directions_walk_rounded,
    BladeIconName.hike => LucideIcons.mountain,
    BladeIconName.gps => LucideIcons.navigation,
    BladeIconName.locate => LucideIcons.locate_fixed,
    BladeIconName.refresh => LucideIcons.refresh_cw,
    BladeIconName.heart => LucideIcons.heart,
    BladeIconName.flag => LucideIcons.flag,
    BladeIconName.cam => LucideIcons.camera,
    BladeIconName.pause => LucideIcons.pause,
    BladeIconName.play => LucideIcons.play,
    BladeIconName.chart => LucideIcons.chart_column,
    BladeIconName.route => LucideIcons.route,
    BladeIconName.pin => LucideIcons.map_pin,
    BladeIconName.map => LucideIcons.map,
    BladeIconName.target => LucideIcons.target,
    BladeIconName.trophy => LucideIcons.trophy,
    BladeIconName.medal => LucideIcons.medal,
    BladeIconName.bolt => LucideIcons.zap,
    BladeIconName.flame => LucideIcons.flame,
    BladeIconName.moon => LucideIcons.moon,
    BladeIconName.sunrise => LucideIcons.sunrise,
    BladeIconName.sun => LucideIcons.sun,
    BladeIconName.mail => LucideIcons.mail,
    BladeIconName.lock => LucideIcons.lock,
    BladeIconName.eye => LucideIcons.eye,
    BladeIconName.eyeOff => LucideIcons.eye_off,
    BladeIconName.shield => LucideIcons.shield,
    BladeIconName.globe => LucideIcons.globe,
    BladeIconName.units => LucideIcons.ruler,
    BladeIconName.sound => LucideIcons.volume_2,
    BladeIconName.export => LucideIcons.share,
    BladeIconName.download => LucideIcons.download,
    BladeIconName.help => LucideIcons.circle_question_mark,
    BladeIconName.info => LucideIcons.info,
    BladeIconName.chevR => LucideIcons.chevron_right,
    BladeIconName.chevL => LucideIcons.chevron_left,
    BladeIconName.arrow => LucideIcons.arrow_right,
    BladeIconName.more => LucideIcons.ellipsis,
    BladeIconName.plus => LucideIcons.plus,
    BladeIconName.edit => LucideIcons.pencil,
    BladeIconName.check => LucideIcons.check,
    BladeIconName.x => LucideIcons.x,
    BladeIconName.search => LucideIcons.search,
    BladeIconName.layers => LucideIcons.layers,
    BladeIconName.share => LucideIcons.share_2,
    BladeIconName.clock => LucideIcons.clock,
    BladeIconName.star => LucideIcons.star,
    BladeIconName.sliders => LucideIcons.sliders_horizontal,
    BladeIconName.logout => LucideIcons.log_out,
    BladeIconName.trash => LucideIcons.trash,
    BladeIconName.doc => LucideIcons.file_text,
    BladeIconName.link => LucideIcons.link,
  };

  static IconData iosIconDataFor(BladeIconName name) => switch (name) {
    BladeIconName.home => CupertinoIcons.house,
    BladeIconName.pulse => CupertinoIcons.waveform,
    BladeIconName.rec => CupertinoIcons.circle_fill,
    BladeIconName.cal => CupertinoIcons.calendar,
    BladeIconName.user => CupertinoIcons.person_crop_circle,
    BladeIconName.bell => CupertinoIcons.bell,
    BladeIconName.gear => CupertinoIcons.gear_alt,
    BladeIconName.hist => CupertinoIcons.clock,
    BladeIconName.run => Icons.directions_run_rounded,
    BladeIconName.bike => Icons.directions_bike_rounded,
    BladeIconName.walk => Icons.directions_walk_rounded,
    BladeIconName.hike => Icons.hiking_rounded,
    BladeIconName.gps => CupertinoIcons.location,
    BladeIconName.locate => CupertinoIcons.viewfinder,
    BladeIconName.refresh => CupertinoIcons.refresh,
    BladeIconName.heart => CupertinoIcons.heart,
    BladeIconName.flag => CupertinoIcons.flag,
    BladeIconName.cam => CupertinoIcons.camera,
    BladeIconName.pause => CupertinoIcons.pause_fill,
    BladeIconName.play => CupertinoIcons.play_fill,
    BladeIconName.chart => CupertinoIcons.chart_bar,
    BladeIconName.route => CupertinoIcons.map,
    BladeIconName.pin => CupertinoIcons.map_pin,
    BladeIconName.map => CupertinoIcons.map,
    BladeIconName.target => CupertinoIcons.scope,
    BladeIconName.trophy => CupertinoIcons.rosette,
    BladeIconName.medal => CupertinoIcons.rosette,
    BladeIconName.bolt => CupertinoIcons.bolt_fill,
    BladeIconName.flame => CupertinoIcons.flame_fill,
    BladeIconName.moon => CupertinoIcons.moon,
    BladeIconName.sunrise => CupertinoIcons.sunrise,
    BladeIconName.sun => CupertinoIcons.sun_max,
    BladeIconName.mail => CupertinoIcons.envelope,
    BladeIconName.lock => CupertinoIcons.lock_fill,
    BladeIconName.eye => CupertinoIcons.eye,
    BladeIconName.eyeOff => CupertinoIcons.eye_slash,
    BladeIconName.shield => CupertinoIcons.shield,
    BladeIconName.globe => CupertinoIcons.globe,
    BladeIconName.units => CupertinoIcons.resize,
    BladeIconName.sound => CupertinoIcons.speaker_2,
    BladeIconName.export => CupertinoIcons.square_arrow_up,
    BladeIconName.download => CupertinoIcons.arrow_down_to_line,
    BladeIconName.help => CupertinoIcons.question_circle,
    BladeIconName.info => CupertinoIcons.info_circle,
    BladeIconName.chevR => CupertinoIcons.chevron_forward,
    BladeIconName.chevL => CupertinoIcons.chevron_back,
    BladeIconName.arrow => CupertinoIcons.arrow_right,
    BladeIconName.more => CupertinoIcons.ellipsis,
    BladeIconName.plus => CupertinoIcons.plus,
    BladeIconName.edit => CupertinoIcons.pencil,
    BladeIconName.check => CupertinoIcons.checkmark,
    BladeIconName.x => CupertinoIcons.xmark,
    BladeIconName.search => CupertinoIcons.search,
    BladeIconName.layers => CupertinoIcons.square_stack,
    BladeIconName.share => CupertinoIcons.square_arrow_up,
    BladeIconName.clock => CupertinoIcons.clock,
    BladeIconName.star => CupertinoIcons.star,
    BladeIconName.sliders => CupertinoIcons.slider_horizontal_3,
    BladeIconName.logout => CupertinoIcons.arrow_right_square,
    BladeIconName.trash => CupertinoIcons.trash,
    BladeIconName.doc => CupertinoIcons.doc_text,
    BladeIconName.link => CupertinoIcons.link,
  };

  @override
  Widget build(BuildContext context) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final resolved =
        color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;

    final Widget glyph;
    if (isIOS && isBladeSportVector(name)) {
      glyph = CustomPaint(
        size: Size(size, size),
        painter: BladeSportPainter(
          name: name,
          color: resolved,
          strokeWidth: strokeWidth ?? resolveBladeStrokeWidth(size),
        ),
      );
    } else {
      glyph = Icon(
        isIOS ? iosIconDataFor(name) : iconDataFor(name),
        size: size,
        color: resolved,
      );
    }

    final display = isIOS
        ? NativeSfSymbol(
            symbol: sfSymbolFor(name),
            size: size,
            color: resolved,
            strokeWidth: strokeWidth,
            fallback: glyph,
          )
        : glyph;

    return ExcludeSemantics(
      excluding: excludeFromSemantics,
      child: SizedBox(
        width: size,
        height: size,
        child: Center(child: display),
      ),
    );
  }
}
