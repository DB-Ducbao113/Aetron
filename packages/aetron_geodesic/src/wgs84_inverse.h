/* Copyright (c) 2026 Aetron contributors. MIT; see LICENSE.
 * The called GeographicLib source is unmodified and retains its MIT notice. */
#ifndef AETRON_WGS84_INVERSE_H
#define AETRON_WGS84_INVERSE_H
#if defined(_WIN32)
#define AETRON_GEO_EXPORT __declspec(dllexport)
#else
#define AETRON_GEO_EXPORT __attribute__((visibility("default")))
#endif
AETRON_GEO_EXPORT double aetron_wgs84_metres(double lat1, double lon1,
                                           double lat2, double lon2);
#endif
