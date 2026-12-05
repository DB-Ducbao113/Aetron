# Aetron source geodesic dependency

This private local package embeds unmodified GeographicLib-C v2.2 at
`321c9a61359661fc2afa650dc888f5b1f5652443`. `third_party/geographiclib/SOURCE.json`
records exact source digests. It computes the WGS84 inverse required by the
MovingPandas/geopy batch input contract, using geopy's kilometre-scale semimajor
axis 6378.137 and flattening 1/298.257223563; the result is converted to metres.
The C routine, coefficients, iteration conditions and tolerance constants are
unchanged. The shim initializes shared source state once using pthread/Windows
synchronization. No fast-math or decision epsilon is used.

Build hooks compile the vendored source offline using native_toolchain_c.
`dart run tool/ffigen.dart` regenerates the narrow function and recorded-use
mapping. `dart run tool/smoke.dart` exercises the bundled native asset. No
precompiled binary or network runtime service is shipped.

Native targets provide global convergence. Web retains the pre-existing
latlong2 Vincenty capability, with unrounded output and an explicit
non-convergence boundary; `supportsGlobalWgs84Inverse` is false there. Full
GeographicLib source parity is locked for verified native targets only. This
preserves normal Web batch functionality and never substitutes spherical
geometry. Near-antipodal Web support remains an explicit open dependency.

This helper does not change canonical Record Haversine distance or its radius.
See repository WP02 source/compatibility tests, the geopy mathematical fixture,
and the component lock register for the exact supported evidence scope.

LICENSE contains the vendored MIT and MovingPandas BSD notices for source and
Flutter's packaged third-party notice collection. The existing native API and
64-vector mathematical/concurrent-first-call tests verify integration; they
make no workout-accuracy or physical-device claims.
