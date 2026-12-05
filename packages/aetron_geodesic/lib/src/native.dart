// Copyright (c) 2026 Aetron contributors. MIT; see LICENSE.
import 'third_party/wgs84_inverse.g.dart' as native;

double distance(double lat1, double lon1, double lat2, double lon2) =>
    native.aetron_wgs84_metres(lat1, lon1, lat2, lon2);

const hasGlobalInverse = true;
