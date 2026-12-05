import { computeCanonicalMetrics, haversineMeters } from "./index.ts";
import fixture from "../../../../test/fixtures/adaptive_haversine_vectors.json" with {
  type: "json",
};

Deno.test("worker Haversine matches independent spherical vectors used by Dart", () => {
  for (const row of fixture.vectors) {
    const meters = haversineMeters({ lat: row.start[0], lng: row.start[1] }, {
      lat: row.end[0],
      lng: row.end[1],
    });
    if (Math.abs(meters - row.meters) > row.tolerance_m) {
      throw new Error(`${row.id}: expected ${row.meters}, got ${meters}`);
    }
  }
});

Deno.test("worker GPS distance uses the client Haversine radius without a second radius convention", () => {
  const started = Date.parse("2026-12-01T00:00:00Z");
  const expectedMeters = 6378137 * Math.PI / 180 * 0.001;
  const result = computeCanonicalMetrics({
    workout: {
      id: "00000000-0000-0000-0000-000000000001",
      user_id: "00000000-0000-0000-0000-000000000002",
      activity_type: "walking",
      mode: "outdoor",
      started_at: new Date(started).toISOString(),
      ended_at: new Date(started + 100000).toISOString(),
      duration_sec: 100,
      moving_time_sec: null,
      distance_km: null,
      avg_speed_kmh: null,
      calories_kcal: null,
      steps: null,
    },
    rawGpsPoints: Array.from({ length: 21 }, (_, i) => ({
      timestamp: new Date(started + i * 5000).toISOString(),
      latitude: 0,
      longitude: i * 0.00005,
      altitude: null,
      speed: null,
      accuracy: 3,
      heading: null,
      device_source: "test",
    })),
    rawStepIntervals: [],
    userProfile: null,
  });
  // Public worker output is kilometres rounded to three decimal places.
  const expectedKm = Math.round(expectedMeters) / 1000;
  if (result.distanceKm !== expectedKm) {
    throw new Error(
      `client sphere expects ${expectedKm} km, got ${result.distanceKm}`,
    );
  }
  const audited = result.segmentAudits.reduce(
    (total, segment) => total + segment.distanceM,
    0,
  );
  // Each segment audit is independently rounded to two decimal places.
  if (
    Math.abs(audited - expectedMeters) >
      result.segmentAudits.length * 0.005 + 1e-9
  ) {
    throw new Error(
      `client sphere expects ${expectedMeters} m, audited ${audited}`,
    );
  }
});
