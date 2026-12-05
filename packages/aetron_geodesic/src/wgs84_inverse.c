/* Copyright (c) 2026 Aetron contributors. MIT; see LICENSE. */
#include "wgs84_inverse.h"
#include "geodesic.h"

static struct geod_geodesic wgs84;
static void init_wgs84(void) {
  /* Exact geopy WGS84 constants/units: km, flattening; output converted to m.
   * No scientific coefficients or tolerances are changed. */
  geod_init(&wgs84, 6378.137, 1.0 / 298.257223563);
}
#if defined(_WIN32)
#include <windows.h>
static INIT_ONCE once = INIT_ONCE_STATIC_INIT;
static BOOL CALLBACK init_once(PINIT_ONCE ignored, PVOID arg, PVOID *context) {
  (void)ignored; (void)arg; (void)context;
  init_wgs84();
  return TRUE;
}
#else
#include <pthread.h>
static pthread_once_t once = PTHREAD_ONCE_INIT;
#endif

double aetron_wgs84_metres(double lat1, double lon1, double lat2, double lon2) {
#if defined(_WIN32)
  InitOnceExecuteOnce(&once, init_once, 0, 0);
#else
  pthread_once(&once, init_wgs84);
#endif
  double distance_km;
  geod_inverse(&wgs84, lat1, lon1, lat2, lon2, &distance_km, 0, 0);
  return distance_km * 1000.0;
}
