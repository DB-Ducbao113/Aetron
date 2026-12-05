// Copyright (c) 2026 Aetron contributors. MIT; see LICENSE.
import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

void main(List<String> arguments) async {
  await build(arguments, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    await CBuilder.library(
      name: 'aetron_geodesic',
      assetName: 'src/third_party/wgs84_inverse.g.dart',
      sources: ['src/wgs84_inverse.c', 'third_party/geographiclib/geodesic.c'],
      includes: ['src', 'third_party/geographiclib'],
      libraries: [
        if (input.config.code.targetOS != OS.windows) 'm',
        if (input.config.code.targetOS == OS.linux) 'pthread',
      ],
    ).run(input: input, output: output);
  });
}
