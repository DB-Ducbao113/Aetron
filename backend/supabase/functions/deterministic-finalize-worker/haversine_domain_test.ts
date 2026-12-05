import { computeCanonicalMetrics, haversineMeters } from "./index.ts";

Deno.test("spherical antipodes stay inside the inverse haversine domain", () => {
  const meters = haversineMeters({ lat: -12, lng: 0 }, { lat: 12, lng: 180 });
  if (
    !Number.isFinite(meters) || Math.abs(meters - Math.PI * 6371000) > 0.001
  ) {
    throw new Error(
      `Antipodal sphere distance must be half circumference: ${meters}`,
    );
  }
});

function replay(
  activity: string,
  first: [number, number],
  last: [number, number],
  seconds = 1,
) {
  const startedAt = "2026-12-05T00:00:00Z";
  return computeCanonicalMetrics({
    workout: {
      id: "geometry-fixture",
      user_id: "owner",
      activity_type: activity,
      mode: "outdoor",
      started_at: startedAt,
      ended_at: "2026-12-05T00:05:00Z",
      duration_sec: 300,
      moving_time_sec: null,
      distance_km: null,
      avg_speed_kmh: null,
      steps: 0,
      calories_kcal: null,
    },
    rawGpsPoints: [first, last].map(([latitude, longitude], index) => ({
      timestamp: new Date(Date.parse(startedAt) + index * seconds * 1000)
        .toISOString(),
      latitude,
      longitude,
      altitude: null,
      speed: null,
      accuracy: 5,
      heading: null,
      device_source: "geometry-fixture",
    })),
    rawStepIntervals: [],
    userProfile: null,
  });
}

for (const activity of ["walking", "running", "cycling"]) {
  Deno.test(`${activity}: antipodal roundoff cannot create NaN canonical meters`, () => {
    // The spherical haversine rounds to 1.0000000000000002 for these antipodes.
    const result = replay(activity, [-12, 0], [12, 180]);
    if (!Number.isFinite(result.distanceKm) || result.distanceKm !== 0) {
      throw new Error(
        `Impossible one-second leg must remain finite: ${result.distanceKm}`,
      );
    }
    if (
      result.routeMatchMetricsJson.dropped_segment_count !== 1 ||
      result.segmentAudits.length !== 0
    ) {
      throw new Error(
        "Impossible speed must drop the leg, never emit a valid NaN audit",
      );
    }
  });
}

Deno.test("an antimeridian edge has the same meters as its short equatorial arc", () => {
  const dateline = replay("walking", [0, 179.999995], [0, -179.999995]);
  const ordinary = replay("walking", [0, 0], [0, 0.00001]);
  if (
    dateline.distanceKm !== ordinary.distanceKm || dateline.distanceKm !== 0.001
  ) {
    throw new Error("Longitude representation must preserve the short edge");
  }
});

Deno.test("worker preserves its 6371000 m sphere independently of pace audit", () => {
  const result = replay("cycling", [0, 0], [0, 0.0005], 5);
  // Equatorial analytic arc R*pi*0.0005/180 = 55.597463 m, audit rounds to cm.
  if (result.segmentAudits[0]?.distanceM !== 55.6) {
    throw new Error("Existing worker radius convention must be preserved");
  }
});
