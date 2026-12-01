import { computeCanonicalMetrics } from "./index.ts";
import fixture from "../../../../docs/research/wp05_record_worker_fixture_20261201.json" with {
  type: "json",
};

const epoch = Date.parse(fixture.origin_utc);
for (const replay of fixture.cases.slice(0, 2)) {
  Deno.test(`${replay.id}: zero-time conflict cannot change the next edge origin`, () => {
    const rawGpsPoints = replay.events.flatMap((e) =>
      e.kind === "gps" && e.capture_ms != null
        ? [{
          timestamp: new Date(epoch + e.capture_ms).toISOString(),
          latitude: e.lat,
          longitude: e.lon,
          accuracy: 5,
          altitude: 10,
          speed: 2,
          heading: 0,
          device_source: "geolocator_position_stream",
        }]
        : []
    );
    if (rawGpsPoints.length !== 5) throw new Error("Unexpected fixture length");
    const [, , first, conflict, next] = rawGpsPoints;
    if (
      first.timestamp !== conflict.timestamp ||
      first.longitude === conflict.longitude
    ) {
      throw new Error("Expected two distinct positions at the same timestamp");
    }
    const input: Parameters<typeof computeCanonicalMetrics>[0] = {
      workout: {
        id: "synthetic-conflict",
        user_id: "synthetic-user",
        activity_type: "Walking",
        mode: "outdoor",
        started_at: fixture.origin_utc,
        ended_at: new Date(epoch + 6000).toISOString(),
        duration_sec: 6,
        moving_time_sec: 5,
        distance_km: null,
        avg_speed_kmh: null,
        calories_kcal: 0,
        steps: 0,
      },
      rawGpsPoints,
      rawStepIntervals: [],
      userProfile: null,
    };
    const metrics = computeCanonicalMetrics(input);
    const firstOnly = computeCanonicalMetrics({
      ...input,
      rawGpsPoints: rawGpsPoints.filter((point) => point !== conflict),
    });
    if (metrics.routeMatchMetricsJson.raw_gps_point_count !== 5) {
      throw new Error("Archive row count changed");
    }
    // The B-first control trips the existing speed audit. Compare the audit
    // rather than require either arm to emit a displayable route.
    const [actual] = metrics.segmentAudits;
    const [expected] = firstOnly.segmentAudits;
    if (!actual || !expected || actual.endedAt !== next.timestamp) {
      throw new Error("Missing following leg in the audit");
    }
    if (
      JSON.stringify(metrics.segmentAudits) !==
        JSON.stringify(firstOnly.segmentAudits)
    ) {
      throw new Error(
        `Conflict changed the audited path: ${actual.distanceM} m vs ${expected.distanceM} m`,
      );
    }
  });
}

for (const activity of ["Running", "Cycling"]) {
  Deno.test(`${activity}: parsed-time collision preserves the valid anchor and recovery`, () => {
    const makeFix = (s: number, lat: number, device_source = "test") => ({
      timestamp: new Date(epoch + s * 1000).toISOString(),
      latitude: lat,
      longitude: 106,
      altitude: 10,
      speed: 3,
      accuracy: 5,
      heading: 0,
      device_source,
    });
    const start = makeFix(0, 10);
    const a = makeFix(1, 10.00004);
    const b = makeFix(1, 10.000041);
    const following = [makeFix(2, 10.00008), makeFix(3, 10.00012)];
    function evaluate(rawGpsPoints: Array<ReturnType<typeof makeFix>>) {
      return computeCanonicalMetrics({
        workout: {
          id: "synthetic",
          user_id: "synthetic",
          activity_type: activity,
          mode: "outdoor",
          started_at: start.timestamp,
          ended_at: following[1].timestamp,
          duration_sec: 3,
          moving_time_sec: 3,
          distance_km: null,
          avg_speed_kmh: null,
          calories_kcal: null,
          steps: null,
        },
        rawGpsPoints,
        rawStepIntervals: [],
        userProfile: null,
      });
    }
    function same(a: unknown, b: unknown) {
      if (JSON.stringify(a) !== JSON.stringify(b)) {
        throw new Error(
          `Expected ${JSON.stringify(b)}, got ${JSON.stringify(a)}`,
        );
      }
    }
    for (const [first, conflict] of [[a, b], [b, a]]) {
      const duplicate = {
        ...first,
        timestamp: first.timestamp.replace("Z", "+00:00"),
      };
      const invalid = { ...first, latitude: 91 };
      const exact = evaluate([
        start,
        invalid,
        first,
        first,
        duplicate,
        conflict,
        ...following,
      ]);
      same(
        exact.segmentAudits,
        evaluate([start, first, ...following]).segmentAudits,
      );
      same(exact.routeMatchMetricsJson.raw_gps_point_count, 8);
      same(exact.routeMatchMetricsJson.equal_time_duplicate_count, 2);
      same(exact.routeMatchMetricsJson.equal_time_conflict_count, 1);
      same(exact.routeMatchMetricsJson.dropped_segment_count, 0);
      const marker = "geolocator_position_stream_recovery";
      const expected = evaluate([
        start,
        { ...first, device_source: marker },
        ...following,
      ]);
      for (const later of [conflict, invalid, duplicate]) {
        const result = evaluate([start, first, {
          ...later,
          device_source: marker,
        }, ...following]);
        same(result.segmentAudits, expected.segmentAudits);
        same(result.routeMatchMetricsJson.recovery_break_count, 2);
      }
    }
  });
}
