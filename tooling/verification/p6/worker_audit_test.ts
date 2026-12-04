import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";
import previous from "../../../docs/research/wp14_closure_evidence_20261201.json" with {
  type: "json",
};
import ingress from "../../../docs/research/wp14_future_ingress_fixture_20261201.json" with {
  type: "json",
};

type Input = Parameters<typeof computeCanonicalMetrics>[0];
type RawGpsPoint = Input["rawGpsPoints"][number];
const ordinary = "geolocator_position_stream";
const future = `${ordinary}_future_at_receipt`;
const origin = Date.parse(ingress.origin_utc);
const stamp = (ms: number) => new Date(origin + ms).toISOString();

function equal(actual: unknown, expected: unknown) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

function rawFix(ms: number, latitude: number, source: string): RawGpsPoint {
  return {
    timestamp: stamp(ms),
    latitude,
    longitude: 106,
    altitude: 10,
    speed: 2,
    accuracy: 5,
    heading: 0,
    device_source: source,
  };
}

function recorded(
  id: string,
  activity: string,
  rawGpsPoints: RawGpsPoint[],
  endedMs: number,
  duration: number,
  moving: number,
  distanceKm: number,
) {
  const claim = {
    version: 1,
    session_id: id,
    activity_type: activity.toLowerCase(),
    mode: "outdoor",
    distance_km: distanceKm,
    duration_sec: duration,
    moving_time_sec: moving,
    calories_kcal: 0,
    steps: 0,
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: "recorded_gps_distance",
      raw_gps_fix_count: rawGpsPoints.length,
      live_distance_km: distanceKm,
    },
  };
  const result = computeCanonicalMetrics({
    workout: {
      id,
      user_id: "synthetic-owner",
      activity_type: activity,
      mode: "outdoor",
      started_at: stamp(0),
      ended_at: stamp(endedMs),
      duration_sec: duration,
      moving_time_sec: moving,
      distance_km: distanceKm,
      avg_speed_kmh: null,
      calories_kcal: 0,
      steps: 0,
      client_research_result_json: claim,
    },
    rawGpsPoints,
    rawStepIntervals: [],
    userProfile: null,
  });
  const metadata = result.routeMatchMetricsJson;
  return {
    distanceKm: result.distanceKm,
    duration: result.durationSec,
    moving: result.movingTimeSec,
    rawCount: metadata.raw_gps_point_count,
    admittedCount: metadata.accepted_point_count,
    recoveryBreaks: metadata.recovery_break_count,
    equalTimeConflicts: metadata.equal_time_conflict_count,
    reconciliation: metadata.client_scientific_reconciliation,
    audits: result.segmentAudits.map((row) => [
      Date.parse(row.startedAt) - origin,
      Date.parse(row.endedAt) - origin,
      row.distanceM,
    ]),
  };
}

Deno.test("D2-01 flagged ordinary GPS cannot create or bridge audited legs", () => {
  const result = recorded(
    "d2-gap",
    "Walking",
    [
      rawFix(0, 10, ordinary),
      rawFix(2000, 10.00002, ordinary),
      rawFix(3000, 10.00003, future),
      rawFix(4000, 10.00004, ordinary),
      rawFix(6000, 10.00006, ordinary),
    ],
    8000,
    8,
    6,
    0.007,
  );
  equal(result.distanceKm, 0.007);
  equal(result.rawCount, 5);
  // On this meridian, the two legal arc lengths are R * delta latitude,
  // each 2.2239... m. Exclude both flagged incident legs and the cross-gap chord.
  console.log(JSON.stringify({ case: "D2-01", ...result }));
  equal(result.audits, [[0, 2000, 2.22], [4000, 6000, 2.22]]);
});

for (const row of previous.deterministic_observations.after_future) {
  const definition = ingress.cases.find((value) => value.id === row.id)!;
  Deno.test(`${row.id}: existing WP-14 custody at the worker boundary`, () => {
    const points = row.raw_capture_rows.map((raw) => {
      const event = definition.events.find((e) =>
        e.capture_ms === raw.capture_ms
      )!;
      if (event.kind !== "gps" || typeof event.lat !== "number") {
        throw new Error(
          `No GPS fixture event for ${row.id}: ${raw.capture_ms}`,
        );
      }
      return rawFix(raw.capture_ms, event.lat, raw.lane);
    });
    const summary = row.persisted.find((entry) => !entry.is_checkpoint)!;
    const result = recorded(
      row.id,
      row.mode,
      points,
      definition.events[definition.events.length - 1].receipt_ms,
      summary.duration_sec,
      summary.moving_sec,
      summary.distance_km,
    );
    const expectedRaw = row.id.includes("-paused-") ? 4 : 5;
    equal(
      [result.rawCount, result.distanceKm, result.duration, result.moving],
      [
        expectedRaw,
        summary.distance_km,
        summary.duration_sec,
        summary.moving_sec,
      ],
    );
    console.log(JSON.stringify({ case: row.id, ...result }));
  });
}
