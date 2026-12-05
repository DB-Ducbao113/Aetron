// Copyright (c) 2026 Aetron contributors. MIT; see LICENSE.
import 'src/vincenty_web.dart'
    if (dart.library.ffi) 'src/native.dart' as implementation;

/// WGS84 Karney inverse matching geopy units, with unrounded metre output.
/// Global convergence is provided on native targets. Web preserves the existing
/// Vincenty capability with its explicit non-convergence boundary; no spherical
/// substitution or full global Web fidelity is claimed.
double wgs84GeodesicMetres(double lat1, double lon1, double lat2, double lon2) =>
    implementation.distance(lat1, lon1, lat2, lon2);

const supportsGlobalWgs84Inverse = implementation.hasGlobalInverse;
