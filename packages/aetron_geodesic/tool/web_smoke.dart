// Copyright (c) 2026 Aetron contributors. MIT; see LICENSE.
import 'package:aetron_geodesic/aetron_geodesic.dart';
void main() {
  if (supportsGlobalWgs84Inverse) throw StateError('Expected explicit Web scope');
  final metres = wgs84GeodesicMetres(0, 0, 0, .001);
  // Capability smoke only; this branch does not claim native source parity.
  if (!metres.isFinite || metres < 100 || metres > 120) {
    throw StateError('Web local inverse mismatch: $metres');
  }
  var convergenceLimited = false;
  try { wgs84GeodesicMetres(0, 0, .5, 179.7); }
  catch (_) { convergenceLimited = true; }
  if (!convergenceLimited) throw StateError('Expected documented Vincenty limit');
  // ignore: avoid_print
  print('Web local inverse PASS; near-antipodal convergence explicitly limited');
}
