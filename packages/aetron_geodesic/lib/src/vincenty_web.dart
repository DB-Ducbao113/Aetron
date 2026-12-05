// Copyright (c) 2026 Aetron contributors. MIT; see LICENSE.
import 'package:latlong2/latlong.dart';

// Preserve the existing Dart/Web ellipsoidal capability without a spherical
// substitution. Global inverse convergence is explicitly native-only.
double distance(double lat1, double lon1, double lat2, double lon2) =>
    const Distance(roundResult: false).distance(LatLng(lat1, lon1), LatLng(lat2, lon2));
const hasGlobalInverse = false;
